import json
import os
import logging
from datetime import datetime, timedelta
from typing import Optional
import secrets
import string

import jwt
import requests
from fastapi import FastAPI, HTTPException, Query, Depends
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel, ValidationError

# Setup logging
logging.basicConfig(
    filename="usage.md",
    level=logging.INFO,
    format="| %(asctime)s | %(message)s |"
)
logger = logging.getLogger(__name__)

app = FastAPI(title="Embedding Gateway", version="1.0.0")
security = HTTPBearer()

# Configuration
JWT_SECRET = os.getenv("JWT_SECRET", "your-secret-key-change-in-production")
JWT_ALGORITHM = "HS256"
JWT_EXPIRY_HOURS = 24
MODELS_CONFIG_FILE = "models.json"
KEYS_FILE = "keys.json"

# Pydantic models
class TextInput(BaseModel):
    text: str

    class Config:
        min_items = 1

class EmbeddingResponse(BaseModel):
    model: str
    embedding: list
    dimensions: int

class AuthResponse(BaseModel):
    token: str
    expires_in: int

# Utility functions
def load_json_file(filepath: str, default: any) -> dict:
    """Load JSON file, return default if not exists."""
    if os.path.exists(filepath):
        try:
            with open(filepath, "r") as f:
                return json.load(f)
        except (json.JSONDecodeError, IOError):
            return default
    return default

def save_json_file(filepath: str, data: dict) -> None:
    """Save data to JSON file."""
    with open(filepath, "w") as f:
        json.dump(data, f, indent=2)

def load_models_config() -> dict:
    """Load model registry from models.json."""
    return load_json_file(MODELS_CONFIG_FILE, {})

def load_active_keys() -> dict:
    """Load active API keys from keys.json."""
    return load_json_file(KEYS_FILE, {})

def verify_jwt_token(credentials: HTTPAuthorizationCredentials) -> dict:
    """Verify and decode JWT token."""
    try:
        payload = jwt.decode(credentials.credentials, JWT_SECRET, algorithms=[JWT_ALGORITHM])
        return payload
    except jwt.ExpiredSignatureError:
        raise HTTPException(status_code=401, detail="Token expired")
    except jwt.InvalidTokenError:
        raise HTTPException(status_code=401, detail="Invalid token")

def create_jwt_token(client_id: str) -> tuple[str, int]:
    """Create JWT token with client_id and expiry."""
    expiry_time = datetime.utcnow() + timedelta(hours=JWT_EXPIRY_HOURS)
    payload = {
        "client_id": client_id,
        "exp": expiry_time
    }
    token = jwt.encode(payload, JWT_SECRET, algorithm=JWT_ALGORITHM)
    expires_in = JWT_EXPIRY_HOURS * 3600  # seconds
    return token, expires_in

def log_request(client_id: str, endpoint: str, model: Optional[str] = None) -> None:
    """Log API usage to usage.md."""
    timestamp = datetime.utcnow().isoformat()
    message = f"{client_id} | {endpoint} | {model or 'N/A'} | {timestamp}"
    logger.info(message)

# Endpoints
@app.post("/auth/new", response_model=AuthResponse)
async def auth_new(password: str = Query(..., min_length=1)):
    """
    Authenticate with a password and receive a JWT token.
    Password must be pre-generated and stored in keys.json.
    """
    active_keys = load_active_keys()
    
    # Check if password exists in active keys
    client_id = active_keys.get(password)
    if not client_id:
        raise HTTPException(status_code=401, detail="Invalid password")
    
    # Generate JWT token
    token, expires_in = create_jwt_token(client_id)
    log_request(client_id, "/auth/new")
    
    return AuthResponse(token=token, expires_in=expires_in)

@app.post("/embed", response_model=EmbeddingResponse)
async def embed(
    payload: TextInput,
    model: str = Query("minilm", regex="^[a-zA-Z0-9_-]+$"),
    credentials: HTTPAuthorizationCredentials = Depends(security)
):
    """
    Generate embeddings for text using specified model.
    Routes to appropriate backend based on model parameter.
    """
    # Verify JWT
    token_data = verify_jwt_token(credentials)
    client_id = token_data.get("client_id")
    
    # Validate text input
    if not payload.text or not isinstance(payload.text, str):
        raise HTTPException(status_code=400, detail="Invalid text input")
    
    try:
        payload.text.encode('utf-8')
    except UnicodeEncodeError:
        raise HTTPException(status_code=400, detail="Invalid UTF-8 encoding")
    
    # Load model config
    models = load_models_config()
    if model not in models:
        raise HTTPException(status_code=400, detail=f"Model '{model}' not found")
    
    model_config = models[model]
    backend = model_config.get("backend")
    
    # Route to backend through registered services
    if backend == "sentence_transformers":
        embedding = generate_minilm_embedding(payload.text)
        dimensions = len(embedding)
    elif backend == "ollama":
        embedding = generate_ollama_embedding(payload.text, model_config)
        dimensions = len(embedding)
    else:
        raise HTTPException(status_code=500, detail=f"Unknown backend: {backend}")
    
    log_request(client_id, "/embed", model)
    
    return EmbeddingResponse(model=model, embedding=embedding, dimensions=dimensions)

def generate_minilm_embedding(text: str) -> list:
    """Route MiniLM embedding generation to the embedding_minilm service."""
    try:
        response = requests.post(
            "http://embedding_minilm:8001/embed",
            json={"text": text},
            timeout=30,
        )
        response.raise_for_status()
        data = response.json()
        return data.get("embedding", [])
    except requests.RequestException as e:
        raise HTTPException(status_code=503, detail=f"MiniLM service error: {str(e)}")

def generate_ollama_embedding(text: str, model_config: dict) -> list:
    """Generate embedding using Ollama backend."""
    import requests
    ollama_host = model_config.get("host", "http://ollama:11434")
    ollama_model = model_config.get("model_name", "nomic-embed-text")
    
    try:
        response = requests.post(
            f"{ollama_host}/api/embed",
            json={"model": ollama_model, "input": text},
            timeout=30
        )
        response.raise_for_status()
        data = response.json()
        return data.get("embedding", [])
    except requests.RequestException as e:
        raise HTTPException(status_code=503, detail=f"Ollama service error: {str(e)}")

@app.get("/health")
async def health_check():
    """Health check endpoint."""
    return {"status": "ok"}

@app.on_event("startup")
async def startup_event():
    """Initialize app on startup."""
    # Create usage.md header if not exists
    if not os.path.exists("usage.md"):
        with open("usage.md", "w") as f:
            f.write("# API Usage Log\n\n")
            f.write("| Timestamp | Client ID | Endpoint | Model |\n")
            f.write("|-----------|-----------|----------|-------|\n")
    
    logger.info("Application started")

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)

import os
from fastapi import FastAPI
from pydantic import BaseModel
from sentence_transformers import SentenceTransformer

app = FastAPI(title="MiniLM Embedding Service")

# Load model
MODEL_NAME = os.getenv("SERVICE_MODEL", "all-MiniLM-L6-v2")
model = SentenceTransformer(MODEL_NAME)

class EmbedRequest(BaseModel):
    text: str

class EmbedResponse(BaseModel):
    embedding: list
    dimensions: int

@app.post("/embed", response_model=EmbedResponse)
async def embed(request: EmbedRequest):
    """Generate embeddings for text."""
    embedding = model.encode(request.text, convert_to_tensor=False).tolist()
    return EmbedResponse(embedding=embedding, dimensions=len(embedding))

@app.get("/health")
async def health():
    """Health check."""
    return {"status": "ok", "model": MODEL_NAME}

if __name__ == "__main__":
    import uvicorn
    port = int(os.getenv("SERVICE_PORT", 8001))
    uvicorn.run(app, host="0.0.0.0", port=port)

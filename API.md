# API Documentation

## Base URL

```
https://localhost  # Development
https://api.example.com  # Production
```

## Authentication

All endpoints except `/auth/new` and `/health` require JWT token in the `Authorization` header:

```
Authorization: Bearer <JWT_TOKEN>
```

## Endpoints

### 1. Authentication

#### `POST /auth/new`

Get a JWT token using a pre-generated password.

**Parameters:**
- `password` (query, required): Pre-generated API password

**Request:**
```bash
curl -X POST "https://localhost/auth/new?password=YOUR_PASSWORD" \
  -H "Content-Type: application/json" \
  -k
```

**Response (200):**
```json
{
  "token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJjbGllbnRfaWQiOiJ0ZXN0X2NsaWVudCIsImV4cCI6MTcwMjM2MDI1OH0.xyz...",
  "expires_in": 86400
}
```

**Response (401):**
```json
{
  "detail": "Invalid password"
}
```

**Notes:**
- Token expires in 24 hours (configurable)
- Password must exist in `keys.json`
- No database lookup; flat-file registry only

---

### 2. Embedding Generation

#### `POST /embed`

Generate embeddings for text using a specified model.

**Query Parameters:**
- `model` (required): Model name from `models.json` (default: `minilm`)

**Request Body:**
```json
{
  "text": "Your text to embed here"
}
```

**Request:**
```bash
TOKEN="eyJ0eXAiOiJKV1QiLCJhbGc..."

curl -X POST "https://localhost/embed?model=minilm" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"text": "Hello, world!"}' \
  -k
```

**Response (200):**
```json
{
  "model": "minilm",
  "embedding": [
    -0.123456,
    0.234567,
    -0.345678,
    ...
  ],
  "dimensions": 384
}
```

**Response (400 - Invalid Input):**
```json
{
  "detail": "Invalid text input"
}
```

**Response (400 - UTF-8 Error):**
```json
{
  "detail": "Invalid UTF-8 encoding"
}
```

**Response (400 - Model Not Found):**
```json
{
  "detail": "Model 'unknown' not found"
}
```

**Response (401 - Unauthorized):**
```json
{
  "detail": "Invalid token"
}
```

**Response (401 - Token Expired):**
```json
{
  "detail": "Token expired"
}
```

**Response (503 - Service Unavailable):**
```json
{
  "detail": "Ollama service error: Connection refused"
}
```

**Validation Rules:**
- `text` must be a non-empty string
- `text` must be valid UTF-8
- `model` must match regex `^[a-zA-Z0-9_-]+$`
- `model` must exist in `models.json`

**Available Models:**

See `models.json` for current registry. Default models:

| Model | Backend | Dimensions | Speed | Description |
|-------|---------|------------|-------|-------------|
| `minilm` | sentence-transformers | 384 | Fast | Lightweight, CPU-friendly |
| `ollama` | Ollama | 768 | Variable | Flexible, extensible |

---

### 3. Health Check

#### `GET /health`

Check if the API is running.

**Request:**
```bash
curl -s https://localhost/health -k | jq .
```

**Response (200):**
```json
{
  "status": "ok"
}
```

---

## Error Responses

All errors follow this format:

```json
{
  "detail": "Error message here"
}
```

### Common Status Codes

| Code | Meaning |
|------|---------|
| 200 | Success |
| 400 | Bad Request (validation error) |
| 401 | Unauthorized (auth error) |
| 403 | Forbidden |
| 503 | Service Unavailable (backend down) |

---

## JWT Token Format

Tokens are signed with HS256 and contain:

```json
{
  "client_id": "test_client",
  "exp": 1702360258
}
```

**Decode a token (for debugging):**
```bash
TOKEN="eyJ0eXAi..."
echo $TOKEN | cut -d. -f2 | base64 -d | jq .
```

---

## Rate Limiting

No built-in rate limiting. Implement at Nginx level if needed:

```nginx
limit_req_zone $binary_remote_addr zone=api:10m rate=100r/m;

location /embed {
    limit_req zone=api burst=10 nodelay;
    proxy_pass http://gateway:8000;
}
```

---

## Logging

All requests logged to `usage.md`:

```markdown
| 2024-01-15T10:30:05.123456 | test_client | /auth/new | N/A |
| 2024-01-15T10:30:10.234567 | test_client | /embed | minilm |
```

**Format:** `| timestamp | client_id | endpoint | model |`

---

## Examples

### Full Workflow

```bash
#!/bin/bash
set -e

# 1. Get token
TOKEN=$(curl -s -k -X POST "https://localhost/auth/new?password=OqO0J87jvBHt9PG8DdOPpfhxcDk67Af" \
  | jq -r '.token')

echo "Token: $TOKEN"

# 2. Generate embedding
RESPONSE=$(curl -s -k -X POST "https://localhost/embed?model=minilm" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"text": "The quick brown fox"}')

echo "Embedding:"
echo $RESPONSE | jq '.embedding | .[0:5]'  # First 5 values

echo "Dimensions: $(echo $RESPONSE | jq '.dimensions')"
```

### Using with Python

```python
import requests
import json

BASE_URL = "https://localhost"
PASSWORD = "OqO0J87jvBHt9PG8DdOPpfhxcDk67Af"

# Get token
auth_resp = requests.post(
    f"{BASE_URL}/auth/new?password={PASSWORD}",
    verify=False
)
token = auth_resp.json()["token"]

# Generate embedding
embed_resp = requests.post(
    f"{BASE_URL}/embed?model=minilm",
    headers={"Authorization": f"Bearer {token}"},
    json={"text": "Hello, world!"},
    verify=False
)

embedding = embed_resp.json()
print(f"Dimensions: {embedding['dimensions']}")
print(f"First 5 values: {embedding['embedding'][:5]}")
```

### Using with curl

```bash
# Store password
PASSWORD="OqO0J87jvBHt9PG8DdOPpfhxcDk67Af"

# Get token and save
curl -s -k -X POST "https://localhost/auth/new?password=$PASSWORD" \
  | jq -r '.token' > token.txt

TOKEN=$(cat token.txt)

# Use token for embedding
curl -k -X POST "https://localhost/embed?model=minilm" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"text": "Your text here"}' \
  | jq .
```

---

## Pagination

Not applicable (embeddings are single-request operations).

---

## Versioning

No API versioning. All endpoints at `/v1/` in future if needed.

---

## Support

For issues:
1. Check `logs/usage.md` for request history
2. View container logs: `docker-compose logs gateway`
3. Test health endpoint: `curl https://localhost/health -k`

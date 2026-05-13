#!/bin/bash

# Test script for embedding gateway API
# Usage: ./test_api.sh [password] [text]

set -e

GATEWAY_URL="${GATEWAY_URL:-https://localhost}"
PASSWORD="${1:-OqO0J87jvBHt9PG8DdOPpfhxcDk67Af}"
TEXT="${2:-Hello, world!}"
MODEL="${3:-minilm}"

echo "================================"
echo "Embedding Gateway API Test"
echo "================================"
echo ""

# Step 1: Get JWT Token
echo "📌 Step 1: Authenticating with password..."
echo "URL: POST $GATEWAY_URL/auth/new?password=$PASSWORD"
echo ""

AUTH_RESPONSE=$(curl -s -k -X POST \
    "$GATEWAY_URL/auth/new?password=$PASSWORD" \
    -H "Content-Type: application/json")

echo "Response:"
echo "$AUTH_RESPONSE" | jq . || echo "$AUTH_RESPONSE"
echo ""

TOKEN=$(echo "$AUTH_RESPONSE" | jq -r '.token' 2>/dev/null)
EXPIRES=$(echo "$AUTH_RESPONSE" | jq -r '.expires_in' 2>/dev/null)

if [ -z "$TOKEN" ] || [ "$TOKEN" == "null" ]; then
    echo "❌ Failed to obtain token!"
    exit 1
fi

echo "✅ Token obtained!"
echo "   Expires in: $EXPIRES seconds"
echo ""

# Step 2: Generate Embedding
echo "📌 Step 2: Generating embedding for text..."
echo "URL: POST $GATEWAY_URL/embed?model=$MODEL"
echo "Text: \"$TEXT\""
echo ""

EMBED_RESPONSE=$(curl -s -k -X POST \
    "$GATEWAY_URL/embed?model=$MODEL" \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"text\": \"$TEXT\"}")

echo "Response:"
echo "$EMBED_RESPONSE" | jq . || echo "$EMBED_RESPONSE"
echo ""

DIMENSIONS=$(echo "$EMBED_RESPONSE" | jq -r '.dimensions' 2>/dev/null)
if [ ! -z "$DIMENSIONS" ] && [ "$DIMENSIONS" != "null" ]; then
    echo "✅ Embedding generated!"
    echo "   Model: $MODEL"
    echo "   Dimensions: $DIMENSIONS"
else
    echo "❌ Failed to generate embedding"
fi

echo ""
echo "================================"
echo "✅ Test Complete!"
echo "================================"

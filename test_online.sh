#!/bin/bash
# Test the online embedding gateway API
# Usage: ./test_online.sh [password] [text] [model]

set -e

GATEWAY_URL="${GATEWAY_URL:-https://framework.srv1275643.hstgr.cloud}"
PASSWORD="${1:-OqO0J87jvBHt9PG8DdOPpfhxcDk67Af}"
TEXT="${2:-Hello, world!}"
MODEL="${3:-minilm}"

echo "╔════════════════════════════════════════════════════════════╗"
echo "║     Testing Online Embedding Gateway                      ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""
echo "🌐 URL: $GATEWAY_URL"
echo "🔑 Password: $PASSWORD"
echo "📝 Text: \"$TEXT\""
echo "🤖 Model: $MODEL"
echo ""

# Step 1: Get JWT Token
echo "📌 Step 1: Authenticating..."
AUTH_RESPONSE=$(curl -s -X POST \
    "$GATEWAY_URL/auth/new?password=$PASSWORD" \
    -H "Content-Type: application/json")

echo "Response:"
echo "$AUTH_RESPONSE" | jq . || echo "$AUTH_RESPONSE"
echo ""

TOKEN=$(echo "$AUTH_RESPONSE" | jq -r '.token' 2>/dev/null)
if [ -z "$TOKEN" ] || [ "$TOKEN" == "null" ]; then
    echo "❌ Failed to obtain token!"
    exit 1
fi

echo "✅ Token obtained!"

# Step 2: Generate Embedding
echo "📌 Step 2: Generating embedding..."
EMBED_RESPONSE=$(curl -s -X POST \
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
    echo ""
    echo "╔════════════════════════════════════════════════════════════╗"
    echo "║                    🎉 SUCCESS!                             ║"
    echo "║   Your embedding gateway is online and working!           ║"
    echo "╚════════════════════════════════════════════════════════════╝"
else
    echo "❌ Failed to generate embedding"
    exit 1
fi

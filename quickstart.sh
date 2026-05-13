#!/bin/bash
# Quick Start Script for Embedding Gateway

set -e

echo "╔════════════════════════════════════════════════════════════╗"
echo "║     Embedding Gateway - Quick Start Setup                  ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

cd /srv/local_run

# Step 1: Verify Docker
echo "✓ Checking Docker..."
docker --version > /dev/null || { echo "✗ Docker not found!"; exit 1; }
docker compose version > /dev/null || { echo "✗ Docker Compose not found!"; exit 1; }

# Step 2: Show generated key
echo "✓ API Key Generated:"
echo "  Password: OqO0J87jvBHt9PG8DdOPpfhxcDk67Af"
echo "  Client:   test_client"
echo ""

# Step 3: Show file structure
echo "✓ Project Files Created:"
ls -1 *.py *.md *.json *.sh 2>/dev/null | head -10
echo "  ... and more (see README.md)"
echo ""

# Step 4: Show next steps
echo "╔════════════════════════════════════════════════════════════╗"
echo "║                     NEXT STEPS                              ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""
echo "1. Start the services:"
echo "   cd /srv/local_run"
echo "   docker compose up --build"
echo ""
echo "2. In another terminal, test the API:"
echo "   cd /srv/local_run"
echo "   ./test_api.sh OqO0J87jvBHt9PG8DdOPpfhxcDk67Af 'Hello, world!'"
echo ""
echo "3. Generate more API keys:"
echo "   ./generate_key.sh my_client_name"
echo ""
echo "4. Check logs:"
echo "   docker compose logs -f gateway"
echo ""
echo "╔════════════════════════════════════════════════════════════╗"
echo "║                  DOCUMENTATION                              ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""
echo "📖 README.md              - Quick start guide"
echo "📖 API.md                 - API endpoint documentation"
echo "📖 DEPLOYMENT.md          - Production deployment guide"
echo "📖 CONFIGURATION.md       - Configuration reference"
echo "📖 PROJECT_SUMMARY.md     - Project overview & architecture"
echo ""
echo "✨ Setup complete! Ready to deploy."
echo ""

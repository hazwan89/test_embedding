#!/bin/bash

# Generate random API key and add to keys.json
# Usage: ./generate_key.sh [client_id]

set -e

KEYS_FILE="keys.json"
CLIENT_ID=${1:-"client_$(date +%s)"}

# Generate random password (32 chars, alphanumeric + special)
PASSWORD=$(openssl rand -base64 24 | tr -d '=+/' | head -c 32)

# Initialize keys.json if it doesn't exist
if [ ! -f "$KEYS_FILE" ]; then
    echo "{}" > "$KEYS_FILE"
fi

# Read current keys, add new one, and write back
python3 << EOF
import json

with open("$KEYS_FILE", "r") as f:
    keys = json.load(f)

keys["$PASSWORD"] = "$CLIENT_ID"

with open("$KEYS_FILE", "w") as f:
    json.dump(keys, f, indent=2)

print(f"✓ New key generated for client: $CLIENT_ID")
print(f"  Password: $PASSWORD")
print(f"  Store this password securely!")
EOF

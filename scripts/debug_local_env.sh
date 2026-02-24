#!/bin/bash
# Load credentials from application_default_credentials.json (simulated)
export GOOGLE_WORKSPACE_CLIENT_ID="${GOOGLE_WORKSPACE_CLIENT_ID:-YOUR_CLIENT_ID}"
export GOOGLE_WORKSPACE_CLIENT_SECRET="${GOOGLE_WORKSPACE_CLIENT_SECRET:-YOUR_CLIENT_SECRET}"
export GOOGLE_WORKSPACE_REFRESH_TOKEN="${GOOGLE_WORKSPACE_REFRESH_TOKEN:-YOUR_REFRESH_TOKEN}"
export GOOGLE_WORKSPACE_ENABLED_CAPABILITIES='["docs", "drive", "gmail", "calendar"]'
export PORT=8001
echo "Starting local MCP server on port 8001..."
../.venv/bin/python -u ../mcp_server/mcp_server.py > ../logs/server_local_auth.log 2>&1 &
SERVER_PID=$!
echo "Server PID: $SERVER_PID"

sleep 5

echo "Running test_doc_creation.sh against local server..."
export MCP_BASE_URL="http://localhost:8001"
# We need a dummy token for the script, but the server doesn't validate it in this local setup 
# (unless we implemented auth validation in mcp_server.py, which we didn't see)
export TOKEN="dummy_token"

bash test_doc_creation.sh

echo "Stopping server..."
kill $SERVER_PID
cat ../logs/server_local_auth.log

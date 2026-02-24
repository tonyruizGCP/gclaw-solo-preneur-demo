#!/bin/bash
export MCP_BASE_URL="https://workspace-mcp-stateless-39067166180.us-central1.run.app"
TOKEN=$(gcloud auth print-identity-token)
SSE_LOG="tools_list.log"
rm -f "$SSE_LOG"

echo "Starting SSE..."
curl -N -H "Authorization: Bearer $TOKEN" "${MCP_BASE_URL}/sse" > "$SSE_LOG" 2>&1 &
SSE_PID=$!

echo "Waiting for session..."
MAX_RETRIES=30
SESSION_DATA=""
for ((i=1; i<=MAX_RETRIES; i++)); do
  if grep -q "event: endpoint" "$SSE_LOG"; then
    SESSION_DATA=$(grep -A 1 "event: endpoint" "$SSE_LOG" | grep "data: " | sed 's/data: //' | tr -d '\r' | xargs)
    break
  fi
  sleep 1
done

if [ -z "$SESSION_DATA" ]; then
  echo "Failed to get session."
  cat "$SSE_LOG"
  kill $SSE_PID
  exit 1
fi

echo "Session: $SESSION_DATA"

# Send initialize request
echo "Sending initialize..."
curl -s -X POST -H "Authorization: Bearer $TOKEN" \
  "${MCP_BASE_URL}${SESSION_DATA}" \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "id": 0,
    "method": "initialize",
    "params": {
      "protocolVersion": "2024-11-05",
      "capabilities": {},
      "clientInfo": {
        "name": "debug_script",
        "version": "1.0"
      }
    }
  }' > /dev/null

echo "Sending notifications/initialized..."
curl -s -X POST -H "Authorization: Bearer $TOKEN" \
  "${MCP_BASE_URL}${SESSION_DATA}" \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "method": "notifications/initialized"
  }' > /dev/null

echo "Sending tools/list..."

curl -s -X POST -H "Authorization: Bearer $TOKEN" \
  "${MCP_BASE_URL}${SESSION_DATA}" \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "id": 1,
    "method": "tools/list",
    "params": {}
  }' > /dev/null

echo "Waiting for result..."
sleep 5
grep "event: message" "$SSE_LOG" -A 1 | grep "data: " | tail -n 1
kill $SSE_PID

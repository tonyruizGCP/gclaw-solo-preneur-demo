#!/bin/bash
SSE_LOG="sse_local.log"
MCP_URL="http://localhost:8000/sse"

# Start SSE connection
echo "Starting SSE connection..."
curl -N -s "$MCP_URL" > "$SSE_LOG" 2>&1 &
SSE_PID=$!

# Wait for session ID
echo "Waiting for session URI..."
sleep 2

if grep -q "event: endpoint" "$SSE_LOG"; then
    SESSION_DATA=$(grep -A 1 "event: endpoint" "$SSE_LOG" | grep "data: " | sed 's/data: //' | tr -d '\r' | xargs)
    echo "Session Endpoint: $SESSION_DATA"
else
    echo "Failed to get session endpoint."
    cat "$SSE_LOG"
    kill $SSE_PID
    exit 1
fi

FULL_URL="http://localhost:8000${SESSION_DATA}"
echo "Sending tools/list to $FULL_URL"

# Send initialize request
echo "Sending initialize..."
curl -s -X POST "$FULL_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "id": 0,
    "method": "initialize",
    "params": {
      "protocolVersion": "2024-11-05",
      "capabilities": {},
      "clientInfo": {
        "name": "manual_test",
        "version": "1.0"
      }
    }
  }' > /dev/null

# Send initialized notification
echo "Sending notifications/initialized..."
curl -s -X POST "$FULL_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "method": "notifications/initialized"
  }' > /dev/null

# Send tools/list request
echo "Sending tools/list..."
curl -v -X POST "$FULL_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "id": 1,
    "method": "tools/list",
    "params": {}
  }'

# Wait for response
sleep 2
echo "SSE Log content:"
cat "$SSE_LOG"

kill $SSE_PID

#!/bin/bash
# debug_sse.sh - Debugs the SSE connection to the MCP server

# 1. Configuration
export MCP_BASE_URL="https://workspace-mcp-stateless-39067166180.us-central1.run.app"
TOKEN=$(gcloud auth print-identity-token)

if [ -z "$TOKEN" ]; then
  echo "Error: Could not retrieve identity token."
  exit 1
fi

echo "Debugging SSE session..."
SSE_LOG="debug_sse_output.log"
rm -f "$SSE_LOG"

# Start SSE listener in background with verbose output
echo "Starting curl..."
curl -v -N -H "Authorization: Bearer $TOKEN" "${MCP_BASE_URL}/sse" > "$SSE_LOG" 2>&1 &
SSE_PID=$!
echo "Curl PID: $SSE_PID"

# Wait for the endpoint event with polling
echo "Waiting for session URI..."
MAX_RETRIES=30
for ((i=1; i<=MAX_RETRIES; i++)); do
  if grep -q "event: endpoint" "$SSE_LOG"; then
    echo "Found endpoint event!"
    SESSION_DATA=$(grep -A 1 "event: endpoint" "$SSE_LOG" | grep "data: " | sed 's/data: //')
    echo "Session URI: $SESSION_DATA"
    
    # Clean up
    kill $SSE_PID
    exit 0
  fi
  
  echo "Attempt $i/$MAX_RETRIES: Waiting..."
  sleep 1
done

echo "Error: Timed out waiting for SSE session."
echo "--- LOG CONTENT ---"
cat "$SSE_LOG"
echo "-------------------"

kill $SSE_PID
exit 1

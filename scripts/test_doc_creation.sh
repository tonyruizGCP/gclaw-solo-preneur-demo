#!/bin/bash
# test_doc_creation.sh - Creates a Google Doc via the MCP server using curl

# 1. Configuration
export MCP_BASE_URL="${MCP_BASE_URL:-https://workspace-mcp-stateless-39067166180.us-central1.run.app}"
TOKEN=$(gcloud auth print-identity-token)

if [ -z "$TOKEN" ]; then
  echo "Error: Could not retrieve identity token."
  exit 1
fi

echo "Establishing SSE session..."
SSE_LOG="sse_output.log"
rm -f "$SSE_LOG"

# Start SSE listener in background
curl -s -N -H "Authorization: Bearer $TOKEN" "${MCP_BASE_URL}/sse" > "$SSE_LOG" &
SSE_PID=$!

# Wait for the endpoint event
echo "Waiting for session URI..."
MAX_RETRIES=30
for ((i=1; i<=MAX_RETRIES; i++)); do
  # Check if we found the endpoint event
  if grep -q "event: endpoint" "$SSE_LOG"; then
    SESSION_DATA=$(grep -A 1 "event: endpoint" "$SSE_LOG" | grep "data: " | sed 's/data: //' | tr -d '\r' | xargs)
    break
  fi
  
  # Check if curl failed (PID no longer exists) but only if we haven't found data yet
  if ! kill -0 $SSE_PID 2>/dev/null; then
    echo "Error: Curl process exited unexpectedly."
    cat "$SSE_LOG"
    exit 1
  fi
  
  if [ $i -eq $MAX_RETRIES ]; then
    echo "Error: Timed out waiting for SSE session (no endpoint event)."
    echo "Last 20 lines of log:"
    tail -n 20 "$SSE_LOG"
    kill $SSE_PID
    exit 1
  fi
  
  echo -n "."
  sleep 1
done
echo "" # Newline after dots

if [ -z "$SESSION_DATA" ]; then
  echo "Error: Could not establish SSE session (no endpoint event found despite polling)."
  cat "$SSE_LOG"
  kill $SSE_PID
  exit 1
fi
echo "Session URI: $SESSION_DATA"

# 1.5 Handshake (Initialize)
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
        "name": "test_script",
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

# 2. Create the Document
# 2. Create the Document
echo "Calling docs_create_document..."
POST_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST -H "Authorization: Bearer $TOKEN" \
  "${MCP_BASE_URL}${SESSION_DATA}" \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "id": 1,
    "method": "tools/call",
    "params": {
      "name": "docs_create_document",
      "arguments": {
        "title": "MCP Test Doc - Hello World"
      }
    }
  }')

HTTP_CODE=$(echo "$POST_RESPONSE" | tail -n1)
POST_BODY=$(echo "$POST_RESPONSE" | sed '$d')

echo "POST Response Code: $HTTP_CODE"
if [ "$HTTP_CODE" != "200" ] && [ "$HTTP_CODE" != "202" ]; then
  echo "Error: POST request failed with code $HTTP_CODE"
  echo "Response Body: $POST_BODY"
  kill $SSE_PID
  exit 1
fi


echo "Waiting for result in SSE stream (up to 60s)..."
for i in {1..60}; do
  # We look for the response to request ID 1
  RESULT=$(grep "event: message" "$SSE_LOG" -A 1 | grep "data: " | grep '"id": *1' | tail -n 1)
  if [ ! -z "$RESULT" ]; then
    break
  fi
  echo -n "."
  sleep 1
done
echo ""

echo "Result line: $RESULT"

# Extract Document ID
DOC_ID=$(echo "$RESULT" | grep -o '"document_id": "[^"]*' | cut -d'"' -f4)

if [ -z "$DOC_ID" ]; then
  echo "Error: Could not extract document_id. The response likely contains an error."
  echo "Full Response: $RESULT"
  echo ""
  echo "NOTE: If you see a 403 error, run this to grant write permissions:"
  echo 'gcloud auth application-default login --scopes="https://www.googleapis.com/auth/documents,https://www.googleapis.com/auth/drive.file,https://www.googleapis.com/auth/gmail.readonly,https://www.googleapis.com/auth/calendar.readonly,https://www.googleapis.com/auth/userinfo.email,openid,https://www.googleapis.com/auth/cloud-platform"'
  kill $SSE_PID
  exit 1
fi

echo "Document Created! ID: $DOC_ID"

# 3. Append text - omitted for brevity in this simple test, but same pattern follows
kill $SSE_PID
rm -f "$SSE_LOG"
echo "Check your Docs for 'MCP Test Doc - Hello World'"

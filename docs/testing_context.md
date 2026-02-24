# Testing the Remote MCP Cloud Run Service

This document explains how to manually test the Gemini Solo-Preneur Assistant MCP server running on Google Cloud Run. 

Because the service uses the **Model Context Protocol (MCP)** over **Server-Sent Events (SSE)**, testing it requires a specific sequence of HTTP requests. Standard single-request `curl` commands to the root URL will return a `404 Not Found`, as the server is designed to establish a persistent streaming connection first.

## Understanding the MCP over SSE Protocol

The testing flow consists of three main steps:

1.  **Establish Connection**: Connect to the `/sse` endpoint. The server will respond with an event stream and provide a unique `session_id` and a callback URL for sending messages.
2.  **Initialize**: Before the server will process tool requests, you must send an `initialize` JSON-RPC message to the callback URL (e.g., `/messages/?session_id=...`).
3.  **Execute Methods**: Once initialized, you can send other JSON-RPC methods, such as `tools/list` or `tools/call`, to the same callback URL. The responses will be streamed back through the original SSE connection established in Step 1.

## Manual Testing Script

Because the process requires maintaining an open connection while making asynchronous POST requests, it is best tested using a script rather than manual `curl` commands.

Below is a Python script that demonstrates the full testing lifecycle. It connects to the SSE endpoint, extracts the session ID, initializes the client, and lists the available tools.

### `test_remote_mcp.py`

```python
import requests
import json
import threading
import time

# Replace with your actual Cloud Run URL
url = "https://gemini-solo-preneur-39067166180.us-central1.run.app"
sse_url = f"{url}/sse"

def listen_sse():
    print(f"Connecting to SSE at {sse_url}...")
    response = requests.get(sse_url, stream=True)
    session_id = None
    
    for line in response.iter_lines():
        if line:
            decoded_line = line.decode('utf-8')
            print(f"SSE: {decoded_line}")
            
            # 1. Extract the session_id from the endpoint event
            if "session_id=" in decoded_line:
                session_id = decoded_line.split("session_id=")[1].strip()
                # Start a new thread to send requests so we don't block the SSE stream
                threading.Thread(target=send_requests, args=(session_id,)).start()
            
            # Print the JSON-RPC responses as they arrive
            if "jsonrpc" in decoded_line:
                print("
RECEIVED RESPONSE:")
                print(decoded_line)

def send_requests(session_id):
    time.sleep(1) # Give the SSE connection a moment to stabilize
    messages_url = f"{url}/messages/?session_id={session_id}"
    print(f"
POSTing to {messages_url}")
    
    # 2. Initialize the connection (Required by MCP)
    init_payload = {
        "jsonrpc": "2.0",
        "id": 0,
        "method": "initialize",
        "params": {
            "protocolVersion": "2024-11-05",
            "capabilities": {},
            "clientInfo": {
                "name": "test-client",
                "version": "1.0.0"
            }
        }
    }
    resp = requests.post(messages_url, json=init_payload)
    print(f"Init POST Status: {resp.status_code}")

    time.sleep(1)

    # 3. Request the list of available tools
    list_payload = {
        "jsonrpc": "2.0",
        "id": 1,
        "method": "tools/list"
    }
    resp = requests.post(messages_url, json=list_payload)
    print(f"List Tools POST Status: {resp.status_code}")

if __name__ == "__main__":
    t = threading.Thread(target=listen_sse)
    t.start()
    
    # Run the script for 10 seconds to allow time for the handshake and responses
    time.sleep(10)
    
    # Force exit to close the background threads and the open SSE connection
    import os
    os._exit(0)
```

## Running the Test

1. Ensure you have the `requests` library installed in your environment (`pip install requests`).
2. Save the script above as `test_remote_mcp.py`.
3. Execute the script: `python test_remote_mcp.py`

### Expected Output

You should see the initial connection, the session ID assignment, the initialization response confirming the server details, and finally, the list of available tools (e.g., `list_emails`, `create_draft`, `list_calendar_events`).

```text
Connecting to SSE at https://gemini-solo-preneur-39067166180.us-central1.run.app/sse...
SSE: event: endpoint
SSE: data: /messages/?session_id=...

POSTing to https://gemini-solo-preneur-39067166180.us-central1.run.app/messages/?session_id=...
Init POST Status: 202
...
RECEIVED RESPONSE:
data: {"jsonrpc":"2.0","id":0,"result":{"protocolVersion":"2024-11-05", ... ,"serverInfo":{"name":"Gemini Solo-Preneur Assistant","version":"1.26.0"}}}
...
RECEIVED RESPONSE:
data: {"jsonrpc":"2.0","id":1,"result":{"tools":[{"name":"list_emails", ... },{"name":"create_draft", ... },{"name":"list_calendar_events", ... }]}}
```
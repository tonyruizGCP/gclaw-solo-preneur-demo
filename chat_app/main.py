import os
import logging
from typing import Dict, Any
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from vertexai.preview import reasoning_engines
import vertexai

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = FastAPI()

# Configuration
PROJECT_ID = os.environ.get("GOOGLE_CLOUD_PROJECT")
LOCATION = os.environ.get("GOOGLE_CLOUD_LOCATION", "us-central1")
AGENT_RESOURCE_NAME = os.environ.get("AGENT_RESOURCE_NAME")

if not AGENT_RESOURCE_NAME:
    logger.warning("AGENT_RESOURCE_NAME environment variable not set. Agent calls will fail.")

# Initialize Vertex AI
try:
    vertexai.init(project=PROJECT_ID, location=LOCATION)
except Exception as e:
    logger.error(f"Failed to initialize Vertex AI: {e}")

import asyncio

import json
import google.auth
import google.auth.transport.requests
import requests
from fastapi import BackgroundTasks

@app.post("/")
async def handle_chat_event(request: Request, background_tasks: BackgroundTasks):
    """Handles Google Chat events asynchronously."""
    try:
        event = await request.json()
        print(f"Received event: {event}", flush=True)

        event_type = event.get("type")
        
        # 1. Normalize Event
        chat_payload = event.get("chat", {})
        message_payload = chat_payload.get("messagePayload") or event.get("messagePayload")

        if not event_type and message_payload:
            event_type = "MESSAGE"
            # Extract common fields for processing
            message = message_payload.get("message", {})
            user_text = message.get("text", "")
            user_name = message.get("sender", {}).get("displayName", "User")
            space_name = message.get("space", {}).get("name", "")
            thread_name = message.get("thread", {}).get("name", "")
            
            print(f"Detected Workspace Add-on schema for MESSAGE. Space: {space_name}", flush=True)
            
            # Queue background processing
            if space_name:
                background_tasks.add_task(process_message_async, split_name(space_name), thread_name, user_text, user_name)
            else:
                print("Error: Could not determine space name from event.", flush=True)

        elif event_type == "MESSAGE":
            message = event.get("message", {})
            user_text = message.get("text", "")
            user_name = message.get("sender", {}).get("displayName", "User")
            space_name = message.get("space", {}).get("name", "")
            thread_name = message.get("thread", {}).get("name", "")
            
            print(f"Processing MESSAGE event via legacy/sync path. Space: {space_name}", flush=True)
            
            if space_name:
                background_tasks.add_task(process_message_async, split_name(space_name), thread_name, user_text, user_name)

        elif event_type == "ADDED_TO_SPACE":
            print("Added to space", flush=True)
            # We can also reply asynchronously here if we want context
            return JSONResponse(content={})

        elif event_type == "REMOVED_FROM_SPACE":
            print("Removed from space", flush=True)
            return JSONResponse(content={})
        
        # Acknowledge immediately to avoid timeout
        return JSONResponse(content={})

    except Exception as e:
        print(f"Error processing request: {e}", flush=True)
        return JSONResponse(content={})

def split_name(full_name):
    """Extracts ID from 'spaces/AAA/...' -> 'AAA' if needed, or returns full name for API."""
    # The API usually takes the full resource name 'spaces/AAA'
    return full_name

def process_message_async(space_name: str, thread_name: str, user_text: str, user_name: str):
    """Processes the message in the background and sends a reply via Chat API."""
    print(f"Async processing started for {user_name}: {user_text}", flush=True)
    
    if not user_text:
        print("Empty text, skipping agent call.", flush=True)
        return

    try:
        if not AGENT_RESOURCE_NAME:
            reply_text = "Error: AGENT_RESOURCE_NAME is not configured."
        else:
            print(f"Querying Agent Engine: {AGENT_RESOURCE_NAME}", flush=True)
            reply_text = query_agent(AGENT_RESOURCE_NAME, user_text)
            print(f"Agent Response: {reply_text}", flush=True)
    except Exception as e:
        print(f"Agent Engine Error: {e}", flush=True)
        reply_text = f"Error contacting agent: {e}"

    # Send reply via Chat API
    send_chat_api_message(space_name, thread_name, str(reply_text))

def send_chat_api_message(space_name: str, thread_name: str, text: str):
    """Sends a message to Google Chat via REST API."""
    try:
        # Get credentials
        scopes = ['https://www.googleapis.com/auth/chat.bot']
        credentials, project = google.auth.default(scopes=scopes)
        request = google.auth.transport.requests.Request()
        credentials.refresh(request)
        token = credentials.token

        # Construct URL
        # space_name is like "spaces/AAA"
        url = f"https://chat.googleapis.com/v1/{space_name}/messages"
        
        headers = {
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json"
        }
        
        payload = {
            "text": text,
            "thread": {"name": thread_name} if thread_name else None
        }
        
        print(f"Sending API Request to {url}", flush=True)
        response = requests.post(url, headers=headers, json=payload)
        
        print(f"Chat API Response Status: {response.status_code}", flush=True)
        print(f"Chat API Response Body: {response.text}", flush=True)
        
    except Exception as e:
        print(f"Failed to send Chat API message: {e}", flush=True)

def query_agent(resource_name: str, text: str) -> Any:
    """Helper to run agent query synchronously."""
    agent = reasoning_engines.ReasoningEngine(resource_name)
    return agent.query(message=text)

if __name__ == "__main__":
    import uvicorn
    port = int(os.environ.get("PORT", 8080))
    # Use standard logging config for uvicorn
    uvicorn.run(app, host="0.0.0.0", port=port)

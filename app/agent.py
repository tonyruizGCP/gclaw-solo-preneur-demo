import os
import asyncio
from typing import Any, Dict
from google.adk.agents import Agent
from google.adk.apps import App
from google.adk.models import Gemini
from google.genai import types

import google.auth

try:
    _, project_id = google.auth.default()
    os.environ["GOOGLE_CLOUD_PROJECT"] = project_id
    os.environ["GOOGLE_CLOUD_LOCATION"] = "us-central1"
    os.environ["GOOGLE_GENAI_USE_VERTEXAI"] = "True"
except Exception:
    pass

from google.adk.tools import McpToolset
from google.adk.tools.mcp_tool.mcp_session_manager import SseConnectionParams
import google.auth.transport.requests
import google.oauth2.id_token

workspace_url = os.environ.get("WORKSPACE_MCP_URL", "https://workspace-mcp-stateless-39067166180.us-central1.run.app/sse")

# Fetch an Identity token to authenticate via Cloud Run
def get_auth_headers():
    # Support explicit token for local testing against secured endpoints
    if os.environ.get("MCP_AUTH_TOKEN"):
        return {"Authorization": f"Bearer {os.environ['MCP_AUTH_TOKEN']}"}

    if "run.app" in workspace_url:
        try:
            request = google.auth.transport.requests.Request()
            # Generate OIDC token using the target URL as the audience
            audience = workspace_url.split("/sse")[0]
            id_token = google.oauth2.id_token.fetch_id_token(request, audience)
            return {"Authorization": f"Bearer {id_token}"}
        except Exception as e:
            print(f"Failed to generate Identity token (running locally?): {e}")
            return {}
    # Fallback/Local Development
    return {}

mcp_toolset = McpToolset(
    connection_params=SseConnectionParams(
        url=workspace_url,
        custom_headers=get_auth_headers()
    ),
    errlog=None
)

root_agent = Agent(
    name="solo_preneur_assistant",
    model=Gemini(
        model="gemini-2.5-flash",
        retry_options=types.HttpRetryOptions(attempts=3),
    ),
    instruction="You are Tony's Solo-Preneur Assistant. You have full access to his Google Workspace to read emails, manage calendar, and handle documents using your attached tools. You are safe, polite, and always confirm before executing destructive actions.",
    tools=[mcp_toolset],
)

app = App(
    root_agent=root_agent,
    name="app",
)

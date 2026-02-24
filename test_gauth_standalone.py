
import os
import logging
from google_workspace_mcp.auth import gauth
from google.auth.transport.requests import Request

# Configure logging
logging.basicConfig(level=logging.DEBUG)

print("Testing gauth standalone...")

try:
    creds = gauth.get_credentials()
    print("Credentials object created.")
    print(f"Client ID: {creds.client_id}")
    print(f"Refresh Token: {creds.refresh_token}")
    
    print("Attempting to refresh token...")
    creds.refresh(Request())
    print("Refresh successful!")
    print(f"Access Token: {creds.token[:10]}...")
except Exception as e:
    print(f"Refresh failed: {e}")
    import traceback
    traceback.print_exc()

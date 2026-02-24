import os
import json
from google_auth_oauthlib.flow import InstalledAppFlow

# Scopes required for the application
SCOPES = ['https://www.googleapis.com/auth/documents', 'https://www.googleapis.com/auth/drive']

def main():
    creds = None
    # Load client secrets
    if os.path.exists('client_secret.json'):
        client_secrets_file = 'client_secret.json'
    elif os.path.exists('../client_secret.json'):
        client_secrets_file = '../client_secret.json'
    else:
        print("Error: client_secret.json not found in current or parent directory.")
        return

    print(f"Using client secrets from: {client_secrets_file}")

    flow = InstalledAppFlow.from_client_secrets_file(
        client_secrets_file, SCOPES)
    
    creds = flow.run_local_server(port=0)

    print("\n--- NEW REFRESH TOKEN ---")
    print(creds.refresh_token)
    print("-------------------------\n")
    print("Please update your Cloud Run service with this token:")
    print(f"gcloud run services update workspace-mcp-stateless --update-env-vars GOOGLE_WORKSPACE_REFRESH_TOKEN={creds.refresh_token} --region us-central1")

if __name__ == '__main__':
    main()

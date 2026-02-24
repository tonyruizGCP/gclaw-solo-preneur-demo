
import os
import json
from google_auth_oauthlib.flow import InstalledAppFlow
from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials

# Define the scopes required
SCOPES = [
    "https://www.googleapis.com/auth/documents",
    "https://www.googleapis.com/auth/drive.file",
    "https://www.googleapis.com/auth/gmail.readonly",
    "https://www.googleapis.com/auth/calendar.readonly",
    "https://www.googleapis.com/auth/userinfo.email",
    "openid",
    "https://www.googleapis.com/auth/cloud-platform"
]

def main():
    creds = None
    # Path to where we want to save the ADC
    adc_path = os.path.expanduser('~/.config/gcloud/application_default_credentials.json')
    
    # Check if we already have valid credentials? No, we want to force login basically to update scopes.
    
    # Locate client_secret.json relative to this script
    script_dir = os.path.dirname(os.path.abspath(__file__))
    client_secret_path = os.path.join(script_dir, '../client_secret.json')
    
    flow = InstalledAppFlow.from_client_secrets_file(
        client_secret_path, SCOPES)

    # Use a local server to handle the callback. 
    # This avoids manual copy-paste and works if browser is on same machine.
    # We specify port 0 to pick a random open port.
    try:
        creds = flow.run_local_server(port=0)
    except OSError as e:
        print(f"Could not start local server: {e}")
        print("Falling back to console flow (OOB)...")
        creds = flow.run_console()

    # Save the credentials to the ADC file
    if creds:
        # We need to save it in a format gcloud expects, or just as a simple JSON
        # application_default_credentials.json format:
        # {
        #   "client_id": "...",
        #   "client_secret": "...",
        #   "refresh_token": "...",
        #   "type": "authorized_user"
        # }
        
        adc_data = {
            "client_id": creds.client_id,
            "client_secret": creds.client_secret,
            "refresh_token": creds.refresh_token,
            "type": "authorized_user",
            "quota_project_id": "truiz-agent-builder" # Optional but good to have
        }
        
        os.makedirs(os.path.dirname(adc_path), exist_ok=True)
        with open(adc_path, 'w') as f:
            json.dump(adc_data, f, indent=2)
            
        print(f"\nSuccess! Credentials saved to: {adc_path}")
        print("You can now run ./test_doc_creation.sh")

if __name__ == '__main__':
    main()

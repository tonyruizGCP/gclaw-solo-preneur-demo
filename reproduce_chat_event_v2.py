
import asyncio
import os
import sys
from unittest.mock import MagicMock

# Add project root to sys.path so we can import chat_app
sys.path.append(os.getcwd())

# Mock environment variables
os.environ["AGENT_RESOURCE_NAME"] = "projects/mock/locations/us-central1/reasoningEngines/mock"

# Import after setting path
from chat_app.main import handle_chat_event

# Create a mock Request object that mimics the REAL log structure
class MockRequest:
    async def json(self):
        return {
          "commonEventObject": {"hostApp": "CHAT"},
          "chat": {
            "messagePayload": {
              "message": {
                "text": "Hello World Real",
                "sender": {"displayName": "Test User"}
              }
            }
          }
        }

async def run_test():
    print("Simulating Chat Event (Real Structure)...")
    request = MockRequest()
    try:
        response = await handle_chat_event(request)
        print(f"Response Status: {response.status_code}")
        print(f"Response Body: {response.body}")
    except Exception as e:
        print(f"Test Failed with Exception: {e}")

if __name__ == "__main__":
    asyncio.run(run_test())

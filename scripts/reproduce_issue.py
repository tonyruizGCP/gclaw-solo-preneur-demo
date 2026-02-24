from vertexai.preview import reasoning_engines
import vertexai
import os

PROJECT_ID = "truiz-agent-builder"
LOCATION = "us-central1"
AGENT_RESOURCE_NAME = "projects/39067166180/locations/us-central1/reasoningEngines/2320280696398020608"

vertexai.init(project=PROJECT_ID, location=LOCATION)

try:
    print(f"Connecting to {AGENT_RESOURCE_NAME}...")
    remote_agent = reasoning_engines.ReasoningEngine(AGENT_RESOURCE_NAME)
    
    print("\n--- Test 1: Query with 'prompt' kwarg ---")
    try:
        res = remote_agent.query(prompt="Hello from Test 1")
        print(f"Result: {res}")
    except Exception as e:
        print(f"Test 1 Failed: {e}")

    print("\n--- Test 2: Query with 'message' kwarg ---")
    try:
        res = remote_agent.query(message="Hello from Test 2")
        print(f"Result: {res}")
    except Exception as e:
        print(f"Test 2 Failed: {e}")

    print("\n--- Test 3: Query with positional argument ---")
    try:
        res = remote_agent.query("Hello from Test 3")
        print(f"Result: {res}")
    except Exception as e:
        print(f"Test 3 Failed: {e}")

except Exception as e:
    print(f"Failed to initialize: {e}")

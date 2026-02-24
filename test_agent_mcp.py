from app.agent_engine_app import agent_engine

print("Running ADK Agent -> MCP Server Integration Test...")
query = "Create a Google Doc called 'Agent Integration Test' and put the text 'Hello from ADK Agent' in it."
print(f"Query: {query}")
print("-" * 50)

response_text = ""
for chunk in agent_engine.stream_query(message=query, user_id='test_user'):
    # ADK stream_query yields chunks that might be dicts or strings depending on configuration
    # Based on deployment_learnings.md, we should be careful with parsing
    if isinstance(chunk, dict):
        # unexpected if running locally with basic setup, but let's see
        print(f"DEBUG CHUNK (dict): {chunk}")
        pass 
    elif isinstance(chunk, str):
        print(chunk, end="", flush=True)
        response_text += chunk
    else:
        # object with .text?
        try:
            print(chunk.text, end="", flush=True)
            response_text += chunk.text
        except:
            print(f"DEBUG CHUNK (unknown): {chunk}")

print("\n" + "-" * 50)
print("Test Complete.")

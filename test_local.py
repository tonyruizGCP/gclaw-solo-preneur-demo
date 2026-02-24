from app.agent_engine_app import agent_engine
for chunk in agent_engine.stream_query(message='say hello', user_id='test'):
    print(chunk)

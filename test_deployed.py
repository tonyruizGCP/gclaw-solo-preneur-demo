import vertexai
from vertexai.preview import reasoning_engines

vertexai.init(project="truiz-agent-builder", location="us-central1")
engine = reasoning_engines.ReasoningEngine('projects/39067166180/locations/us-central1/reasoningEngines/2017132146480644096')
print("Sending query to New Workspace Vertex AI Agent Engine:")
response = engine.query(prompt="Can you give me a summary of my recent emails?")
print(f"Response:\n{response}")

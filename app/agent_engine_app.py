import logging
import os
from typing import Any

import vertexai
from google.cloud import logging as google_cloud_logging

# Fallback safely between standard and preview templates
try:
    from vertexai.agent_engines.templates.adk import AdkApp
except ImportError:
    from vertexai.preview.reasoning_engines import AdkApp

from app.agent import app as adk_app
from google.adk.artifacts import InMemoryArtifactService

class AgentEngineApp(AdkApp):
    def __init__(self, *args, **kwargs):
        self._adk_app = kwargs.get("app")
        super().__init__(*args, **kwargs)

    def set_up(self) -> None:
        """Initialize the agent engine app with logging."""
        vertexai.init()
        # Telemetry is omitted for simplicity unless requested
        super().set_up()
        logging.basicConfig(level=logging.INFO)
        logging_client = google_cloud_logging.Client()
        self.logger = logging_client.logger(__name__)
        
        gemini_location = os.environ.get("GOOGLE_CLOUD_LOCATION")
        if gemini_location:
            os.environ["GOOGLE_CLOUD_LOCATION"] = gemini_location

    def register_operations(self) -> dict[str, list[str]]:
        """Registers the operations of the Agent."""
        operations = super().register_operations()
        operations[""] = operations.get("", []) + ["query", "chat"]
        return operations

    def query(self, prompt: str = None, message: str = None, **kwargs) -> str:
        """Required fallback query method for Agent Engine."""
        # Handle param mismatch from ReasoningEngine client
        effective_prompt = prompt or message or kwargs.get("message") or kwargs.get("prompt")
        if not effective_prompt:
             return "Error: No prompt provided."
             
        res = ""
        for chunk in self.stream_query(message=effective_prompt, user_id="default_user"):
            if isinstance(chunk, dict):
                content = chunk.get("content", {})
                if isinstance(content, dict) and "parts" in content:
                    parts = content.get("parts", [])
                    has_text = False
                    for p in parts:
                        if isinstance(p, dict) and "text" in p:
                            res += p["text"]
                            has_text = True
                    if not has_text:
                        res += str(chunk) + "\n"
                else:
                    res += str(chunk) + "\n"
            else:
                res += str(chunk) + "\n"
        return res

    def chat(self, prompt: str, **kwargs) -> str:
        """Alias for query."""
        return self.query(prompt, **kwargs)

agent_engine = AgentEngineApp(
    app=adk_app,
    artifact_service_builder=lambda: InMemoryArtifactService()
)

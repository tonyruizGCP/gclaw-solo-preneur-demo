# Vertex AI Agent Engine Deployment Learnings

This document captures the architectural decisions, bug fixes, and best practices encountered while deploying a Google Cloud ADK (Agent Development Kit) application to a production Vertex AI Agent Engine endpoint. This guide is specifically documented so that an agentic coding tool can learn the precise patterns required for successful Google Cloud ADK deployments and avoid the common pitfalls of `.app` missing references, `nest_asyncio` event loops, or silent Vertex Cloud Log errors.

---

## 🏗 Requirements & Environment Setup

### 1. External Dependencies & PyPI
**Challenge**: When extracting dependencies for the Vertex container using `uv export` or standard `pip freeze`, local editable paths (`file:///`) and missing auth tokens for private registries (e.g. Google Corporation packages) will break the Docker build steps in GCP.
**Solution**: 
Generate the requirements manifest using standard `freeze` but filtering out local paths before handing it off to `ReasoningEngine.create()`:
```bash
uv pip freeze | grep -v "file://" > .requirements.txt
```

### 2. Nested Uvicorn Asyncio Events
**Challenge**: When the Vertex AI Agent Engine spins up a Uvicorn container to run your `.query()` or `.chat()` methods, it will already be inside an executing event loop. Instantiating a secondary run command via the base agent will result in: `RuntimeError: This event loop is already running`.
**Solution**: 
Inject `nest-asyncio` into your `pyproject.toml` dependencies (`"nest-asyncio>=1.6.0,<2.0.0"`) and invoke it inside your Agent Engine entrypoint adapter:
```python
import asyncio
import nest_asyncio
try:
    loop = asyncio.get_running_loop()
    nest_asyncio.apply(loop)
except RuntimeError:
    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)
```

### 3. Region Availability For LLM Previews
**Challenge**: When requesting `"gemini-3-flash-preview"` in `us-central1` via the Vertex API, Agent Engine deployment tools will fail with a `404 NOT_FOUND` because preview models are often restricted tightly by location.
**Solution**: Stick to Production models like `gemini-2.5-flash` in production endpoints unless you explicitly know the preview model is approved for the current Google Cloud region.

---

## 🧩 AdkApp & Entrypoint Wrapper Construction

Vertex Agent Engine requires a deployed codebase to have a dedicated entrypoint object with `query`, `chat`, and `register_operations` attributes. The agent template ecosystem provides the `AdkApp` base class to subclass to wrap an `Agent()`.

### 4. Overriding `__init__` for App Tracking
**Challenge**: Internally, the native `AdkApp` structure in `vertexai.agent_engines.templates.adk` doesn't always permanently persist the `App(app)` object as `self.app` for subsequent data queries. 
Attempting to proxy calls to `self.app` or `self.root_agent` naturally will throw: `"AgentEngineApp" object has no attribute "app"`.
**Solution**: Override `__init__` explicitly in the deployment adapter implementation:
```python
class AgentEngineApp(AdkApp):
    def __init__(self, *args, **kwargs):
        self._adk_app = kwargs.get("app") # Persist manually
        super().__init__(*args, **kwargs)
```

### 5. Passing Source Packages
**Challenge**: Upon running `ReasoningEngine.create()`, the remote API returns `AttributeError: module 'app' has no attribute 'agent_engine_app'`. By default, only the entrypoint module is passed up to GCP, omitting your secondary implementation scripts.
**Solution**: Force the Reasoning Engine wrapper script to bundle your local `src` or `app` directory over the wire:
```python
engine = reasoning_engines.ReasoningEngine.create(
    reasoning_engine="app.agent_engine_app.agent_engine", # path to your instance
    requirements="requirements.txt",
    extra_packages=["./app"] # Critical to bundle your workspace logic
)
```

---

## 🔍 Parsing LLM Output Events (`stream_query`)

Using `self._adk_app.root_agent.run_live()` is risky when dealing with strings instead of `types.Content` structures inside Vertex pipelines.

### 6. Avoid Hardcoded Sessions (400 INVALID_ARGUMENT)
**Challenge**: Reusing code like `for chunk in self.stream_query(message=prompt, session_id="default")` causes silent container errors on Vertex AI. Upon inspecting the GCP Cloud Logging tool, the result is `grpc_channel._InactiveRpcError` followed by a `google.genai.errors.ClientError: 400 INVALID_ARGUMENT` from the `events.list` command.
**Solution**: Do not attempt to forcefully dictate custom `session_id` logic via `stream_query`. Call it directly and let it generate a pristine session in GCP:
```python
self.stream_query(message=prompt, user_id="default_user") 
```

### 7. Explicit JSON Chunk Extraction
**Challenge**: When reading streams from `stream_query` remotely in GCP, interpreting `chunk.text` causes `"str" object has no attribute "text"` or `"dict" object has no attribute "text"`, silently yielding empty strings (`[]`) back across the API.
**Solution**: Aggressive `dict` deserialization checking is mandatory because intermediate chunks may inject system events, artifact updates, or unparsable dictionaries:
```python
def query(self, prompt: str, **kwargs) -> str:
    res = ""
    for chunk in self.stream_query(message=prompt, user_id="default_user"):
        if isinstance(chunk, dict):
            content = chunk.get("content", {})
            if isinstance(content, dict):
                parts = content.get("parts", [])
                for p in parts:
                    if isinstance(p, dict) and "text" in p:
                        res += p["text"]
    return res
```

---

## 🚀 MCP Server Deployment & Debugging (FastMCP)

Troubleshooting the Google Workspace MCP server on Cloud Run revealed several critical patterns for stateless SSE (Server-Sent Events) deployments.

### 8. SSE Protocol Handshake (Session Failure)
**Challenge**: Clients failed to interact with the server, hanging at "Establishing SSE session" or failing with timeouts, even though `curl` to `/sse` seemed to connect.
**Root Cause**: The MCP protocol requires a specific handshake sequence. A raw SSE connection is idle until initialized.
**Solution**: Clients **must** perform this sequence immediately after the SSE connection opens:
1.  Connect to `/sse` and extract the `session_id`.
2.  POST `{"method": "initialize", ...}` to the session endpoint.
3.  POST `{"method": "notifications/initialized"}` to the session endpoint.
Only *then* can tool calls be executed.

### 9. Uvicorn Tool Registration (FastMCP)
**Challenge**: The server returns `Method not found` or `Unknown tool` for tools that definitely exist in the code (e.g., `docs_create_document`), or code changes seem ignored.
**Root Cause**: When using `FastMCP`, tools are often registered via decorators (`@mcp.tool`). If `uvicorn` runs via a string import path (e.g., `uvicorn.run("pkg.main:app")`), it may import the module in a way that doesn't trigger side-effects or uses a different instance than the one where tools were registered.
**Solution**: Pass the instantiated Startlette/ASGI app object **directly** to Uvicorn, ensuring it is the *exact same object* that received the decorator calls:
```python
from my_package import mcp
app = mcp.sse_app()
if __name__ == "__main__":
    uvicorn.run(app, ...) # Pass 'app' object, not string "main:app"
```

### 10. Zombie Processes & Port Conflicts
**Challenge**: "Why are my debug prints not showing up?" during local testing.
**Root Cause**: `uvicorn` or `python` processes from previous debug runs can detach and hold the port (e.g., 8000) even after the parent script exits. The new server instance fails to bind (or binds to a different port if configured), but clients keep hitting the stale zombie process.
**Solution**: 
- Use `lsof -i :8000` to find and kill processes.
- Or simply switch ports (e.g., `PORT=8001`) to guarantee a fresh runtime environment.

### 11. Google API Authentication in Cloud Run
**Challenge**: `403 Forbidden` (`unauthorized_client`) when calling tools, even if the service account has permissions.
**Root Cause**: 
1.  **API Not Enabled**: The specific API (e.g., `docs.googleapis.com`) must be enabled in the Google Cloud Console for the project.
2.  **Scope Mismatch**: The OAuth Refresh Token must be generated with scopes that match the tool's operations (e.g., `https://www.googleapis.com/auth/documents`).
3.  **Env Var Consistency**: Ensure Cloud Run environment variables (`GOOGLE_WORKSPACE_CLIENT_ID`, etc.) exactly match the values required by `gauth.py`.

### 12. Local Agent vs Remote MCP Authentication
**Challenge**: When running the ADK Agent locally (`test_agent_mcp.py`) against a secured Cloud Run MCP server, `google.auth.default()` fails to generate an ID token because the local environment isn't a GCP service credential.
**Solution**: 
1.  Modify `app/agent.py` to accept an explicit token override:
    ```python
    if os.environ.get("MCP_AUTH_TOKEN"):
        return {"Authorization": f"Bearer {os.environ['MCP_AUTH_TOKEN']}"}
    ```
2.  Run the test with a manually fetched token:
    ```bash
    export MCP_AUTH_TOKEN=$(gcloud auth print-identity-token)
    uv run python test_agent_mcp.py
    ```

### 13. Google Chat Integration Architecture
**Challenge**: Integrating a Vertex AI Agent with Google Chat requires a bridge to translate Chat JSON events into Agent queries.
**Solution**: 
- **Architecture**: `Chat (HTTP)` -> `Cloud Run (FastAPI)` -> `Vertex AI Agent Engine`.
- **Key Component**: A lightweight Python service (`chat_app`) that:
    1. Receives `ADDED_TO_SPACE` and `MESSAGE` events.
    2. Instantiates `reasoning_engines.ReasoningEngine(RESOURCE_NAME)`.
    3. Calls `.query(message=text)`.
    4. Returns `{ "text": response }` JSON.
**Benefit**: This avoids complex Apps Script deployments and keeps the entire stack in Python/Cloud Run.

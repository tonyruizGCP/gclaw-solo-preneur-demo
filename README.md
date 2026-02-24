# Solo-Preneur Assistant

## Mission
The **Solo-Preneur Assistant** is an autonomous agent designed to orchestrate business tasks across the Google Workspace ecosystem. It serves as a "Chief of Staff" for solo-preneurs, capable of managing documents, emails, and calendar events through natural language commands.

## Architecture
The system consists of three main components working in harmony:

```mermaid
graph TD
    User[User] -->|Chat| ChatApp[Chat App Adapter\n(Cloud Run)]
    ChatApp -->|Query| Agent[Vertex AI Agent Engine\n(Solo-Preneur Agent)]
    Agent -->|Tool Calls| MCPServer[Workspace MCP Server\n(Cloud Run)]
    MCPServer -->|API| Workspace[Google Workspace APIs\n(Docs, Drive, Gmail)]
```

### Components
1.  **Agent Engine (`app/`)**:
    -   Host: Vertex AI Agent Engine.
    -   Logic: LangChain/ReasoningEngine based agent.
    -   Role: Understands user intent, plans tasks, and calls tools.

2.  **Workspace MCP Server (`mcp_server/`)**:
    -   Host: Cloud Run (Stateless).
    -   Protocol: Model Context Protocol (MCP) over SSE.
    -   Role: Provides secure tools for Google Docs, Drive, Gmail, and Calendar.

3.  **Google Chat Adapter (`chat_app/`)**:
    -   Host: Cloud Run.
    -   Framework: FastAPI.
    -   Role: Bridges Google Chat webhook events to the Agent Engine.

## Directory Structure
-   `app/`: Agent Engine source code.
-   `chat_app/`: Google Chat adapter service.
-   `mcp_server/`: Workspace MCP server source code and Dockerfile.
-   `scripts/`: Utility scripts for testing and debugging.
-   `docs/`: Detailed documentation and learning logs.
-   `logs/`: Local execution logs (ignored).
-   `infra/`: Infrastructure definitions (Terraform/Config).
-   `tests/`: Unit and Integration tests.

## Setup & Deployment

### Prerequisites
-   Google Cloud Project with Vertex AI, Cloud Run, and Cloud Build enabled.
-   `uv` package manager installed (`curl -LsSf https://astral.sh/uv/install.sh | sh`).
-   `gcloud` CLI authenticated.

### 1. Deploy Agent Engine
```bash
make deploy
```
*Outputs the `AGENT_RESOURCE_NAME` (e.g., `projects/.../reasoningEngines/...`).*

### 2. Deploy Workspace MCP Server
```bash
cd mcp_server
gcloud builds submit --tag gcr.io/YOUR_PROJECT/workspace-mcp-stateless .
gcloud run deploy workspace-mcp-stateless --image gcr.io/YOUR_PROJECT/workspace-mcp-stateless ...
```

### 3. Deploy Google Chat Adapter
Update `chat_app` with the agent resource name and deploy:
```bash
cd chat_app
gcloud builds submit --tag gcr.io/YOUR_PROJECT/chat-app-adapter .
gcloud run deploy chat-app --image gcr.io/YOUR_PROJECT/chat-app-adapter --set-env-vars AGENT_RESOURCE_NAME="..."
```

## specific specific Testing
-   **Run Tests**: `make test`
-   **Debug MCP Locally**: `cd scripts && ./debug_local_env.sh` (Requires `application_default_credentials.json`)
-   **Verify Agent Connection**: `uv run python scripts/reproduce_issue.py`

## Documentation
-   [Deployment Learnings](docs/deployment_learnings.md)
-   [Google Chat Integration](docs/google-chat-integration-learnings.md)

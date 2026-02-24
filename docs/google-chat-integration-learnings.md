# Google Chat Integration Learnings & Status

## Architecture
We implemented a serverless bridge pattern to connect Google Chat with the Vertex AI Agent Engine.

-   **Frontend**: Google Chat (configured via Google Cloud Console).
-   **Bridge Service**: `chat_app` (FastAPI on Cloud Run).
    -   Receives JSON events (`ADDED_TO_SPACE`, `MESSAGE`).
    -   Translates them into `ReasoningEngine` queries.
-   **Backend**: `solo-preneur-assistant` (Vertex AI Agent Engine).

## Deployment Components
1.  **Agent Engine**: Deployed to Vertex AI to handle business logic.
    -   **Resource Name**: `projects/39067166180/locations/us-central1/reasoningEngines/2320280696398020608`
2.  **Chat App Adapter**: Deployed to Cloud Run to bridge HTTP to Agent Engine.
    -   **URL**: `https://chat-app-39067166180.us-central1.run.app`
    -   **Source**: `/chat_app/` directory.

## Issues Resolved
### 1. Positional Argument Mismatch (`TypeError`)
-   **Issue**: The `ReasoningEngine` client automatically converts requests to use the `message` keyword argument, but our `AgentEngineApp.query` method signature strictly expected `prompt`.
-   **Error**: `_wrap_query_operation.<locals>._method() takes 1 positional argument but 2 were given`.
-   **Fix**:
    1.  Updated `AgentEngineApp.query` signature to accept `prompt=None, message=None, **kwargs` and handle the fallback.
    2.  Redeployed Agent Engine (`make deploy`).
    3.  Updated `chat_app/main.py` to explicitly use `.query(message=user_text)`.

### 2. Reachability
-   **Verification**: Verified `chat_app` is reachable via `curl` and successfully returns agent responses.
    ```bash
    curl -X POST https://chat-app-39067166180.us-central1.run.app/ \
    -H "Content-Type: application/json" \
    -d '{"type": "MESSAGE", "message": {"text": "Hello verification"}}'
    ```

## Current Status (Paused)
-   **Works**: `curl` requests to the Cloud Run URL work perfectly. The logs show the event received, sent to Agent Engine, and response returned.
-   **Fails**: Messages sent from the actual **Google Chat UI** are **NOT** appearing in the Cloud Run logs.
-   **Configuration Verified**:
    -   Google Chat API "Connection Settings" -> "App URL" matches the Cloud Run URL.
    -   "Triggers" -> "Use a common HTTP endpoint" is selected (or specific triggers populated).
    -   Cloud Run IAM Policy allows `allUsers` (publicly accessible).

### Next Steps / Hypothesis
Since `curl` works but Chat UI doesn't, the blockage is likely at the **Google Chat API ingress**.
1.  **Propagation Delay**: New Chat Ops integrations can sometimes take hours to fully propagate permissions/routes.
2.  **Error Logs**: Check "consumed_api" resource logs in Google Cloud Console for `chat.googleapis.com` errors.
3.  **Project Quota/Permissions**: Ensure the Google Cloud Project has the Chat API enabled (it is) and no quota limits are hit.
4.  **Visibility**: Ensure the user email is explicitly listed in "Visibility" (Trusted Testers) if the app is not published.

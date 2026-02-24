# Install dependencies using uv package manager
install:
	@command -v uv >/dev/null 2>&1 || { echo "uv is not installed. Installing uv..."; curl -LsSf https://astral.sh/uv/0.8.13/install.sh | sh; source $$HOME/.local/bin/env; }
	uv sync

# Launch local dev playground
playground:
	@echo "==============================================================================="
	@echo "| 🚀 Starting your agent playground...                                        |"
	@echo "|                                                                             |"
	@echo "| 🔍 IMPORTANT: Select the 'app' folder to interact with your agent.          |"
	@echo "==============================================================================="
	uv run adk web . --port 8501 --reload_agents

# Local Development Commands
local-backend:
	uv run python -m app.app_utils.expose_app --mode local --port $$(or $$(PORT),8000) --local-agent app.agent.root_agent

# Backend Deployment Targets
deploy:
	# Export dependencies to requirements file using uv pip freeze to bypass registry bugs
	uv pip freeze | grep -v "file://" > app/app_utils/.requirements.txt && \
	uv run --no-sync -m app.app_utils.deploy \
		--source-packages=./app \
		--entrypoint-module=app.agent_engine_app \
		--entrypoint-object=agent_engine \
		--requirements-file=app/app_utils/.requirements.txt \
		$(if $(AGENT_IDENTITY),--agent-identity)

backend: deploy

# Testing & Code Quality
test:
	uv sync --dev
	uv run pytest tests/unit && uv run pytest tests/integration

lint:
	uv sync --dev --extra lint
	uv run codespell
	uv run ruff check . --diff
	uv run ruff format . --check --diff
	uv run ty check .

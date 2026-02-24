FROM python:3.10-slim

# Install system dependencies
RUN apt-get update && apt-get install -y \
    gcc \
    libpq-dev \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Install uv for fast dependency resolution
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

WORKDIR /app

# Copy dependency files
COPY pyproject.toml .

# Install dependencies into the system python using uv
RUN uv pip install --system --index-url https://pypi.org/simple/ -e . "google-workspace-mcp>=0.1.0" "uvicorn>=0.34.0"

# Copy application files
COPY app/ ./app/
COPY config/ ./config/

# Expose port (Cloud Run defaults to 8080)
EXPOSE 8080

# Environment variables
ENV PORT=8080
ENV PYTHONUNBUFFERED=1

# By default, ADK apps wrap FastAPI, so we can run uvicorn on the adk app instance
CMD ["uvicorn", "app.agent:app.fastapi_app", "--host", "0.0.0.0", "--port", "8080"]

import logging
import os
import google_workspace_mcp.__main__ # Force registration of all tools
from google_workspace_mcp.app import mcp
import uvicorn


# Ensure OAuth 2.1 is enabled
from mcp.server.transport_security import TransportSecuritySettings
from uvicorn.middleware.proxy_headers import ProxyHeadersMiddleware
from mcp.server.transport_security import TransportSecuritySettings
from uvicorn.middleware.proxy_headers import ProxyHeadersMiddleware

# Disable DNS rebinding protection to allow Cloud Run's proxied Host headers
mcp.settings.transport_security = TransportSecuritySettings(enable_dns_rebinding_protection=False)

# Instantiate the underlying Starlette app
app = mcp.sse_app()

# Add native ProxyHeadersMiddleware so Starlette trusts Cloud Run's X-Forwarded-* headers
app.add_middleware(ProxyHeadersMiddleware, trusted_hosts=["*"])

if __name__ == "__main__":
    port = int(os.environ.get("PORT", "8000"))
    uvicorn.run(app, host="0.0.0.0", port=port, log_level="info", proxy_headers=True, forwarded_allow_ips="*")

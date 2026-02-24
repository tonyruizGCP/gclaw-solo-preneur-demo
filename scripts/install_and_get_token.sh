#!/bin/bash
echo "Installing dependencies..."
python3 -m pip install google-auth-oauthlib

echo "Starting token generation..."
python3 scripts/get_refresh_token.py

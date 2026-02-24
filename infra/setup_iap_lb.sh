#!/bin/bash
set -e

PROJECT_ID=$(gcloud config get-value project)
REGION="us-central1"
SERVICE_NAME="gemini-solo-preneur"
BACKEND_SERVICE_NAME="gemini-agent-backend"
URL_MAP_NAME="gemini-agent-url-map"
SSL_CERT_NAME="gemini-agent-cert"

echo "Setting up IAP and Load Balancer for $SERVICE_NAME"

# 1. Reserve Static IP
gcloud compute addresses create gemini-agent-ip --global || echo "IP already exists"

# 2. Create Serverless NEG
gcloud compute network-endpoint-groups create gemini-agent-neg \
    --region=$REGION \
    --network-endpoint-type=serverless \
    --cloud-run-service=$SERVICE_NAME || echo "NEG already exists"

# 3. Create Backend Service with IAP enabled
gcloud compute backend-services create $BACKEND_SERVICE_NAME \
    --global \
    --iap=enabled \
    --protocol=HTTPS \
    --enable-logging \
    --logging-sample-rate=1.0 || echo "Backend Service already exists"

# 4. Add NEG to Backend Service
gcloud compute backend-services add-backend $BACKEND_SERVICE_NAME \
    --global \
    --network-endpoint-group=gemini-agent-neg \
    --network-endpoint-group-region=$REGION || echo "Backend already added"

# 5. Create URL Map
gcloud compute url-maps create $URL_MAP_NAME \
    --default-service $BACKEND_SERVICE_NAME || echo "URL Map already exists"

# 6. Create Target HTTPS Proxy (Requires SSL Cert)
# Note: You must create a managed SSL cert for your domain first!
# gcloud compute ssl-certificates create $SSL_CERT_NAME --domains custom.domain.com
# For this script we assume it exists or use a self-managed one.
# echo "Skipping Target Proxy - requires SSL Cert"

echo "Load Balancer setup commands drafted. Please ensure SSL Certificate is created and run:"
echo "gcloud compute target-https-proxies create gemini-agent-proxy --url-map=$URL_MAP_NAME --ssl-certificates=$SSL_CERT_NAME"
echo "gcloud compute forwarding-rules create gemini-agent-forwarding-rule --address=gemini-agent-ip --global --target-https-proxy=gemini-agent-proxy --ports=443"

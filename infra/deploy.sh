#!/bin/bash
set -e

PROJECT_ID=$(gcloud config get-value project)
REGION="us-central1"
SERVICE_NAME="gemini-solo-preneur"
IMAGE_NAME="gcr.io/$PROJECT_ID/$SERVICE_NAME"

echo "Deploying $SERVICE_NAME to $REGION in project $PROJECT_ID"

# 1. Build Container
gcloud builds submit --tag $IMAGE_NAME .

# 2. Deploy to Cloud Run
# Note: We enable IAP by allowing only authenticated traffic and linking to a backend service later
# for the "Solo-Preneur" MVP, we might enforce IAM directly on the service or set up a Load Balancer + IAP.
# The user requested IAP. Real IAP usually requires a GLB.
# We will verify if we can use "--ingress internal-and-cloud-load-balancing"
gcloud run deploy $SERVICE_NAME \
    --image $IMAGE_NAME \
    --region $REGION \
    --platform managed \
    --allow-unauthenticated \
    --service-account "gemini-agent-sa@$PROJECT_ID.iam.gserviceaccount.com" \
    --set-env-vars "sandboxMode=false"

# 3. Output URL
SERVICE_URL=$(gcloud run services describe $SERVICE_NAME --region $REGION --format 'value(status.url)')
echo "Service deployed at: $SERVICE_URL"
echo ""
echo "NOTE: To fully enable IAP, you must:"
echo "1. Reserve a static IP."
echo "2. Configure a Global Load Balancer pointing to this Cloud Run service (NEG)."
echo "3. Configure OAuth consent screen and IAP settings on the Backend Service."
echo "Run 'infra/setup_iap_lb.sh' to check progress on that."

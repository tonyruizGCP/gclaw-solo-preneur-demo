#!/bin/bash
set -e

PROJECT_ID=$(gcloud config get-value project)
SA_NAME="gemini-agent-sa"
SA_EMAIL="$SA_NAME@$PROJECT_ID.iam.gserviceaccount.com"
USER_EMAIL=$(gcloud config get-value account)

echo "Creating Service Account: $SA_EMAIL"
gcloud iam service-accounts create $SA_NAME \
    --display-name="Gemini Agent Service Account" \
    --project=$PROJECT_ID || echo "Service account might already exist."

echo "Binding roles to the Service Account..."
ROLES=(
    "roles/aiplatform.user"
    "roles/modelarmor.admin"
    "roles/dlp.user"
    "roles/logging.logWriter"
    "roles/cloudsql.client"
    "roles/run.invoker"
)

for role in "${ROLES[@]}"; do
    gcloud projects add-iam-policy-binding $PROJECT_ID \
        --member="serviceAccount:$SA_EMAIL" \
        --role="$role" \
        --condition=None
done

echo "Granting User ($USER_EMAIL) permission to impsonate the Service Account..."
gcloud iam service-accounts add-iam-policy-binding $SA_EMAIL \
    --member="user:$USER_EMAIL" \
    --role="roles/iam.serviceAccountUser" \
    --project=$PROJECT_ID

echo "Done setting up service account."

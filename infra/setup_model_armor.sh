#!/bin/bash
set -e

PROJECT_ID=$(gcloud config get-value project)
LOCATION="us-central1"
TEMPLATE_ID="gemini-solo-neur-armor"

echo "Setting up Model Armor for Project: $PROJECT_ID"

# 1. Enable Services
gcloud services enable modelarmor.googleapis.com
gcloud services enable dlp.googleapis.com # For SDP

# 2. Create Sensitive Data Protection (SDP) De-identification Template
# This allows Model Armor to redact PII
# Create DLP Template via API (since gcloud dlp might be missing)
curl -X POST \
    -H "Authorization: Bearer $(gcloud auth print-access-token)" \
    -H "x-goog-user-project: $PROJECT_ID" \
    -H "Content-Type: application/json" \
    "https://dlp.googleapis.com/v2/projects/$PROJECT_ID/locations/$LOCATION/deidentifyTemplates?templateId=basic-pii-redaction" \
    -d '{
        "deidentifyTemplate": {
            "deidentifyConfig": {
                "infoTypeTransformations": {
                    "transformations": [
                        {
                            "primitiveTransformation": {
                                "replaceWithInfoTypeConfig": {}
                            },
                            "infoTypes": [
                                {"name": "EMAIL_ADDRESS"},
                                {"name": "PHONE_NUMBER"},
                                {"name": "CREDIT_CARD_NUMBER"},
                                {"name": "US_SOCIAL_SECURITY_NUMBER"}
                            ]
                        }
                    ]
                }
            }
        }
    }' || echo "Template might already exist."

gcloud beta model-armor templates create $TEMPLATE_ID \
    --location=$LOCATION \
    --basic-config-filter-enforcement=enabled \
    --pi-and-jailbreak-filter-settings-confidence-level=low-and-above \
    --pi-and-jailbreak-filter-settings-enforcement=enabled \
    --rai-settings-filters='[{"filterType":"hate-speech","confidenceLevel":"low-and-above"},{"filterType":"sexually-explicit","confidenceLevel":"low-and-above"},{"filterType":"dangerous","confidenceLevel":"low-and-above"},{"filterType":"harassment","confidenceLevel":"low-and-above"}]' \
    --template-metadata-enforcement-type=inspect-and-block \
    --quiet

echo "Model Armor Template '$TEMPLATE_ID' created."

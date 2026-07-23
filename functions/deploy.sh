#!/bin/bash
# Deploy PLY-to-GLB converter to Cloud Run with Eventarc trigger

set -e

PROJECT_ID="oyola-ai"
REGION="us-central1"
SERVICE_NAME="ply-converter"
BUCKET_NAME="oyola-ai.firebasestorage.app"  # Your Firebase Storage bucket

echo "🚀 Deploying PLY-to-GLB converter to Cloud Run..."

# Build and deploy to Cloud Run
gcloud run deploy $SERVICE_NAME \
  --source . \
  --project $PROJECT_ID \
  --region $REGION \
  --platform managed \
  --memory 2Gi \
  --cpu 2 \
  --timeout 540 \
  --concurrency 1 \
  --min-instances 0 \
  --max-instances 10 \
  --allow-unauthenticated \
  --set-env-vars "GOOGLE_CLOUD_PROJECT=$PROJECT_ID"

echo "✅ Cloud Run service deployed!"

# Get the service URL
SERVICE_URL=$(gcloud run services describe $SERVICE_NAME --region $REGION --project $PROJECT_ID --format 'value(status.url)')
echo "📍 Service URL: $SERVICE_URL"

# Create Eventarc trigger for Cloud Storage
echo "🔗 Setting up Eventarc trigger for Cloud Storage..."

# Delete existing trigger if it exists
gcloud eventarc triggers delete ply-upload-trigger \
  --location $REGION \
  --project $PROJECT_ID \
  --quiet 2>/dev/null || true

# Create new trigger
gcloud eventarc triggers create ply-upload-trigger \
  --location $REGION \
  --project $PROJECT_ID \
  --destination-run-service $SERVICE_NAME \
  --destination-run-region $REGION \
  --event-filters "type=google.cloud.storage.object.v1.finalized" \
  --event-filters "bucket=$BUCKET_NAME" \
  --service-account "${PROJECT_ID}@appspot.gserviceaccount.com"

echo "✅ Eventarc trigger created!"
echo ""
echo "🎉 Deployment complete! Upload a .ply file to test."

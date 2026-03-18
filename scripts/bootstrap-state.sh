#!/usr/bin/env bash
# bootstrap-state.sh
# Run ONCE before the first terraform init.
# Creates the S3 bucket + DynamoDB table used for remote Terraform state.
#
# Usage:
#   ./scripts/bootstrap-state.sh <region> <project-name>
#   ./scripts/bootstrap-state.sh eu-west-1 my-project

set -euo pipefail

REGION="${1:-eu-west-1}"
PROJECT="${2:-my-project}"
ENV="dev"
BUCKET="${PROJECT}-terraform-state-${ENV}"
TABLE="terraform-state-lock-${ENV}"

echo ""
echo "==> Bootstrapping Terraform remote state"
echo "    Region  : ${REGION}"
echo "    Bucket  : ${BUCKET}"
echo "    Table   : ${TABLE}"
echo ""

# ── S3 bucket ───────────────────────────────────────────────
echo "==> Creating S3 bucket..."
aws s3api create-bucket \
  --bucket "${BUCKET}" \
  --region "${REGION}" \
  --create-bucket-configuration LocationConstraint="${REGION}"

echo "==> Enabling versioning..."
aws s3api put-bucket-versioning \
  --bucket "${BUCKET}" \
  --versioning-configuration Status=Enabled

echo "==> Enabling server-side encryption..."
aws s3api put-bucket-encryption \
  --bucket "${BUCKET}" \
  --server-side-encryption-configuration '{
    "Rules": [{
      "ApplyServerSideEncryptionByDefault": {"SSEAlgorithm": "AES256"},
      "BucketKeyEnabled": true
    }]
  }'

echo "==> Blocking public access..."
aws s3api put-public-access-block \
  --bucket "${BUCKET}" \
  --public-access-block-configuration \
    "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# ── DynamoDB lock table ──────────────────────────────────────
echo "==> Creating DynamoDB lock table..."
aws dynamodb create-table \
  --table-name "${TABLE}" \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region "${REGION}"

echo ""
echo "✓ Done. Update environments/dev/main.tf backend block:"
echo ""
echo "  backend \"s3\" {"
echo "    bucket         = \"${BUCKET}\""
echo "    key            = \"dev/terraform.tfstate\""
echo "    region         = \"${REGION}\""
echo "    encrypt        = true"
echo "    dynamodb_table = \"${TABLE}\""
echo "  }"
echo ""

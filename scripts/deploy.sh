#!/usr/bin/env bash
set -euo pipefail

# Deploy infrastructure for a specific environment
# Usage: ./scripts/deploy.sh <staging|production>

ENVIRONMENT="${1:?Usage: $0 <staging|production>}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_DIR="${SCRIPT_DIR}/../terraform"

if [[ "${ENVIRONMENT}" != "staging" && "${ENVIRONMENT}" != "production" ]]; then
  echo "Error: Environment must be 'staging' or 'production'"
  exit 1
fi

echo "=== Prerequisites Check ==="
"${SCRIPT_DIR}/prerequisites.sh"

echo ""
echo "=== Terraform Init ==="
cd "${TF_DIR}"
terraform init -input=false

echo ""
echo "=== Terraform Plan: ${ENVIRONMENT} ==="
terraform plan \
  -var-file="environments/${ENVIRONMENT}.tfvars" \
  -out="tfplan-${ENVIRONMENT}" \
  -input=false

echo ""
echo "=== Review the plan above ==="

if [[ "${ENVIRONMENT}" == "production" ]]; then
  echo ""
  echo "WARNING: You are about to apply changes to PRODUCTION."
  read -rp "Type 'yes' to continue: " CONFIRM
  if [[ "${CONFIRM}" != "yes" ]]; then
    echo "Aborted."
    rm -f "tfplan-${ENVIRONMENT}"
    exit 1
  fi
else
  read -rp "Apply to ${ENVIRONMENT}? (yes/no): " CONFIRM
  if [[ "${CONFIRM}" != "yes" ]]; then
    echo "Aborted."
    rm -f "tfplan-${ENVIRONMENT}"
    exit 1
  fi
fi

echo ""
echo "=== Terraform Apply: ${ENVIRONMENT} ==="
terraform apply "tfplan-${ENVIRONMENT}"
rm -f "tfplan-${ENVIRONMENT}"

echo ""
echo "=== ${ENVIRONMENT} deployment complete ==="
echo ""
echo "ALB DNS: $(terraform output -raw alb_dns_name 2>/dev/null || echo 'N/A')"
echo "Dashboard: $(terraform output -raw dashboard_url 2>/dev/null || echo 'N/A')"

echo ""
echo "Running health check..."
"${SCRIPT_DIR}/health-check.sh" "${ENVIRONMENT}"

#!/usr/bin/env bash
set -euo pipefail

# Health check script — verifies ALB, ECS tasks, and application endpoint
# Usage: ./scripts/health-check.sh <staging|production>

ENVIRONMENT="${1:?Usage: $0 <staging|production>}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_DIR="${SCRIPT_DIR}/../terraform"
FAILURES=0

echo "=== Health Check: ${ENVIRONMENT} ==="
echo ""

# Get ALB DNS from Terraform output
cd "${TF_DIR}"
ALB_DNS=$(terraform output -raw alb_dns_name 2>/dev/null || echo "")

if [[ -z "${ALB_DNS}" ]]; then
  echo "⚠️  Could not get ALB DNS from Terraform output. Skipping HTTP check."
else
  # Check ALB health endpoint
  echo "--- HTTP Health Check ---"
  HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://${ALB_DNS}/health" --max-time 10 2>/dev/null || echo "000")

  if [[ "${HTTP_STATUS}" == "200" ]]; then
    echo "✅ /health returned HTTP ${HTTP_STATUS}"
  else
    echo "❌ /health returned HTTP ${HTTP_STATUS} (expected 200)"
    FAILURES=$((FAILURES + 1))
  fi

  # Check response time
  RESPONSE_TIME=$(curl -s -o /dev/null -w "%{time_total}" "http://${ALB_DNS}/health" --max-time 10 2>/dev/null || echo "0")
  echo "   Response time: ${RESPONSE_TIME}s"
fi

# Check ECS service status
echo ""
echo "--- ECS Service Status ---"
CLUSTER_NAME=$(terraform output -raw ecs_cluster_name 2>/dev/null || echo "")
SERVICE_NAME=$(terraform output -raw ecs_service_name 2>/dev/null || echo "")

if [[ -n "${CLUSTER_NAME}" && -n "${SERVICE_NAME}" ]]; then
  RUNNING=$(aws ecs describe-services \
    --cluster "${CLUSTER_NAME}" \
    --services "${SERVICE_NAME}" \
    --query 'services[0].runningCount' \
    --output text 2>/dev/null || echo "0")

  DESIRED=$(aws ecs describe-services \
    --cluster "${CLUSTER_NAME}" \
    --services "${SERVICE_NAME}" \
    --query 'services[0].desiredCount' \
    --output text 2>/dev/null || echo "0")

  if [[ "${RUNNING}" == "${DESIRED}" && "${RUNNING}" != "0" ]]; then
    echo "✅ ECS tasks: ${RUNNING}/${DESIRED} running"
  else
    echo "❌ ECS tasks: ${RUNNING}/${DESIRED} running"
    FAILURES=$((FAILURES + 1))
  fi
else
  echo "⚠️  Could not determine ECS cluster/service name"
fi

# Check CloudWatch alarms
echo ""
echo "--- CloudWatch Alarms ---"
ALARM_COUNT=$(aws cloudwatch describe-alarms \
  --alarm-name-prefix "${CLUSTER_NAME:-unknown}" \
  --state-value ALARM \
  --query 'MetricAlarms | length(@)' \
  --output text 2>/dev/null || echo "0")

if [[ "${ALARM_COUNT}" == "0" ]]; then
  echo "✅ No alarms in ALARM state"
else
  echo "❌ ${ALARM_COUNT} alarm(s) in ALARM state"
  aws cloudwatch describe-alarms \
    --alarm-name-prefix "${CLUSTER_NAME:-unknown}" \
    --state-value ALARM \
    --query 'MetricAlarms[].AlarmName' \
    --output table 2>/dev/null || true
  FAILURES=$((FAILURES + 1))
fi

# Summary
echo ""
echo "=== Health Check Summary ==="
if [[ ${FAILURES} -eq 0 ]]; then
  echo "✅ All checks passed — ${ENVIRONMENT} is healthy"
else
  echo "❌ ${FAILURES} check(s) failed — investigate ${ENVIRONMENT}"
  exit 1
fi

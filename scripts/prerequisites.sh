#!/usr/bin/env bash
set -euo pipefail

# Check prerequisites for deploying this infrastructure
echo "=== Checking Prerequisites ==="

MISSING=0

check_command() {
  if command -v "$1" &>/dev/null; then
    echo "✅ $1 found: $(command -v "$1")"
  else
    echo "❌ $1 not found — install it: $2"
    MISSING=$((MISSING + 1))
  fi
}

check_command "terraform" "https://terraform.io/downloads"
check_command "aws" "https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html"
check_command "docker" "https://docs.docker.com/get-docker/"
check_command "jq" "brew install jq / apt install jq"

echo ""
echo "=== Checking AWS Credentials ==="
if aws sts get-caller-identity &>/dev/null; then
  ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
  echo "✅ AWS authenticated — Account: ${ACCOUNT_ID}"
else
  echo "❌ AWS credentials not configured — run: aws configure"
  MISSING=$((MISSING + 1))
fi

echo ""
echo "=== Checking Docker ==="
if docker info &>/dev/null; then
  echo "✅ Docker daemon is running"
else
  echo "❌ Docker daemon is not running — start Docker Desktop or dockerd"
  MISSING=$((MISSING + 1))
fi

echo ""
if [[ ${MISSING} -eq 0 ]]; then
  echo "✅ All prerequisites met. Ready to deploy."
else
  echo "❌ ${MISSING} prerequisite(s) missing. Fix them and re-run."
  exit 1
fi

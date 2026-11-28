set -e

echo "Starting Terraform + Checkov + Ollama AI review using EC2 IAM Role..."

export PATH="$HOME/.local/bin:$PATH"

echo "Checking required CLI tools..."

if ! command -v terraform >/dev/null 2>&1; then
  echo "ERROR: terraform command not found in Delegate container."
  exit 1
fi

if ! command -v checkov >/dev/null 2>&1; then
  echo "Checkov not found. Installing checkov using pip..."
  python3 -m pip install --user checkov
  export PATH="$HOME/.local/bin:$PATH"
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: jq command not found in Delegate container."
  exit 1
fi

if ! command -v git >/dev/null 2>&1; then
  echo "ERROR: git command not found in Delegate container."
  exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "ERROR: curl command not found in Delegate container."
  exit 1
fi

echo "Tool versions:"
terraform version
checkov --version
python3 --version
jq --version
git --version
curl --version

echo "Using EC2 IAM role credentials..."

unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN
unset AWS_PROFILE
unset AWS_EC2_METADATA_DISABLED

export AWS_DEFAULT_REGION='ap-south-1'
export AWS_REGION='ap-south-1'
export TF_INPUT=false

echo "Testing IAM role access from Delegate container..."

TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" || true)

ROLE_NAME=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/iam/security-credentials/ || true)

echo "IAM Role detected: $ROLE_NAME"

if [ -z "$ROLE_NAME" ]; then
  echo "ERROR: Delegate container cannot access EC2 IAM role metadata."
  echo "Fix: set EC2 metadata hop limit to 2."
  exit 1
fi

REPO_URL="https://github.com/swapnilshetgar/tf-harness.git"
WORKDIR="/tmp/terraform-harness-ollama-project"

rm -rf "$WORKDIR"

echo "Cloning repository..."
git clone "$REPO_URL" "$WORKDIR"

cd "$WORKDIR"

echo "Detecting EC2 host gateway from Delegate container..."
HOST_GATEWAY=$(ip route | awk '/default/ {print $3}' || true)

if [ -z "$HOST_GATEWAY" ]; then
  HOST_GATEWAY="172.17.0.1"
fi

export OLLAMA_MODEL="llama3.2:1b"
export OLLAMA_URL="http://${HOST_GATEWAY}:11434/api/generate"
export ENFORCE_AI_DECISION="false"

echo "Using Ollama URL: $OLLAMA_URL"

echo "Testing Ollama connectivity..."
curl -s "$OLLAMA_URL" \
  -d '{
    "model": "llama3.2:1b",
    "prompt": "Reply only: Ollama OK",
    "stream": false
  }' | jq -r '.response'

echo "Running Terraform fmt/init/validate..."
cd terraform/ec2-secure

terraform fmt -check -recursive

echo "Cleaning old Terraform provider cache..."
rm -rf .terraform
rm -f .terraform.lock.hcl
rm -f tfplan

echo "Initializing Terraform with IAM role..."
terraform init -input=false

echo "Selected AWS provider version:"
grep -A8 'registry.terraform.io/hashicorp/aws' .terraform.lock.hcl || true

echo "Validating Terraform..."
terraform validate

cd "$WORKDIR"

echo "Running Checkov scan..."
rm -rf checkov-report.json

checkov \
  -d terraform/ec2-secure \
  --check CKV_AWS_24,CKV_AWS_8 \
  -o json \
  > checkov-report.json || true

python3 -m json.tool checkov-report.json > /dev/null

FAILED=$(jq '.summary.failed' checkov-report.json)

echo "Checkov failed count: $FAILED"

if [ "$FAILED" -gt 0 ]; then
  echo "Checkov failed. Fix Terraform security issues before apply."
  cat checkov-report.json
  exit 1
fi

echo "Creating Terraform plan JSON..."
cd terraform/ec2-secure

terraform plan -out=tfplan -input=false

terraform show -json tfplan > "$WORKDIR/plan.json"

cd "$WORKDIR"

python3 -m json.tool plan.json > /dev/null

echo "Running Ollama AI Terraform review..."
python3 scripts/ai_terraform_review_ollama.py

echo "AI review completed."
cat reports/ai-review.md

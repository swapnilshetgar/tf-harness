set -e

echo "Starting Slack notification step using EC2 IAM Role..."

export PATH="$HOME/.local/bin:$PATH"

unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN
unset AWS_PROFILE
unset AWS_EC2_METADATA_DISABLED

export AWS_DEFAULT_REGION='ap-south-1'
export AWS_REGION='ap-south-1'
export TF_INPUT=false

export SLACK_WEBHOOK_URL='<+secrets.getValue("SLACK_WEBHOOK_URL")>'

REPO_URL="https://github.com/swapnilshetgar/tf-harness.git"
WORKDIR="/tmp/terraform-harness-ollama-project-slack"

rm -rf "$WORKDIR"

echo "Cloning repository..."
git clone "$REPO_URL" "$WORKDIR"

cd "$WORKDIR/terraform/ec2-secure"

echo "Cleaning Terraform local cache..."
rm -rf .terraform
rm -f tfplan

echo "Initializing Terraform backend..."
terraform init -upgrade -input=false

echo "Reading Terraform outputs from remote state..."

INSTANCE_ID=$(terraform output -raw instance_id 2>/dev/null || echo "unknown")
PRIVATE_IP=$(terraform output -raw private_ip 2>/dev/null || echo "unknown")
SECURITY_GROUP_ID=$(terraform output -raw security_group_id 2>/dev/null || echo "unknown")

echo "Instance ID: $INSTANCE_ID"
echo "Private IP: $PRIVATE_IP"
echo "Security Group ID: $SECURITY_GROUP_ID"

echo "Sending Slack notification..."

curl -X POST -H 'Content-type: application/json' \
  --data "{
    \"text\": \"Terraform deployment completed successfully using Harness + Checkov + local Ollama AI.\nEC2 Instance ID: ${INSTANCE_ID}\nPrivate IP: ${PRIVATE_IP}\nSecurity Group ID: ${SECURITY_GROUP_ID}\"
  }" \
  "$SLACK_WEBHOOK_URL"

echo "Slack notification sent."

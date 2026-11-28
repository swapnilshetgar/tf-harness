set -e

echo "Starting Terraform destroy using EC2 IAM Role..."

export PATH="$HOME/.local/bin:$PATH"

unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN
unset AWS_PROFILE
unset AWS_EC2_METADATA_DISABLED

export AWS_DEFAULT_REGION='ap-south-1'
export AWS_REGION='ap-south-1'
export TF_INPUT=false

REPO_URL="https://github.com/swapnilshetgar/tf-harness.git"
WORKDIR="/tmp/terraform-harness-ollama-project-destroy"

rm -rf "$WORKDIR"

echo "Cloning repository..."
git clone "$REPO_URL" "$WORKDIR"

cd "$WORKDIR/terraform/ec2-secure"

echo "Showing backend configuration..."
cat backend.tf

echo "Cleaning Terraform local cache..."
rm -rf .terraform
rm -f tfplan
rm -f destroy.tfplan

echo "Initializing Terraform backend..."
terraform init -reconfigure -input=false

echo "Checking Terraform state..."
STATE_LIST=$(terraform state list || true)

if [ -z "$STATE_LIST" ]; then
  echo "ERROR: No Terraform state resources found."
  echo "This means destroy is using the wrong S3 backend bucket/key, or apply never created resources."
  echo "Check backend.tf and confirm the S3 state file exists."
  exit 1
fi

echo "Resources found in Terraform state:"
echo "$STATE_LIST"

echo "Creating Terraform destroy plan..."
terraform plan -destroy -out=destroy.tfplan -input=false

echo "Applying Terraform destroy..."
terraform apply -auto-approve destroy.tfplan

echo "Terraform destroy completed."

echo "State after destroy:"
terraform state list || true

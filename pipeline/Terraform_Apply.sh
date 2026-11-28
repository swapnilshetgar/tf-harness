set -e

echo "Starting Terraform apply using EC2 IAM Role..."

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
WORKDIR="/tmp/terraform-harness-ollama-project-apply"

rm -rf "$WORKDIR"

git clone "$REPO_URL" "$WORKDIR"

cd "$WORKDIR/terraform/ec2-secure"

echo "Cleaning old Terraform provider cache..."
rm -rf .terraform
rm -f tfplan

echo "Initializing Terraform with provider lock update..."
terraform init -upgrade -input=false

echo "Selected AWS provider version:"
grep -A8 'registry.terraform.io/hashicorp/aws' .terraform.lock.hcl || true

echo "Creating Terraform apply plan..."
terraform plan -out=tfplan -input=false

echo "Applying Terraform..."
terraform apply -auto-approve tfplan

terraform output

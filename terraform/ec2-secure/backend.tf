terraform {
  backend "s3" {
    bucket       = "sapi-bkt-12345"
    key          = "dev/ec2-secure/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}

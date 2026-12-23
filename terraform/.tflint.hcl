plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

# The Terraform version is pinned once, in the root terraform.tf
rule "terraform_required_version" {
  enabled = false
}

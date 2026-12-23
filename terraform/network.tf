################################################################################
# Network
# Private subnets with no route to the internet. The agent reaches AWS services
# through VPC endpoints.
################################################################################
module "network" {
  source = "./modules/network"

  name                  = "cost-agent-${var.environment}"
  cidr                  = "10.20.0.0/20"
  availability_zone_ids = ["euw1-az1", "euw1-az2"]
}

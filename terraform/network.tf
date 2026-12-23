################################################################################
# Network
# The agent has no route to the internet, and reaches AWS services through VPC
# endpoints. Only LiteLLM can reach the internet, through a NAT gateway.
################################################################################
module "network" {
  source = "./modules/network"

  name                  = "cost-agent-${var.environment}"
  cidr                  = "10.20.0.0/20"
  availability_zone_ids = ["euw1-az1", "euw1-az2"]
}

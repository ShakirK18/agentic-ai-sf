################################################################################
# LLM Gateway
# LiteLLM on ECS, with a database and an admin UI. The agent's only way to reach
# a model. Tools go through the AgentCore gateway in tool_gateway.tf instead.
################################################################################
module "llm_gateway" {
  source = "./modules/llm_gateway"

  name        = "cost-agent-${var.environment}-llm"
  config_file = "${path.root}/system_files/llm_gateway/litellm_config.yaml"
  image       = "ghcr.io/berriai/litellm@sha256:bbd6a42197374609fba9da8ca2e4a48d96cae2c60662d94ecd4627fe3481bec3" # v1.114.2

  vpc_id                   = module.network.vpc_id
  subnet_ids               = module.network.outbound_subnet_ids
  database_subnet_ids      = module.network.private_subnet_ids
  client_security_group_id = module.network.agent_security_group_id

  protect_database = var.environment == "prod"
}

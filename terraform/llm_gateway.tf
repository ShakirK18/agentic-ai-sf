################################################################################
# LLM Gateway
# LiteLLM on ECS. The agent's only way to reach a model. Tools go through the
# AgentCore gateway in tool_gateway.tf instead.
################################################################################
module "llm_gateway" {
  source = "./modules/llm_gateway"

  name        = "cost-agent-${var.environment}-llm"
  config_file = "${path.root}/system_files/llm_gateway/litellm_config.yaml"
  image_tag   = "v1.114.2" # must be in ECR first: see README.md, step 3

  vpc_id                   = module.network.vpc_id
  subnet_ids               = module.network.private_subnet_ids
  client_security_group_id = module.network.agent_security_group_id
}

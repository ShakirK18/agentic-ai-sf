################################################################################
# Cost Agent Runtime
# Runs the container in agents/cost-agent. The image must be in ECR before the
# runtime can be created, which the Deploy workflow takes care of.
################################################################################
module "runtime" {
  source = "./modules/runtime"

  runtime_name = "cost_agent_${var.environment}"
  description  = "Answers questions about AWS costs"
  image_tag    = var.image_tag
  prod_version = var.prod_version

  subnet_ids         = module.network.private_subnet_ids
  security_group_ids = [module.network.agent_security_group_id]

  discovery_url   = module.cognito.discovery_url
  allowed_clients = [module.cognito.client_id]

  trace_content = var.live_evaluations # AWS scores the text, so it must be in the traces

  memory_arn             = module.memory.memory_arn
  llm_api_key_secret_arn = module.llm_gateway.agent_key_secret_arn

  # Read by agents/cost-agent/app/config.py
  environment_variables = {
    TOOL_GATEWAY_URL       = module.tool_gateway.gateway_url
    MEMORY_ID              = module.memory.memory_id
    MEMORY_FACTS_NAMESPACE = module.memory.facts_namespace
    LLM_BASE_URL           = module.llm_gateway.base_url
    LLM_MODEL_ID           = "claude-sonnet" # a model_name in litellm_config.yaml
    LLM_API_KEY_SECRET_ARN = module.llm_gateway.agent_key_secret_arn
  }
}

output "ecr_repository_url" {
  description = "Repository to push the agent's image to."
  value       = module.runtime.ecr_repository_url
}

output "runtime_arn" {
  description = "ARN of the agent runtime."
  value       = module.runtime.runtime_arn
}

output "runtime_latest_version" {
  description = "Newest runtime version. Set prod_version to this to release it."
  value       = module.runtime.latest_version
}

output "prod_version" {
  description = "Runtime version that users get now."
  value       = var.prod_version
}

output "image_tag" {
  description = "Tag of the agent's image in the newest version."
  value       = var.image_tag
}

output "user_pool_id" {
  description = "ID of the Cognito user pool, needed to create users."
  value       = module.cognito.user_pool_id
}

output "tool_gateway_arn" {
  description = "ARN of the tool gateway."
  value       = module.tool_gateway.gateway_arn
}

output "litellm" {
  description = "Used by the scripts that open the LiteLLM UI and set up the agent's key. Holds no secrets."
  value = {
    region            = var.region
    cluster           = module.llm_gateway.cluster_name
    agent_key_secret  = module.llm_gateway.agent_key_secret_arn
    master_key_secret = module.llm_gateway.master_key_secret_arn
  }
}

output "llm_gateway_log_group" {
  description = "Log group of LiteLLM."
  value       = module.llm_gateway.log_group_name
}

output "memory_id" {
  description = "ID of the AgentCore memory."
  value       = module.memory.memory_id
}

output "dashboard_url" {
  description = "Address of the CloudWatch dashboard."
  value       = module.observability.dashboard_url
}

output "evaluation_results_log_group" {
  description = "Log group with the scores of real conversations. Empty when live_evaluations is false."
  value       = one(module.evaluations[*].results_log_group)
}

output "client_config" {
  description = "Settings for client/chat.py. Save as client/config.json. Holds no secrets."
  value = {
    region        = var.region
    agents        = { cost-agent = module.runtime.runtime_arn }
    discovery_url = module.cognito.discovery_url
    client_id     = module.cognito.client_id
    scopes        = "openid profile"
    user_pool_id  = module.cognito.user_pool_id # only evals/run.py --temporary-users needs it
  }
}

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

output "user_pool_id" {
  description = "ID of the Cognito user pool, needed to create users."
  value       = module.cognito.user_pool_id
}

output "tool_gateway_arn" {
  description = "ARN of the tool gateway."
  value       = module.tool_gateway.gateway_arn
}

output "llm_gateway_ecr_repository_url" {
  description = "Repository to copy the LiteLLM image to."
  value       = module.llm_gateway.ecr_repository_url
}

output "llm_gateway_log_group" {
  description = "Log group of LiteLLM."
  value       = module.llm_gateway.log_group_name
}

output "memory_id" {
  description = "ID of the AgentCore memory."
  value       = module.memory.memory_id
}

output "client_config" {
  description = "Settings for client/chat.py. Save as client/config.json. Holds no secrets."
  value = {
    region        = var.region
    agents        = { cost-agent = module.runtime.runtime_arn }
    discovery_url = module.cognito.discovery_url
    client_id     = module.cognito.client_id
    scopes        = "openid profile"
  }
}

output "runtime_arn" {
  description = "ARN of the runtime."
  value       = aws_bedrockagentcore_agent_runtime.this.agent_runtime_arn
}

output "runtime_id" {
  description = "ID of the runtime."
  value       = aws_bedrockagentcore_agent_runtime.this.agent_runtime_id
}

output "latest_version" {
  description = "Newest version of the runtime."
  value       = aws_bedrockagentcore_agent_runtime.this.agent_runtime_version
}

output "ecr_repository_url" {
  description = "Repository to push the agent's image to."
  value       = aws_ecr_repository.agent.repository_url
}

output "role_name" {
  description = "Name of the runtime role, for attaching extra policies."
  value       = aws_iam_role.runtime.name
}

output "log_group_name" {
  description = "Log group of the prod endpoint. Holds logs and traces."
  value       = aws_cloudwatch_log_group.prod.name
}

output "service_name" {
  description = "Name of the prod endpoint in traces."
  value       = "${var.runtime_name}.${aws_bedrockagentcore_agent_runtime_endpoint.prod.name}"
}

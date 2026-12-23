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

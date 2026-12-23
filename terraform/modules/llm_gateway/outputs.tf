output "base_url" {
  description = "Address agents send model requests to (Anthropic Messages format)."
  value       = "http://${aws_lb.this.dns_name}"

  # Don't hand out the address until LiteLLM is healthy and agents can reach it
  depends_on = [
    aws_ecs_service.litellm,
    aws_vpc_security_group_egress_rule.client_to_load_balancer,
    aws_vpc_security_group_ingress_rule.load_balancer_from_client,
  ]
}

output "agent_key_secret_arn" {
  description = "Secret that holds the agent's key."
  value       = aws_secretsmanager_secret.this["agent-key"].arn
}

output "master_key_secret_arn" {
  description = "Secret that holds the master key, which is also the admin UI password."
  value       = aws_secretsmanager_secret.this["master-key"].arn
}

output "cluster_name" {
  description = "ECS cluster that LiteLLM runs in."
  value       = aws_ecs_cluster.this.name
}

output "log_group_name" {
  description = "Log group of the LiteLLM tasks."
  value       = aws_cloudwatch_log_group.litellm.name
}

output "load_balancer_arn_suffix" {
  description = "Load balancer's name in CloudWatch metrics."
  value       = aws_lb.this.arn_suffix
}

output "target_group_arn_suffix" {
  description = "Target group's name in CloudWatch metrics."
  value       = aws_lb_target_group.litellm.arn_suffix
}

output "guardrail_arn" {
  description = "ARN of the guardrail that checks every call."
  value       = aws_bedrock_guardrail.this.guardrail_arn
}

output "guardrail_version" {
  description = "Version of the guardrail in use."
  value       = aws_bedrock_guardrail_version.this.version
}

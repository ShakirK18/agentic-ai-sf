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

output "api_key_secret_arn" {
  description = "Secret that holds the API key."
  value       = aws_secretsmanager_secret.api_key.arn
}

output "ecr_repository_url" {
  description = "Repository to copy the LiteLLM image to."
  value       = aws_ecr_repository.litellm.repository_url
}

output "log_group_name" {
  description = "Log group of the LiteLLM tasks."
  value       = aws_cloudwatch_log_group.litellm.name
}

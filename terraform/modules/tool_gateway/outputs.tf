output "gateway_arn" {
  description = "ARN of the gateway."
  value       = aws_bedrockagentcore_gateway.this.gateway_arn
}

output "gateway_url" {
  description = "MCP endpoint URL of the gateway."
  value       = aws_bedrockagentcore_gateway.this.gateway_url
}

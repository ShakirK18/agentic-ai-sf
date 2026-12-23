output "memory_id" {
  description = "ID of the memory."
  value       = aws_bedrockagentcore_memory.this.id
}

output "memory_arn" {
  description = "ARN of the memory."
  value       = aws_bedrockagentcore_memory.this.arn
}

output "facts_namespace" {
  description = "Where a user's facts are filed."
  value       = one(aws_bedrockagentcore_memory_strategy.facts.namespace_templates)
}

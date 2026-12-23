output "results_log_group" {
  description = "Log group that AWS writes the scores and reasons to."
  value       = "/aws/bedrock-agentcore/evaluations/results/${aws_bedrockagentcore_online_evaluation_config.this.online_evaluation_config_id}"
}

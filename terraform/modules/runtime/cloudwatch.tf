################################################################################
# Runtime: Logging
################################################################################
# Runtime writes to this name. If the group doesn't exist, it makes one that keeps logs for ever.
resource "aws_cloudwatch_log_group" "prod" {
  name              = "/aws/bedrock-agentcore/runtimes/${aws_bedrockagentcore_agent_runtime.this.agent_runtime_id}-prod"
  retention_in_days = var.log_retention_days
}

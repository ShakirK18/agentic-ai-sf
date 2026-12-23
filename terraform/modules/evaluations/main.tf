################################################################################
# Online evaluation
# AWS reads the agent's traces after each conversation, and a model it runs gives scores
################################################################################
resource "aws_bedrockagentcore_online_evaluation_config" "this" {
  online_evaluation_config_name = var.name
  description                   = "Scores real conversations with ${var.service_name}"
  evaluation_execution_role_arn = aws_iam_role.evaluations.arn
  enable_on_create              = true

  data_source_config {
    cloudwatch_logs {
      log_group_names = [var.log_group_name]
      service_names   = [var.service_name]
    }
  }

  dynamic "evaluator" {
    for_each = var.evaluators
    content {
      evaluator_id = evaluator.value
    }
  }

  rule {
    sampling_config {
      sampling_percentage = var.sampling_percentage
    }
    session_config {
      session_timeout_minutes = var.session_timeout_minutes
    }
  }

  depends_on = [time_sleep.iam_propagation]
}

################################################################################
# Who gets told
################################################################################
resource "aws_sns_topic" "alarms" {
  name = "${var.name}-alarms"
}

# No alarm arrives until someone clicks the link in AWS's confirmation email
resource "aws_sns_topic_subscription" "email" {
  count = var.alarm_email == null || var.alarm_email == "" ? 0 : 1

  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

################################################################################
# Failed requests
# The agent writes a request_failed line each time a user gets an error
################################################################################
resource "aws_cloudwatch_log_metric_filter" "failed_requests" {
  name           = "${var.name}-failed-requests"
  log_group_name = var.runtime_log_group
  pattern        = "{ $.event = \"request_failed\" }"

  metric_transformation {
    namespace     = var.name
    name          = "FailedRequests"
    value         = "1"
    default_value = "0"
  }
}

resource "aws_cloudwatch_metric_alarm" "failed_requests" {
  alarm_name          = "${var.name}-failed-requests"
  alarm_description   = "Users are getting errors from the agent. The log group ${var.runtime_log_group} has the cause."
  namespace           = var.name
  metric_name         = "FailedRequests"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching" # no traffic isn't a fault
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}

################################################################################
# AgentCore errors
# Covers what the agent can't log itself, such as a container that doesn't start.
# These are queries because AWS doesn't document every dimension of these metrics,
# and a normal alarm must name them all.
################################################################################
resource "aws_cloudwatch_metric_alarm" "agentcore_errors" {
  for_each = local.agentcore_resources

  alarm_name          = "${var.name}-${each.key}-errors"
  alarm_description   = "AgentCore is returning server errors for the ${each.key}."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]

  metric_query {
    id          = "errors"
    expression  = "SELECT SUM(SystemErrors) FROM \"AWS/Bedrock-AgentCore\" WHERE Resource = '${each.value}'"
    period      = 300
    return_data = true
  }
}

################################################################################
# LiteLLM
################################################################################
resource "aws_cloudwatch_metric_alarm" "litellm_down" {
  alarm_name          = "${var.name}-litellm-down"
  alarm_description   = "No healthy LiteLLM task, so the agent can't answer. Check the ECS service, then the database."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HealthyHostCount"
  dimensions          = local.litellm_dimensions
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 5
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}

resource "aws_cloudwatch_metric_alarm" "litellm_refusing" {
  alarm_name          = "${var.name}-litellm-refusing"
  alarm_description   = "LiteLLM is refusing the agent: a rate limit, a used-up budget or a key that isn't registered. The LiteLLM UI shows which."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_4XX_Count"
  dimensions          = local.litellm_dimensions
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 5
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}

################################################################################
# Tools
################################################################################
resource "aws_cloudwatch_metric_alarm" "tool_errors" {
  for_each = var.tool_functions

  alarm_name          = "${var.name}-${each.key}-errors"
  alarm_description   = "The ${each.key} Lambda function is crashing or timing out."
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  dimensions          = { FunctionName = each.value }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}

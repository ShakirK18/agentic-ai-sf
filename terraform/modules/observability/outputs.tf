output "dashboard_url" {
  description = "Address of the dashboard."
  value       = "https://${data.aws_region.current.region}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.region}#dashboards/dashboard/${aws_cloudwatch_dashboard.this.dashboard_name}"
}

output "alarm_topic_arn" {
  description = "SNS topic that alarms go to, for adding Slack or a pager."
  value       = aws_sns_topic.alarms.arn
}

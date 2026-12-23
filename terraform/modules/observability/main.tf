################################################################################
# Dashboard
# Top to bottom: is it working, is it safe, what does it use, the latest requests
################################################################################
locals {
  agentcore_resources = {
    agent        = var.runtime_arn
    tool-gateway = var.tool_gateway_arn
  }

  litellm_dimensions = {
    LoadBalancer = var.llm_load_balancer
    TargetGroup  = var.llm_target_group
  }

  litellm   = ["LoadBalancer", var.llm_load_balancer, "TargetGroup", var.llm_target_group]
  guardrail = ["GuardrailArn", var.guardrail_arn, "GuardrailVersion", var.guardrail_version]
  policy    = "FROM \"AWS/Bedrock-AgentCore\" WHERE OperationName = 'AuthorizeAction'"
  tokens    = "FROM SCHEMA(\"AWS/Bedrock\", ModelId)"

  charts = [
    {
      title = "Requests that failed"
      stat  = "Sum"
      metrics = [
        [var.name, "FailedRequests", { label = "failed" }],
      ]
    },
    {
      title = "LiteLLM responses"
      stat  = "Sum"
      metrics = [
        concat(["AWS/ApplicationELB", "HTTPCode_Target_2XX_Count"], local.litellm, [{ label = "answered" }]),
        concat(["AWS/ApplicationELB", "HTTPCode_Target_4XX_Count"], local.litellm, [{ label = "refused (limit, budget or key)" }]),
        concat(["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count"], local.litellm, [{ label = "failed" }]),
      ]
    },
    {
      title = "Tool errors"
      stat  = "Sum"
      metrics = [
        for name, function in var.tool_functions : ["AWS/Lambda", "Errors", "FunctionName", function, { label = name }]
      ]
    },
    {
      title = "Tool calls that Cedar allowed or refused (whole account)"
      stat  = "Sum"
      metrics = [
        [{ expression = "SELECT SUM(AllowDecisions) ${local.policy}", label = "allowed" }],
        [{ expression = "SELECT SUM(DenyDecisions) ${local.policy}", label = "refused" }],
      ]
    },
    {
      title = "Model tokens (whole account)"
      stat  = "Sum"
      metrics = [
        [{ expression = "SELECT SUM(InputTokenCount) ${local.tokens}", label = "read" }],
        [{ expression = "SELECT SUM(OutputTokenCount) ${local.tokens}", label = "written" }],
      ]
    },
    {
      title = "Messages that the guardrail checked or blocked"
      stat  = "Sum"
      metrics = [
        concat(["AWS/Bedrock/Guardrails", "Invocations"], local.guardrail, [{ label = "checked" }]),
        concat(["AWS/Bedrock/Guardrails", "InvocationsIntervened"], local.guardrail, [{ label = "blocked" }]),
      ]
    },
  ]

  chart_widgets = [
    for i, chart in local.charts : {
      type   = "metric"
      x      = ((i + 1) % 3) * 8 # the first place is for the response times below
      y      = floor((i + 1) / 3) * 6
      width  = 8
      height = 6
      properties = {
        title   = chart.title
        region  = data.aws_region.current.region
        view    = "timeSeries"
        stat    = chart.stat
        period  = 300
        metrics = chart.metrics
      }
    }
  ]

  # These read the JSON line that the agent writes for each request (agents/cost-agent/app/main.py)
  log_widgets = [
    {
      type   = "log"
      x      = 0
      y      = 0
      width  = 8
      height = 6
      properties = {
        title  = "Response time (ms)"
        region = data.aws_region.current.region
        view   = "timeSeries"
        query = join(" | ", [
          "SOURCE '${var.runtime_log_group}'",
          "filter event = 'request_finished'",
          "stats pct(duration_ms, 50) as typical, pct(duration_ms, 95) as slowest_5_percent by bin(5m)",
        ])
      }
    },
    {
      type   = "log"
      x      = 0
      y      = 18
      width  = 24
      height = 8
      properties = {
        title  = "Latest requests"
        region = data.aws_region.current.region
        view   = "table"
        query = join(" | ", [
          "SOURCE '${var.runtime_log_group}'",
          "filter event in ['request_finished', 'request_failed']",
          "display @timestamp, event, user, duration_ms, tools, error",
          "sort @timestamp desc",
          "limit 50",
        ])
      }
    },
  ]
}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = var.name
  dashboard_body = jsonencode({ widgets = concat(local.log_widgets, local.chart_widgets) })
}

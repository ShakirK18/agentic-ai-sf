# observability

Creates one **CloudWatch dashboard** and a set of **alarms** for the whole platform.

| Alarm | Goes off when |
| --- | --- |
| `failed-requests` | A user got an error from the agent |
| `agent-errors`, `tool-gateway-errors` | AgentCore itself returned a server error |
| `litellm-down` | There has been no healthy LiteLLM task for 5 minutes |
| `litellm-refusing` | LiteLLM refused 5 calls in 5 minutes: a rate limit, a used-up budget or an unregistered key |
| `cost-reader-errors`, `delete-bucket-errors` | A tool's Lambda function crashed or timed out |

## Usage

```hcl
module "observability" {
  source = "./modules/observability"

  name        = "my-agent"
  alarm_email = "team@example.com"

  runtime_arn       = module.runtime.runtime_arn
  runtime_log_group = module.runtime.log_group_name
  tool_gateway_arn  = module.tool_gateway.gateway_arn
  tool_functions    = { cost-reader = module.cost_reader.function_name }

  llm_load_balancer = module.llm_gateway.load_balancer_arn_suffix
  llm_target_group  = module.llm_gateway.target_group_arn_suffix

  guardrail_arn     = module.llm_gateway.guardrail_arn
  guardrail_version = module.llm_gateway.guardrail_version
}
```

## Notes

- **Confirm the email.** AWS sends a link to `alarm_email` first, and no alarm arrives until someone clicks it.
- **The agent's log lines matter.** Failed requests, response times and the list of requests come from the JSON line that `agents/cost-agent/app/main.py` writes. If you change that line, change this module too.
- **Only `prod` is watched** for failed requests and response times. Testing a new version on `DEFAULT` doesn't set off that alarm.
- **Thresholds are low,** which suits a quiet system. With real traffic, raise them in `alarms.tf`.
- **Check the AgentCore alarms after deploying.** AWS doesn't document every detail of those metrics, and a query that matches nothing looks the same as no errors. In CloudWatch, under `AWS/Bedrock-AgentCore`, check that `Resource` holds the runtime's ARN.
- **Two charts cover the whole account:** Cedar decisions and model tokens. In a shared account, they include other people's use.

## Requirements

| Name | Version   |
| ---- | --------- |
| aws  | >= 6.75.0 |

## Resources

| Name                                               |
| -------------------------------------------------- |
| `aws_cloudwatch_dashboard.this`                    |
| `aws_cloudwatch_log_metric_filter.failed_requests` |
| `aws_cloudwatch_metric_alarm.agentcore_errors`     |
| `aws_cloudwatch_metric_alarm.failed_requests`      |
| `aws_cloudwatch_metric_alarm.litellm_down`         |
| `aws_cloudwatch_metric_alarm.litellm_refusing`     |
| `aws_cloudwatch_metric_alarm.tool_errors`          |
| `aws_sns_topic.alarms`                             |
| `aws_sns_topic_subscription.email`                 |

## Inputs

| Name                | Description                                                   | Type          | Default  |
| ------------------- | ------------------------------------------------------------- | ------------- | -------- |
| `alarm_email`       | Address that gets alarms. Leave out for none.                 | `string`      | `null`   |
| `guardrail_arn`     | ARN of the Bedrock guardrail that LiteLLM uses.               | `string`      | required |
| `guardrail_version` | Version of the guardrail that LiteLLM uses.                   | `string`      | required |
| `llm_load_balancer` | ARN suffix of LiteLLM's load balancer.                        | `string`      | required |
| `llm_target_group`  | ARN suffix of LiteLLM's target group.                         | `string`      | required |
| `name`              | Name of the dashboard, and start of every alarm name.         | `string`      | required |
| `runtime_arn`       | ARN of the agent runtime.                                     | `string`      | required |
| `runtime_log_group` | Log group that the agent writes to.                           | `string`      | required |
| `tool_functions`    | Lambda function names of the tools, by a short name for each. | `map(string)` | required |
| `tool_gateway_arn`  | ARN of the tool gateway.                                      | `string`      | required |

## Outputs

| Name              | Description                                               |
| ----------------- | --------------------------------------------------------- |
| `alarm_topic_arn` | SNS topic that alarms go to, for adding Slack or a pager. |
| `dashboard_url`   | Address of the dashboard.                                 |

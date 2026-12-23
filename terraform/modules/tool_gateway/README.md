# tool_gateway

Creates an AgentCore **MCP gateway** that offers Lambda functions as tools, and a **policy engine** that decides who may use each one.

Every tool call passes these checks, all outside the agent:
1. Is the user's token genuine? (the gateway's JWT authorizer)
2. May this user use this tool? (Cedar policies)

## Usage

```hcl
module "tool_gateway" {
  source = "./modules/tool_gateway"

  gateway_name    = "my-agent-tools"
  discovery_url   = module.cognito.discovery_url
  allowed_clients = [module.cognito.client_id]

  targets = {
    cost-reader = {
      lambda_arn  = module.cost_reader.function_arn
      description = "AWS cost data"
      tools = {
        get_costs = {
          description = "Get AWS costs for one month."
          inputs = {
            month = { description = "Month as YYYY-MM" }
          }
        }
      }
    }
  }

  policy_files = {
    allow_cost_reads = "${path.root}/system_files/guardrail_policies/allow_cost_reads.cedar"
  }
}
```

## Notes

- **Refused by default:** the engine runs in `ENFORCE` mode, so a tool that no policy permits can't be used by anyone.
- **Tool names in Cedar** are `<target>___<tool>`, with three underscores.
- **Policy files** can use the placeholder `${gateway_arn}`. Keep them free of comments: it isn't confirmed that AgentCore accepts comments in a stored policy.
- **Group check:** the gateway turns the list of groups into text, such as `["admins","finance"]`. `allow_admin_delete` looks for `"admins"` with its quote marks, so that a group called `not-admins` doesn't match.
- **Descriptions matter:** the model chooses a tool by its description and fills in the inputs from theirs.
- **Logs** can contain tool requests and responses. Limit who can read them.

## IAM

The gateway role can be assumed only by `bedrock-agentcore.amazonaws.com` for this gateway in this account and region. It can:
- invoke the Lambda functions in `targets`
- read its policy engine and ask it for decisions

## Requirements

| Name | Version   |
| ---- | --------- |
| aws  | >= 6.75.0 |
| time | >= 0.9.0  |

## Resources

| Name                                                     |
| -------------------------------------------------------- |
| `aws_bedrockagentcore_gateway.this`                      |
| `aws_bedrockagentcore_gateway_target.lambda`             |
| `aws_bedrockagentcore_policy.this`                       |
| `aws_bedrockagentcore_policy_engine.this`                |
| `aws_cloudwatch_log_delivery.gateway_logs`               |
| `aws_cloudwatch_log_delivery.gateway_traces`             |
| `aws_cloudwatch_log_delivery_destination.gateway_logs`   |
| `aws_cloudwatch_log_delivery_destination.gateway_traces` |
| `aws_cloudwatch_log_delivery_source.gateway_logs`        |
| `aws_cloudwatch_log_delivery_source.gateway_traces`      |
| `aws_cloudwatch_log_group.gateway_logs`                  |
| `aws_iam_role.gateway`                                   |
| `aws_iam_role_policy.gateway`                            |
| `time_sleep.iam_propagation`                             |

## Inputs

| Name                 | Description                                                                                                                         | Type           | Default  |
| -------------------- | ----------------------------------------------------------------------------------------------------------------------------------- | -------------- | -------- |
| `allowed_clients`    | App client IDs whose tokens are accepted.                                                                                           | `list(string)` | required |
| `discovery_url`      | OpenID configuration address of the sign-in provider.                                                                               | `string`       | required |
| `enable_logging`     | Send application logs to CloudWatch Logs.                                                                                           | `bool`         | `false`  |
| `enable_tracing`     | Send traces to X-Ray.                                                                                                               | `bool`         | `false`  |
| `gateway_name`       | Name of the gateway.                                                                                                                | `string`       | required |
| `log_retention_days` | Days to keep logs.                                                                                                                  | `number`       | `30`     |
| `policy_files`       | Paths of Cedar policy files, keyed by policy name (letters, digits and underscores). Each file can use the placeholder gateway_arn. | `map(string)`  | required |
| `targets`            | Lambda functions to offer as tools. The map key is the target name. Cedar policies refer to a tool as <target>___<tool>.            | `map(object)`  | required |

## Outputs

| Name          | Description                      |
| ------------- | -------------------------------- |
| `gateway_arn` | ARN of the gateway.              |
| `gateway_url` | MCP endpoint URL of the gateway. |

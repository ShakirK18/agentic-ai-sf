# runtime

Creates an AgentCore **runtime** that runs an agent's container inside a VPC. The module also creates the ECR repository, the runtime's role, a log group and the `prod` endpoint that users call.

## Usage

```hcl
module "runtime" {
  source = "./modules/runtime"

  runtime_name = "my_agent"
  description  = "My agent"
  image_tag    = "v1"
  prod_version = "1"

  subnet_ids         = module.network.private_subnet_ids
  security_group_ids = [module.network.agent_security_group_id]

  discovery_url   = module.cognito.discovery_url
  allowed_clients = [module.cognito.client_id]

  memory_arn             = module.memory.memory_arn
  llm_api_key_secret_arn = module.llm_gateway.agent_key_secret_arn

  environment_variables = {
    MEMORY_ID = module.memory.memory_id
  }
}
```

## Notes

- **The image must exist first.** AgentCore can't create a runtime without one, so the first deployment creates the repository, then pushes an image, then applies the rest. See [the deployment guide](../../README.md#2-deploy).
- **Images must be Linux arm64.** Tags can't be overwritten, so use a new tag for each build.
- **Versions:** every change to the runtime creates a new version. The built-in `DEFAULT` endpoint moves to it at once. `prod` stays on `prod_version`.
- **`DEFAULT` is reachable** by anyone who can sign in, so they could use a version that isn't released yet. The same Cedar policies apply.
- **Traces** leave out questions, answers and tool data, because they may be personal. Set `trace_content = true` to include them, which live evaluations need.
- **Logs:** the `prod` log group is managed here. AgentCore creates the one for `DEFAULT` itself, and it keeps logs for ever.
- **Old images:** untagged ones are deleted after 14 days. Tagged ones stay until you delete them, so a rollback always has its image.
- **Destroying** also deletes the images in the repository.

## IAM

The runtime role can be assumed only by `bedrock-agentcore.amazonaws.com` in this account and region. It can:
- pull its own image
- read and write the memory in `memory_arn`
- read the LLM gateway's API key in `llm_api_key_secret_arn`
- write its own logs, and send traces and metrics
- use AgentCore workload identity

It is explicitly denied direct access to Bedrock models. It has no permission for the tool gateway either: the agent calls that with the user's token, so it can never do more than the user can. Use the `role_name` output to attach extra policies.

## Requirements

| Name | Version   |
| ---- | --------- |
| aws  | >= 6.75.0 |
| time | >= 0.9.0  |

## Resources

| Name                                               |
| -------------------------------------------------- |
| `aws_bedrockagentcore_agent_runtime.this`          |
| `aws_bedrockagentcore_agent_runtime_endpoint.prod` |
| `aws_cloudwatch_log_group.prod`                    |
| `aws_ecr_lifecycle_policy.agent`                   |
| `aws_ecr_repository.agent`                         |
| `aws_iam_role.runtime`                             |
| `aws_iam_role_policy.runtime`                      |
| `time_sleep.iam_propagation`                       |

## Inputs

| Name                           | Description                                                                         | Type           | Default  |
| ------------------------------ | ----------------------------------------------------------------------------------- | -------------- | -------- |
| `allowed_clients`              | App client IDs whose tokens are accepted.                                           | `list(string)` | required |
| `description`                  | Description of the runtime.                                                         | `string`       | `null`   |
| `discovery_url`                | OpenID configuration address of the sign-in provider.                               | `string`       | required |
| `environment_variables`        | Environment variables passed to the agent.                                          | `map(string)`  | `{}`     |
| `idle_runtime_session_timeout` | Seconds a session may sit idle before it ends.                                      | `number`       | `900`    |
| `image_tag`                    | Tag of the image in the module's ECR repository.                                    | `string`       | required |
| `llm_api_key_secret_arn`       | Secret that holds the key for the LLM gateway.                                      | `string`       | required |
| `log_retention_days`           | Days to keep logs.                                                                  | `number`       | `30`     |
| `max_lifetime`                 | Maximum session lifetime in seconds.                                                | `number`       | `28800`  |
| `memory_arn`                   | ARN of the memory the agent uses.                                                   | `string`       | required |
| `prod_version`                 | Runtime version the prod endpoint serves.                                           | `string`       | required |
| `runtime_name`                 | Name of the runtime. Letters, numbers and underscores only, starting with a letter. | `string`       | required |
| `security_group_ids`           | Security groups for the agent.                                                      | `list(string)` | required |
| `subnet_ids`                   | Private subnets to run in.                                                          | `list(string)` | required |
| `trace_content`                | Put questions, answers and tool data in traces. They may be personal.               | `bool`         | `false`  |

## Outputs

| Name                 | Description                                             |
| -------------------- | ------------------------------------------------------- |
| `ecr_repository_url` | Repository to push the agent's image to.                |
| `latest_version`     | Newest version of the runtime.                          |
| `log_group_name`     | Log group of the prod endpoint. Holds logs and traces.  |
| `role_name`          | Name of the runtime role, for attaching extra policies. |
| `runtime_arn`        | ARN of the runtime.                                     |
| `runtime_id`         | ID of the runtime.                                      |
| `service_name`       | Name of the prod endpoint in traces.                    |

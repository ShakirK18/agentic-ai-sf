# llm_gateway

Runs **[LiteLLM](https://docs.litellm.ai)** as an ECS service on Fargate, with a Postgres database and an admin UI. It exposes a chosen list of Bedrock models to agents, and is their only way to reach a model. Tools don't go through it: they use the AgentCore gateway in [tool_gateway](../tool_gateway).

```
agent ──► internal load balancer ──► LiteLLM (ECS) ──► NAT gateway ──► Bedrock
            only /v1/messages          │   ▲
                                       ▼   │ private tunnel
                                  database admin, for the UI
```

## Usage

```hcl
module "llm_gateway" {
  source = "./modules/llm_gateway"

  name        = "my-agent-llm"
  config_file = "${path.root}/system_files/llm_gateway/litellm_config.yaml"
  image       = "ghcr.io/berriai/litellm@sha256:<digest>"

  vpc_id                   = module.network.vpc_id
  subnet_ids               = module.network.outbound_subnet_ids
  database_subnet_ids      = module.network.private_subnet_ids
  client_security_group_id = module.network.agent_security_group_id
}
```

## Notes

- **Admin UI:** it has no public address. `scripts/litellm_ui.sh` opens a tunnel to it, using your AWS login. See [the deployment guide](../../README.md#5-open-the-litellm-ui).
- **Who can open it:** anyone with permission for `ssm:StartSession` on the tasks and to read the master key. The same access lets someone run commands inside the container, so give it to few people.
- **Guardrail:** AWS checks each question and answer for prompt attacks, harmful content and AWS keys. If it blocks something, the user sees a short message instead of an answer. If AWS can't run the check, the call fails.
- **What the guardrail doesn't check:** results from tools, earlier messages and the agent's instructions. If you add a tool that returns text written by outsiders, such as emails or web pages, look at this again.
- **Tuning it:** if it blocks normal questions, lower a strength in `guardrail.tf` and add the question to `evals/questions.json`.
- **Models** are listed in the LiteLLM config. Terraform reads the same list to set permissions, so LiteLLM can call those models and no others. Models added in the UI won't work, so change the file and apply.
- **Model IDs start with `eu.`** They name an EU inference profile, so AWS may run a request in another EU region, but not outside the EU.
- **Four secrets,** made by Terraform and never saved in its state: the agent's key, the master key, the database password and the salt key. The salt key encrypts secrets in the database, so it must never change.
- **The agent's key** works only after `scripts/litellm_agent_key.sh` has registered it with its limits. The Deploy workflow does that.
- **Two levels of limits:** `rpm` and `tpm` in the config apply to each model, and a key's limits apply to one agent. Requests over a limit get a 429 error, and requests over a budget get a 422. Each task counts rate limits separately. Sharing the count needs Redis.
- **Internet access:** LiteLLM can open HTTPS connections to any address. It needs this to pull its image and reach Bedrock. Agents can't.
- **The image comes straight from GitHub,** pinned by digest. If GitHub's registry is down, running tasks carry on but new ones can't start.
- **Keep LiteLLM up to date.** It gets security fixes often. Check its [advisories](https://github.com/BerriAI/litellm/security/advisories) and change `image`. If the new version never becomes healthy, ECS goes back to the old one and the apply fails.
- **Database:** one small instance in one zone, with 7 days of backups. If it stops, LiteLLM can't check keys. Set `protect_database = true` for anything you want to keep.
- **HTTP inside the VPC:** agents reach the load balancer over HTTP. Only their security group can connect. For HTTPS, add a certificate for a domain you own to the listener.

## IAM

- **Execution role**, used by ECS to start the task: read LiteLLM's own secrets and write logs.
- **Task role**, used by LiteLLM: invoke the models in the config, only through their EU profiles, use the guardrail, and open the admin tunnel.

## Requirements

| Name   | Version   |
| ------ | --------- |
| aws    | >= 6.75.0 |
| random | >= 3.7.0  |

## Resources

| Name                                                             |
| ---------------------------------------------------------------- |
| `aws_bedrock_guardrail.this`                                     |
| `aws_bedrock_guardrail_version.this`                             |
| `aws_cloudwatch_log_group.litellm`                               |
| `aws_db_instance.litellm`                                        |
| `aws_db_subnet_group.litellm`                                    |
| `aws_ecs_cluster.this`                                           |
| `aws_ecs_service.litellm`                                        |
| `aws_ecs_task_definition.litellm`                                |
| `aws_iam_role.execution`                                         |
| `aws_iam_role.task`                                              |
| `aws_iam_role_policy.execution`                                  |
| `aws_iam_role_policy.task`                                       |
| `aws_lb.this`                                                    |
| `aws_lb_listener.http`                                           |
| `aws_lb_listener_rule.messages`                                  |
| `aws_lb_target_group.litellm`                                    |
| `aws_secretsmanager_secret.this`                                 |
| `aws_secretsmanager_secret_version.this`                         |
| `aws_security_group.database`                                    |
| `aws_security_group.litellm`                                     |
| `aws_security_group.load_balancer`                               |
| `aws_vpc_security_group_egress_rule.client_to_load_balancer`     |
| `aws_vpc_security_group_egress_rule.litellm_to_database`         |
| `aws_vpc_security_group_egress_rule.litellm`                     |
| `aws_vpc_security_group_egress_rule.load_balancer_to_litellm`    |
| `aws_vpc_security_group_ingress_rule.database_from_litellm`      |
| `aws_vpc_security_group_ingress_rule.litellm_from_load_balancer` |
| `aws_vpc_security_group_ingress_rule.load_balancer_from_client`  |

## Inputs

| Name                       | Description                                                                                                    | Type           | Default          |
| -------------------------- | -------------------------------------------------------------------------------------------------------------- | -------------- | ---------------- |
| `agent_key_version`        | Raise this by one to make a new key for the agent, then run scripts/litellm_agent_key.sh.                      | `number`       | `1`              |
| `client_security_group_id` | Security group of the agents that may call LiteLLM.                                                            | `string`       | required         |
| `config_file`              | Path of the LiteLLM config. The Bedrock models in its model_list are the only ones LiteLLM may call.           | `string`       | required         |
| `cpu`                      | CPU units for each task (1024 is one vCPU).                                                                    | `number`       | `1024`           |
| `database_instance_class`  | Size of the database.                                                                                          | `string`       | `"db.t4g.micro"` |
| `database_subnet_ids`      | Subnets for the database, in at least two zones. They don't need a route to the internet.                      | `list(string)` | required         |
| `desired_count`            | How many tasks to run. Each task counts the limits in the config separately, so two tasks allow twice as much. | `number`       | `1`              |
| `image`                    | LiteLLM image, pinned by digest so that every task runs the same one.                                          | `string`       | required         |
| `log_retention_days`       | Days to keep logs.                                                                                             | `number`       | `30`             |
| `master_key_version`       | Raise this by one to make a new master key.                                                                    | `number`       | `1`              |
| `memory`                   | Memory in MiB for each task. LiteLLM recommends 4 GiB for one vCPU.                                            | `number`       | `4096`           |
| `name`                     | Prefix for resource names. At most 32 characters, the limit for load balancer names.                           | `string`       | required         |
| `protect_database`         | Refuse to delete the database, and keep a final snapshot. Turn off for test environments.                      | `bool`         | `true`           |
| `subnet_ids`               | Subnets for LiteLLM and its load balancer, in at least two zones. They need a route to the internet.           | `list(string)` | required         |
| `vpc_id`                   | VPC to run in.                                                                                                 | `string`       | required         |

## Outputs

| Name                       | Description                                                            |
| -------------------------- | ---------------------------------------------------------------------- |
| `agent_key_secret_arn`     | Secret that holds the agent's key.                                     |
| `base_url`                 | Address agents send model requests to (Anthropic Messages format).     |
| `cluster_name`             | ECS cluster that LiteLLM runs in.                                      |
| `guardrail_arn`            | ARN of the guardrail that checks every call.                           |
| `guardrail_version`        | Version of the guardrail in use.                                       |
| `load_balancer_arn_suffix` | Load balancer's name in CloudWatch metrics.                            |
| `log_group_name`           | Log group of the LiteLLM tasks.                                        |
| `master_key_secret_arn`    | Secret that holds the master key, which is also the admin UI password. |
| `target_group_arn_suffix`  | Target group's name in CloudWatch metrics.                             |

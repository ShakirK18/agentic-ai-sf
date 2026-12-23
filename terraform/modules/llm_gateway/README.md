# llm_gateway

Runs **[LiteLLM](https://docs.litellm.ai)** as an ECS service on Fargate. It exposes a chosen list of Bedrock models to agents, and is their only way to reach a model. Tools don't go through it: they use the AgentCore gateway in [tool_gateway](../tool_gateway).

```
agent ──► internal load balancer ──► LiteLLM (ECS) ──► Bedrock endpoint ──► Claude
            only /v1/messages          checks the key,
                                       limits and model
```

## Usage

```hcl
module "llm_gateway" {
  source = "./modules/llm_gateway"

  name        = "my-agent-llm"
  config_file = "${path.root}/system_files/llm_gateway/litellm_config.yaml"
  image_tag   = "v1.114.2"

  vpc_id                   = module.network.vpc_id
  subnet_ids               = module.network.private_subnet_ids
  client_security_group_id = module.network.agent_security_group_id
}
```

## Notes

- **Models** are listed in the LiteLLM config. Terraform reads the same list to set permissions, so LiteLLM can call those models and no others. Changing the config needs an apply, but no new image.
- **Model IDs start with `eu.`** They name an EU inference profile, so AWS may run a request in another EU region, but not outside the EU.
- **The image must be in ECR first.** Tasks have no internet access, so copy the image there before the first apply. See [the deployment guide](../../README.md#3-push-the-container-images).
- **Keep LiteLLM up to date.** It gets security fixes often. Check its [advisories](https://github.com/BerriAI/litellm/security/advisories), copy the new image and change `image_tag`. If the new version never becomes healthy, ECS goes back to the old one and the apply fails.
- **API key:** Terraform makes the key and stores it in Secrets Manager. It is never saved in the state. To change it, raise `api_key_version`, apply, then restart LiteLLM with `aws ecs update-service --force-new-deployment`. Requests fail between those two steps.
- **The key is LiteLLM's master key,** because LiteLLM needs a database to make smaller ones. The load balancer only passes on `/v1/messages`, so the key can't be used for admin routes.
- **Limits:** `rpm` and `tpm` in the config are enforced, and requests over them get a 429 error. Each task counts separately. Sharing the count needs Redis.
- **No database:** LiteLLM doesn't store spending, users or budgets, and has no admin page here.
- **HTTP inside the VPC:** agents reach the load balancer over HTTP. Only their security group can connect. For HTTPS, add a certificate for a domain you own to the listener.

## IAM

- **Execution role**, used by ECS to start the task: pull this image, read the API key and write logs.
- **Task role**, used by LiteLLM: invoke the models in the config, only through their EU profiles. Nothing else.

## Requirements

| Name   | Version   |
| ------ | --------- |
| aws    | >= 6.75.0 |
| random | >= 3.7.0  |

## Resources

| Name                                                             |
| ---------------------------------------------------------------- |
| `aws_cloudwatch_log_group.litellm`                               |
| `aws_ecr_repository.litellm`                                     |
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
| `aws_secretsmanager_secret.api_key`                              |
| `aws_secretsmanager_secret_version.api_key`                      |
| `aws_security_group.litellm`                                     |
| `aws_security_group.load_balancer`                               |
| `aws_vpc_security_group_egress_rule.client_to_load_balancer`     |
| `aws_vpc_security_group_egress_rule.litellm`                     |
| `aws_vpc_security_group_egress_rule.load_balancer_to_litellm`    |
| `aws_vpc_security_group_ingress_rule.litellm_from_load_balancer` |
| `aws_vpc_security_group_ingress_rule.load_balancer_from_client`  |

## Inputs

| Name                       | Description                                                                                                    | Type           | Default  |
| -------------------------- | -------------------------------------------------------------------------------------------------------------- | -------------- | -------- |
| `api_key_version`          | Raise this by one to make a new API key.                                                                       | `number`       | `1`      |
| `client_security_group_id` | Security group of the agents that may call LiteLLM.                                                            | `string`       | required |
| `config_file`              | Path of the LiteLLM config. The Bedrock models in its model_list are the only ones LiteLLM may call.           | `string`       | required |
| `cpu`                      | CPU units for each task (1024 is one vCPU).                                                                    | `number`       | `1024`   |
| `desired_count`            | How many tasks to run. Each task counts the limits in the config separately, so two tasks allow twice as much. | `number`       | `1`      |
| `image_tag`                | Tag of the LiteLLM image in the module's ECR repository.                                                       | `string`       | required |
| `log_retention_days`       | Days to keep logs.                                                                                             | `number`       | `30`     |
| `memory`                   | Memory in MiB for each task. LiteLLM recommends 4 GiB for one vCPU.                                            | `number`       | `4096`   |
| `name`                     | Prefix for resource names. At most 32 characters, the limit for load balancer names.                           | `string`       | required |
| `subnet_ids`               | Private subnets to run in, in at least two zones.                                                              | `list(string)` | required |
| `vpc_id`                   | VPC to run in.                                                                                                 | `string`       | required |

## Outputs

| Name                 | Description                                                        |
| -------------------- | ------------------------------------------------------------------ |
| `api_key_secret_arn` | Secret that holds the API key.                                     |
| `base_url`           | Address agents send model requests to (Anthropic Messages format). |
| `ecr_repository_url` | Repository to copy the LiteLLM image to.                           |
| `log_group_name`     | Log group of the LiteLLM tasks.                                    |

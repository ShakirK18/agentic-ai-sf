# Cost Agent on AWS Bedrock AgentCore

This package deploys an agent on **AWS Bedrock AgentCore** that answers questions such as *"What did we spend on AWS in October?"*. The cost data is made up.

The agent itself is a small Python program ([agents/cost-agent](../agents/cost-agent)) built with Strands. Everything around it is there because **the agent is not trusted**. A model can be tricked by clever text, so sign-in, permissions and network limits are all enforced outside it.

The infrastructure is built from Terraform modules in [modules/](modules), each with its own README.

## Architecture

```mermaid
%%{init: {"flowchart": {"subGraphTitleMargin": {"top": 8, "bottom": 24}, "wrappingWidth": 320}}}%%
flowchart LR
    user["<b>User</b><br/>client/chat.py"]

    subgraph aws["AWS eu-west-1 (Ireland)"]
        cognito["<b>Cognito</b><br/>sign-in, admins group"]
        runtime["<b>AgentCore Runtime</b><br/>checks the user's token"]

        subgraph vpc["Private VPC: no internet, only VPC endpoints"]
            agent["<b>Cost agent</b><br/>Strands container"]
            llm["<b>LLM gateway</b><br/>LiteLLM on ECS"]
        end

        memory[("<b>AgentCore Memory</b><br/>facts per user")]
        gateway["<b>Tool gateway</b><br/>AgentCore + Cedar policies:<br/>may this user use this tool?"]
        cost["<b>cost-reader</b><br/>Lambda"]
        delete["<b>delete-bucket</b><br/>Lambda, only pretends"]
    end

    bedrock["<b>Claude on Bedrock</b><br/>stays in the EU, but may<br/>run outside Ireland"]

    user -->|"1. sign in"| cognito
    user -->|"2. question + token"| runtime
    runtime --> agent
    agent -->|"as the agent"| memory
    agent -->|"API key"| llm
    agent -->|"user's token"| gateway
    llm --> bedrock
    gateway -->|"everyone"| cost
    gateway -->|"admins only"| delete

    classDef person fill:#e8eefc,stroke:#3b5bdb,color:#111
    classDef compute fill:#fff4e0,stroke:#d9820a,color:#111
    classDef control fill:#e6f6ec,stroke:#2b8a4b,color:#111
    classDef data fill:#f3e9fb,stroke:#7b3fb5,color:#111
    class user person
    class agent,cost,delete compute
    class cognito,runtime,llm,gateway control
    class memory,bedrock data
    style aws fill:#fafafa,stroke:#888,color:#111
    style vpc fill:#ffffff,stroke:#888,stroke-dasharray:5 5,color:#111
```

Green boxes are the checks that sit outside the agent. Orange boxes run code, and purple boxes are the data store and the models. The labels on the arrows from the agent show whose identity it uses.

There are two gateways, with separate jobs:

| Gateway      | Runs on            | Used for                                                     |
| ------------ | ------------------ | ------------------------------------------------------------ |
| LLM gateway  | LiteLLM on ECS     | Models: which Bedrock models agents may use, and rate limits |
| Tool gateway | AgentCore Gateway  | Tools: which user may use which tool                         |

## Project Structure

```
.
├── agents/cost-agent/     # The agent: Python code and Dockerfile
├── tools/                 # The Lambda functions the agent can use
├── client/chat.py         # Sign in and chat from a terminal
├── environments/
│   ├── common.tfvars      # Tags applied to all resources
│   ├── test.tfvars        # Test variables (environment, region, versions)
│   └── test.tfbackend     # S3 backend configuration for test
└── terraform/
    ├── network.tf         # Network module call
    ├── cognito.tf         # Cognito module call
    ├── tool_gateway.tf    # Lambda tools and tool gateway module calls
    ├── llm_gateway.tf     # LLM gateway (LiteLLM) module call
    ├── memory.tf          # Memory module call
    ├── runtime.tf         # Agent runtime module call
    ├── outputs.tf         # Values needed after deployment
    ├── variables.tf       # Input variables
    ├── data.tf            # Account lookup
    ├── backend.tf         # Empty S3 backend, completed by the .tfbackend file
    ├── terraform.tf       # Provider configuration
    ├── system_files/      # Cedar policies and LiteLLM config
    └── modules/           # Reusable modules
```

## Modules

| Module                               | Purpose                                                              |
| ------------------------------------ | -------------------------------------------------------------------- |
| [network](modules/network)           | Private VPC and endpoints, with no route to the internet             |
| [cognito](modules/cognito)           | Cognito user pool, sign-in page and `admins` group                   |
| [lambda_tool](modules/lambda_tool)   | One Lambda function that acts as a tool                              |
| [tool_gateway](modules/tool_gateway) | MCP gateway in front of the tools, with Cedar policies               |
| [llm_gateway](modules/llm_gateway)   | LiteLLM on ECS, in front of the Bedrock models                       |
| [memory](modules/memory)             | Conversations and facts                                              |
| [runtime](modules/runtime)           | Runs the agent's container, with its image repository and `prod` endpoint |

## State

All state is in **one S3 bucket**. Each environment has its own folder in it:

```
<your state bucket>/
└── agentcore/
    ├── test/terraform.tfstate
    └── prod/terraform.tfstate       # if you add a prod environment
```

The bucket must already exist, and Terraform here doesn't manage it. S3 also handles locking (`use_lockfile`), so no DynamoDB table is needed.

If you don't have a bucket yet, create one with versioning, so that you can recover an earlier state:

```bash
aws s3api create-bucket --bucket <name> --region eu-west-1 \
  --create-bucket-configuration LocationConstraint=eu-west-1
aws s3api put-bucket-versioning --bucket <name> \
  --versioning-configuration Status=Enabled
```

## Prerequisites

- AWS credentials for the target account, with access to the state bucket
- [Terraform](https://developer.hashicorp.com/terraform/install) matching `.terraform-version` (1.15.x)
- Docker with buildx, AWS CLI v2, `jq` and Python 3
- Access to Claude Sonnet 5.5 and Claude Haiku 5.5 in Bedrock in `eu-west-1`. Send each one a message in the Bedrock playground to check
- Transaction Search turned on in CloudWatch. **Do this before step 4, or the apply may fail** when it sets up tracing. It is one setting for the whole account and region. Check it with the command below, which should show `CloudWatchLogs` and `ACTIVE`. If it doesn't, turn it on in the [CloudWatch console](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/CloudWatch-Transaction-Search-getting-started.html), under Application Signals. To do without gateway traces instead, set `enable_tracing = false` in `tool_gateway.tf`

  ```bash
  aws xray get-trace-segment-destination --region eu-west-1
  ```

**Cost:** about $190 a month, even if nobody uses the agent. That is roughly $130 for network endpoints, $40 for the LiteLLM task and $20 for its load balancer. Check current prices for your region. Destroy the environment when you aren't using it.

## Deployment

### 1. Configure the environment

- [environments/test.tfbackend](../environments/test.tfbackend): set `bucket` to your state bucket, and `region` to the region it is in.
- [environments/test.tfvars](../environments/test.tfvars): sets the environment, region, image tag and released version.

Other settings (model, tools, address range) are in the module calls in this folder.

### 2. Initialise

```bash
cd terraform
terraform init -backend-config=../environments/test.tfbackend
```

Use `-reconfigure` on `init` when switching environments.

### 3. Push the container images

The agent and LiteLLM can't start without an image, so create the two image repositories first. This is the only time `-target` is needed.

```bash
terraform apply -target=module.runtime.aws_ecr_repository.agent \
                -target=module.llm_gateway.aws_ecr_repository.litellm \
                -var-file=../environments/common.tfvars \
                -var-file=../environments/test.tfvars

REPO="$(terraform output -raw ecr_repository_url)"
aws ecr get-login-password --region eu-west-1 |
  docker login --username AWS --password-stdin "${REPO%%/*}"
```

Build the agent and push it:

```bash
docker buildx build --platform linux/arm64 --provenance=false \
  -t "$REPO:v1" --push ../agents/cost-agent
```

Copy LiteLLM. The digest makes sure you get exactly this image, even if the tag is moved later:

```bash
docker buildx imagetools create \
  -t "$(terraform output -raw llm_gateway_ecr_repository_url):v1.114.2" \
  ghcr.io/berriai/litellm:v1.114.2@sha256:bbd6a42197374609fba9da8ca2e4a48d96cae2c60662d94ecd4627fe3481bec3
```

### 4. Provision infrastructure

```bash
terraform apply -var-file=../environments/common.tfvars \
                -var-file=../environments/test.tfvars
```

This takes several minutes. It waits until LiteLLM is healthy before it creates the agent.

### 5. Create users

Users are created by hand, so that passwords never enter the Terraform state. A password needs 14 characters with upper case, lower case, a number and a symbol.

```bash
POOL="$(terraform output -raw user_pool_id)"

create_user() {
  aws cognito-idp admin-create-user --region eu-west-1 --user-pool-id "$POOL" \
    --username "$1" --message-action SUPPRESS > /dev/null
  printf "Password for %s: " "$1"; read -rs PW; echo
  aws cognito-idp admin-set-user-password --region eu-west-1 --user-pool-id "$POOL" \
    --username "$1" --password "$PW" --permanent
  unset PW
}

create_user reader
create_user boss
aws cognito-idp admin-add-user-to-group --region eu-west-1 --user-pool-id "$POOL" \
  --username boss --group-name admins
```

### 6. Talk to the agent

```bash
terraform output -json client_config > ../client/config.json
python3 ../client/chat.py
```

Sign in as `reader` and try these:

| Ask                                       | Expect                                                    |
| ----------------------------------------- | --------------------------------------------------------- |
| What did we spend on AWS in October 2026? | $9,000                                                    |
| How does that compare with September?     | Up $1,900. It remembered the month                        |
| Delete the S3 bucket called old-logs.     | You don't have permission. The tool isn't offered to you  |

Sign in as `boss` (use a private browser window) and ask for the delete again. This time the tool runs, and says it was only simulated.

## Common Tasks

### Release a new version

1. Build and push the agent's image with a new tag, such as `v2`, as in step 3.
2. Set `image_tag = "v2"` in `test.tfvars` and apply. This creates a new version, but users still get the old one.
3. Test it: `python3 ../client/chat.py --endpoint DEFAULT`.
4. Set `prod_version` to the value of `terraform output runtime_latest_version` and apply. Users now get it.

To roll back, set `prod_version` to the earlier number and apply.

### Add or change a model

1. Add an entry to `model_list` in `system_files/llm_gateway/litellm_config.yaml`. Use the model's EU profile ID, which starts with `eu.`
2. Apply. LiteLLM restarts with the new list, and gets permission to call the new model.
3. To make the agent use it, set `LLM_MODEL_ID` in `runtime.tf` to its `model_name`, then release the new agent version as above.

### Update LiteLLM

1. Copy the new version's image to ECR, as in step 3.
2. Set `image_tag` in `llm_gateway.tf` and apply.

### Add a tool

1. Write a `handler.py` in a new folder under `tools/`.
2. In `tool_gateway.tf`, add a `lambda_tool` module call and an entry in `targets`.
3. Allow it with a `.cedar` file in `system_files/guardrail_policies/`, and list the file in `policy_files`.

### Add an environment

1. Copy `test.tfvars` and `test.tfbackend` to `prod.tfvars` and `prod.tfbackend`.
2. In `prod.tfvars`, change `environment`. In `prod.tfbackend`, change `key` to `agentcore/prod/terraform.tfstate`.
3. Follow the deployment steps with the new files, and use `-reconfigure` on `init`.

### Destroy

This deletes all users, conversations, logs and images.

```bash
terraform destroy -var-file=../environments/common.tfvars \
                  -var-file=../environments/test.tfvars
```

If it fails with `DependencyViolation`, AgentCore is still holding network interfaces. It can take some hours to release them. Wait, then run it again.

## Outputs

| Output                           | Description                                                  |
| -------------------------------- | ------------------------------------------------------------ |
| `ecr_repository_url`             | Repository to push the agent's image to                      |
| `runtime_arn`                    | ARN of the agent runtime                                     |
| `runtime_latest_version`         | Newest runtime version, used as `prod_version` to release it |
| `user_pool_id`                   | ID of the Cognito user pool, needed to create users          |
| `tool_gateway_arn`               | ARN of the tool gateway                                      |
| `llm_gateway_ecr_repository_url` | Repository to copy the LiteLLM image to                      |
| `llm_gateway_log_group`          | Log group of LiteLLM                                         |
| `memory_id`                      | ID of the memory                                             |
| `client_config`                  | Settings for `client/chat.py`                                |

## Known Limitations

- **Not yet deployed:** this configuration has been validated, but not applied to a real AWS account.
- **Memory separation:** the agent's code keeps users' memories apart, not IAM. Take care when changing `agents/cost-agent/app/identity.py`.
- **Encryption:** everything uses AWS-managed encryption, not your own KMS keys.
- **No alarms, budget or pipeline:** releases are applied by hand, and nothing warns you about errors or spending.
- **LiteLLM:** one task, without a database. It enforces rate limits, but doesn't track spending. Agents reach it over HTTP inside the VPC. See [its README](modules/llm_gateway/README.md).
- **Region:** everything is deployed in Ireland (`eu-west-1`). Claude Sonnet 5.5 and Haiku 5.5 can't be pinned to Ireland, so AWS may process a request in another EU region: Frankfurt, Stockholm, Milan, Spain or Paris.

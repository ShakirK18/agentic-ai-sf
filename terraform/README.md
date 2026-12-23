# Cost Agent on AWS Bedrock AgentCore

This package deploys an agent on **AWS Bedrock AgentCore** that answers questions such as *"What did we spend on AWS in October?"*. The cost data is made up.

The agent itself is a small Python program ([agents/cost-agent](../agents/cost-agent)) built with Strands. Everything around it is there because **the agent is not trusted**. A model can be tricked by clever text, so sign-in, permissions and network limits are all enforced outside it.

The infrastructure is built from Terraform modules in [modules/](modules), each with its own README.

## Architecture

```mermaid
%%{init: {"flowchart": {"subGraphTitleMargin": {"top": 8, "bottom": 24}, "wrappingWidth": 320}}}%%
flowchart LR
    user["<b>User</b><br/>client/chat.py"]
    admin["<b>LiteLLM admin</b><br/>browser"]

    subgraph aws["AWS eu-west-1 (Ireland)"]
        cognito["<b>Cognito</b><br/>sign-in, admins group"]
        runtime["<b>AgentCore Runtime</b><br/>checks the user's token"]

        subgraph vpc["VPC"]
            agent["<b>Cost agent</b><br/>Strands container,<br/>no route to the internet"]
            llm["<b>LLM gateway</b><br/>LiteLLM on ECS, reaches<br/>out through a NAT gateway"]
            db[("<b>LiteLLM database</b><br/>keys, budgets, logs")]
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
    llm --> db
    admin -->|"private tunnel"| llm
    gateway -->|"everyone"| cost
    gateway -->|"admins only"| delete

    classDef person fill:#e8eefc,stroke:#3b5bdb,color:#111
    classDef compute fill:#fff4e0,stroke:#d9820a,color:#111
    classDef control fill:#e6f6ec,stroke:#2b8a4b,color:#111
    classDef data fill:#f3e9fb,stroke:#7b3fb5,color:#111
    class user,admin person
    class agent,cost,delete compute
    class cognito,runtime,llm,gateway control
    class memory,bedrock,db data
    style aws fill:#fafafa,stroke:#888,color:#111
    style vpc fill:#ffffff,stroke:#888,stroke-dasharray:5 5,color:#111
```

Green boxes are the checks that sit outside the agent. Orange boxes run code, and purple boxes are the data stores and the models. The labels on the arrows from the agent show whose identity it uses.

There are two gateways, with separate jobs:

| Gateway      | Runs on            | Used for                                                     |
| ------------ | ------------------ | ------------------------------------------------------------ |
| LLM gateway  | LiteLLM on ECS     | Models: which ones agents may use, rate limits and budgets   |
| Tool gateway | AgentCore Gateway  | Tools: which user may use which tool                         |

## Guardrails

Each layer works even if the ones before it fail:

| Layer             | Stops                                                                 | Where it is set                                         |
| ----------------- | --------------------------------------------------------------------- | ------------------------------------------------------- |
| Sign-in           | People without an account                                             | [cognito.tf](cognito.tf)                                |
| Bedrock guardrail | Prompt attacks, harmful content, and AWS keys in questions or answers | [guardrail.tf](modules/llm_gateway/guardrail.tf)        |
| Limits and budget | A runaway or expensive agent                                          | [litellm_agent_key.sh](../scripts/litellm_agent_key.sh) |
| Cedar policies    | Using a tool that this user may not use                               | [guardrail_policies](system_files/guardrail_policies)   |
| Network           | Sending data to the internet from the agent                           | [network](modules/network)                              |

The Bedrock guardrail makes a judgement, so it will sometimes miss an attack or block a normal question. The Cedar policies don't: whatever the model is talked into, only an admin can delete a bucket.

## Project Structure

```
.
├── agents/cost-agent/     # The agent: Python code and Dockerfile
├── tools/                 # The Lambda functions the agent can use
├── client/chat.py         # Sign in and chat from a terminal
├── scripts/               # One-time setup, the LiteLLM UI and the agent's key
├── evals/                 # Questions with known answers, to test a new version
├── .github/workflows/     # Deploy, destroy and checks
├── environments/
│   ├── common.tfvars      # Tags applied to all resources
│   ├── test.tfvars        # Test variables (environment, region, live evaluations)
│   └── test.tfbackend     # S3 backend configuration for test
└── terraform/
    ├── network.tf         # Network module call
    ├── cognito.tf         # Cognito module call
    ├── tool_gateway.tf    # Lambda tools and tool gateway module calls
    ├── llm_gateway.tf     # LLM gateway (LiteLLM) module call
    ├── memory.tf          # Memory module call
    ├── runtime.tf         # Agent runtime module call
    ├── observability.tf   # Dashboard, alarms and live evaluations module calls
    ├── outputs.tf         # Values needed after deployment
    ├── variables.tf       # Input variables
    ├── data.tf            # Account lookup
    ├── backend.tf         # Empty S3 backend, completed by the .tfbackend file
    ├── terraform.tf       # Provider configuration
    ├── system_files/      # Cedar policies and LiteLLM config
    └── modules/           # Reusable modules
```

## Modules

| Module                                 | Purpose                                                                   |
| -------------------------------------- | ------------------------------------------------------------------------- |
| [network](modules/network)             | VPC, endpoints and a NAT gateway for LiteLLM only                         |
| [cognito](modules/cognito)             | Cognito user pool, sign-in page and `admins` group                        |
| [lambda_tool](modules/lambda_tool)     | One Lambda function that acts as a tool                                   |
| [tool_gateway](modules/tool_gateway)   | MCP gateway in front of the tools, with Cedar policies                    |
| [llm_gateway](modules/llm_gateway)     | LiteLLM on ECS, with its database and admin UI                            |
| [memory](modules/memory)               | Conversations and facts                                                   |
| [runtime](modules/runtime)             | Runs the agent's container, with its image repository and `prod` endpoint |
| [observability](modules/observability) | Dashboard and alarms                                                      |
| [evaluations](modules/evaluations)     | Scores real conversations. Off by default                                 |

## State

All state is in **one S3 bucket**. Each environment has its own folder in it:

```
<your state bucket>/
└── agentcore/
    ├── test/terraform.tfstate
    └── prod/terraform.tfstate       # if you add a prod environment
```

The setup script in step 1 creates the bucket, with versioning so that you can recover an earlier state. Terraform here doesn't manage it. S3 also handles locking (`use_lockfile`), so no DynamoDB table is needed.

## Prerequisites

- Administrator access to the AWS account, once, for the setup script
- Access to Claude Sonnet 5.5 and Claude Haiku 5.5 in Bedrock in `eu-west-1`. Send each one a message in the Bedrock playground to check
- Transaction Search turned on in CloudWatch, for traces. It is one setting for the whole account and region: turn it on in the [CloudWatch console](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/CloudWatch-Transaction-Search-getting-started.html), under Application Signals. The Deploy workflow stops early if it is off

GitHub Actions does the deploying, so you don't need Terraform or Docker. To use the scripts in `scripts/` or run Terraform on your own computer, install [Terraform](https://developer.hashicorp.com/terraform/install) 1.15.x, AWS CLI v2, its [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html), `jq` and Python 3.

**Cost:** about $225 a month, even if nobody uses the agent. That is roughly $112 for network endpoints, $40 for the LiteLLM task, $35 for the NAT gateway, $20 for the load balancer and $16 for the database. Check current prices for your region. Run the Destroy workflow when you aren't using it. Models, the guardrail and live evaluations are charged by use, on top of this.

## Deployment

### 1. Set up AWS and GitHub, once

1. In [environments/test.tfbackend](../environments/test.tfbackend), set `bucket` to a new name of your choice. Commit and push it.
2. As an AWS administrator, run the setup script. [AWS CloudShell](https://console.aws.amazon.com/cloudshell/home?region=eu-west-1) is the easiest place, because it is already signed in:

   ```bash
   git clone https://github.com/ShakirK18/agentic-ai-sf.git
   agentic-ai-sf/scripts/setup_github.sh test
   ```

   It creates the state bucket, and a role that only this repo's `test` environment can use. No AWS key is stored in GitHub.
3. In GitHub, go to **Settings > Environments** and create an environment called `test`. Under **Deployment branches and tags**, allow only `main`. Then add these environment secrets:

   | Secret                | Value                                                          |
   | --------------------- | -------------------------------------------------------------- |
   | `AWS_DEPLOY_ROLE_ARN` | The last line that the script printed                          |
   | `ALARM_EMAIL`         | Optional. Who gets alarms. AWS emails a link to confirm first  |

They are secrets, not variables, because this repo's workflow logs are public.

### 2. Deploy

In GitHub, go to **Actions > Deploy > Run workflow**. The first run can take 40 minutes or so, mostly for the database. It does everything:

```
check the code ─► build the agent's image ─► apply Terraform ─► set up the agent's key
                                                                          │
                      users get the new version ◄── passes ── release test ┘
```

- **The image** is rebuilt only when something in `agents/cost-agent` has changed.
- **The agent's key** gets the limits in `scripts/litellm_agent_key.sh`: Claude Sonnet only, 30 requests and 100,000 tokens a minute, and $5 a day. Change them there, not in the LiteLLM UI, because each deployment sets them again.
- **If the release test fails,** users stay on the version they had. Changes to the infrastructure have been applied by then.

**Destroy infrastructure** is the other workflow that uses AWS. Both start only by hand, so nothing is deployed until you press the button.

Every pull request runs **Validate Terraform**, **Python CI** and **Lint workflows and scripts**. They have no access to AWS or to secrets. To stop a pull request from being merged when one fails, go to **Settings > Rules > Rulesets** in GitHub and add a rule for `main` that requires these checks: `Validate Terraform`, `Lint and test`, `Build the agent's image` and `Lint workflows and scripts`.

### 3. Create users

Users are created by hand, so that passwords never enter the Terraform state. A password needs 14 characters with upper case, lower case, a number and a symbol. From this folder:

```bash
terraform init -backend-config=../environments/test.tfbackend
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

### 4. Talk to the agent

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

### 5. Open the LiteLLM UI

LiteLLM has no public address, so this opens a private tunnel to it. Keep it running while you use the UI:

```bash
../scripts/litellm_ui.sh
```

It prints the address, the username and the command that shows the password. The agent's key is called `cost-agent`.

## Observability

Open the dashboard with the address from `terraform output -raw dashboard_url`. It shows response times, failed requests, LiteLLM's answers, tool errors, Cedar decisions, model tokens, guardrail blocks and the latest requests.

| To find out                               | Look at                                                                                  |
| ----------------------------------------- | ---------------------------------------------------------------------------------------- |
| Is it working?                            | The dashboard, and the [alarms](modules/observability)                                   |
| Why did one request fail or take so long? | CloudWatch > GenAI Observability > Bedrock AgentCore. A trace shows each step's time     |
| What was the error?                       | The agent's log group, which the `failed-requests` alarm names                           |
| Who spent what on models?                 | The [LiteLLM UI](#5-open-the-litellm-ui), under Usage and Logs |

Logs and traces hold a user ID, times and tool names, but not questions or answers. Error messages in the agent's log can still contain some details.

## Evaluations

There are two kinds, for different jobs:

|                      | Release test                         | Live evaluations                         |
| -------------------- | ------------------------------------ | ---------------------------------------- |
| Question it answers  | Is this new version safe to release? | How good are the answers real users get? |
| How it scores        | Exact figures and tool names         | A model that AWS runs gives an opinion   |
| When it runs         | In every deployment, before release  | After each real conversation             |
| Text kept in traces  | No                                   | **Yes, in CloudWatch**                   |
| On by default        | Yes                                  | No                                       |

### Release test

It asks the newest version the questions in [evals/questions.json](../evals/questions.json). They cover right figures, using the right tool, not inventing data, blocking a prompt attack, and refusing to delete for someone who isn't an admin.

The Deploy workflow runs it as a temporary normal user and a temporary admin, and deletes both afterwards. To run it yourself with AWS credentials:

```bash
python3 ../evals/run.py --temporary-users
```

It takes about four minutes, and exits with an error if any question fails.

When a real user gets a bad answer, add their question to the file in your own words. That stops the same mistake coming back.

### Live evaluations

These are off, because AWS needs the text of conversations to score them. To turn them on:

1. Tell users that their conversations are stored and scored.
2. Set `live_evaluations = true` in `test.tfvars`, and run the Deploy workflow.

Scores appear in CloudWatch, under GenAI Observability, about 15 minutes after a conversation goes quiet. The reasons are in the log group from `terraform output evaluation_results_log_group`. Turning it off again doesn't delete what was already stored.

It scores every conversation, at about 5 cents each by our estimate. Lower `sampling_percentage` in `observability.tf` when there is real traffic. See the [module's README](modules/evaluations/README.md).

## Common Tasks

### Release a new version

1. Merge your change into `main`.
2. Run the **Deploy** workflow. It tests the new version, and releases it if it passes.

To roll back, revert the change and run **Deploy** again. The old image is still there, so it doesn't need building.

### Try a change before merging it

Open a pull request, and the checks run by themselves. To see what Terraform would change, run this here:

```bash
terraform plan -var-file=../environments/common.tfvars -var-file=../environments/test.tfvars \
  -var "image_tag=$(terraform output -raw image_tag)" \
  -var "prod_version=$(terraform output -raw prod_version)"
```

### Add or change a model

1. Add an entry to `model_list` in `system_files/llm_gateway/litellm_config.yaml`. Use the model's EU profile ID, which starts with `eu.`
2. To make the agent use it, set `LLM_MODEL_ID` in `runtime.tf` to its `model_name`, and add that name to `models` in `scripts/litellm_agent_key.sh`.
3. Run the Deploy workflow. LiteLLM restarts with the new list, and gets permission to call the new model.

### Update LiteLLM

1. Get the new version's digest: `docker buildx imagetools inspect ghcr.io/berriai/litellm:<version>`.
2. Set `image` in `llm_gateway.tf` and deploy. LiteLLM updates its own database tables when it starts, so in production take a database snapshot first.

### Change LiteLLM's keys

- **The agent's key:** raise `agent_key_version` in `llm_gateway.tf` and deploy. The agent can't answer for a few minutes, until the workflow registers the new key.
- **The master key:** raise `master_key_version` and deploy. The step that sets up the agent's key fails, because LiteLLM still has the old master key. Restart LiteLLM, then deploy again. Restart it with `aws ecs update-service --cluster <cluster> --service litellm --force-new-deployment`.

### Add a tool

1. Write a `handler.py` in a new folder under `tools/`.
2. In `tool_gateway.tf`, add a `lambda_tool` module call and an entry in `targets`.
3. Allow it with a `.cedar` file in `system_files/guardrail_policies/`, and list the file in `policy_files`.

### Add an environment

1. Copy `test.tfvars` and `test.tfbackend` to `prod.tfvars` and `prod.tfbackend`.
2. In `prod.tfvars`, change `environment`. In `prod.tfbackend`, change `key` to `agentcore/prod/terraform.tfstate`.
3. Add `prod` to the `options` list in `deploy.yaml`.
4. Repeat step 1 of the deployment for `prod`. In its GitHub environment, add yourself or a colleague as a required reviewer, so that nobody releases to it by accident.

### Destroy

This deletes all users, conversations, logs and images, and the LiteLLM database.

In GitHub, go to **Actions > Destroy infrastructure > Run workflow**, and type the environment's name to confirm. The state bucket and the deploy role stay.

If it fails with `DependencyViolation`, AgentCore is still holding network interfaces. It can take some hours to release them. Wait, then run it again.

## Outputs

| Output                         | Description                                             |
| ------------------------------ | ------------------------------------------------------- |
| `ecr_repository_url`           | Repository to push the agent's image to                 |
| `runtime_arn`                  | ARN of the agent runtime                                |
| `runtime_latest_version`       | Newest runtime version. The Deploy workflow releases it |
| `prod_version`                 | Runtime version that users get now                      |
| `image_tag`                    | Tag of the agent's image in the newest version          |
| `user_pool_id`                 | ID of the Cognito user pool, needed to create users     |
| `tool_gateway_arn`             | ARN of the tool gateway                                 |
| `litellm`                      | Settings for the scripts in `scripts/`                  |
| `llm_gateway_log_group`        | Log group of LiteLLM                                    |
| `memory_id`                    | ID of the memory                                        |
| `dashboard_url`                | Address of the CloudWatch dashboard                     |
| `evaluation_results_log_group` | Log group with the scores, when live evaluations are on |
| `client_config`                | Settings for `client/chat.py`                           |

## Known Limitations

- **Not yet deployed:** this configuration and its workflows have been checked, but not run against a real AWS account. After the first deployment, check that each chart fills in and that a test failure sets off an alarm.
- **Memory separation:** the agent's code keeps users' memories apart, not IAM. Take care when changing `agents/cost-agent/app/identity.py`.
- **Encryption:** everything uses AWS-managed encryption, not your own KMS keys.
- **The deploy role is powerful:** it can manage almost everything in the account, and create roles for this project. Anyone who can push to `main` and run the workflow can use it, so protect `main`.
- **First deployment:** there is no earlier version to stay on, so version 1 is available even if its release test fails.
- **No AWS budget:** LiteLLM limits spending on models, but nothing limits or warns about the rest of AWS.
- **LiteLLM:** one task, one small database and one NAT gateway, so a failure of any of them stops the agent. Agents reach it over HTTP inside the VPC. See [its README](modules/llm_gateway/README.md).
- **Limits reached:** when the agent runs out of requests or budget, users see a slow or general error, not a clear message.
- **Region:** everything is deployed in Ireland (`eu-west-1`). Claude Sonnet 5.5 and Haiku 5.5 can't be pinned to Ireland, so AWS may process a request in another EU region: Frankfurt, Stockholm, Milan, Spain or Paris.

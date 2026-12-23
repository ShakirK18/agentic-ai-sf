# agentic-ai-sf

An agent on **Amazon Bedrock AgentCore** that answers questions about AWS costs, deployed with Terraform to Ireland (`eu-west-1`). The cost data is made up.

**Start here:** [terraform/README.md](terraform/README.md) has the [architecture diagram](terraform/README.md#architecture) and the [deployment steps](terraform/README.md#deployment).

| Folder                                 | What it holds                                                     |
| -------------------------------------- | ----------------------------------------------------------------- |
| [agents/cost-agent](agents/cost-agent) | The agent: Python code (Strands) and Dockerfile                   |
| [tools](tools)                         | The Lambda functions that the agent can use                       |
| [client](client)                       | `chat.py`: sign in and chat from a terminal                       |
| [terraform](terraform)                 | All infrastructure, as small modules                              |
| [environments](environments)           | Settings for each environment                                     |
| [agent.py](agent.py)                   | A separate, minimal Strands example. It is not part of the deployment |

## Run the tests

They need [uv](https://docs.astral.sh/uv/), but no AWS account.

```bash
cd agents/cost-agent
uv run pytest                          # the agent
uv run pytest ../../client ../../tools # the chat client and the tools
```

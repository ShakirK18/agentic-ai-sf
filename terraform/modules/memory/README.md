# memory

Creates an AgentCore **memory** that stores conversations, and a strategy that picks out lasting facts for later ones.

## Usage

```hcl
module "memory" {
  source = "./modules/memory"

  memory_name       = "my_agent"
  event_expiry_days = 30
}
```

## Notes

- **Users are kept apart by the agent's code.** Facts are filed under `/users/{actorId}/facts/`, and `agents/cost-agent/app/identity.py` takes the user ID from the verified token. IAM doesn't separate users, because one role serves them all.
- **Facts take a minute or more to appear.** Messages in the same conversation are available at once.
- **Destroying** the memory deletes every conversation and fact.

## Requirements

| Name | Version   |
| ---- | --------- |
| aws  | >= 6.75.0 |

## Resources

| Name                                         |
| -------------------------------------------- |
| `aws_bedrockagentcore_memory.this`           |
| `aws_bedrockagentcore_memory_strategy.facts` |

## Inputs

| Name                | Description                                                | Type     | Default  |
| ------------------- | ---------------------------------------------------------- | -------- | -------- |
| `event_expiry_days` | Days to keep conversation messages (7 to 365).             | `number` | `30`     |
| `memory_name`       | Name of the memory. Letters, numbers and underscores only. | `string` | required |

## Outputs

| Name              | Description                     |
| ----------------- | ------------------------------- |
| `facts_namespace` | Where a user's facts are filed. |
| `memory_arn`      | ARN of the memory.              |
| `memory_id`       | ID of the memory.               |

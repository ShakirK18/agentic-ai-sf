# evaluations

Lets **AgentCore Evaluations** score real conversations. After a conversation ends, a model that AWS runs reads its trace and gives three scores:

| Evaluator | Question it answers |
| --- | --- |
| `GoalSuccessRate` | Did the user get what they came for? |
| `Faithfulness` | Does the answer match what the tools returned? |
| `ToolSelectionAccuracy` | Did the agent pick the right tool? |

## Usage

```hcl
module "evaluations" {
  source = "./modules/evaluations"

  name                = "my_agent"
  log_group_name      = module.runtime.log_group_name
  service_name        = module.runtime.service_name
  sampling_percentage = 10
}
```

## Notes

- **Privacy:** the evaluators need the conversation's text, so the runtime must have `trace_content = true`. Questions, answers and tool data are then stored in the agent's log group, for as long as it keeps logs.
- **Where the text goes:** AWS may run the scoring model in another region in the same geography.
- **Results** go to the log group in the `results_log_group` output, and to CloudWatch metrics under `Bedrock-AgentCore/Evaluations`. AWS creates that log group, and it keeps results for ever. Each one explains its score, so it may quote the conversation.
- **Cost:** AWS charges for the text that its model reads and writes. Lower `sampling_percentage` when there is real traffic.
- **Scores are opinions.** A model gives them, so watch the trend and read the reasons. For known right answers, use `evals/run.py`.

## IAM

The evaluation role can be assumed only by AgentCore Evaluations in this account and region. It can read the agent's log group and the account's shared `aws/spans` group, and write scores. It has no Bedrock permission, because AWS runs the model for its built-in evaluators.

## Requirements

| Name | Version   |
| ---- | --------- |
| aws  | >= 6.75.0 |
| time | >= 0.9.0  |

## Resources

| Name                                                 |
| ---------------------------------------------------- |
| `aws_bedrockagentcore_online_evaluation_config.this` |
| `aws_iam_role.evaluations`                           |
| `aws_iam_role_policy.evaluations`                    |
| `time_sleep.iam_propagation`                         |

## Inputs

| Name                      | Description                                                                            | Type           | Default                                                                                |
| ------------------------- | -------------------------------------------------------------------------------------- | -------------- | -------------------------------------------------------------------------------------- |
| `evaluators`              | Scores to give.                                                                        | `list(string)` | `["Builtin.GoalSuccessRate", "Builtin.Faithfulness", "Builtin.ToolSelectionAccuracy"]` |
| `log_group_name`          | Log group that holds the agent's traces.                                               | `string`       | required                                                                               |
| `name`                    | Name of the evaluation. Letters, numbers and underscores only, starting with a letter. | `string`       | required                                                                               |
| `sampling_percentage`     | Share of conversations to score, from 0.01 to 100.                                     | `number`       | `10`                                                                                   |
| `service_name`            | Name of the agent in its traces, as <runtime name>.<endpoint name>.                    | `string`       | required                                                                               |
| `session_timeout_minutes` | Minutes without a message before a conversation counts as finished and is scored.      | `number`       | `15`                                                                                   |

## Outputs

| Name                | Description                                          |
| ------------------- | ---------------------------------------------------- |
| `results_log_group` | Log group that AWS writes the scores and reasons to. |

# lambda_tool

Creates one **Lambda function** that acts as a tool, with its own role and log group. Terraform zips the source folder, and redeploys when the code changes.

## Usage

```hcl
module "cost_reader" {
  source = "./modules/lambda_tool"

  function_name = "my-agent-cost-reader"
  description   = "Reads AWS cost data"
  source_dir    = "${path.root}/../tools/cost_reader"
}
```

## Notes

- The source folder must contain `handler.py` with a function called `lambda_handler`. It runs on Python 3.13.
- Dependencies are not installed. The tools here use only the standard library.
- The function does nothing for agents until it is a target in the [tool_gateway](../tool_gateway) and a Cedar policy allows it.

## IAM

The role can write to its own log group and nothing else. Use the `role_name` output to attach what a real tool needs, such as `ce:GetCostAndUsage`.

## Requirements

| Name    | Version   |
| ------- | --------- |
| archive | >= 2.4.0  |
| aws     | >= 6.75.0 |

## Resources

| Name                              |
| --------------------------------- |
| `aws_cloudwatch_log_group.lambda` |
| `aws_iam_role.lambda`             |
| `aws_iam_role_policy.lambda`      |
| `aws_lambda_function.this`        |

## Inputs

| Name                 | Description                        | Type     | Default  |
| -------------------- | ---------------------------------- | -------- | -------- |
| `description`        | What the tool does.                | `string` | required |
| `function_name`      | Name of the function and its role. | `string` | required |
| `log_retention_days` | Days to keep logs.                 | `number` | `30`     |
| `source_dir`         | Folder that holds handler.py.      | `string` | required |

## Outputs

| Name            | Description                                                |
| --------------- | ---------------------------------------------------------- |
| `function_arn`  | ARN of the function.                                       |
| `function_name` | Name of the function.                                      |
| `role_name`     | Name of the function's role, for attaching extra policies. |

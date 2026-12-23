# network

Creates a private **VPC** for agents, with no internet gateway and no NAT gateway. Agents reach AWS services through VPC endpoints. If an agent is tricked into sending data somewhere, there is no route for it to leave by.

## Usage

```hcl
module "network" {
  source = "./modules/network"

  name                  = "my-agent"
  cidr                  = "10.20.0.0/20"
  availability_zone_ids = ["euw1-az1", "euw1-az2"]
}
```

## Notes

- **Cost:** the eight interface endpoints are billed per zone, even when nobody uses the agent. Two zones cost about $130 a month.
- **Bedrock:** the `bedrock-runtime` endpoint is for LiteLLM. Agents have no permission to call models, and their role explicitly denies it.
- **Endpoint policies:** the memory and gateway endpoints only reach resources in this account. The S3 endpoint only reads the AWS bucket that holds ECR image layers.
- **Zone IDs:** use IDs such as `euw1-az1`, not names such as `eu-west-1a`. Names point to different zones in different accounts.
- **Destroying:** AgentCore can hold its network interfaces for some hours after an agent is deleted. Until then, deleting the subnets fails with `DependencyViolation`. Wait, then run destroy again.

## Requirements

| Name | Version   |
| ---- | --------- |
| aws  | >= 6.75.0 |

## Resources

| Name                                                     |
| -------------------------------------------------------- |
| `aws_route_table.private`                                |
| `aws_route_table_association.private`                    |
| `aws_security_group.agent`                               |
| `aws_security_group.endpoints`                           |
| `aws_subnet.private`                                     |
| `aws_vpc.this`                                           |
| `aws_vpc_endpoint.interface`                             |
| `aws_vpc_endpoint.s3`                                    |
| `aws_vpc_security_group_egress_rule.agent_to_endpoints`  |
| `aws_vpc_security_group_egress_rule.agent_to_s3`         |
| `aws_vpc_security_group_ingress_rule.endpoints_from_vpc` |

## Inputs

| Name                    | Description                                                                                                          | Type           | Default  |
| ----------------------- | -------------------------------------------------------------------------------------------------------------------- | -------------- | -------- |
| `availability_zone_ids` | Availability Zone IDs (not names) that AgentCore supports. Each one adds the cost of every interface endpoint again. | `list(string)` | required |
| `cidr`                  | Address range of the VPC.                                                                                            | `string`       | required |
| `name`                  | Prefix for resource names.                                                                                           | `string`       | required |

## Outputs

| Name                      | Description                         |
| ------------------------- | ----------------------------------- |
| `agent_security_group_id` | Security group to attach to agents. |
| `private_subnet_ids`      | Subnets that agents run in.         |
| `vpc_id`                  | ID of the VPC.                      |

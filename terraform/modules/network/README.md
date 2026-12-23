# network

Creates a **VPC** with three kinds of subnet:

| Subnets | Used by | Internet |
| --- | --- | --- |
| Private | Agents and the LiteLLM database | No route. Agents use VPC endpoints to reach AWS services |
| Outbound | LiteLLM and its load balancer | Out only, through the NAT gateway |
| Public | The NAT gateway, and nothing else | Yes |

If an agent is tricked into sending data somewhere, there is no route for it to leave by.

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

- **Cost:** the seven interface endpoints are billed per zone, even when nobody uses the agent. Two zones cost about $112 a month. The NAT gateway adds about $35.
- **Bedrock:** there is no `bedrock-runtime` endpoint, so agents have no network path to the models. LiteLLM reaches Bedrock through the NAT gateway.
- **One NAT gateway:** it is in the first zone. If that zone fails, LiteLLM can't reach Bedrock until it is back.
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
| `aws_eip.nat`                                            |
| `aws_internet_gateway.this`                              |
| `aws_nat_gateway.this`                                   |
| `aws_route.outbound_to_nat`                              |
| `aws_route.public_to_internet`                           |
| `aws_route_table.outbound`                               |
| `aws_route_table.private`                                |
| `aws_route_table.public`                                 |
| `aws_route_table_association.outbound`                   |
| `aws_route_table_association.private`                    |
| `aws_route_table_association.public`                     |
| `aws_security_group.agent`                               |
| `aws_security_group.endpoints`                           |
| `aws_subnet.outbound`                                    |
| `aws_subnet.private`                                     |
| `aws_subnet.public`                                      |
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

| Name                      | Description                                                               |
| ------------------------- | ------------------------------------------------------------------------- |
| `agent_security_group_id` | Security group to attach to agents.                                       |
| `outbound_subnet_ids`     | Subnets that can reach the internet through the NAT gateway, for LiteLLM. |
| `private_subnet_ids`      | Subnets with no route to the internet, for agents and databases.          |
| `vpc_id`                  | ID of the VPC.                                                            |

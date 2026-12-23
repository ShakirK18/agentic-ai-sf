output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "Subnets with no route to the internet, for agents and databases."
  value       = [for subnet in aws_subnet.private : subnet.id]

  # An agent can't start until it can reach these, so nothing gets the subnets before they are ready
  depends_on = [
    aws_route_table_association.private,
    aws_vpc_endpoint.interface,
    aws_vpc_endpoint.s3,
    aws_vpc_security_group_egress_rule.agent_to_endpoints,
    aws_vpc_security_group_egress_rule.agent_to_s3,
    aws_vpc_security_group_ingress_rule.endpoints_from_vpc,
  ]
}

output "outbound_subnet_ids" {
  description = "Subnets that can reach the internet through the NAT gateway, for LiteLLM."
  value       = [for subnet in aws_subnet.outbound : subnet.id]

  # LiteLLM can't start until it can pull its image and read its secrets
  depends_on = [
    aws_route.outbound_to_nat,
    aws_route_table_association.outbound,
    aws_vpc_endpoint.interface,
    aws_vpc_security_group_ingress_rule.endpoints_from_vpc,
  ]
}

output "agent_security_group_id" {
  description = "Security group to attach to agents."
  value       = aws_security_group.agent.id
}

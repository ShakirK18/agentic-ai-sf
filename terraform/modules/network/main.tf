################################################################################
# VPC and private subnets
# Agents and the database run here. These subnets have no route to the internet.
################################################################################
resource "aws_vpc" "this" {
  cidr_block           = var.cidr
  enable_dns_support   = true # both are needed for private DNS on the endpoints
  enable_dns_hostnames = true
  tags                 = { Name = var.name }
}

resource "aws_subnet" "private" {
  for_each = { for index, az in var.availability_zone_ids : az => index }

  vpc_id               = aws_vpc.this.id
  availability_zone_id = each.key
  cidr_block           = cidrsubnet(var.cidr, 4, each.value)
  tags                 = { Name = "${var.name}-private-${each.key}" }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-private" }
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

################################################################################
# Subnets that can reach the internet, for LiteLLM only
# Traffic can go out through the NAT gateway. Nothing can come in.
################################################################################
resource "aws_subnet" "outbound" {
  for_each = { for index, az in var.availability_zone_ids : az => index }

  vpc_id               = aws_vpc.this.id
  availability_zone_id = each.key
  cidr_block           = cidrsubnet(var.cidr, 4, each.value + 4)
  tags                 = { Name = "${var.name}-outbound-${each.key}" }
}

resource "aws_route_table" "outbound" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-outbound" }
}

resource "aws_route" "outbound_to_nat" {
  route_table_id         = aws_route_table.outbound.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this.id
}

resource "aws_route_table_association" "outbound" {
  for_each = aws_subnet.outbound

  subnet_id      = each.value.id
  route_table_id = aws_route_table.outbound.id
}

################################################################################
# NAT gateway, in a public subnet that holds nothing else
################################################################################
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = var.name }
}

resource "aws_subnet" "public" {
  vpc_id               = aws_vpc.this.id
  availability_zone_id = var.availability_zone_ids[0]
  cidr_block           = cidrsubnet(var.cidr, 4, 8)
  tags                 = { Name = "${var.name}-public" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-public" }
}

resource "aws_route" "public_to_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  domain     = "vpc"
  tags       = { Name = "${var.name}-nat" }
  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id
  tags          = { Name = var.name }
  depends_on    = [aws_route.public_to_internet, aws_route_table_association.public]
}

################################################################################
# Security groups
# The agent may open HTTPS to the endpoints and S3, and nothing else
################################################################################
resource "aws_security_group" "agent" {
  name        = "${var.name}-agent"
  description = "Agents on AgentCore Runtime"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group" "endpoints" {
  name        = "${var.name}-endpoints"
  description = "VPC endpoints for AWS services"
  vpc_id      = aws_vpc.this.id
}

resource "aws_vpc_security_group_egress_rule" "agent_to_endpoints" {
  security_group_id            = aws_security_group.agent.id
  description                  = "HTTPS to AWS services through the endpoints"
  referenced_security_group_id = aws_security_group.endpoints.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_vpc_security_group_egress_rule" "agent_to_s3" {
  security_group_id = aws_security_group.agent.id
  description       = "HTTPS to S3, where ECR keeps image layers"
  prefix_list_id    = aws_vpc_endpoint.s3.prefix_list_id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_ingress_rule" "endpoints_from_vpc" {
  security_group_id = aws_security_group.endpoints.id
  description       = "HTTPS from inside the VPC"
  cidr_ipv4         = var.cidr
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

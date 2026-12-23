################################################################################
# Security groups
# agent -> load balancer -> LiteLLM -> database, Bedrock
################################################################################
resource "aws_security_group" "load_balancer" {
  name        = "${var.name}-load-balancer"
  description = "Load balancer in front of LiteLLM"
  vpc_id      = var.vpc_id
}

resource "aws_security_group" "litellm" {
  name        = "${var.name}-litellm"
  description = "LiteLLM tasks"
  vpc_id      = var.vpc_id
}

resource "aws_security_group" "database" {
  name        = "${var.name}-database"
  description = "LiteLLM database"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "client_to_load_balancer" {
  security_group_id            = var.client_security_group_id
  description                  = "Model requests to LiteLLM"
  referenced_security_group_id = aws_security_group.load_balancer.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

resource "aws_vpc_security_group_ingress_rule" "load_balancer_from_client" {
  security_group_id            = aws_security_group.load_balancer.id
  description                  = "Model requests from agents"
  referenced_security_group_id = var.client_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

resource "aws_vpc_security_group_egress_rule" "load_balancer_to_litellm" {
  security_group_id            = aws_security_group.load_balancer.id
  description                  = "Requests and health checks to LiteLLM"
  referenced_security_group_id = aws_security_group.litellm.id
  ip_protocol                  = "tcp"
  from_port                    = local.port
  to_port                      = local.port
}

resource "aws_vpc_security_group_ingress_rule" "litellm_from_load_balancer" {
  security_group_id            = aws_security_group.litellm.id
  description                  = "Requests and health checks from the load balancer"
  referenced_security_group_id = aws_security_group.load_balancer.id
  ip_protocol                  = "tcp"
  from_port                    = local.port
  to_port                      = local.port
}

# Bedrock and other AWS services, and ghcr.io for the image
resource "aws_vpc_security_group_egress_rule" "litellm" {
  security_group_id = aws_security_group.litellm.id
  description       = "HTTPS to Bedrock, AWS services and the image registry"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "litellm_to_database" {
  security_group_id            = aws_security_group.litellm.id
  description                  = "Postgres"
  referenced_security_group_id = aws_security_group.database.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_ingress_rule" "database_from_litellm" {
  security_group_id            = aws_security_group.database.id
  description                  = "Postgres from LiteLLM"
  referenced_security_group_id = aws_security_group.litellm.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

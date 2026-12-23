################################################################################
# VPC endpoints: private connections to single AWS services
################################################################################
locals {
  interface_endpoints = {
    "ecr.api"                   = null                                               # find the image
    "ecr.dkr"                   = null                                               # pull the image
    "logs"                      = null                                               # write logs
    "xray"                      = null                                               # send traces
    "secretsmanager"            = null                                               # read the LiteLLM API key
    "bedrock-runtime"           = data.aws_iam_policy_document.bedrock_endpoint.json # for LiteLLM; agents have no permission
    "bedrock-agentcore"         = data.aws_iam_policy_document.memory_endpoint.json
    "bedrock-agentcore.gateway" = data.aws_iam_policy_document.gateway_endpoint.json
  }
}

resource "aws_vpc_endpoint" "interface" {
  for_each = local.interface_endpoints

  vpc_id              = aws_vpc.this.id
  service_name        = "com.amazonaws.${data.aws_region.current.region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [for subnet in aws_subnet.private : subnet.id]
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true
  policy              = each.value
  tags                = { Name = "${var.name}-${each.key}" }
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]
  policy            = data.aws_iam_policy_document.s3_endpoint.json
  tags              = { Name = "${var.name}-s3" }
}

################################################################################
# Endpoint policies: keep data inside this account
################################################################################
data "aws_iam_policy_document" "bedrock_endpoint" {
  statement {
    effect    = "Allow"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = ["*"]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }
}

data "aws_iam_policy_document" "memory_endpoint" {
  statement {
    effect    = "Allow"
    actions   = ["bedrock-agentcore:*"]
    resources = ["arn:aws:bedrock-agentcore:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:memory/*"]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }
}

data "aws_iam_policy_document" "gateway_endpoint" {
  statement {
    effect    = "Allow"
    actions   = ["bedrock-agentcore:InvokeGateway"]
    resources = ["arn:aws:bedrock-agentcore:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:gateway/*"]
    # The tool gateway is called with a user's token, which AWS refuses if a principal is named here
    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

data "aws_iam_policy_document" "s3_endpoint" {
  statement {
    sid       = "ReadEcrImageLayersOnly"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["arn:aws:s3:::prod-${data.aws_region.current.region}-starport-layer-bucket/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

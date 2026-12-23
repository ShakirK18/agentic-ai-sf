################################################################################
# AgentCore Gateway permissions
################################################################################
resource "aws_iam_role" "gateway" {
  name               = "${var.gateway_name}-gateway"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

data "aws_iam_policy_document" "assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["bedrock-agentcore.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:bedrock-agentcore:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:gateway/${var.gateway_name}-*"]
    }
  }
}

resource "aws_iam_role_policy" "gateway" {
  name   = "gateway"
  role   = aws_iam_role.gateway.id
  policy = data.aws_iam_policy_document.gateway.json
}

data "aws_iam_policy_document" "gateway" {
  statement {
    sid       = "InvokeTools"
    effect    = "Allow"
    actions   = ["lambda:InvokeFunction"]
    resources = [for target in var.targets : target.lambda_arn]
  }

  statement {
    sid       = "GetPolicyEngine"
    effect    = "Allow"
    actions   = ["bedrock-agentcore:GetPolicyEngine"]
    resources = [aws_bedrockagentcore_policy_engine.this.policy_engine_arn]
  }

  statement {
    sid     = "AuthorizeActions"
    effect  = "Allow"
    actions = ["bedrock-agentcore:AuthorizeAction", "bedrock-agentcore:PartiallyAuthorizeActions"]
    resources = [
      aws_bedrockagentcore_policy_engine.this.policy_engine_arn,
      "arn:aws:bedrock-agentcore:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:gateway/${var.gateway_name}-*",
    ]
  }
}

# IAM changes take a few seconds to work everywhere, and AgentCore tests the role as
# soon as the gateway is created. So the gateway waits.
resource "time_sleep" "iam_propagation" {
  create_duration = "15s"
  triggers        = { policy = data.aws_iam_policy_document.gateway.json }
  depends_on      = [aws_iam_role_policy.gateway]
}

################################################################################
# Evaluation role
# AWS runs the model for its built-in evaluators, so no Bedrock permission is needed
################################################################################
resource "aws_iam_role" "evaluations" {
  name               = "${var.name}-evaluations"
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
      test     = "StringEquals"
      variable = "aws:ResourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "${local.agentcore_arn}:evaluator/*",
        "${local.agentcore_arn}:online-evaluation-config/*",
      ]
    }
  }
}

resource "aws_iam_role_policy" "evaluations" {
  name   = "evaluations"
  role   = aws_iam_role.evaluations.id
  policy = data.aws_iam_policy_document.evaluations.json
}

locals {
  agentcore_arn = "arn:aws:bedrock-agentcore:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}"
  logs_arn      = "arn:aws:logs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:log-group"

  # aws/spans is the account's shared trace log group, which AWS's own example role includes
  trace_log_groups = flatten([
    for name in [var.log_group_name, "aws/spans"] : ["${local.logs_arn}:${name}", "${local.logs_arn}:${name}:*"]
  ])
}

data "aws_iam_policy_document" "evaluations" {
  statement {
    sid       = "ReadTraces"
    effect    = "Allow"
    actions   = ["logs:StartQuery", "logs:DescribeIndexPolicies", "logs:PutIndexPolicy"]
    resources = local.trace_log_groups
  }

  statement {
    sid       = "ReadQueryResults"
    effect    = "Allow"
    actions   = ["logs:DescribeLogGroups", "logs:GetQueryResults"]
    resources = ["*"]
  }

  statement {
    sid       = "WriteScores"
    effect    = "Allow"
    actions   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${local.logs_arn}:/aws/bedrock-agentcore/evaluations/*"]
  }
}

# IAM changes take a few seconds to work everywhere
resource "time_sleep" "iam_propagation" {
  create_duration = "15s"
  triggers        = { policy = data.aws_iam_policy_document.evaluations.json }
  depends_on      = [aws_iam_role_policy.evaluations]
}

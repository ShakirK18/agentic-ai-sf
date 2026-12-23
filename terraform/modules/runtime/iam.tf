################################################################################
# AgentCore Runtime permissions
# There is no permission for the tool gateway: the agent calls it with the user's token
################################################################################
resource "aws_iam_role" "runtime" {
  name               = "${var.runtime_name}-runtime"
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
      values   = ["${local.agentcore_arn}:*"]
    }
  }
}

resource "aws_iam_role_policy" "runtime" {
  name   = "runtime"
  role   = aws_iam_role.runtime.id
  policy = data.aws_iam_policy_document.runtime.json
}

locals {
  agentcore_arn = "arn:aws:bedrock-agentcore:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}"
  logs_arn      = "arn:aws:logs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:log-group"
  own_log_group = "${local.logs_arn}:/aws/bedrock-agentcore/runtimes/${var.runtime_name}-*" # Runtime adds a random ending
}

data "aws_iam_policy_document" "runtime" {
  statement {
    sid       = "PullImage"
    effect    = "Allow"
    actions   = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"]
    resources = [aws_ecr_repository.agent.arn]
  }

  statement {
    sid       = "EcrLogin"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # One role serves all users, so this covers every user's memory.
  # agents/cost-agent/app/identity.py is what keeps users apart.
  statement {
    sid    = "Memory"
    effect = "Allow"
    actions = [
      "bedrock-agentcore:CreateEvent",
      "bedrock-agentcore:GetEvent",
      "bedrock-agentcore:ListEvents",
      "bedrock-agentcore:DeleteEvent",
      "bedrock-agentcore:RetrieveMemoryRecords",
    ]
    resources = [var.memory_arn]
  }

  statement {
    sid       = "ReadLlmApiKey"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [var.llm_api_key_secret_arn]
  }

  statement {
    sid       = "NeverCallModelsDirectly"
    effect    = "Deny"
    actions   = ["bedrock:InvokeModel*", "bedrock-mantle:*"]
    resources = ["*"]
  }

  statement {
    sid    = "WriteOwnLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:DescribeLogStreams",
      "logs:PutLogEvents",
      "logs:PutResourcePolicy", # lets X-Ray deliver traces into the agent's log group
    ]
    resources = [local.own_log_group, "${local.own_log_group}:log-stream:*"]
  }

  statement {
    sid       = "DescribeLogGroups"
    effect    = "Allow"
    actions   = ["logs:DescribeLogGroups"]
    resources = ["${local.logs_arn}:*"]
  }

  statement {
    sid    = "SendTraces"
    effect = "Allow"
    actions = [
      "xray:PutTraceSegments",
      "xray:PutTelemetryRecords",
      "xray:GetSamplingRules",
      "xray:GetSamplingTargets",
    ]
    resources = ["*"]
  }

  statement {
    sid       = "SendMetrics"
    effect    = "Allow"
    actions   = ["cloudwatch:PutMetricData"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "cloudwatch:namespace"
      values   = ["bedrock-agentcore"]
    }
  }

  statement {
    sid     = "WorkloadIdentity"
    effect  = "Allow"
    actions = ["bedrock-agentcore:GetWorkloadAccessToken", "bedrock-agentcore:GetWorkloadAccessTokenForJWT"]
    resources = [
      "${local.agentcore_arn}:workload-identity-directory/default",
      "${local.agentcore_arn}:workload-identity-directory/default/workload-identity/${var.runtime_name}-*",
    ]
  }
}

# IAM changes take a few seconds to work everywhere, and AgentCore pulls the image with
# this role as soon as the runtime is created. So the runtime waits.
resource "time_sleep" "iam_propagation" {
  create_duration = "15s"
  triggers        = { policy = data.aws_iam_policy_document.runtime.json }
  depends_on      = [aws_iam_role_policy.runtime]
}

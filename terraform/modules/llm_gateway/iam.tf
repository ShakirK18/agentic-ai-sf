################################################################################
# Execution role: used by ECS to start the task
################################################################################
resource "aws_iam_role" "execution" {
  name               = "${var.name}-execution"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

data "aws_iam_policy_document" "assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role_policy" "execution" {
  name   = "start-task"
  role   = aws_iam_role.execution.id
  policy = data.aws_iam_policy_document.execution.json
}

data "aws_iam_policy_document" "execution" {
  statement {
    sid     = "ReadLitellmSecrets"
    effect  = "Allow"
    actions = ["secretsmanager:GetSecretValue"]
    # Not the agent's key: LiteLLM keeps its own record of that one
    resources = [for name in ["master-key", "salt-key", "database-password"] : aws_secretsmanager_secret.this[name].arn]
  }

  statement {
    sid       = "WriteLogs"
    effect    = "Allow"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.litellm.arn}:*"]
  }
}

################################################################################
# Task role: used by LiteLLM itself
# The only role on the platform that may call a model
################################################################################
resource "aws_iam_role" "task" {
  name               = "${var.name}-task"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

resource "aws_iam_role_policy" "task" {
  name   = "invoke-models"
  role   = aws_iam_role.task.id
  policy = data.aws_iam_policy_document.task.json
}

# A request to an EU inference profile needs permission for the profile, and for the model
# in every EU region the profile may use
data "aws_iam_policy_document" "task" {
  statement {
    sid       = "InvokeProfilesInConfig"
    effect    = "Allow"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = local.profile_arns
  }

  statement {
    sid       = "InvokeModelsThroughThoseProfiles"
    effect    = "Allow"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = [for id in local.profile_ids : "arn:aws:bedrock:eu-*::foundation-model/${trimprefix(id, "eu.")}"]
    condition {
      test     = "StringEquals"
      variable = "bedrock:InferenceProfileArn"
      values   = local.profile_arns
    }
  }

  # Like the models, the guardrail's profile may use any of its EU regions
  statement {
    sid     = "UseGuardrail"
    effect  = "Allow"
    actions = ["bedrock:ApplyGuardrail"]
    resources = [
      aws_bedrock_guardrail.this.guardrail_arn,
      "arn:aws:bedrock:eu-*:${data.aws_caller_identity.current.account_id}:guardrail-profile/eu.guardrail.v1:0",
    ]
  }

  statement {
    sid    = "OpenAdminTunnel"
    effect = "Allow"
    actions = [
      "ssmmessages:CreateControlChannel",
      "ssmmessages:CreateDataChannel",
      "ssmmessages:OpenControlChannel",
      "ssmmessages:OpenDataChannel",
    ]
    resources = ["*"]
  }
}

locals {
  profile_arns = [for id in local.profile_ids : "arn:aws:bedrock:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:inference-profile/${id}"]
}

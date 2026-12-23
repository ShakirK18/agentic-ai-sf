################################################################################
# AgentCore Runtime (container image from ECR)
# Every change here creates a new version. Users stay on prod_version.
################################################################################
resource "aws_bedrockagentcore_agent_runtime" "this" {
  agent_runtime_name = var.runtime_name
  description        = var.description
  role_arn           = aws_iam_role.runtime.arn

  # Anyone who can view the runtime can read these, so never put a secret here
  environment_variables = merge(
    var.environment_variables,
    {
      UNIFIED_TRACES_DESTINATION_ENABLED                 = "true" # traces go in the agent's own log group
      OTEL_INSTRUMENTATION_GENAI_CAPTURE_MESSAGE_CONTENT = "false"
    },
    # Keep questions, answers and tool data out of traces, because they may be personal.
    # The list of attributes to show is empty, so all of them are redacted.
    var.trace_content ? {} : { OTEL_SEMCONV_STABILITY_OPT_IN = "gen_ai_unredacted_attributes=" },
  )

  agent_runtime_artifact {
    container_configuration {
      container_uri = "${aws_ecr_repository.agent.repository_url}:${var.image_tag}"
    }
  }

  network_configuration {
    network_mode = "VPC"
    network_mode_config {
      subnets         = var.subnet_ids
      security_groups = var.security_group_ids
    }
  }

  # Checks the user's token before the agent runs
  authorizer_configuration {
    custom_jwt_authorizer {
      discovery_url   = var.discovery_url
      allowed_clients = var.allowed_clients
    }
  }

  # Hands the token to the agent, which needs it to identify the user and to call the tool gateway
  request_header_configuration {
    request_header_allowlist = ["Authorization"]
  }

  protocol_configuration {
    server_protocol = "HTTP"
  }

  lifecycle_configuration {
    idle_runtime_session_timeout = var.idle_runtime_session_timeout
    max_lifetime                 = var.max_lifetime
  }

  depends_on = [time_sleep.iam_propagation]
}

################################################################################
# Endpoint that users call
# It stays on one version until prod_version changes
################################################################################
resource "aws_bedrockagentcore_agent_runtime_endpoint" "prod" {
  name                  = "prod"
  agent_runtime_id      = aws_bedrockagentcore_agent_runtime.this.agent_runtime_id
  agent_runtime_version = var.prod_version

  depends_on = [aws_cloudwatch_log_group.prod]
}

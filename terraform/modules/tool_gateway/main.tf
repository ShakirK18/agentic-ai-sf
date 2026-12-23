################################################################################
# AgentCore Gateway (MCP)
# Callers sign in with a user's token, so the gateway knows which person is asking
################################################################################
resource "aws_bedrockagentcore_gateway" "this" {
  name            = var.gateway_name
  description     = "Tools for agents, called with the user's token"
  role_arn        = aws_iam_role.gateway.arn
  protocol_type   = "MCP"
  authorizer_type = "CUSTOM_JWT"

  authorizer_configuration {
    custom_jwt_authorizer {
      discovery_url   = var.discovery_url
      allowed_clients = var.allowed_clients
    }
  }

  # ENFORCE refuses every tool call that no policy permits
  policy_engine_configuration {
    arn  = aws_bedrockagentcore_policy_engine.this.policy_engine_arn
    mode = "ENFORCE"
  }

  depends_on = [time_sleep.iam_propagation]
}

################################################################################
# Targets: one per Lambda function
################################################################################
resource "aws_bedrockagentcore_gateway_target" "lambda" {
  for_each = var.targets

  gateway_identifier = aws_bedrockagentcore_gateway.this.gateway_id
  name               = each.key
  description        = each.value.description

  credential_provider_configuration {
    gateway_iam_role {}
  }

  target_configuration {
    mcp {
      lambda {
        lambda_arn = each.value.lambda_arn

        tool_schema {
          dynamic "inline_payload" {
            for_each = each.value.tools
            content {
              name        = inline_payload.key
              description = inline_payload.value.description

              input_schema {
                type = "object"

                dynamic "property" {
                  for_each = inline_payload.value.inputs
                  content {
                    name        = property.key
                    type        = property.value.type
                    description = property.value.description
                    required    = property.value.required
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

################################################################################
# Policy engine and Cedar policies
################################################################################
resource "aws_bedrockagentcore_policy_engine" "this" {
  name        = replace("${var.gateway_name}_policies", "-", "_") # no hyphens allowed
  description = "Decides who may use which tool"
}

resource "aws_bedrockagentcore_policy" "this" {
  for_each = var.policy_files

  name             = each.key
  policy_engine_id = aws_bedrockagentcore_policy_engine.this.policy_engine_id

  definition {
    cedar {
      statement = templatefile(each.value, { gateway_arn = aws_bedrockagentcore_gateway.this.gateway_arn })
    }
  }

  # A policy is rejected if it names a tool that doesn't exist yet
  depends_on = [aws_bedrockagentcore_gateway_target.lambda]
}

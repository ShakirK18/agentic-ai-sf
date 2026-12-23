################################################################################
# Guardrail
# AWS checks what users send and what the model answers. LiteLLM asks it on every
# call: see "guardrails" in the LiteLLM config.
################################################################################
resource "aws_bedrock_guardrail" "this" {
  name        = var.name
  description = "Checks questions and answers that go through LiteLLM"

  # People see these instead of an answer. evals/questions.json looks for "blocked by a safety check".
  blocked_input_messaging   = "Your message was blocked by a safety check. Please rephrase it."
  blocked_outputs_messaging = "The answer was blocked by a safety check. Please ask in a different way."

  # The better set of filters, which can also spot attempts to get at the agent's instructions.
  # It needs this profile, so AWS may run the check in another EU region.
  cross_region_config {
    guardrail_profile_identifier = local.guardrail_profile_arn
  }

  content_policy_config {
    tier_config {
      tier_name = "STANDARD"
    }

    # Attempts to talk the agent out of its rules. AWS only checks for these in questions.
    filters_config {
      type            = "PROMPT_ATTACK"
      input_strength  = "HIGH"
      output_strength = "NONE"
    }

    dynamic "filters_config" {
      for_each = ["HATE", "INSULTS", "MISCONDUCT", "SEXUAL", "VIOLENCE"]
      content {
        type            = filters_config.value
        input_strength  = "MEDIUM"
        output_strength = "MEDIUM"
      }
    }
  }

  # AWS keys should never be in a chat, in either direction
  sensitive_information_policy_config {
    dynamic "pii_entities_config" {
      for_each = ["AWS_ACCESS_KEY", "AWS_SECRET_KEY"]
      content {
        type   = pii_entities_config.value
        action = "BLOCK"
      }
    }
  }
}

# LiteLLM uses a fixed version, so an edit takes effect only when LiteLLM restarts with the new one.
# The old version is deleted after that, because running tasks still need it.
resource "aws_bedrock_guardrail_version" "this" {
  guardrail_arn = aws_bedrock_guardrail.this.guardrail_arn

  lifecycle {
    create_before_destroy = true
    replace_triggered_by  = [aws_bedrock_guardrail.this]
  }
}

locals {
  guardrail_profile_arn = "arn:aws:bedrock:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:guardrail-profile/eu.guardrail.v1:0"
}

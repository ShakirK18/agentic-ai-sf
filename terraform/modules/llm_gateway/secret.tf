################################################################################
# API key that agents send to LiteLLM
# Terraform makes the key and passes it on without saving it in the state
################################################################################
ephemeral "random_password" "api_key" {
  length  = 48
  special = false
}

resource "aws_secretsmanager_secret" "api_key" {
  name                    = "${var.name}-api-key"
  description             = "Key that agents use to call LiteLLM"
  recovery_window_in_days = 0 # the key can be made again, so destroy may delete it at once
}

resource "aws_secretsmanager_secret_version" "api_key" {
  secret_id                = aws_secretsmanager_secret.api_key.id
  secret_string_wo         = "sk-${ephemeral.random_password.api_key.result}" # LiteLLM keys must start with sk-
  secret_string_wo_version = var.api_key_version
}

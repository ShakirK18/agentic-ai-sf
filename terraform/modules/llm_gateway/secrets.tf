################################################################################
# Secrets
# Terraform makes each value and stores it without saving it in the state
################################################################################
locals {
  secrets = {
    agent-key         = { prefix = "sk-", version = var.agent_key_version, description = "Key the agent sends to LiteLLM" }
    master-key        = { prefix = "sk-", version = var.master_key_version, description = "LiteLLM admin key, also the admin UI password" }
    salt-key          = { prefix = "sk-", version = 1, description = "Encrypts secrets in the LiteLLM database. Never change it" }
    database-password = { prefix = "", version = 1, description = "Password of the LiteLLM database" }
  }
}

ephemeral "random_password" "this" {
  for_each = local.secrets

  length  = 48
  special = false
}

resource "aws_secretsmanager_secret" "this" {
  for_each = local.secrets

  name                    = "${var.name}-${each.key}"
  description             = each.value.description
  recovery_window_in_days = 0 # destroy deletes the database too, so there is nothing left to recover
}

resource "aws_secretsmanager_secret_version" "this" {
  for_each = local.secrets

  secret_id                = aws_secretsmanager_secret.this[each.key].id
  secret_string_wo         = "${each.value.prefix}${ephemeral.random_password.this[each.key].result}"
  secret_string_wo_version = each.value.version
}

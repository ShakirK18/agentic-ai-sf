################################################################################
# Cognito user pool
################################################################################
resource "aws_cognito_user_pool" "this" {
  name = var.name

  # Only an administrator can add users. Otherwise anyone who finds the sign-in page could register.
  admin_create_user_config {
    allow_admin_create_user_only = true
  }

  password_policy {
    minimum_length                   = 14
    require_lowercase                = true
    require_uppercase                = true
    require_numbers                  = true
    require_symbols                  = true
    temporary_password_validity_days = 1
  }

  mfa_configuration = "OPTIONAL"
  software_token_mfa_configuration {
    enabled = true
  }
}

resource "aws_cognito_user_pool_domain" "this" {
  domain       = var.domain_prefix
  user_pool_id = aws_cognito_user_pool.this.id
}

# The Cedar policy allow_admin_delete looks for this group name in the user's token
resource "aws_cognito_user_group" "admins" {
  name         = "admins"
  user_pool_id = aws_cognito_user_pool.this.id
  description  = "May use the delete_bucket tool"
}

################################################################################
# App client that people sign in to (client/chat.py)
################################################################################
resource "aws_cognito_user_pool_client" "chat" {
  name         = "${var.name}-chat"
  user_pool_id = aws_cognito_user_pool.this.id

  # A script on a laptop can't keep a secret, so it uses PKCE instead
  generate_secret = false

  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = ["openid", "profile"]
  supported_identity_providers         = ["COGNITO"]
  callback_urls                        = var.callback_urls
  prevent_user_existence_errors        = "ENABLED"

  # The second one lets evals/run.py sign in as a test user without a browser. It needs AWS
  # credentials for this account, so people who only have the sign-in page can't use it.
  explicit_auth_flows = ["ALLOW_REFRESH_TOKEN_AUTH", "ALLOW_ADMIN_USER_PASSWORD_AUTH"]

  access_token_validity  = 60
  id_token_validity      = 60
  refresh_token_validity = 8
  token_validity_units {
    access_token  = "minutes"
    id_token      = "minutes"
    refresh_token = "hours"
  }
}

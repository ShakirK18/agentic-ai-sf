################################################################################
# Cognito
# User pool that people sign in to
################################################################################
module "cognito" {
  source = "./modules/cognito"

  name          = "cost-agent-${var.environment}"
  domain_prefix = "cost-agent-${var.environment}-${data.aws_caller_identity.current.account_id}"
  callback_urls = ["http://localhost:8765/callback"] # must match client/chat.py
}

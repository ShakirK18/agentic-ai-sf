################################################################################
# Memory
# Conversations and facts, kept separately for each user
################################################################################
module "memory" {
  source = "./modules/memory"

  memory_name       = "cost_agent_${var.environment}"
  event_expiry_days = 30
}

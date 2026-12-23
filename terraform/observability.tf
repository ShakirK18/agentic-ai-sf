################################################################################
# Observability
# One dashboard and a few alarms for the whole platform
################################################################################
module "observability" {
  source = "./modules/observability"

  name        = "cost-agent-${var.environment}"
  alarm_email = var.alarm_email

  runtime_arn       = module.runtime.runtime_arn
  runtime_log_group = module.runtime.log_group_name
  tool_gateway_arn  = module.tool_gateway.gateway_arn

  tool_functions = {
    cost-reader   = module.cost_reader.function_name
    delete-bucket = module.delete_bucket.function_name
  }

  llm_load_balancer = module.llm_gateway.load_balancer_arn_suffix
  llm_target_group  = module.llm_gateway.target_group_arn_suffix

  guardrail_arn     = module.llm_gateway.guardrail_arn
  guardrail_version = module.llm_gateway.guardrail_version
}

################################################################################
# Live evaluations
# AWS scores a share of real conversations. Off unless live_evaluations is true.
################################################################################
module "evaluations" {
  source = "./modules/evaluations"
  count  = var.live_evaluations ? 1 : 0

  name                = "cost_agent_${var.environment}"
  log_group_name      = module.runtime.log_group_name
  service_name        = module.runtime.service_name
  sampling_percentage = 100 # lower this when there is real traffic, because each score costs money
}

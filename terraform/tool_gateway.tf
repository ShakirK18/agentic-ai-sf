################################################################################
# Tools
# Lambda functions the agent can use. The code is in tools/.
################################################################################
module "cost_reader" {
  source = "./modules/lambda_tool"

  function_name = "cost-agent-${var.environment}-cost-reader"
  description   = "Reads made-up AWS cost data"
  source_dir    = "${path.root}/../tools/cost_reader"
}

module "delete_bucket" {
  source = "./modules/lambda_tool"

  function_name = "cost-agent-${var.environment}-delete-bucket"
  description   = "Pretends to delete an S3 bucket"
  source_dir    = "${path.root}/../tools/delete_bucket"
}

################################################################################
# Tool Gateway
# Offers the Lambda functions as tools. Cedar policies decide who may use each one.
################################################################################
module "tool_gateway" {
  source = "./modules/tool_gateway"

  gateway_name    = "cost-agent-${var.environment}-tools"
  discovery_url   = module.cognito.discovery_url
  allowed_clients = [module.cognito.client_id]
  enable_logging  = true
  enable_tracing  = true

  # The model picks a tool by its description, so keep these clear
  targets = {
    cost-reader = {
      lambda_arn  = module.cost_reader.function_arn
      description = "AWS cost data"
      tools = {
        get_costs = {
          description = "Get AWS costs in US dollars for one month, in total and for each service. Use for questions about spending in a single month."
          inputs = {
            month   = { description = "Month as YYYY-MM, for example 2026-11" }
            service = { description = "Only this service, for example Amazon EC2. Leave out for all services.", required = false }
          }
        }
        compare_months = {
          description = "Compare AWS costs between two months and show the change for each service. Use for questions about increases, decreases or trends."
          inputs = {
            earlier_month = { description = "Earlier month as YYYY-MM" }
            later_month   = { description = "Later month as YYYY-MM" }
          }
        }
      }
    }
    storage-admin = {
      lambda_arn  = module.delete_bucket.function_arn
      description = "Storage administration"
      tools = {
        delete_bucket = {
          description = "Delete an S3 bucket by name. Only use when the user clearly asks to delete a specific bucket."
          inputs = {
            bucket_name = { description = "Exact name of the bucket" }
          }
        }
      }
    }
  }

  # A tool that no policy permits can't be used by anyone
  policy_files = {
    allow_cost_reads   = "${path.root}/system_files/guardrail_policies/allow_cost_reads.cedar"
    allow_admin_delete = "${path.root}/system_files/guardrail_policies/allow_admin_delete.cedar"
  }
}

variable "runtime_name" {
  description = "Name of the runtime. Letters, numbers and underscores only, starting with a letter."
  type        = string
}

variable "description" {
  description = "Description of the runtime."
  type        = string
  default     = null
}

variable "image_tag" {
  description = "Tag of the image in the module's ECR repository."
  type        = string

  validation {
    condition     = var.image_tag != "latest"
    error_message = "Use a fixed tag. With \"latest\" you can't tell which code is running or roll back to it."
  }
}

variable "prod_version" {
  description = "Runtime version the prod endpoint serves."
  type        = string
}

variable "environment_variables" {
  description = "Environment variables passed to the agent."
  type        = map(string)
  default     = {}
}

variable "subnet_ids" {
  description = "Private subnets to run in."
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security groups for the agent."
  type        = list(string)
}

variable "discovery_url" {
  description = "OpenID configuration address of the sign-in provider."
  type        = string
}

variable "allowed_clients" {
  description = "App client IDs whose tokens are accepted."
  type        = list(string)

  validation {
    condition     = length(var.allowed_clients) > 0
    error_message = "Name at least one client, or tokens from any app in the user pool would work."
  }
}

variable "memory_arn" {
  description = "ARN of the memory the agent uses."
  type        = string
}

variable "llm_api_key_secret_arn" {
  description = "Secret that holds the key for the LLM gateway."
  type        = string
}

variable "idle_runtime_session_timeout" {
  description = "Seconds a session may sit idle before it ends."
  type        = number
  default     = 900
}

variable "max_lifetime" {
  description = "Maximum session lifetime in seconds."
  type        = number
  default     = 28800
}

variable "log_retention_days" {
  description = "Days to keep logs."
  type        = number
  default     = 30
}

variable "trace_content" {
  description = "Put questions, answers and tool data in traces. They may be personal."
  type        = bool
  default     = false
}

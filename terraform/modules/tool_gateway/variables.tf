variable "gateway_name" {
  description = "Name of the gateway."
  type        = string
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

variable "targets" {
  description = "Lambda functions to offer as tools. The map key is the target name. Cedar policies refer to a tool as <target>___<tool>."
  type = map(object({
    lambda_arn  = string
    description = string
    tools = map(object({
      description = string
      inputs = map(object({
        description = string
        type        = optional(string, "string")
        required    = optional(bool, true)
      }))
    }))
  }))
}

variable "policy_files" {
  description = "Paths of Cedar policy files, keyed by policy name (letters, digits and underscores). Each file can use the placeholder gateway_arn."
  type        = map(string)
}

variable "enable_logging" {
  description = "Send application logs to CloudWatch Logs."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Days to keep logs."
  type        = number
  default     = 30
}

variable "enable_tracing" {
  description = "Send traces to X-Ray."
  type        = bool
  default     = false
}

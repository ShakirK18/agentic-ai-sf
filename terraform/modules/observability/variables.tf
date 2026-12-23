variable "name" {
  description = "Name of the dashboard, and start of every alarm name."
  type        = string
}

variable "alarm_email" {
  description = "Address that gets alarms. Leave out for none."
  type        = string
  default     = null
}

variable "runtime_arn" {
  description = "ARN of the agent runtime."
  type        = string
}

variable "runtime_log_group" {
  description = "Log group that the agent writes to."
  type        = string
}

variable "tool_gateway_arn" {
  description = "ARN of the tool gateway."
  type        = string
}

variable "tool_functions" {
  description = "Lambda function names of the tools, by a short name for each."
  type        = map(string)
}

variable "llm_load_balancer" {
  description = "ARN suffix of LiteLLM's load balancer."
  type        = string
}

variable "llm_target_group" {
  description = "ARN suffix of LiteLLM's target group."
  type        = string
}

variable "guardrail_arn" {
  description = "ARN of the Bedrock guardrail that LiteLLM uses."
  type        = string
}

variable "guardrail_version" {
  description = "Version of the guardrail that LiteLLM uses."
  type        = string
}

variable "name" {
  description = "Prefix for resource names. At most 32 characters, the limit for load balancer names."
  type        = string

  validation {
    condition     = length(var.name) <= 32
    error_message = "Load balancer names can have at most 32 characters."
  }
}

variable "config_file" {
  description = "Path of the LiteLLM config. The Bedrock models in its model_list are the only ones LiteLLM may call."
  type        = string

  validation {
    condition = alltrue([
      for model in yamldecode(file(var.config_file)).model_list : can(regex("^bedrock/eu\\.anthropic\\.", model.litellm_params.model))
    ])
    error_message = "Each model must look like bedrock/eu.anthropic.<model>. Other kinds need different permissions in iam.tf."
  }
}

variable "image_tag" {
  description = "Tag of the LiteLLM image in the module's ECR repository."
  type        = string
}

variable "vpc_id" {
  description = "VPC to run in."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets to run in, in at least two zones."
  type        = list(string)
}

variable "client_security_group_id" {
  description = "Security group of the agents that may call LiteLLM."
  type        = string
}

variable "cpu" {
  description = "CPU units for each task (1024 is one vCPU)."
  type        = number
  default     = 1024
}

variable "memory" {
  description = "Memory in MiB for each task. LiteLLM recommends 4 GiB for one vCPU."
  type        = number
  default     = 4096
}

variable "desired_count" {
  description = "How many tasks to run. Each task counts the limits in the config separately, so two tasks allow twice as much."
  type        = number
  default     = 1
}

variable "api_key_version" {
  description = "Raise this by one to make a new API key."
  type        = number
  default     = 1
}

variable "log_retention_days" {
  description = "Days to keep logs."
  type        = number
  default     = 30
}

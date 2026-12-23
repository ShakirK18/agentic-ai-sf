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

variable "image" {
  description = "LiteLLM image, pinned by digest so that every task runs the same one."
  type        = string

  validation {
    condition     = can(regex("@sha256:[0-9a-f]{64}$", var.image))
    error_message = "Pin the image by digest, such as ghcr.io/berriai/litellm@sha256:<64 characters>."
  }
}

variable "vpc_id" {
  description = "VPC to run in."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for LiteLLM and its load balancer, in at least two zones. They need a route to the internet."
  type        = list(string)
}

variable "database_subnet_ids" {
  description = "Subnets for the database, in at least two zones. They don't need a route to the internet."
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

variable "database_instance_class" {
  description = "Size of the database."
  type        = string
  default     = "db.t4g.micro"
}

variable "protect_database" {
  description = "Refuse to delete the database, and keep a final snapshot. Turn off for test environments."
  type        = bool
  default     = true
}

variable "master_key_version" {
  description = "Raise this by one to make a new master key."
  type        = number
  default     = 1
}

variable "agent_key_version" {
  description = "Raise this by one to make a new key for the agent, then run scripts/litellm_agent_key.sh."
  type        = number
  default     = 1
}

variable "log_retention_days" {
  description = "Days to keep logs."
  type        = number
  default     = 30
}

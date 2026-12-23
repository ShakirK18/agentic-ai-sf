variable "function_name" {
  description = "Name of the function and its role."
  type        = string
}

variable "description" {
  description = "What the tool does."
  type        = string
}

variable "source_dir" {
  description = "Folder that holds handler.py."
  type        = string
}

variable "log_retention_days" {
  description = "Days to keep logs."
  type        = number
  default     = 30
}

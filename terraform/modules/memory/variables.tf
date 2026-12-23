variable "memory_name" {
  description = "Name of the memory. Letters, numbers and underscores only."
  type        = string
}

variable "event_expiry_days" {
  description = "Days to keep conversation messages (7 to 365)."
  type        = number
  default     = 30
}

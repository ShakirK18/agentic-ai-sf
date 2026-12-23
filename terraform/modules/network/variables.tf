variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "cidr" {
  description = "Address range of the VPC."
  type        = string
}

variable "availability_zone_ids" {
  description = "Availability Zone IDs (not names) that AgentCore supports. Each one adds the cost of every interface endpoint again."
  type        = list(string)

  validation {
    condition     = length(var.availability_zone_ids) >= 2 && length(var.availability_zone_ids) <= 4
    error_message = "Use two to four zones. The load balancer and the database need at least two."
  }
}

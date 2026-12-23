variable "region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "eu-west-1"
}

variable "environment" {
  description = "The environment to deploy resources in (e.g., test, dev, prod)."
  type        = string
}

variable "tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default     = {}
}

variable "image_tag" {
  description = "Tag of the agent's container image. Changing it creates a new runtime version. The Deploy workflow sets it."
  type        = string
}

variable "prod_version" {
  description = "Runtime version that users get. The Deploy workflow raises it when the release test has passed."
  type        = string
}

variable "alarm_email" {
  description = "Address that gets alarms. AWS emails it a link to confirm first. Empty means none."
  type        = string
  default     = null
}

variable "live_evaluations" {
  description = "Let AWS score real conversations. This puts questions and answers in the agent's traces."
  type        = bool
  default     = false
}

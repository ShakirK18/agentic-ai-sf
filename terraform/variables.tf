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
  description = "Tag of the agent's container image. Changing it creates a new runtime version."
  type        = string
}

variable "prod_version" {
  description = "Runtime version that users get. Raise it to release, lower it to roll back."
  type        = string
  default     = "1"
}

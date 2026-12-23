variable "name" {
  description = "Name of the user pool, and prefix for the app client."
  type        = string
}

variable "domain_prefix" {
  description = "First part of the sign-in page address. Must be unique across all AWS customers in the region."
  type        = string
}

variable "callback_urls" {
  description = "Where the browser returns to after sign-in. Must match the client exactly."
  type        = list(string)
}

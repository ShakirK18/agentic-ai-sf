output "user_pool_id" {
  description = "ID of the user pool."
  value       = aws_cognito_user_pool.this.id
}

output "client_id" {
  description = "ID of the app client. The runtime and tool gateway accept only its tokens."
  value       = aws_cognito_user_pool_client.chat.id
}

output "discovery_url" {
  description = "OpenID configuration address, used to check users' tokens."
  value       = "https://cognito-idp.${data.aws_region.current.region}.amazonaws.com/${aws_cognito_user_pool.this.id}/.well-known/openid-configuration"
}

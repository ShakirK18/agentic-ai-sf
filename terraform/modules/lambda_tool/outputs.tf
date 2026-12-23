output "function_arn" {
  description = "ARN of the function."
  value       = aws_lambda_function.this.arn
}

output "role_name" {
  description = "Name of the function's role, for attaching extra policies."
  value       = aws_iam_role.lambda.name
}

output "function_name" {
  description = "Name of the function."
  value       = aws_lambda_function.this.function_name
}

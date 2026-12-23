################################################################################
# Lambda function
################################################################################
data "archive_file" "code" {
  type             = "zip"
  source_dir       = var.source_dir
  output_path      = "${path.module}/build/${var.function_name}.zip"
  output_file_mode = "0644" # the same zip on every machine
  excludes         = ["__pycache__"]
}

resource "aws_lambda_function" "this" {
  function_name    = var.function_name
  description      = var.description
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.13"
  architectures    = ["arm64"]
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.code.output_path
  source_code_hash = data.archive_file.code.output_base64sha256
  timeout          = 15
  memory_size      = 256

  depends_on = [aws_cloudwatch_log_group.lambda, aws_iam_role_policy.lambda]
}

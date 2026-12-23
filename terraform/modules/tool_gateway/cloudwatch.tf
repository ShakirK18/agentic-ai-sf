################################################################################
# Gateway: Logging
################################################################################
resource "aws_cloudwatch_log_group" "gateway_logs" {
  count = var.enable_logging ? 1 : 0

  name              = "/aws/vendedlogs/bedrock-agentcore/gateway/application_logs/${aws_bedrockagentcore_gateway.this.gateway_id}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_delivery_source" "gateway_logs" {
  count = var.enable_logging ? 1 : 0

  name         = "${var.gateway_name}-log-source"
  log_type     = "APPLICATION_LOGS"
  resource_arn = aws_bedrockagentcore_gateway.this.gateway_arn
}

resource "aws_cloudwatch_log_delivery_destination" "gateway_logs" {
  count = var.enable_logging ? 1 : 0

  name                      = "${var.gateway_name}-log-destination"
  delivery_destination_type = "CWL"

  delivery_destination_configuration {
    destination_resource_arn = aws_cloudwatch_log_group.gateway_logs[0].arn
  }
}

resource "aws_cloudwatch_log_delivery" "gateway_logs" {
  count = var.enable_logging ? 1 : 0

  delivery_source_name     = aws_cloudwatch_log_delivery_source.gateway_logs[0].name
  delivery_destination_arn = aws_cloudwatch_log_delivery_destination.gateway_logs[0].arn
}

################################################################################
# Gateway: Tracing
################################################################################
resource "aws_cloudwatch_log_delivery_source" "gateway_traces" {
  count = var.enable_tracing ? 1 : 0

  name         = "${var.gateway_name}-trace-source"
  log_type     = "TRACES"
  resource_arn = aws_bedrockagentcore_gateway.this.gateway_arn
}

resource "aws_cloudwatch_log_delivery_destination" "gateway_traces" {
  count = var.enable_tracing ? 1 : 0

  name                      = "${var.gateway_name}-trace-destination"
  delivery_destination_type = "XRAY"
}

resource "aws_cloudwatch_log_delivery" "gateway_traces" {
  count = var.enable_tracing ? 1 : 0

  delivery_source_name     = aws_cloudwatch_log_delivery_source.gateway_traces[0].name
  delivery_destination_arn = aws_cloudwatch_log_delivery_destination.gateway_traces[0].arn
}

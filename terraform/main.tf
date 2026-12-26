terraform {
  required_providers { aws = { source = "hashicorp/aws", version = "~> 5.0" } }
}
provider "aws" { region = var.aws_region }

resource "aws_dynamodb_table" "transactions" {
  name         = "transactions"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "transaction_id"
  attribute {
    name = "transaction_id"
    type = "S"
  }
  point_in_time_recovery { enabled = true }
  server_side_encryption { enabled = true }
}
resource "aws_sns_topic" "alerts" { name = "transaction-alerts" }
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/../lambda/handler.py"
  output_path = "${path.module}/handler.zip"
}
resource "aws_iam_role" "lambda" {
  name               = "transaction-monitoring-lambda"
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = "sts:AssumeRole" }] })
}
resource "aws_lambda_function" "monitor" {
  function_name    = "transaction-monitoring"
  role             = aws_iam_role.lambda.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  environment { variables = { TABLE_NAME = aws_dynamodb_table.transactions.name, ALERT_TOPIC_ARN = aws_sns_topic.alerts.arn, HIGH_VALUE_THRESHOLD = var.high_value_threshold } }
}
resource "aws_apigatewayv2_api" "http" {
  name          = "transaction-monitor-api"
  protocol_type = "HTTP"
}
resource "aws_apigatewayv2_integration" "lambda" {
  api_id                 = aws_apigatewayv2_api.http.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.monitor.invoke_arn
  payload_format_version = "2.0"
}
resource "aws_apigatewayv2_route" "post_txn" {
  api_id    = aws_apigatewayv2_api.http.id
  route_key = "POST /transactions"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/transaction-monitoring"
  retention_in_days = 14
}
resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name          = "transaction-monitoring-lambda-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 0
  alarm_actions       = [aws_sns_topic.alerts.arn]
  dimensions          = { FunctionName = aws_lambda_function.monitor.function_name }
}
output "api_endpoint" { value = aws_apigatewayv2_api.http.api_endpoint }

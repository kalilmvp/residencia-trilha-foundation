# Valores de site/.env.production.local
output "api_url" {
  description = "VITE_API_URL"
  value       = aws_api_gateway_stage.prod.invoke_url
}

output "user_pool_id" {
  description = "VITE_COGNITO_USER_POOL_ID"
  value       = aws_cognito_user_pool.marketplace.id
}

output "user_pool_client_id" {
  description = "VITE_COGNITO_CLIENT_ID"
  value       = aws_cognito_user_pool_client.web.id
}

# Valores usados na validação ponta a ponta
output "marketplace_table_name" {
  description = "DynamoDB table with products and orders"
  value       = aws_dynamodb_table.marketplace.name
}

output "images_bucket_id" {
  description = "Private bucket of product images"
  value       = aws_s3_bucket.images.id
}

output "order_events_queue_url" {
  description = "Queue consumed by the order-processor"
  value       = aws_sqs_queue.order_events.url
}

output "order_events_dlq_url" {
  description = "Dead-letter queue, expected to stay empty"
  value       = aws_sqs_queue.order_events_dlq.url
}

output "lambda_function_names" {
  description = "Function names by role in the application"
  value       = { for key, function in aws_lambda_function.marketplace : key => function.function_name }
}

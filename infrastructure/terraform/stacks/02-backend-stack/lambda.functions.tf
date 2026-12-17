locals {
  lambda_timeout_seconds = 15

  # Zips gerados por backend/package.sh. A chave é o sufixo do nome da função.
  lambda_functions = {
    "catalog-api" = {
      runtime  = "nodejs24.x"
      handler  = "index.handler"
      zip_path = "${path.module}/../../../../backend/lambdas/01-catalog-backend-api-lambda/catalog-backend-api-lambda.zip"
      environment = {
        PRODUCT_IMAGES_BUCKET    = aws_s3_bucket.images.id
        UPLOAD_URL_TTL_SECONDS   = "900"
        DOWNLOAD_URL_TTL_SECONDS = "3600"
        ALLOWED_ORIGIN           = var.frontend_origin
      }
    }
    "order-api" = {
      # dotnet8 foi descontinuado em 10/11/2026; a criação é bloqueada em 29/07/2027.
      runtime  = "dotnet8"
      handler  = "Residencia.Foundation.Orders::Residencia.Foundation.Orders.Function::FunctionHandler"
      zip_path = "${path.module}/../../../../backend/lambdas/02-order-backend-api-lambda/order-backend-api-lambda.zip"
      environment = {
        ORDER_QUEUE_URL = aws_sqs_queue.order_events.url
        ALLOWED_ORIGIN  = var.frontend_origin
      }
    }
    "order-processor" = {
      runtime     = "nodejs24.x"
      handler     = "index.handler"
      zip_path    = "${path.module}/../../../../backend/lambdas/03-order-processor-lambda/order-processor-lambda.zip"
      environment = {}
    }
  }
}

resource "aws_lambda_function" "marketplace" {
  for_each = local.lambda_functions

  function_name    = "${var.name_prefix}-${each.key}"
  role             = aws_iam_role.lambda[each.key].arn
  runtime          = each.value.runtime
  handler          = each.value.handler
  architectures    = ["arm64"]
  memory_size      = 256
  timeout          = local.lambda_timeout_seconds
  filename         = each.value.zip_path
  source_code_hash = filebase64sha256(each.value.zip_path)

  environment {
    variables = merge(each.value.environment, {
      DATA_SOURCE            = "dynamodb"
      MARKETPLACE_TABLE_NAME = aws_dynamodb_table.marketplace.name
    })
  }

  tracing_config {
    mode = "Active"
  }

  # Log group antes da função, para ela não criar o seu sem retenção.
  depends_on = [
    aws_cloudwatch_log_group.lambda,
    aws_iam_role_policy.lambda,
  ]
}

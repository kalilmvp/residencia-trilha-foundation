data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# Path, prefixo e boundary são exigidos pela role de provisionamento.
resource "aws_iam_role" "lambda" {
  for_each = local.lambda_functions

  name                 = "${var.name_prefix}-${each.key}"
  path                 = "/residencia/runtime/"
  assume_role_policy   = data.aws_iam_policy_document.lambda_assume_role.json
  permissions_boundary = "arn:aws:iam::${var.profile.aws_account}:policy/ResidenciaBackendRuntimeBoundary"
}

# Logs e X-Ray: comuns às três funções.
data "aws_iam_policy_document" "lambda_observability" {
  for_each = local.lambda_functions

  statement {
    sid       = "WriteLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.lambda[each.key].arn}:*"]
  }

  statement {
    sid       = "WriteTraces"
    actions   = ["xray:PutTraceSegments", "xray:PutTelemetryRecords"]
    resources = ["*"]
  }
}

# As ações abaixo são só as que o código de cada função chama.
data "aws_iam_policy_document" "catalog_api" {
  source_policy_documents = [data.aws_iam_policy_document.lambda_observability["catalog-api"].json]

  statement {
    sid       = "ManageProducts"
    actions   = ["dynamodb:Scan", "dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:DeleteItem"]
    resources = [aws_dynamodb_table.marketplace.arn]
  }

  statement {
    sid       = "ManageProductImages"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.images.arn}/*"]
  }
}

data "aws_iam_policy_document" "order_api" {
  source_policy_documents = [data.aws_iam_policy_document.lambda_observability["order-api"].json]

  statement {
    sid       = "ReadProductsAndCreateOrders"
    actions   = ["dynamodb:Scan", "dynamodb:GetItem", "dynamodb:PutItem"]
    resources = [aws_dynamodb_table.marketplace.arn]
  }

  statement {
    sid       = "PublishOrderEvents"
    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.order_events.arn]
  }
}

data "aws_iam_policy_document" "order_processor" {
  source_policy_documents = [data.aws_iam_policy_document.lambda_observability["order-processor"].json]

  # TransactWriteItems é autorizado pelas ações PutItem e UpdateItem.
  statement {
    sid       = "ProcessOrders"
    actions   = ["dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:UpdateItem"]
    resources = [aws_dynamodb_table.marketplace.arn]
  }

  statement {
    sid       = "ConsumeOrderEvents"
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes", "sqs:ChangeMessageVisibility"]
    resources = [aws_sqs_queue.order_events.arn]
  }
}

resource "aws_iam_role_policy" "lambda" {
  for_each = {
    "catalog-api"     = data.aws_iam_policy_document.catalog_api.json
    "order-api"       = data.aws_iam_policy_document.order_api.json
    "order-processor" = data.aws_iam_policy_document.order_processor.json
  }

  name   = "${var.name_prefix}-${each.key}"
  role   = aws_iam_role.lambda[each.key].id
  policy = each.value
}

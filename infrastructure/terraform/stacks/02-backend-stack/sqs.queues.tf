resource "aws_sqs_queue" "order_events_dlq" {
  name                      = "${var.name_prefix}-order-events-dlq"
  message_retention_seconds = 1209600 # 14 dias
}

resource "aws_sqs_queue" "order_events" {
  name                       = "${var.name_prefix}-order-events"
  visibility_timeout_seconds = 6 * local.lambda_timeout_seconds # mínimo recomendado pela AWS

  # 3 é o contrato da Sprint 2; a AWS recomenda pelo menos 5.
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.order_events_dlq.arn
    maxReceiveCount     = 3
  })
}

# Só as mensagens que falharem voltam para a fila.
resource "aws_lambda_event_source_mapping" "order_events" {
  event_source_arn        = aws_sqs_queue.order_events.arn
  function_name           = aws_lambda_function.marketplace["order-processor"].arn
  batch_size              = 10
  function_response_types = ["ReportBatchItemFailures"]
}

resource "aws_cloudwatch_metric_alarm" "order_events_dlq_not_empty" {
  alarm_name          = "${var.name_prefix}-order-events-dlq-not-empty"
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible" # NumberOfMessagesSent não conta o redrive
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  period              = 60
  evaluation_periods  = 1
  treat_missing_data  = "ignore" # fila inativa pode não enviar métricas; isso não é recuperação
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    QueueName = aws_sqs_queue.order_events_dlq.name
  }
}

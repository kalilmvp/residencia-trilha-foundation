# Sem KMS: com a chave alias/aws/sns, o CloudWatch não consegue publicar.
resource "aws_sns_topic" "alerts" {
  name = "${var.name_prefix}-alerts"
}

# Só entrega avisos depois que alguém confirma o link recebido por e-mail.
resource "aws_sns_topic_subscription" "alerts_email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Implemente aws_cloudfront_origin_access_control.frontend conforme o roteiro.
# Origem S3, assinatura always e protocolo sigv4.
resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = var.cloudfront.oac.name
  origin_access_control_origin_type = var.cloudfront.oac.origin_type
  signing_behavior                  = var.cloudfront.oac.signing_behavior
  signing_protocol                  = var.cloudfront.oac.signing_protocol
}
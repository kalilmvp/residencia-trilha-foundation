# Produtos (PRODUCT#id) e pedidos (ORDER#id) na mesma tabela.
resource "aws_dynamodb_table" "marketplace" {
  name         = "${var.name_prefix}-marketplace"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "pk"

  attribute {
    name = "pk"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }
}

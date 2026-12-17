resource "aws_api_gateway_rest_api" "marketplace" {
  name = "${var.name_prefix}-rest-api"

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

resource "aws_api_gateway_authorizer" "cognito" {
  name            = "${var.name_prefix}-cognito"
  rest_api_id     = aws_api_gateway_rest_api.marketplace.id
  type            = "COGNITO_USER_POOLS"
  provider_arns   = [aws_cognito_user_pool.marketplace.arn]
  identity_source = "method.request.header.Authorization"
}

resource "aws_api_gateway_resource" "products" {
  rest_api_id = aws_api_gateway_rest_api.marketplace.id
  parent_id   = aws_api_gateway_rest_api.marketplace.root_resource_id
  path_part   = "products"
}

resource "aws_api_gateway_resource" "product" {
  rest_api_id = aws_api_gateway_rest_api.marketplace.id
  parent_id   = aws_api_gateway_resource.products.id
  path_part   = "{id}"
}

resource "aws_api_gateway_resource" "orders" {
  rest_api_id = aws_api_gateway_rest_api.marketplace.id
  parent_id   = aws_api_gateway_rest_api.marketplace.root_resource_id
  path_part   = "orders"
}

# /seller só existe como pai de /seller/orders; não tem métodos.
resource "aws_api_gateway_resource" "seller" {
  rest_api_id = aws_api_gateway_rest_api.marketplace.id
  parent_id   = aws_api_gateway_rest_api.marketplace.root_resource_id
  path_part   = "seller"
}

resource "aws_api_gateway_resource" "seller_orders" {
  rest_api_id = aws_api_gateway_rest_api.marketplace.id
  parent_id   = aws_api_gateway_resource.seller.id
  path_part   = "orders"
}

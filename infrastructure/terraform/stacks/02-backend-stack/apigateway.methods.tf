locals {
  api_resource_ids = {
    "/products"      = aws_api_gateway_resource.products.id
    "/products/{id}" = aws_api_gateway_resource.product.id
    "/orders"        = aws_api_gateway_resource.orders.id
    "/seller/orders" = aws_api_gateway_resource.seller_orders.id
  }

  # Contrato da Sprint 2: sete operações, todas autenticadas.
  api_routes = {
    "GET /products"         = { method = "GET", path = "/products", function = "catalog-api" }
    "POST /products"        = { method = "POST", path = "/products", function = "catalog-api" }
    "PUT /products/{id}"    = { method = "PUT", path = "/products/{id}", function = "catalog-api" }
    "DELETE /products/{id}" = { method = "DELETE", path = "/products/{id}", function = "catalog-api" }
    "POST /orders"          = { method = "POST", path = "/orders", function = "order-api" }
    "GET /orders"           = { method = "GET", path = "/orders", function = "order-api" }
    "GET /seller/orders"    = { method = "GET", path = "/seller/orders", function = "order-api" }
  }
}

# Sem authorization_scopes: o frontend envia o ID token, não o access token.
resource "aws_api_gateway_method" "business" {
  for_each = local.api_routes

  rest_api_id   = aws_api_gateway_rest_api.marketplace.id
  resource_id   = local.api_resource_ids[each.value.path]
  http_method   = each.value.method
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
}

resource "aws_api_gateway_integration" "business" {
  for_each = local.api_routes

  rest_api_id             = aws_api_gateway_rest_api.marketplace.id
  resource_id             = aws_api_gateway_method.business[each.key].resource_id
  http_method             = aws_api_gateway_method.business[each.key].http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST" # a invocação da Lambda é sempre POST
  uri                     = aws_lambda_function.marketplace[each.value.function].invoke_arn
}

resource "aws_lambda_permission" "api_gateway" {
  for_each = toset(["catalog-api", "order-api"])

  statement_id  = "AllowApiGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.marketplace[each.key].function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.marketplace.execution_arn}/*/*"
}

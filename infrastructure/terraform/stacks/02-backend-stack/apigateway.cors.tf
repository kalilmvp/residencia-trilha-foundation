locals {
  cors_allow_headers = "'Content-Type,Authorization'"
  cors_allow_methods = "'GET,POST,PUT,DELETE,OPTIONS'"
  cors_allow_origin  = "'${var.frontend_origin}'"
}

# Preflight sem authorizer: o navegador não envia credenciais no OPTIONS.
resource "aws_api_gateway_method" "preflight" {
  for_each = local.api_resource_ids

  rest_api_id   = aws_api_gateway_rest_api.marketplace.id
  resource_id   = each.value
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "preflight" {
  for_each = aws_api_gateway_method.preflight

  rest_api_id       = each.value.rest_api_id
  resource_id       = each.value.resource_id
  http_method       = each.value.http_method
  type              = "MOCK"
  request_templates = { "application/json" = jsonencode({ statusCode = 200 }) }
}

resource "aws_api_gateway_method_response" "preflight" {
  for_each = aws_api_gateway_method.preflight

  rest_api_id = each.value.rest_api_id
  resource_id = each.value.resource_id
  http_method = each.value.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "preflight" {
  for_each = aws_api_gateway_method_response.preflight

  rest_api_id = each.value.rest_api_id
  resource_id = each.value.resource_id
  http_method = each.value.http_method
  status_code = each.value.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = local.cors_allow_headers
    "method.response.header.Access-Control-Allow-Methods" = local.cors_allow_methods
    "method.response.header.Access-Control-Allow-Origin"  = local.cors_allow_origin
  }

  depends_on = [aws_api_gateway_integration.preflight]
}

# Erros do próprio gateway (401, 5xx) não passam pela Lambda e precisam de CORS aqui.
resource "aws_api_gateway_gateway_response" "cors" {
  for_each = toset(["DEFAULT_4XX", "DEFAULT_5XX"])

  rest_api_id   = aws_api_gateway_rest_api.marketplace.id
  response_type = each.key

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Headers" = local.cors_allow_headers
    "gatewayresponse.header.Access-Control-Allow-Methods" = local.cors_allow_methods
    "gatewayresponse.header.Access-Control-Allow-Origin"  = local.cors_allow_origin
  }

  response_templates = {
    "application/json" = "{\"message\":$context.error.messageString}"
  }
}

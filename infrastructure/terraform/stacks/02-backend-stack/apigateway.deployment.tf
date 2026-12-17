resource "aws_api_gateway_deployment" "marketplace" {
  rest_api_id = aws_api_gateway_rest_api.marketplace.id

  # Um deployment é uma foto da API: ao criar um novo tipo de recurso da API,
  # inclua-o aqui, ou a mudança não será publicada no stage.
  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_authorizer.cognito.id,
      aws_api_gateway_authorizer.cognito.provider_arns,
      [for method in aws_api_gateway_method.business : [method.id, method.authorization, method.authorizer_id]],
      [for integration in aws_api_gateway_integration.business : [integration.id, integration.type, integration.uri]],
      [for method in aws_api_gateway_method.preflight : [method.id, method.authorization]],
      [for response in aws_api_gateway_integration_response.preflight : [response.id, response.response_parameters]],
      [for response in aws_api_gateway_gateway_response.cors : [response.id, response.response_parameters, response.response_templates]],
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "prod" {
  rest_api_id          = aws_api_gateway_rest_api.marketplace.id
  deployment_id        = aws_api_gateway_deployment.marketplace.id
  stage_name           = "prod"
  xray_tracing_enabled = true
}

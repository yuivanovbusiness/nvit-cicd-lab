# ---------------------------------------------------------------------------
# infra/outputs.tf: the values you copy into GitHub in Part 5
# ---------------------------------------------------------------------------
output "dev_url" {
  description = "Public URL of the dev alias"
  value       = aws_lambda_function_url.env["dev"].function_url
}

output "prod_url" {
  description = "Public URL of the prod alias"
  value       = aws_lambda_function_url.env["prod"].function_url
}

output "deploy_role_arn" {
  description = "The role GitHub Actions assumes (repository variable AWS_ROLE_ARN)"
  value       = aws_iam_role.deploy.arn
}

output "function_name" {
  value = aws_lambda_function.api.function_name
}

output "region" {
  value = var.region
}

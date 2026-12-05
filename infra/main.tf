# ---------------------------------------------------------------------------
# infra/main.tf: everything the pipeline deploys INTO. Run once from your
# laptop. After this, GitHub Actions ships the code; Terraform does not.
# ---------------------------------------------------------------------------

# 1. A first zip of the app, so the function can be created.
#    Files go inside an app/ folder, as the handler app.main.handler expects.
data "archive_file" "initial" {
  type        = "zip"
  output_path = "${path.module}/build/initial.zip"

  source {
    content  = file("${path.module}/../app/main.py")
    filename = "app/main.py"
  }

  source {
    content  = ""
    filename = "app/__init__.py"
  }
}

# 2. The identity the function runs as: it may only write its own logs
resource "aws_iam_role" "lambda" {
  name = "${var.function_name}-exec"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "logs" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# 3. Where the function's logs go, kept for 7 days
resource "aws_cloudwatch_log_group" "api" {
  name              = "/aws/lambda/${var.function_name}"
  retention_in_days = 7
}

# 4. The function itself
resource "aws_lambda_function" "api" {
  function_name    = var.function_name
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.12"
  handler          = "app.main.handler" # folder app, file main.py, function handler
  filename         = data.archive_file.initial.output_path
  source_code_hash = data.archive_file.initial.output_base64sha256
  publish          = true # create version 1
  timeout          = 10
  memory_size      = 128

  depends_on = [aws_cloudwatch_log_group.api, aws_iam_role_policy_attachment.logs]

  # From now on the PIPELINE uploads the code: Terraform must not undo it
  lifecycle {
    ignore_changes = [filename, source_code_hash]
  }
}

# 5. Two aliases (movable names) and a public URL for each
locals {
  environments = toset(["dev", "prod"])
}

resource "aws_lambda_alias" "env" {
  for_each         = local.environments
  name             = each.key
  function_name    = aws_lambda_function.api.function_name
  function_version = aws_lambda_function.api.version # both start at version 1

  # The PIPELINE moves the aliases: Terraform must not move them back
  lifecycle {
    ignore_changes = [function_version]
  }
}

resource "aws_lambda_function_url" "env" {
  for_each           = local.environments
  function_name      = aws_lambda_function.api.function_name
  qualifier          = aws_lambda_alias.env[each.key].name
  authorization_type = "NONE" # public: anyone with the URL can call it
}

# Since October 2025 a public function URL needs BOTH permissions
resource "aws_lambda_permission" "url" {
  for_each               = local.environments
  statement_id           = "PublicUrl-${each.key}"
  action                 = "lambda:InvokeFunctionUrl"
  function_name          = aws_lambda_function.api.function_name
  qualifier              = aws_lambda_alias.env[each.key].name
  principal              = "*"
  function_url_auth_type = "NONE"
}

resource "aws_lambda_permission" "invoke" {
  for_each                 = local.environments
  statement_id             = "PublicInvoke-${each.key}"
  action                   = "lambda:InvokeFunction"
  function_name            = aws_lambda_function.api.function_name
  qualifier                = aws_lambda_alias.env[each.key].name
  principal                = "*"
  invoked_via_function_url = true # only when called through the URL
}

# 6. Let AWS trust GitHub's login tokens (one per AWS account)
resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_oidc_provider ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 0 : 1
  url   = "https://token.actions.githubusercontent.com"
}

locals {
  oidc_provider_arn = (
    var.create_oidc_provider
    ? aws_iam_openid_connect_provider.github[0].arn
    : data.aws_iam_openid_connect_provider.github[0].arn
  )
}

# 7. The role the pipeline takes on: only for jobs in YOUR repository
#    that use the dev or prod environment
resource "aws_iam_role" "deploy" {
  name = "${var.function_name}-github-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = local.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
        StringLike = {
          "token.actions.githubusercontent.com:sub" = [
            # classic format: repo:OWNER/REPO:environment:NAME
            "repo:${var.github_owner}/${var.github_repo}:environment:dev",
            "repo:${var.github_owner}/${var.github_repo}:environment:prod",
            # format for repositories created after 15 July 2026:
            # repo:OWNER@OWNER-ID/REPO@REPO-ID:environment:NAME
            "repo:${var.github_owner}@*/${var.github_repo}@*:environment:dev",
            "repo:${var.github_owner}@*/${var.github_repo}@*:environment:prod",
          ]
        }
      }
    }]
  })
}

# What the pipeline may do: update THIS function and move its aliases. Nothing else.
resource "aws_iam_role_policy" "deploy" {
  name = "deploy-lambda"
  role = aws_iam_role.deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "lambda:UpdateFunctionCode",
        "lambda:PublishVersion",
        "lambda:UpdateAlias",
        "lambda:GetAlias",
        "lambda:GetFunction",
        "lambda:GetFunctionConfiguration",
        "lambda:ListVersionsByFunction",
      ]
      Resource = [
        aws_lambda_function.api.arn,
        "${aws_lambda_function.api.arn}:*",
      ]
    }]
  })
}

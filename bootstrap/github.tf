# Lets GitHub Actions into this AWS account without a stored password.
# Added in the GitHub Actions step, so its variables and outputs are kept in
# this one file instead of being spread over variables.tf and outputs.tf.

variable "github_repo" {
  description = "GitHub repository allowed to plan and deploy, as owner/name"
  type        = string
  default     = "tammclaughlin/ftp-bluegreen"
}

locals {
  github_oidc_arn = "arn:aws:iam::${local.account_id}:oidc-provider/token.actions.githubusercontent.com"
}

# Tells the account to trust identity tokens signed by GitHub.
# An account can hold only one of these.
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# --- Plan role: read-only, for pull requests -------------------------------

resource "aws_iam_role" "github_plan" {
  name       = "${var.project}-github-plan"
  depends_on = [aws_iam_openid_connect_provider.github]

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = local.github_oidc_arn }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_repo}:pull_request"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "github_plan" {
  role       = aws_iam_role.github_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# --- Deploy role: can change things, for the main branch only --------------

resource "aws_iam_role" "github_deploy" {
  name       = "${var.project}-github-deploy"
  depends_on = [aws_iam_openid_connect_provider.github]

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = local.github_oidc_arn }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_repo}:ref:refs/heads/main"
        }
      }
    }]
  })
}

# Everything except IAM, billing and account settings.
resource "aws_iam_role_policy_attachment" "github_deploy" {
  role       = aws_iam_role.github_deploy.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# The one IAM permission it needs: handing this project's roles to ECS and
# to the scheduler. It can't create roles or change what they allow.
resource "aws_iam_role_policy" "github_deploy_pass_role" {
  name = "pass-project-roles"
  role = aws_iam_role.github_deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "PassProjectRoles"
      Effect = "Allow"
      Action = "iam:PassRole"
      Resource = [
        aws_iam_role.ecs_execution.arn,
        aws_iam_role.ecs_task.arn,
        aws_iam_role.sync_task.arn,
        aws_iam_role.scheduler.arn,
      ]
    }]
  })
}

output "github_plan_role_arn" {
  description = "Role for pull requests - goes into the AWS_PLAN_ROLE_ARN repo variable"
  value       = aws_iam_role.github_plan.arn
}

output "github_deploy_role_arn" {
  description = "Role for the main branch - goes into the AWS_DEPLOY_ROLE_ARN repo variable"
  value       = aws_iam_role.github_deploy.arn
}

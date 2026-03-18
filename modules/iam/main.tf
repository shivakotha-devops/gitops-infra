data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# IAM role assumed by the Jenkins agent (via EC2 instance profile or IAM user)
resource "aws_iam_role" "cicd_deploy" {
  name = "${var.project_name}-${var.environment}-cicd-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ec2.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-${var.environment}-cicd-deploy"
  }
}

resource "aws_iam_role_policy" "cicd_deploy" {
  name = "${var.project_name}-${var.environment}-cicd-policy"
  role = aws_iam_role.cicd_deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "TerraformStateS3"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetBucketVersioning"
        ]
        Resource = [
          "arn:aws:s3:::${var.project_name}-terraform-state-${var.environment}",
          "arn:aws:s3:::${var.project_name}-terraform-state-${var.environment}/*"
        ]
      },
      {
        Sid    = "TerraformStateLock"
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:DeleteItem",
          "dynamodb:DescribeTable"
        ]
        Resource = "arn:aws:dynamodb:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:table/terraform-state-lock-${var.environment}"
      },
      {
        Sid    = "EC2AndVPC"
        Effect = "Allow"
        Action = [
          "ec2:*",
          "elasticloadbalancing:*"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = data.aws_region.current.name
          }
        }
      },
      {
        Sid    = "IAMPassRole"
        Effect = "Allow"
        Action = ["iam:PassRole", "iam:GetRole", "iam:ListRoles"]
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.project_name}-*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "cicd_deploy" {
  name = "${var.project_name}-${var.environment}-cicd-profile"
  role = aws_iam_role.cicd_deploy.name
}

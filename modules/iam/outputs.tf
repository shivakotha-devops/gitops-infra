output "cicd_role_arn" {
  description = "ARN of the CI/CD deploy IAM role"
  value       = aws_iam_role.cicd_deploy.arn
}

output "cicd_instance_profile_name" {
  description = "Name of the EC2 instance profile for the Jenkins agent"
  value       = aws_iam_instance_profile.cicd_deploy.name
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.vpc.private_subnet_ids
}

output "s3_bucket_name" {
  description = "Name of the app S3 bucket"
  value       = module.s3.bucket_name
}

output "cicd_role_arn" {
  description = "ARN of the CI/CD IAM role"
  value       = module.iam.cicd_role_arn
}

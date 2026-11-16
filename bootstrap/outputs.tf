output "state_bucket" {
  description = "Bucket holding Terraform state"
  value       = aws_s3_bucket.state.bucket
}

output "role_names" {
  description = "IAM roles created for the containers and the scheduler"
  value = [
    aws_iam_role.ecs_execution.name,
    aws_iam_role.ecs_task.name,
    aws_iam_role.sync_task.name,
    aws_iam_role.scheduler.name,
  ]
}

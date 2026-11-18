output "ecr_repository_url" {
  description = "Where docker pushes the image"
  value       = aws_ecr_repository.ftp.repository_url
}

output "ftp_dns_name" {
  description = "The name FTP clients connect to (resolves only inside the VPC)"
  value       = "ftp.${var.dns_zone}"
}

output "live_colour" {
  description = "The colour currently receiving traffic"
  value       = var.live_colour
}

output "colour_dns_names" {
  description = "Names that reach one colour directly, whatever the weights say"
  value       = { for colour in keys(var.colours) : colour => "${colour}.${var.discovery_zone}" }
}

output "zone_id" {
  description = "ID of the private zone holding the weighted records"
  value       = aws_route53_zone.private.zone_id
}

output "cluster" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.main.name
}

output "subnet_ids" {
  description = "Subnets a hand-started task runs in"
  value       = aws_subnet.public[*].id
}

output "job_security_group_id" {
  description = "Security group a hand-started task uses"
  value       = aws_security_group.job.id
}

output "ftp_password" {
  description = "Password of the test FTP account"
  value       = random_password.ftp_user.result
  sensitive   = true
}

output "sync_bucket" {
  description = "Bucket the sync job moves uploaded files into"
  value       = var.sync_bucket
}

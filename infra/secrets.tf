# Terraform invents the password, so it is never typed into a file.
resource "random_password" "ftp_user" {
  length  = 20
  special = false
}

# Stored encrypted. ECS reads it when it starts a container and hands it to
# the container as the FTP_PASSWORD environment variable.
resource "aws_ssm_parameter" "ftp_password" {
  name  = "/${var.project}/ftp/${var.ftp_user}/password"
  type  = "SecureString"
  value = random_password.ftp_user.result
}

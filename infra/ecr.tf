resource "aws_ecr_repository" "ftp" {
  name         = var.project
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

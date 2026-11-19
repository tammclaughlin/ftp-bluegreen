# In production, cron runs only on the primary server and moves uploaded
# files to S3. After a swap you move cron by hand with "primary_ftp disable"
# and "primary_ftp enable".
#
# Here the job is not inside the FTP servers at all. EventBridge Scheduler
# starts a short-lived container on a timer, and var.live_colour decides
# which colour's image it runs. Switching colour moves the job.

# --- Where the files go ----------------------------------------------------

resource "aws_s3_bucket" "sync" {
  bucket        = var.sync_bucket
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "sync" {
  bucket = aws_s3_bucket.sync.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "sync" {
  bucket = aws_s3_bucket.sync.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# --- The job ---------------------------------------------------------------

resource "aws_ecs_task_definition" "sync" {
  for_each = var.colours

  family                   = "${var.project}-sync-${each.key}"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = local.execution_role_arn
  task_role_arn            = "${local.role_prefix}-sync-task"

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  volume {
    name = "ftp-home"

    efs_volume_configuration {
      file_system_id     = aws_efs_file_system.home.id
      transit_encryption = "ENABLED"
    }
  }

  container_definitions = jsonencode([{
    name      = "sync"
    image     = local.image[each.key]
    essential = true
    command   = ["sync"]

    environment = [
      { name = "FTP_COLOUR", value = each.key },
      { name = "SYNC_BUCKET", value = aws_s3_bucket.sync.bucket },
      { name = "AWS_DEFAULT_REGION", value = var.region },
    ]

    mountPoints = [{ sourceVolume = "ftp-home", containerPath = "/srv/ftp" }]

    logConfiguration = local.log_configuration["sync"]
  }])
}

resource "aws_scheduler_schedule" "sync" {
  name                = "${var.project}-sync"
  description         = "Moves uploaded files to S3, from the live colour"
  schedule_expression = var.sync_schedule

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_ecs_cluster.main.arn
    role_arn = "${local.role_prefix}-scheduler"

    ecs_parameters {
      task_definition_arn = aws_ecs_task_definition.sync[var.live_colour].arn
      launch_type         = "FARGATE"

      network_configuration {
        subnets          = aws_subnet.public[*].id
        security_groups  = [aws_security_group.job.id]
        assign_public_ip = true
      }
    }

    retry_policy {
      maximum_retry_attempts = 0
    }
  }

  depends_on = [aws_efs_mount_target.home]
}

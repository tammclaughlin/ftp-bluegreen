data "aws_caller_identity" "current" {}

locals {
  # The roles were created by bootstrap/. Their names are built from the
  # project name, so the ARNs can be worked out without looking them up.
  role_prefix        = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.project}"
  execution_role_arn = "${local.role_prefix}-ecs-execution"
  task_role_arn      = "${local.role_prefix}-ecs-task"

  # Full image name for each colour, for example <registry>/ftplab:v1
  image = {
    for colour, cfg in var.colours :
    colour => "${aws_ecr_repository.ftp.repository_url}:${cfg.image_tag}"
  }

  # Settings every container shares.
  ftp_password_secret = [
    { name = "FTP_PASSWORD", valueFrom = aws_ssm_parameter.ftp_password.arn },
  ]

  log_configuration = {
    for stream in ["green", "blue", "sync", "smoke"] :
    stream => {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.ftp.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = stream
      }
    }
  }
}

resource "aws_ecs_cluster" "main" {
  name = var.project
}

resource "aws_cloudwatch_log_group" "ftp" {
  name              = "/ecs/${var.project}"
  retention_in_days = 7
}

# --- The FTP server: one task definition and one service per colour -------

resource "aws_ecs_task_definition" "ftp" {
  for_each = var.colours

  family                   = "${var.project}-${each.key}"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = local.execution_role_arn
  task_role_arn            = local.task_role_arn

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
    name      = "ftp"
    image     = local.image[each.key]
    essential = true
    command   = ["server"]

    portMappings = [{ containerPort = 21, protocol = "tcp" }]

    environment = [
      { name = "FTP_COLOUR", value = each.key },
      { name = "FTP_USER", value = var.ftp_user },
    ]
    secrets = local.ftp_password_secret

    mountPoints = [{ sourceVolume = "ftp-home", containerPath = "/srv/ftp" }]

    linuxParameters = { initProcessEnabled = true }

    healthCheck = {
      command     = ["CMD-SHELL", "pgrep -x vsftpd >/dev/null || exit 1"]
      interval    = 15
      timeout     = 5
      retries     = 3
      startPeriod = 20
    }

    logConfiguration = local.log_configuration[each.key]
  }])
}

resource "aws_ecs_service" "ftp" {
  for_each = var.colours

  name                   = "${var.project}-${each.key}"
  cluster                = aws_ecs_cluster.main.id
  task_definition        = aws_ecs_task_definition.ftp[each.key].arn
  desired_count          = each.value.desired_count
  launch_type            = "FARGATE"
  enable_execute_command = true

  network_configuration {
    subnets          = aws_subnet.public[*].id
    security_groups  = [aws_security_group.ftp.id]
    assign_public_ip = true
  }

  service_registries {
    registry_arn = aws_service_discovery_service.colour[each.key].arn
  }

  # The disk must be reachable before a container tries to mount it.
  depends_on = [aws_efs_mount_target.home]
}

# --- The smoke test: an FTP client you start by hand ----------------------

resource "aws_ecs_task_definition" "smoke" {
  family                   = "${var.project}-smoke"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = local.execution_role_arn
  task_role_arn            = local.task_role_arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([{
    name      = "smoke"
    image     = local.image[var.live_colour]
    essential = true
    command   = ["smoke-test"]

    environment = [
      { name = "FTP_HOST", value = "ftp.${var.dns_zone}" },
      { name = "FTP_USER", value = var.ftp_user },
    ]
    secrets = local.ftp_password_secret

    logConfiguration = local.log_configuration["smoke"]
  }])
}

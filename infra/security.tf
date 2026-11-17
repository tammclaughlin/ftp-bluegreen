# FTP servers: the same two rules as production's FTPInSecurityGroup, but
# open to the VPC only instead of to the internet.
resource "aws_security_group" "ftp" {
  name        = "${var.project}-ftp"
  description = "FTP servers: control and passive data ports, from inside the VPC"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "FTP control connection"
    from_port   = 21
    to_port     = 21
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  ingress {
    description = "FTP passive data connections"
    from_port   = 64000
    to_port     = 65000
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    description = "Anything out (pull the image, write logs, reach EFS)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Short-lived jobs (smoke test, sync): nothing in, anything out.
resource "aws_security_group" "job" {
  name        = "${var.project}-job"
  description = "Smoke test and sync jobs: outbound only"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "Anything out"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# The shared disk: NFS in, only from the containers that mount it.
resource "aws_security_group" "efs" {
  name        = "${var.project}-efs"
  description = "EFS: NFS from the FTP servers and the sync job"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "NFS"
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [aws_security_group.ftp.id, aws_security_group.job.id]
  }
}

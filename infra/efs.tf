# One disk shared by every container of both colours, holding the FTP home
# directories. It is what lets you switch colour without moving any files.
resource "aws_efs_file_system" "home" {
  encrypted = true

  tags = { Name = "${var.project}-home" }
}

# A mount target is the disk's network address inside one subnet.
# length() makes this follow the subnet count in network.tf automatically.
resource "aws_efs_mount_target" "home" {
  count = length(aws_subnet.public)

  file_system_id  = aws_efs_file_system.home.id
  subnet_id       = aws_subnet.public[count.index].id
  security_groups = [aws_security_group.efs.id]
}

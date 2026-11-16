variable "region" {
  description = "AWS region everything is created in"
  type        = string
  default     = "eu-west-2"
}

variable "project" {
  description = "Prefix used to name every resource"
  type        = string
  default     = "ftplab"
}

variable "vpc_cidr" {
  description = "IP address range of the VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "dns_zone" {
  description = "Private DNS zone that holds the ftp name clients use"
  type        = string
  default     = "ftplab.internal"
}

variable "discovery_zone" {
  description = "Private DNS zone where ECS registers the address of each running container"
  type        = string
  default     = "ftplab-sd.internal"
}

variable "ftp_user" {
  description = "Name of the test FTP account"
  type        = string
  default     = "tam1"
}

variable "colours" {
  description = "The two deployments: which image each runs and how many containers"
  type = map(object({
    image_tag     = string
    desired_count = number
  }))
}

variable "live_colour" {
  description = "The colour that receives traffic. Changing this is the blue/green switch"
  type        = string

  validation {
    condition     = contains(["green", "blue"], var.live_colour)
    error_message = "live_colour must be \"green\" or \"blue\"."
  }
}

variable "live_weight" {
  description = "DNS weight of the live colour. The other colour gets 0"
  type        = number
  default     = 250
}

variable "sync_bucket" {
  description = "S3 bucket the sync job moves uploaded files into (must match bootstrap)"
  type        = string
  default     = "tammclaughlin-ftplab-sync"
}

variable "sync_schedule" {
  description = "How often the sync job runs"
  type        = string
  default     = "rate(5 minutes)"
}

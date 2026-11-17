# --- Zone 1: the name clients use -----------------------------------------
# A private zone answers only inside the VPC it is attached to.

resource "aws_route53_zone" "private" {
  name = var.dns_zone

  vpc {
    vpc_id = aws_vpc.main.id
  }
}

# --- Zone 2: where the containers are right now ---------------------------
# Cloud Map ("service discovery") owns this zone. ECS adds an A record when a
# container starts and removes it when the container stops, giving
# green.ftplab-sd.internal and blue.ftplab-sd.internal.

resource "aws_service_discovery_private_dns_namespace" "tasks" {
  name = var.discovery_zone
  vpc  = aws_vpc.main.id
}

resource "aws_service_discovery_service" "colour" {
  for_each = var.colours

  name          = each.key
  force_destroy = true

  dns_config {
    namespace_id   = aws_service_discovery_private_dns_namespace.tasks.id
    routing_policy = "MULTIVALUE"

    dns_records {
      type = "A"
      ttl  = 10
    }
  }

  # Let ECS decide which containers are healthy enough to be listed.
  health_check_custom_config {}
}

# --- The weighted records: this is the blue/green switch ------------------
# Two records with the same name. Route 53 answers with one of them, chosen
# in proportion to the weights. 250 and 0 means "always the live colour".

resource "aws_route53_record" "ftp" {
  for_each = var.colours

  zone_id = aws_route53_zone.private.zone_id
  name    = "ftp.${var.dns_zone}"
  type    = "CNAME"
  ttl     = 30
  records = ["${each.key}.${var.discovery_zone}"]

  set_identifier = each.key

  weighted_routing_policy {
    weight = each.key == var.live_colour ? var.live_weight : 0
  }
}

# A PeerCloak customer relay: one instance of the relay image with an Elastic IP and a
# security group.

locals {
  tags = merge({ Name = "peercloak-relay-${var.name}" }, var.tags)

  serves_turn = contains(["relay", "both"], var.mode)
  hosts_exit  = contains(["exit", "both"], var.mode)

  ingress_rules = {
    turn_udp = { when = local.serves_turn, protocol = "udp", from = 3478, to = 3478, description = "TURN over UDP" }
    turn_tcp = { when = local.serves_turn, protocol = "tcp", from = 3478, to = 3478, description = "TURN over TCP" }
    # The ports turn-server relays on.
    turn_relay = { when = local.serves_turn, protocol = "udp", from = 49152, to = 65535, description = "TURN relay ports" }
    # The default ephemeral ports of Linux, which hold the sockets devices connect to
    # directly, and the WireGuard port 51820.
    exit_direct = { when = local.hosts_exit, protocol = "udp", from = 32768, to = 60999, description = "Direct connections to the exit node" }
  }

  instance_type = coalesce(var.instance_type, var.architecture == "arm64" ? "t4g.small" : "t3.small")
}

data "aws_ami" "relay" {
  count = var.ami_id == null ? 1 : 0

  most_recent = true
  owners      = var.image_owner_account_id == null ? null : [var.image_owner_account_id]

  filter {
    name   = "name"
    values = ["peercloak-relay-*-${var.architecture}-*"]
  }

  lifecycle {
    precondition {
      condition     = var.image_owner_account_id != null
      error_message = "Set ami_id, or image_owner_account_id to look the image up."
    }
  }
}

resource "aws_security_group" "this" {
  name_prefix = "peercloak-relay-${var.name}-"
  description = "PeerCloak relay ${var.name}"
  vpc_id      = var.vpc_id
  tags        = local.tags
}

resource "aws_vpc_security_group_ingress_rule" "relay" {
  for_each = { for key, rule in local.ingress_rules : key => rule if rule.when }

  security_group_id = aws_security_group.this.id
  description       = each.value.description
  ip_protocol       = each.value.protocol
  from_port         = each.value.from
  to_port           = each.value.to
  cidr_ipv4         = "0.0.0.0/0"
  tags              = local.tags
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  for_each = toset(var.allowed_ssh_cidrs)

  security_group_id = aws_security_group.this.id
  description       = "SSH"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = each.value
  tags              = local.tags
}

# A relay sends to devices on any address and port, and an exit node carries their
# traffic to the internet.
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.this.id
  description       = "All IPv4 traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
  tags              = local.tags
}

resource "aws_eip" "this" {
  domain = "vpc"
  tags   = local.tags
}

data "aws_partition" "current" {}

resource "aws_iam_role" "ssm" {
  count = var.enable_ssm ? 1 : 0

  name_prefix = substr("peercloak-relay-${var.name}-", 0, 38)
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
  tags = local.tags
}

resource "aws_iam_role_policy_attachment" "ssm" {
  count = var.enable_ssm ? 1 : 0

  role       = aws_iam_role.ssm[0].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm" {
  count = var.enable_ssm ? 1 : 0

  name_prefix = substr("peercloak-relay-${var.name}-", 0, 38)
  role        = aws_iam_role.ssm[0].name
  tags        = local.tags
}

resource "aws_instance" "this" {
  ami                    = var.ami_id != null ? var.ami_id : data.aws_ami.relay[0].id
  instance_type          = local.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.this.id]
  iam_instance_profile   = var.enable_ssm ? aws_iam_instance_profile.ssm[0].name : null
  # On, as by default: the exit node sends forwarded traffic from the instance's own
  # address.
  source_dest_check = true

  # public_ip makes the relay wait for the Elastic IP, so that it does not enroll
  # from the address it was launched with.
  user_data = templatefile("${path.module}/templates/user-data.yaml.tftpl", {
    enrollment = jsonencode({
      controller_url = var.controller_url
      token          = var.enrollment_token
      public_ip      = aws_eip.this.public_ip
    })
  })
  user_data_replace_on_change = false

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
    tags        = local.tags
  }

  tags = local.tags

  lifecycle {
    # Both are read when the instance is created, and again when it is replaced
    # (terraform apply -replace). Without this, publishing a new image would replace a
    # working relay with one that has no usable token, and a new token would stop and
    # start the instance to no effect: cloud-init writes the file once.
    ignore_changes = [ami, user_data]

    precondition {
      condition     = var.enrollment_token != ""
      error_message = "enrollment_token is required. On a relay that already exists, any earlier token of its will do: the value is only used to create an instance."
    }
  }

  depends_on = [aws_iam_role_policy_attachment.ssm]
}

# EC2 does not copy an instance's tags to its network interface.
resource "aws_ec2_tag" "network_interface" {
  for_each = local.tags

  resource_id = aws_instance.this.primary_network_interface_id
  key         = each.key
  value       = each.value
}

resource "aws_eip_association" "this" {
  instance_id   = aws_instance.this.id
  allocation_id = aws_eip.this.id
}

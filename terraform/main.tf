locals {
  ssh_enabled              = trimspace(var.allowed_ssh_cidr) != ""
  generated_key_dir        = "${path.module}/.ssh"
  ssm_client_config_name   = "/vpn/${var.vpn_name}/client-config"
  ssm_client_config_policy = "arn:aws:ssm:${var.aws_region}:*:parameter/vpn/${var.vpn_name}/client-config"
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

resource "tls_private_key" "ssh" {
  count     = var.ssh_public_key_path == "" ? 1 : 0
  algorithm = "ED25519"
}

resource "local_sensitive_file" "ssh_private_key" {
  count           = var.ssh_public_key_path == "" ? 1 : 0
  filename        = "${local.generated_key_dir}/openvpn-us-key"
  content         = tls_private_key.ssh[0].private_key_openssh
  file_permission = "0600"
}

resource "local_file" "ssh_public_key" {
  count           = var.ssh_public_key_path == "" ? 1 : 0
  filename        = "${local.generated_key_dir}/openvpn-us-key.pub"
  content         = tls_private_key.ssh[0].public_key_openssh
  file_permission = "0644"
}

resource "aws_key_pair" "vpn" {
  key_name   = "${var.vpn_name}-${var.aws_region}"
  public_key = var.ssh_public_key_path == "" ? tls_private_key.ssh[0].public_key_openssh : file(var.ssh_public_key_path)
}

resource "aws_security_group" "vpn" {
  name        = var.vpn_name
  description = "OpenVPN ingress and outbound internet access"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "OpenVPN"
    from_port   = var.vpn_port
    to_port     = var.vpn_port
    protocol    = "udp"
    cidr_blocks = [var.allowed_vpn_cidr]
  }

  dynamic "ingress" {
    for_each = local.ssh_enabled ? [var.allowed_ssh_cidr] : []

    content {
      description = "SSH"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = var.vpn_name
  }
}

resource "aws_iam_role" "vpn" {
  name = "${var.vpn_name}-${var.aws_region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = var.vpn_name
  }
}

resource "aws_iam_role_policy_attachment" "ssm_managed_instance" {
  role       = aws_iam_role.vpn.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "write_client_config" {
  name = "write-openvpn-client-config"
  role = aws_iam_role.vpn.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "ssm:PutParameter",
          "ssm:AddTagsToResource"
        ]
        Effect   = "Allow"
        Resource = local.ssm_client_config_policy
      }
    ]
  })
}

resource "aws_iam_instance_profile" "vpn" {
  name = "${var.vpn_name}-${var.aws_region}"
  role = aws_iam_role.vpn.name
}

resource "aws_eip" "vpn" {
  domain = "vpc"

  tags = {
    Name = var.vpn_name
  }
}

resource "aws_instance" "vpn" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default.ids[0]
  vpc_security_group_ids      = [aws_security_group.vpn.id]
  associate_public_ip_address = true
  key_name                    = aws_key_pair.vpn.key_name
  iam_instance_profile        = aws_iam_instance_profile.vpn.name
  source_dest_check           = false

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  credit_specification {
    cpu_credits = var.cpu_credits
  }

  root_block_device {
    volume_size           = 8
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  user_data_replace_on_change = false
  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    vpn_name               = var.vpn_name
    project_name           = var.project_name
    enviroment             = var.enviroment
    vpn_port               = var.vpn_port
    vpn_cidr               = var.vpn_cidr
    vpn_netmask            = var.vpn_netmask
    client_dns             = var.client_dns
    openvpn_tun_mtu        = var.openvpn_tun_mtu
    openvpn_mssfix         = var.openvpn_mssfix
    endpoint_ip            = aws_eip.vpn.public_ip
    ssm_client_config_name = local.ssm_client_config_name
  })

  tags = {
    Name = var.vpn_name
  }
}

resource "aws_eip_association" "vpn" {
  instance_id   = aws_instance.vpn.id
  allocation_id = aws_eip.vpn.id
}

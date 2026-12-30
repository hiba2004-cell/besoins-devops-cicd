terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = { source = "hashicorp/aws", version = ">= 5.0, < 7.0" }
  }
}

provider "aws" {
  region = var.region
  default_tags { tags = { Project = "besoins" } }
}

data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}
data "aws_availability_zones" "az" { state = "available" }

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
}
resource "aws_internet_gateway" "gw" { vpc_id = aws_vpc.main.id }
resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = data.aws_availability_zones.az.names[0]
}
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
}
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "ci" {
  name   = "besoins-ci"
  vpc_id = aws_vpc.main.id
  dynamic "ingress" {
    for_each = [22, 8080, 9000]
    content {
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = [var.admin_cidr]
    }
  }
  # Webhook GitHub (plages publiées par https://api.github.com/meta)
  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = var.github_hook_cidrs
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "k3s" {
  name   = "besoins-k3s"
  vpc_id = aws_vpc.main.id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  ingress {
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  ingress {
    from_port       = 6443
    to_port         = 6443
    protocol        = "tcp"
    cidr_blocks = ["${aws_eip.node["ci"].public_ip}/32"]
    description = "Jenkins"
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_ecr_repository" "app" {
  name         = "besoins"
  force_delete = true
  image_scanning_configuration { scan_on_push = true }
}

resource "aws_iam_role" "node" {
  for_each = { ci = "AmazonEC2ContainerRegistryPowerUser", k3s = "AmazonEC2ContainerRegistryReadOnly" }
  name     = "besoins-${each.key}"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "ec2.amazonaws.com" } }]
  })
}
resource "aws_iam_role_policy_attachment" "ecr" {
  for_each   = { ci = "AmazonEC2ContainerRegistryPowerUser", k3s = "AmazonEC2ContainerRegistryReadOnly" }
  role       = aws_iam_role.node[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/${each.value}"
}
resource "aws_iam_instance_profile" "node" {
  for_each = aws_iam_role.node
  name     = "besoins-${each.key}"
  role     = each.value.name
}

resource "aws_eip" "node" {
  for_each = toset(["ci", "k3s"])
  domain   = "vpc"
}

locals {
  nodes = {
    ci  = { type = "t3.large", sg = aws_security_group.ci.id, data = file("${path.module}/ci.sh") }
    k3s = { type = "t3.large", sg = aws_security_group.k3s.id, data = templatefile("${path.module}/k3s.sh", { public_ip = aws_eip.node["k3s"].public_ip }) }
  }
}

resource "aws_instance" "node" {
  for_each               = local.nodes
  ami                    = data.aws_ssm_parameter.ubuntu.value
  instance_type          = each.value.type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [each.value.sg]
  iam_instance_profile   = aws_iam_instance_profile.node[each.key].name
  key_name               = var.key_name
  user_data              = each.value.data
  # IP temporaire pour que le script de démarrage ait Internet avant l'association de l'EIP
  associate_public_ip_address = true
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
  root_block_device {
    volume_size = 40
    volume_type = "gp3"
    encrypted   = true
  }
  lifecycle { ignore_changes = [ami] }
  tags       = { Name = "besoins-${each.key}" }
  depends_on = [aws_route_table_association.public]
}

resource "aws_eip_association" "node" {
  for_each      = aws_instance.node
  instance_id   = each.value.id
  allocation_id = aws_eip.node[each.key].id
}

output "jenkins_url" { value = "http://${aws_eip.node["ci"].public_ip}:8080" }
output "sonarqube_url" { value = "http://${aws_eip.node["ci"].public_ip}:9000" }
output "application_url" { value = "http://${aws_eip.node["k3s"].public_ip}/besoins/login.php" }
output "k3s_ip" { value = aws_eip.node["k3s"].public_ip }
output "ecr_url" { value = aws_ecr_repository.app.repository_url }

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

resource "aws_vpc" "project" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "project-3-vpc" }
}

resource "aws_subnet" "public" {
  for_each = {
    ci      = { cidr = var.ci_subnet_cidr, az = var.ci_availability_zone }
    cluster = { cidr = var.cluster_subnet_cidr, az = var.cluster_availability_zone }
  }
  vpc_id                  = aws_vpc.project.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = true
  tags                    = { Name = "project-3-${each.key}-public-subnet" }
}

resource "aws_internet_gateway" "project" {
  vpc_id = aws_vpc.project.id
  tags   = { Name = "project-3-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.project.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.project.id
  }
  tags = { Name = "project-3-public-routes" }
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_key_pair" "admin" {
  key_name   = "project-3-admin"
  public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
}

resource "aws_security_group" "host" {
  for_each    = toset(["controller", "agent", "cluster"])
  name_prefix = "project-3-${each.key}-"
  description = "Project 3 ${each.key} hosts"
  vpc_id      = aws_vpc.project.id
  tags        = { Name = "project-3-${each.key}-sg" }
}

resource "aws_vpc_security_group_egress_rule" "internet" {
  for_each          = aws_security_group.host
  security_group_id = each.value.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "Package repositories, GitHub and container registries"
}

resource "aws_vpc_security_group_ingress_rule" "admin_ssh" {
  for_each          = aws_security_group.host
  security_group_id = each.value.id
  cidr_ipv4         = var.admin_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  description       = "Administration from your public IP only"
}

resource "aws_vpc_security_group_ingress_rule" "jenkins_ui" {
  security_group_id = aws_security_group.host["controller"].id
  cidr_ipv4         = var.admin_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
}

resource "aws_vpc_security_group_ingress_rule" "agent_ssh" {
  security_group_id            = aws_security_group.host["agent"].id
  referenced_security_group_id = aws_security_group.host["controller"].id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  description                  = "Controller launches build agent over private IP"
}

resource "aws_vpc_security_group_ingress_rule" "deploy_ssh" {
  security_group_id            = aws_security_group.host["cluster"].id
  referenced_security_group_id = aws_security_group.host["agent"].id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  description                  = "Build agent publishes deployment over SSH"
}

resource "aws_vpc_security_group_ingress_rule" "cluster_internal" {
  security_group_id            = aws_security_group.host["cluster"].id
  referenced_security_group_id = aws_security_group.host["cluster"].id
  ip_protocol                  = "-1"
  description                  = "API, kubelet, etcd and CNI traffic between cluster nodes only"
}

resource "aws_vpc_security_group_ingress_rule" "nodeport" {
  security_group_id = aws_security_group.host["cluster"].id
  cidr_ipv4         = var.admin_cidr
  ip_protocol       = "tcp"
  from_port         = 31028
  to_port           = 31028
  description       = "Application test access from your public IP only"
}

locals {
  hosts = {
    jenkins-controller = { type = "t3.micro", group = "controller", subnet = "ci", name = "jenkins-controller" }
    jenkins-agent      = { type = "t3.micro", group = "agent", subnet = "ci", name = "docker-agent" }
    kmaster-node       = { type = "t3.small", group = "cluster", subnet = "cluster", name = "kube-master" }
    worker-node1       = { type = "t3.small", group = "cluster", subnet = "cluster", name = "kube-wn-1" }
    worker-node2       = { type = "t3.small", group = "cluster", subnet = "cluster", name = "kube-wn-2" }
  }
}

resource "aws_instance" "host" {
  for_each                    = local.hosts
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = each.value.type
  key_name                    = aws_key_pair.admin.key_name
  subnet_id                   = aws_subnet.public[each.value.subnet].id
  availability_zone           = aws_subnet.public[each.value.subnet].availability_zone
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.host[each.value.group].id]
  metadata_options {
    http_tokens = "required"
  }
  root_block_device {
    volume_type           = "gp3"
    volume_size           = 30
    encrypted             = true
    delete_on_termination = true
  }
  tags       = { Name = each.value.name }
  depends_on = [aws_route_table_association.public]
}

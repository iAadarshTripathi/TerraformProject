resource "aws_security_group" "app_sg" {
  name        = "cloudnova-app-sg"
  description = "Allow HTTP application traffic and restricted SSH access"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP access to Flask application via Nginx"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH access strictly from AWS EC2 Instance Connect service range (closed to public internet)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.ec2_instance_connect_cidr]
  }

  dynamic "ingress" {
    for_each = var.ssh_allowed_ip != "" ? [var.ssh_allowed_ip] : []
    content {
      description = "Optional direct SSH access restricted to administrator IP"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  egress {
    description = "Allow outbound traffic for OS updates and CloudWatch API calls"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "cloudnova-app-sg"
  }
}

resource "aws_key_pair" "deployer" {
  count      = var.ssh_public_key != "" ? 1 : 0
  key_name   = "cloudnova-deployer-key"
  public_key = var.ssh_public_key

  tags = {
    Name = "cloudnova-deployer-key"
  }
}

resource "aws_instance" "app" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default.ids[0]
  vpc_security_group_ids      = [aws_security_group.app_sg.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_profile.name
  key_name                    = var.ssh_public_key != "" ? aws_key_pair.deployer[0].key_name : null
  associate_public_ip_address = true
  user_data_replace_on_change = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  user_data = templatefile("${path.module}/scripts/user_data.sh", {
    app_py_b64       = base64encode(file("${path.module}/app/app.py"))
    requirements_b64 = base64encode(file("${path.module}/app/requirements.txt"))
    cw_agent_b64     = base64encode(file("${path.module}/config/cloudwatch-agent.json"))
  })

  depends_on = [
    aws_cloudwatch_log_group.app,
    aws_cloudwatch_log_group.system,
    aws_iam_role_policy.cloudwatch_agent
  ]

  tags = {
    Name = "cloudnova-app-server"
  }
}

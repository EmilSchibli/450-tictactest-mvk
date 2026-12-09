data "aws_vpc" "default" {
  default = true
}

data "aws_internet_gateway" "default" {
  filter {
    name   = "attachment.vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

data "aws_route_table" "main" {
  vpc_id = data.aws_vpc.default.id

  filter {
    name   = "association.main"
    values = ["true"]
  }
}

# Die Default-Route 0.0.0.0/0 wird von staging und prod geteilt und darf bei
# tofu destroy auf staging nicht fuer prod geloescht werden.
resource "terraform_data" "ensure_public_route" {
  input = {
    route_table_id = data.aws_route_table.main.id
    gateway_id     = data.aws_internet_gateway.default.id
    region         = var.aws_region
  }

  provisioner "local-exec" {
    when        = create
    interpreter = ["bash", "-c"]
    command     = "aws ec2 create-route --route-table-id ${self.input.route_table_id} --destination-cidr-block 0.0.0.0/0 --gateway-id ${self.input.gateway_id} --region ${self.input.region} 2>/dev/null || true"
  }
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

resource "aws_security_group" "web" {
  name_prefix = coalesce(var.security_group_name_prefix, "tictactest-${var.environment}-")
  description = var.allow_ssh ? "SSH nur von der eigenen Adresse, Spiel und Version aus dem Browser" : "Nur Spiel und Version aus dem Browser (kein SSH)"
  vpc_id      = data.aws_vpc.default.id

  dynamic "ingress" {
    for_each = var.allow_ssh ? [1] : []
    content {
      description = "SSH fuer Deploy und Fehlersuche, nur von ssh_cidr"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [var.ssh_cidr]
    }
  }

  ingress {
    description = "ttyd. Der Browser des Spielers oeffnet das Terminal direkt"
    from_port   = 7681
    to_port     = 7681
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Versionsabfrage. Frontend und spaeter die Pipeline rufen sie auf"
    from_port   = 7682
    to_port     = 7682
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTPS: Corretto, ttyd, S3 und SSM"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "DNS"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "tictactest-${var.environment}"
    Environment = var.environment
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_eip" "web" {
  domain = "vpc"

  tags = {
    Name        = "tictactest-${var.environment}"
    Environment = var.environment
  }
}

resource "aws_eip_association" "web" {
  instance_id   = aws_instance.web.id
  allocation_id = aws_eip.web.id
}

resource "aws_security_group" "osrm_security_group" {
  name        = "self_route_osrm_security_group"
  description = "Allows the routing API port from allowed_cidr"

  vpc_id = aws_vpc.self_route_vpc.id

  ingress {
    from_port   = 5000
    to_port     = 5000
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
    description = "OSRM routing API"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name = "SelfRouteSecurityGroup"
  }
} 
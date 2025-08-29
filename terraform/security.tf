
resource "aws_security_group" "bastion_sg" {
  vpc_id = aws_vpc.main.id
  name   = "bastion-sg"


  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    # cidr_blocks = ["203.130.22.162/32"] # Get your public IP using: curl ifconfig.me
    cidr_blocks = ["0.0.0.0/0"]  
  }


  # Port 80 allows HTTP traffic for web access
  # This is needed for the Nginx reverse proxy on the bastion host
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  
  }


  # Protocol "-1" means all protocols (TCP, UDP, ICMP)
  # Ports 0-0 means all ports

  # This is necessary for the bastion host to:
  # - Download packages and updates
  # - Access AWS services
  # - Forward traffic to private instances
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}



resource "aws_security_group" "app_sg" {
  vpc_id = aws_vpc.main.id
  name   = "app-sg"

  # Port 22 allows SSH connections, but ONLY from the bastion host

  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]  # Only bastion can SSH to app server
  }

  # Jenkins Access Rule (Bastion Only)

  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]  # Only bastion can access Jenkins
  }

  # SonarQube Access Rule (Bastion Only)
  ingress {
    from_port       = 9000
    to_port         = 9000
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]  # Only bastion can access SonarQube
  }

  # Grafana Access Rule (Bastion Only)
  ingress {
    from_port       = 3000
    to_port         = 3000
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]  # Only bastion can access Grafana
  }

  # Protocol "-1" means all protocols (TCP, UDP, ICMP)
  # Ports 0-0 means all ports
  # cidr_blocks = ["0.0.0.0/0"] allows outbound traffic to anywhere
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

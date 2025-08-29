data "aws_ami" "ubuntu" {
  # DESCRIPTION: Retrieves the latest Ubuntu AMI dynamically
  # Reasoning: Ensures EC2 instances always use a secure and up-to-date OS image

  most_recent = true
  # Always fetches the newest matching AMI

  owners = ["099720109477"]
  # Canonical's official AWS account—ensures authenticity and trust

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
    # Targets Ubuntu 22.04 LTS ("jammy") HVM SSD images
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
    # Ensures compatibility with modern instance types
  }
}

resource "aws_instance" "bastion" {
  ami = data.aws_ami.ubuntu.id
  
  instance_type = "t3.small"
  
  # Place in public subnet for internet accessibility
  # This allows external users to connect to the bastion host
  subnet_id = aws_subnet.public.id
  
  # Apply bastion security group
  # This controls which ports are open and accessible
  vpc_security_group_ids = [aws_security_group.bastion_sg.id]
  
  # SSH key pair for authentication
  key_name = "ec2-lab"

  tags = {
    Name = "lab-bastion"
  }
}

resource "aws_instance" "app" {
  ami = data.aws_ami.ubuntu.id
  

  instance_type = "m7i-flex.large"
  
  # Place in private subnet for security
  # This prevents direct internet access while allowing outbound connections via NAT Gateway
  subnet_id = aws_subnet.private.id
  
  vpc_security_group_ids = [aws_security_group.app_sg.id]
  
  # SSH key pair for authentication
  key_name = "ec2-lab"

  tags = {
    Name = "lab-app"
  }
}

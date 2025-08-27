# Bastion host in public subnet
resource "aws_instance" "bastion" {
  ami           = "ami-0c4fc5dcabc9df21d"
  instance_type = "t3.micro"
  subnet_id     = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.bastion_sg.id]
  key_name = "ec2-lab"   # Replace with your AWS keypair name

  tags = {
    Name = "lab-bastion"
  }
}

# App server in private subnet
resource "aws_instance" "app" {
  ami           = "ami-0c4fc5dcabc9df21d" 
  instance_type = "t3.micro"
  subnet_id     = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.app_sg.id]
  key_name = "ec2-lab"

  tags = {
    Name = "lab-app"
  }
}

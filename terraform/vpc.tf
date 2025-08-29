# A Virtual Private Cloud (VPC) is a logically isolated section of AWS cloud
# where you can launch AWS resources in a virtual network that you define

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  
  enable_dns_support = true
  
  # automatic assignment of public DNS hostnames to instances
  enable_dns_hostnames = true

  tags = {
    Name = "lab-vpc"
  }
}


# Public subnets are directly accessible from the internet
# They have a route table that routes traffic to an Internet Gateway

resource "aws_subnet" "public" {
  vpc_id = aws_vpc.main.id
  
  # 10.0.1.0/24 provides (2^8) subset of the VPC CIDR (10.0.0.0/16)
  cidr_block = "10.0.1.0/24"
  
  # Availability Zone ensures high availability
  availability_zone = "eu-north-1a"
  
  # automatically assigns public IP addresses
  # bastion host to be accessible from the internet
  map_public_ip_on_launch = true

  tags = {
    Name = "lab-public-subnet"
  }
}

# NOT directly accessible from the internet
# They route internet traffic through a NAT Gateway for security

resource "aws_subnet" "private" {
  vpc_id = aws_vpc.main.id
  
  # This is separate from the public subnet to ensure network isolation
  cidr_block = "10.0.2.0/24"
  
  availability_zone = "eu-north-1b"
  
  # Map_public_ip_on_launch is false by default for private subnets
  # This ensures instances in private subnet don't get public IPs

  tags = {
    Name = "lab-private-subnet"
  }
}

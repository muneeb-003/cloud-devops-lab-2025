# An Internet Gateway provides a target in your VPC route tables for internet-routable traffic
# It enables communication between instances in your VPC and the internet

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "lab-igw"
  }
}

# Elastic IPs are static, public IPv4 addresses 

resource "aws_eip" "nat_eip" {
  # This is required for NAT Gateway association
  domain = "vpc"

  tags = {
    Name = "lab-nat-eip"
  }
}

#private subnets to connect to the internet

resource "aws_nat_gateway" "nat" {
  
  allocation_id = aws_eip.nat_eip.id
  
  # subnet_id places the NAT Gateway in the public subnet
  # This is required because NAT Gateway needs internet access
  subnet_id = aws_subnet.public.id

  tags = {
    Name = "lab-nat"
  }
}


# Public route table routes traffic from public subnet to the internet
# Instances in public subnet can have public IPs and direct internet access

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # Default route (0.0.0.0/0) sends all internet traffic to Internet Gateway
  # This enables instances in public subnet to access the internet directly
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "lab-public-rt"
  }
}

# Associate public subnet with public route table
# ===============================================
# This ensures that instances in the public subnet use the public route table
# and can access the internet through the Internet Gateway

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Private Route Table Configuration
# =================================
# Private route table routes traffic from private subnet through NAT Gateway
# This allows private instances to access internet while maintaining security

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  # Default route (0.0.0.0/0) sends all internet traffic to NAT Gateway
  # NAT Gateway then forwards traffic to internet using its public IP
  # Private instances can initiate outbound connections but can't receive inbound
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "lab-private-rt"
  }
}

# Associate private subnet with private route table
# ================================================
# This ensures that instances in the private subnet use the private route table
# and access internet through NAT Gateway instead of directly

resource "aws_route_table_association" "private_assoc" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

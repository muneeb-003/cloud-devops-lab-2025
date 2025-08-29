# IAM (Identity and Access Management) Configuration
# =================================================
# IAM controls who can access what AWS resources and services


# EC2 Instance Role
# =================
# An IAM role is a collection of permissions that can be attached to AWS resources
# EC2 instances can assume this role to get temporary credentials for AWS API calls

resource "aws_iam_role" "ec2_role" {
  name = "ec2-role"

  # Assume Role Policy (Trust Policy)
  # ==================================
  # This policy defines which AWS services can assume this role
  # Only EC2 instances can use this role (not users or other services)
  assume_role_policy = jsonencode({
    Version = "2012-10-17",  # Policy language version
    Statement = [{
      Effect = "Allow",       
      Principal = { 
        Service = "ec2.amazonaws.com"  
      },
      Action = "sts:AssumeRole"  
    }]
  })
}


resource "aws_iam_policy" "ec2_policy" {
  name        = "ec2-policy"
  description = "Allow EC2 to access S3 and CloudWatch"

 
  # - S3: Storing logs, artifacts, backups, and configuration files
  # - CloudWatch: Monitoring, logging, and metrics collection
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect   = "Allow",
      Action   = ["s3:*", "cloudwatch:*"],
      Resource = "*" #applies to all
    }]
  })
}

# Without this attachment, the role won't have any permissions

resource "aws_iam_role_policy_attachment" "ec2_policy_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.ec2_policy.arn
}

# Instance Profile
# It allows EC2 instances to pass the role to the instance when it launches

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "ec2-profile"
  role = aws_iam_role.ec2_role.name 
}


# How This Works in Practice:
# ===========================
# 1. EC2 instance launches with the instance profile
# 2. AWS automatically provides temporary credentials to the instance
# 3. Applications on the instance can use these credentials to access S3/CloudWatch
# 4. Credentials are automatically rotated every few hours
# 5. No need to store or manage long-term access keys
# 6. Permissions can be updated by modifying the policy, not the instance

# Use Cases for S3 and CloudWatch Access:
# =======================================
# S3 Access:
# - Store application logs and backups
# - Store Jenkins artifacts and build outputs
# - Store configuration files and templates
# - Store monitoring data and reports

# CloudWatch Access:
# - Send custom metrics from applications
# - Create and manage alarms
# - Store application logs
# - Monitor resource utilization
# - Set up automated responses to events

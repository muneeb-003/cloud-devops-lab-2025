# AWS Systems Manager (SSM) Parameter Store Configuration
# ======================================================
# SSM Parameter Store provides secure, hierarchical storage for configuration data
# and secrets management. This is more secure than hardcoding credentials in code.


resource "random_password" "jenkins_password" {
  length  = 16        # 16 characters provides strong security
  special = true      # Include special characters (!@#$%^&*)
  
}

# Store the Jenkins admin username in SSM Parameter Store
# This allows easy management and updates without code changes

resource "aws_ssm_parameter" "jenkins_user" {
  name  = "/jenkins/user"     
  type  = "String"            # Plain text parameter (not encrypted)
  value = "admin"             

  
  # Why Store Username in SSM:
  # - Centralized configuration management
  # - Easy to update across all environments
  # - Version control and audit trail
  # - No hardcoded values in infrastructure code
}


resource "aws_ssm_parameter" "jenkins_password" {
  name   = "/jenkins/password"                
  type   = "SecureString"                         # Encrypted parameter type
  value  = random_password.jenkins_password.result 
  

}

# SSM Parameter Store Architecture Benefits:
# =========================================
# 1. Security:
#    - No hardcoded credentials in code
#    - Encryption at rest and in transit
#    - IAM-based access control
#    - Audit trail for all parameter access
#
# 2. Management:
#    - Centralized configuration storage
#    - Easy updates across environments
#    - Version control and history
#    - Environment-specific values
#
# 3. Integration:
#    - Native AWS service integration
#    - Ansible lookup plugin support
#    - CLI and SDK access
#    - CloudFormation/Terraform support

# How This Works with Ansible:
# ============================
# In your Ansible playbooks, you can access these parameters using:
# - jenkins_user_ssm: "/jenkins/user"
# - jenkins_password_ssm: "/jenkins/password"
#
# Ansible will:
# 1. Connect to AWS using configured credentials
# 2. Retrieve the parameter values from SSM
# 3. Automatically decrypt SecureString parameters
# 4. Use the values in your configuration

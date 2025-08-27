# Generate a random password for Jenkins
resource "random_password" "jenkins_password" {
  length  = 16
  special = true
}

# Store Jenkins username (plain string)
resource "aws_ssm_parameter" "jenkins_user" {
  name  = "/jenkins/user"
  type  = "String"
  value = "admin"   # Or whatever username you want
}

# Store Jenkins password (encrypted SecureString)
resource "aws_ssm_parameter" "jenkins_password" {
  name   = "/jenkins/password"
  type   = "SecureString"
  value  = random_password.jenkins_password.result
}

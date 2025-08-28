# DevOps Lab 2025 - Ansible Infrastructure Automation

## Table of Contents
1. [Project Overview](#project-overview)
2. [Architecture & Design](#architecture--design)
3. [Prerequisites & Setup](#prerequisites--setup)
4. [Ansible Concepts & Implementation](#ansible-concepts--implementation)
5. [Infrastructure Components](#infrastructure-components)
6. [Security Implementation](#security-implementation)
7. [Monitoring & Observability](#monitoring--observability)
8. [CI/CD Pipeline](#cicd-pipeline)
9. [Troubleshooting](#troubleshooting)
10. [Viva Preparation](#viva-preparation)

## Project Overview

This project demonstrates a complete DevOps infrastructure using Ansible for automation, featuring:
- **Infrastructure as Code (IaC)** with Terraform and Ansible
- **Multi-tier architecture** with bastion host and application servers
- **Containerized services** using Docker and Docker Compose
- **CI/CD pipeline** with Jenkins, SonarQube, and monitoring tools
- **Security hardening** with UFW firewall and SSH configuration
- **Monitoring stack** with Prometheus and Grafana
- **Reverse proxy** with Nginx for service routing

## Architecture & Design

### Network Architecture
```
Internet → Bastion Host (Public) → App Server (Private)
    ↓              ↓                    ↓
  13.60.60.66   10.0.2.79        10.0.2.79
  Ports: 22,80,443                Ports: 22,8080,9000,3000,9090
```

### Service Architecture
```
Nginx (Bastion) → Reverse Proxy
    ↓
├── /jenkins → Jenkins:8080
├── /sonar → SonarQube:9000  
├── /grafana → Grafana:3000
└── /graph → Prometheus:9090
```

### Why This Architecture?

1. **Security**: Bastion host acts as a single entry point, limiting direct access to private resources
2. **Scalability**: Services are containerized and can be easily scaled horizontally
3. **Maintainability**: Infrastructure as code allows version control and repeatable deployments
4. **Monitoring**: Centralized monitoring with Prometheus and Grafana
5. **CI/CD**: Jenkins provides automation capabilities for continuous integration/deployment

## Prerequisites & Setup

### Required Tools
- **Ansible**: 2.9+ (for automation)
- **Terraform**: 1.0+ (for infrastructure provisioning)
- **AWS CLI**: Configured with appropriate permissions
- **SSH Key**: `~/.ssh/ec2-lab` for EC2 access

### AWS Resources
- **VPC**: Custom network with public/private subnets
- **EC2 Instances**: Bastion (public) + App server (private)
- **Security Groups**: Restrictive access policies
- **IAM Roles**: For SSM Parameter Store access

## Ansible Concepts & Implementation

### What is Ansible?

Ansible is an **agentless automation tool** that uses SSH to connect to remote servers and execute tasks. It's declarative, meaning you describe the desired state rather than writing procedural scripts.

### Key Ansible Concepts

#### 1. **Inventory** (`inventory/hosts.ini`)
```ini
[bastion]
bastion1 ansible_host=13.60.60.66 ansible_user=ubuntu

[app]
app1 ansible_host=10.0.2.79 ansible_user=ubuntu 
    ansible_ssh_common_args='-o ProxyJump=ubuntu@13.60.60.66'
```

**Why ProxyJump?**
- App server is in private subnet, not directly accessible from internet
- ProxyJump creates SSH tunnel through bastion host
- Enables Ansible to reach private instances securely

#### 2. **Playbooks** (`playbooks/site.yml`)
Playbooks are YAML files that define automation workflows:

```yaml
- name: Configure bastion host
  hosts: bastion
  become: true  # Run tasks with sudo privileges
  roles:
    - common      # Basic system configuration
    - docker      # Docker installation
    - security    # Firewall configuration
    - nginx       # Reverse proxy setup
```

**Why `become: true`?**
- Many tasks require root privileges (package installation, service management)
- Ansible uses sudo to escalate privileges temporarily
- More secure than running entire playbook as root

#### 3. **Roles** (Organized in `roles/` directory)
Roles organize related tasks into reusable modules:

**Common Role** (`roles/common/`):
- User management (create devops user)
- SSH configuration (disable root login, enable key-based auth)
- Basic package installation
- Jenkins credentials setup

**Docker Role** (`roles/docker/`):
- Docker Engine installation
- Docker Compose setup
- User group configuration

**Security Role** (`roles/security/`):
- UFW firewall configuration
- Port-specific access rules
- Bastion vs App server differentiation

**Nginx Role** (`roles/nginx/`):
- Nginx installation and configuration
- Reverse proxy setup for services
- Template-based configuration

**Stack Role** (`roles/stack/`):
- Docker Compose deployment
- Service orchestration
- Volume management

### Ansible Configuration (`ansible.cfg`)

```ini
[defaults]
inventory = ./inventory/hosts.ini
roles_path = ./roles
host_key_checking = False  # Skip SSH host key verification
timeout = 30               # Connection timeout
interpreter_python = auto_silent  # Python interpreter detection

[ssh_connection]
pipelining = True          # Enable SSH pipelining for performance
```

**Why `host_key_checking = False`?**
- EC2 instances have dynamic IPs
- Host keys change frequently
- Reduces connection issues in cloud environments

## Infrastructure Components

### 1. **Docker & Docker Compose**

#### Docker Installation Process
```yaml
# roles/docker/tasks/main.yml
- name: Add Docker's official GPG key
  shell: |
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
```

**Why GPG Key?**
- Ensures package authenticity
- Prevents man-in-the-middle attacks
- Required for official Docker repositories

#### Docker Compose Setup
```yaml
- name: Download Docker Compose plugin
  get_url:
    url: https://github.com/docker/compose/releases/download/v2.27.1/docker-compose-linux-x86_64
    dest: /usr/local/lib/docker/cli-plugins/docker-compose
    mode: '0755'
```

**Why Plugin Approach?**
- Integrates with `docker` command
- Better version management
- Consistent with Docker CLI

### 2. **Jenkins Configuration**

#### Jenkins Container Setup
```yaml
# docker-compose.yml.j2
jenkins:
  image: jenkins/jenkins:lts
  environment:
    - JENKINS_OPTS=--prefix=/jenkins  # URL path prefix
  volumes:
    - jenkins_data:/var/jenkins_home  # Persistent storage
  ports:
    - "8080:8080"
```

**Why `--prefix=/jenkins`?**
- Enables reverse proxy routing
- Multiple services can share same domain
- Clean URL structure

#### Jenkins Credentials Management
```yaml
# roles/common/tasks/main.yml
- name: Fetch Jenkins credentials from SSM
  copy:
    dest: "/etc/jenkins/credentials.env"
    content: |
      JENKINS_USER={{ lookup('aws_ssm', jenkins_user_ssm, region=region) }}
      JENKINS_PASSWORD={{ lookup('aws_ssm', jenkins_password_ssm, region=region, decrypt=True) }}
```

**Why SSM Parameter Store?**
- **Security**: No hardcoded credentials in code
- **Centralized**: Single source of truth for secrets
- **Audit Trail**: Track who accessed what and when
- **Encryption**: Automatic encryption at rest

### 3. **SonarQube + PostgreSQL**

#### Database Configuration
```yaml
postgres:
  image: postgres:15
  environment:
    POSTGRES_USER: sonar
    POSTGRES_PASSWORD: "{{ sonar_db_password }}"
    POSTGRES_DB: sonar
  volumes:
    - postgres_data:/var/lib/postgresql/data
```

**Why PostgreSQL?**
- **Reliability**: ACID compliance for code quality data
- **Performance**: Optimized for read-heavy workloads
- **Scalability**: Can handle large codebases
- **Community**: Extensive ecosystem and support

#### SonarQube Integration
```yaml
sonarqube:
  image: sonarqube:latest
  environment:
    - SONAR_JDBC_URL=jdbc:postgresql://postgres:5432/sonar
    - SONAR_WEB_CONTEXT=/sonar
  depends_on:
    - postgres
```

**Why `depends_on`?**
- Ensures database is ready before starting SonarQube
- Prevents connection errors during startup
- Docker Compose dependency management

### 4. **Prometheus + Grafana**

#### Prometheus Configuration
```yaml
# prometheus.yml.j2
scrape_configs:
  - job_name: 'jenkins'
    static_configs:
      - targets: ['jenkins:8080']
    metrics_path: /prometheus

  - job_name: 'postgres'
    static_configs:
      - targets: ['postgres:5432']
```

**Why Metrics Collection?**
- **Monitoring**: Track application performance
- **Alerting**: Proactive issue detection
- **Capacity Planning**: Resource utilization trends
- **Troubleshooting**: Historical data analysis

#### Grafana Dashboard
```yaml
grafana:
  image: grafana/grafana:latest
  environment:
    - GF_SERVER_SERVE_FROM_SUB_PATH=true
    - GF_SERVER_ROOT_URL=%(protocol)s://{{ bastion_public_ip }}/grafana
```

**Why Sub-path Configuration?**
- Enables reverse proxy routing
- Consistent URL structure
- Single domain for all services

### 5. **Nginx Reverse Proxy**

#### Configuration Template
```nginx
# nginx.conf.j2
location /jenkins/ {
    proxy_pass http://{{ app_private_ip }}:8080/jenkins/;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
}
```

**Why Reverse Proxy?**
- **Single Entry Point**: One domain for all services
- **SSL Termination**: Centralized SSL management
- **Load Balancing**: Can distribute traffic across multiple instances
- **Security**: Hide internal service details

**Why Proxy Headers?**
- **Host**: Preserves original request hostname
- **X-Real-IP**: Passes client's real IP address
- **X-Forwarded-For**: Maintains request chain for logging

## Security Implementation

### 1. **UFW Firewall Configuration**

#### Bastion Host Rules
```yaml
# roles/security/tasks/main.yml
- name: Allow SSH on bastion
  community.general.ufw:
    rule: limit          # Rate limiting
    port: "22"
    proto: tcp

- name: Allow HTTP/HTTPS on bastion
  community.general.ufw:
    rule: allow
    port: "{{ item }}"
    proto: tcp
  with_items: [80, 443]
```

**Why Rate Limiting for SSH?**
- Prevents brute force attacks
- Limits connection attempts per time period
- Protects against automated scanning

#### App Server Rules
```yaml
- name: Allow SSH on app (only from bastion)
  community.general.ufw:
    rule: allow
    port: "22"
    proto: tcp
    src: "{{ hostvars[groups['bastion'][0]].ansible_host }}"
```

**Why Source IP Restriction?**
- Only bastion host can SSH to app server
- Follows principle of least privilege
- Reduces attack surface

### 2. **SSH Security Hardening**

```yaml
# roles/common/tasks/main.yml
- name: Disable root SSH login safely
  ansible.builtin.lineinfile:
    path: /etc/ssh/sshd_config
    regexp: '^PermitRootLogin'
    line: 'PermitRootLogin no'

- name: Ensure PubkeyAuthentication on
  ansible.builtin.lineinfile:
    path: /etc/ssh/sshd_config
    regexp: '^PubkeyAuthentication'
    line: 'PubkeyAuthentication yes'

- name: Ensure PasswordAuthentication off
  ansible.builtin.lineinfile:
    path: /etc/ssh/sshd_config
    regexp: '^PasswordAuthentication'
    line: 'PasswordAuthentication no'
```

**Why These SSH Settings?**
- **No Root Login**: Prevents direct root access
- **Key-based Auth**: More secure than passwords
- **No Password Auth**: Eliminates password-based attacks

### 3. **Ansible Vault for Secrets**

```yaml
# group_vars/all/vault.yml (encrypted)
$ANSIBLE_VAULT;1.1;AES256
# Encrypted content includes:
# - jenkins_user_ssm: SSM parameter name for Jenkins username
# - jenkins_password_ssm: SSM parameter name for Jenkins password
# - sonar_db_password: SonarQube database password
# - grafana_admin_password: Grafana admin password
# - devops_pubkey: SSH public key for devops user
```

**Why Ansible Vault?**
- **Encryption**: Secrets are encrypted at rest
- **Version Control**: Can safely commit encrypted files
- **Access Control**: Only users with vault password can decrypt
- **Audit Trail**: Track who has access to secrets

## Monitoring & Observability

### 1. **Prometheus Metrics Collection**

#### Service Discovery
```yaml
# prometheus.yml.j2
scrape_configs:
  - job_name: 'jenkins'
    static_configs:
      - targets: ['jenkins:8080']
    metrics_path: /prometheus

  - job_name: 'postgres'
    static_configs:
      - targets: ['postgres:5432']
```

**What Metrics Are Collected?**
- **Jenkins**: Build success/failure rates, queue length, executor usage
- **PostgreSQL**: Connection count, query performance, lock statistics
- **Grafana**: Dashboard rendering times, user activity
- **System**: CPU, memory, disk usage

### 2. **Grafana Visualization**

#### Dashboard Configuration
```yaml
grafana:
  environment:
    - GF_SECURITY_ADMIN_PASSWORD={{ grafana_admin_password }}
    - GF_SERVER_SERVE_FROM_SUB_PATH=true
    - GF_SERVER_ROOT_URL=%(protocol)s://{{ bastion_public_ip }}/grafana
```

**Why Grafana?**
- **Rich Visualizations**: Charts, graphs, tables
- **Alerting**: Threshold-based notifications
- **Dashboard Sharing**: Team collaboration
- **Plugin Ecosystem**: Extensible functionality

## CI/CD Pipeline

### 1. **Jenkins Pipeline Capabilities**

#### What Jenkins Provides:
- **Build Automation**: Compile, test, package applications
- **Pipeline as Code**: Jenkinsfile for version-controlled pipelines
- **Plugin Ecosystem**: Integration with various tools
- **Distributed Builds**: Scale across multiple agents

#### Typical CI/CD Flow:
```
Code Commit → Jenkins Build → Tests → SonarQube Analysis → Deploy
```

### 2. **SonarQube Code Quality**

#### Quality Gates:
- **Code Coverage**: Minimum test coverage requirements
- **Code Duplication**: Maximum duplicate code allowed
- **Technical Debt**: Maintainability index
- **Security Hotspots**: Vulnerability detection

#### Benefits:
- **Early Detection**: Catch issues before production
- **Quality Metrics**: Quantifiable code quality
- **Team Standards**: Consistent coding practices
- **Technical Debt**: Track and reduce maintenance burden

## Troubleshooting

### Common Issues & Solutions

#### 1. **SSH Connection Problems**
```bash
# Test bastion connectivity
ssh -i ~/.ssh/ec2-lab ubuntu@13.60.60.66

# Test app server through bastion
ssh -i ~/.ssh/ec2-lab -o ProxyJump=ubuntu@13.60.60.66 ubuntu@10.0.2.79
```

#### 2. **Docker Service Issues**
```bash
# Check container status
docker ps -a

# View container logs
docker logs <container_name>

# Restart services
docker compose restart
```

#### 3. **Ansible Execution Issues**
```bash
# Test connectivity
ansible all -m ping

# Run with verbose output
ansible-playbook -v playbooks/site.yml

# Check syntax
ansible-playbook --check playbooks/site.yml
```

## Viva Preparation

### Key Concepts to Understand

#### 1. **DevOps Principles**
- **Automation**: Reduce manual tasks and human error
- **Infrastructure as Code**: Version control for infrastructure
- **Continuous Integration**: Automated testing and validation
- **Monitoring**: Proactive issue detection and resolution

#### 2. **Ansible Advantages**
- **Agentless**: No software installation on target servers
- **Declarative**: Describe desired state, not how to achieve it
- **Idempotent**: Safe to run multiple times
- **YAML-based**: Human-readable configuration

#### 3. **Container Benefits**
- **Isolation**: Services don't interfere with each other
- **Portability**: Run anywhere Docker is available
- **Scalability**: Easy horizontal scaling
- **Consistency**: Same environment across development/production

#### 4. **Security Best Practices**
- **Principle of Least Privilege**: Minimal access required
- **Defense in Depth**: Multiple security layers
- **Secret Management**: No hardcoded credentials
- **Network Segmentation**: Public/private subnet separation

#### 5. **Monitoring Importance**
- **Proactive Detection**: Identify issues before users report them
- **Performance Optimization**: Identify bottlenecks and optimize
- **Capacity Planning**: Plan for growth and scaling
- **Business Intelligence**: Understand system usage patterns

### Sample Viva Questions & Answers

#### Q: Why did you choose Ansible over other automation tools?
**A**: Ansible is agentless (no software installation required), uses YAML (human-readable), and has excellent AWS integration. It's also idempotent, meaning it's safe to run multiple times.

#### Q: Explain the bastion host architecture.
**A**: The bastion host acts as a secure entry point to the private network. It's the only server accessible from the internet, and all access to private resources goes through it. This provides security through controlled access and reduces the attack surface.

#### Q: How do you handle secrets in this setup?
**A**: We use Ansible Vault for encrypting sensitive data and AWS SSM Parameter Store for storing credentials. This ensures no secrets are hardcoded in the codebase and provides centralized secret management with encryption and audit trails.

#### Q: What monitoring capabilities does this stack provide?
**A**: Prometheus collects metrics from all services (Jenkins, PostgreSQL, Grafana) and stores time-series data. Grafana provides visualization dashboards and alerting capabilities. This enables proactive monitoring, performance optimization, and capacity planning.

#### Q: How would you scale this infrastructure?
**A**: The containerized approach makes horizontal scaling straightforward. We can add more app servers behind a load balancer, scale individual services using Docker Compose scaling, and use auto-scaling groups in AWS for dynamic scaling based on demand.

### Running the Project

#### 1. **Decrypt Vault**
```bash
cd ansible
ansible-vault decrypt group_vars/all/vault.yml
```

#### 2. **Run Ansible Playbook**
```bash
ansible-playbook playbooks/site.yml
```

#### 3. **Verify Services**
```bash
# Check if containers are running
docker ps

# Test web access
curl http://13.60.60.66/health
curl http://13.60.60.66/jenkins
curl http://13.60.60.66/sonar
curl http://13.60.60.66/grafana
```

This documentation provides comprehensive coverage of your DevOps project, explaining the "why" behind each design decision and implementation detail. Use this for your viva preparation and as a reference for understanding the complete system architecture.

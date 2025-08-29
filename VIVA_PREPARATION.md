# DevOps Viva Preparation Guide - Ansible Infrastructure

## Table of Contents
1. [Core DevOps Concepts](#core-devops-concepts)
2. [Ansible Deep Dive](#ansible-deep-dive)
3. [Infrastructure Components](#infrastructure-components)
4. [Security & Best Practices](#security--best-practices)
5. [Monitoring & Observability](#monitoring--observability)
6. [CI/CD Pipeline](#cicd-pipeline)
7. [Common Viva Questions](#common-viva-questions)

## Core DevOps Concepts

### What is DevOps?
DevOps is a **culture and practice** that combines software development (Dev) and IT operations (Ops) to shorten the development lifecycle and provide continuous delivery of high-quality software.

#### Key Principles:
- **Automation**: Reduce manual tasks and human error
- **Infrastructure as Code (IaC)**: Version control for infrastructure
- **Continuous Integration/Deployment**: Automated testing and deployment
- **Monitoring & Feedback**: Proactive issue detection and resolution
- **Collaboration**: Cross-functional team cooperation

### Infrastructure as Code (IaC)
**Definition**: Managing and provisioning infrastructure through code instead of manual processes.

**Benefits:**
- **Version Control**: Track infrastructure changes
- **Reproducibility**: Consistent environments
- **Automation**: Reduce manual configuration errors
- **Scalability**: Easy to replicate and scale

**Tools Used in This Project:**
- **Terraform**: Infrastructure provisioning (VPC, EC2, Security Groups)
- **Ansible**: Configuration management and automation

## Ansible Deep Dive

### What is Ansible?
Ansible is an **agentless automation tool** that uses SSH to connect to remote servers and execute tasks. It's declarative, meaning you describe the desired state rather than writing procedural scripts.

#### Key Characteristics:
- **Agentless**: No software installation required on target machines
- **Declarative**: Describe desired state, not how to achieve it
- **Idempotent**: Safe to run multiple times without side effects
- **YAML-based**: Human-readable configuration files
- **SSH-based**: Uses SSH for secure communication

### Core Components Explained

#### 1. **Inventory** (`inventory/hosts.ini`)
```ini
[bastion]
bastion1 ansible_host=13.60.60.66 ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/ec2-lab

[app]
app1 ansible_host=10.0.2.79 ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/ec2-lab 
    ansible_ssh_common_args='-o ProxyJump=ubuntu@13.60.60.66'
```

**Why This Structure?**
- **bastion**: Public-facing server (entry point to private network)
- **app**: Private application servers (not directly accessible)
- **ProxyJump**: Creates SSH tunnel through bastion to reach private servers

**SSH Configuration Details:**
- `ansible_host`: Target server IP address
- `ansible_user`: Username for SSH connection
- `ansible_ssh_private_key_file`: SSH private key for authentication
- `ansible_ssh_common_args`: Additional SSH options (ProxyJump for private servers)

#### 2. **Playbooks** (`playbooks/site.yml`)
Playbooks define automation workflows in YAML format:

```yaml
- name: Configure bastion host
  hosts: bastion
  become: true
  vars_files:
    - ../group_vars/all.yml
    - ../group_vars/all/vault.yml
  pre_tasks:
    - name: Ensure Python present
      raw: test -e /usr/bin/python3 || (apt-get update -y && apt-get install -y python3)
      changed_when: false
  roles:
    - role: common
    - role: docker
    - role: security
    - role: nginx
```

**Playbook Elements Explained:**
- **name**: Human-readable description of the playbook
- **hosts**: Target host group or pattern
- **become**: Privilege escalation (sudo) for tasks requiring root access
- **vars_files**: Load variable files (including encrypted vault)
- **pre_tasks**: Tasks executed before roles (e.g., ensuring Python is available)
- **roles**: Reusable task collections executed in order

#### 3. **Roles** (Organized in `roles/` directory)
Roles organize related tasks into reusable, modular components:

**Common Role** (`roles/common/`):
- User management (create devops user with sudo access)
- SSH security hardening (disable root login, enable key-based auth)
- Basic package installation (Python, Git, etc.)
- Jenkins credentials setup from AWS SSM

**Docker Role** (`roles/docker/`):
- Docker Engine installation with official repositories
- Docker Compose setup as a plugin
- User group configuration (add devops user to docker group)

**Security Role** (`roles/security/`):
- UFW firewall configuration with different rules for bastion vs app servers
- Port-specific access rules (SSH, HTTP, service ports)
- Source IP restrictions (app server only accessible from bastion)

**Nginx Role** (`roles/nginx/`):
- Nginx installation and configuration
- Reverse proxy setup for all services
- Template-based configuration using Jinja2

**Stack Role** (`roles/stack/`):
- Docker Compose deployment
- Service orchestration (Jenkins, SonarQube, PostgreSQL, Prometheus, Grafana)
- Volume management for persistent data

### Ansible Configuration (`ansible.cfg`)
```ini
[defaults]
inventory = ./inventory/hosts.ini
roles_path = ./roles
host_key_checking = False
timeout = 30
interpreter_python = auto_silent

[ssh_connection]
pipelining = True
```

**Configuration Options Explained:**
- **inventory**: Specifies the inventory file location
- **roles_path**: Directory where Ansible looks for roles
- **host_key_checking**: Disables SSH host key verification (useful for cloud environments with dynamic IPs)
- **timeout**: Maximum time to wait for SSH connection
- **interpreter_python**: Python interpreter to use on target hosts
- **pipelining**: Enables SSH pipelining for better performance

### Variable Management

#### Group Variables (`group_vars/all.yml`)
```yaml
region: eu-north-1
firewall: "ufw"
devops_user: "muneeb-devops"
```

**Why Group Variables?**
- **Centralized Configuration**: Single place to manage common settings
- **Environment-specific**: Can have different values per environment
- **Reusability**: Variables used across multiple roles
- **Maintainability**: Easy to update configuration

#### Encrypted Variables (`group_vars/all/vault.yml`)
```yaml
$ANSIBLE_VAULT;1.1;AES256
# Encrypted content includes:
# - jenkins_user_ssm: SSM parameter name for Jenkins username
# - jenkins_password_ssm: SSM parameter name for Jenkins password
# - sonar_db_password: SonarQube database password
# - grafana_admin_password: Grafana admin password
# - devops_pubkey: SSH public key for devops user
```

**Ansible Vault Benefits:**
- **Encryption**: Secrets are encrypted using AES256
- **Version Control**: Can safely commit encrypted files
- **Access Control**: Only users with vault password can decrypt
- **Audit Trail**: Track who has access to secrets

## Infrastructure Components

### 1. **Docker & Docker Compose**

#### Docker Installation Process
```yaml
# roles/docker/tasks/main.yml
- name: Add Docker's official GPG key
  shell: |
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
  args:
    creates: /etc/apt/keyrings/docker.gpg
```

**Why GPG Key?**
- **Package Authenticity**: Ensures packages come from official Docker repository
- **Security**: Prevents man-in-the-middle attacks
- **Trust**: Verifies package integrity
- **Requirement**: Official Docker repositories require GPG verification

#### Docker Compose Setup
```yaml
- name: Download Docker Compose plugin
  get_url:
    url: https://github.com/docker/compose/releases/download/v2.27.1/docker-compose-linux-x86_64
    dest: /usr/local/lib/docker/cli-plugins/docker-compose
    mode: '0755'
```

**Why Plugin Approach?**
- **Integration**: Works seamlessly with `docker compose` command
- **Version Management**: Easy to update specific version
- **Consistency**: Same command structure across environments
- **Modern**: Follows Docker's current best practices

### 2. **Jenkins Configuration**

#### Jenkins Container Setup
```yaml
# docker-compose.yml.j2
jenkins:
  image: jenkins/jenkins:lts
  container_name: jenkins
  environment:
    - JENKINS_OPTS=--prefix=/jenkins
  volumes:
    - jenkins_data:/var/jenkins_home
  ports:
    - "8080:8080"
  networks:
    - devops
```

**Why `--prefix=/jenkins`?**
- **Reverse Proxy**: Enables routing through Nginx
- **URL Structure**: Clean, organized URL paths
- **Service Sharing**: Multiple services can share same domain
- **Professional Appearance**: Professional-looking URLs

#### Jenkins Credentials Management
```yaml
# roles/common/tasks/main.yml
- name: Fetch Jenkins credentials from SSM
  copy:
    dest: "/etc/jenkins/credentials.env"
    content: |
      JENKINS_USER={{ lookup('aws_ssm', jenkins_user_ssm, region=region) }}
      JENKINS_PASSWORD={{ lookup('aws_ssm', jenkins_password_ssm, region=region, decrypt=True) }}
    owner: root
    group: root
    mode: '0600'
```

**Why AWS SSM Parameter Store?**
- **Security**: No hardcoded credentials in code
- **Centralized**: Single source of truth for secrets
- **Audit Trail**: Track who accessed what and when
- **Encryption**: Automatic encryption at rest
- **Integration**: Native AWS service integration

### 3. **SonarQube + PostgreSQL**

#### Database Configuration
```yaml
postgres:
  image: postgres:15
  container_name: postgres
  environment:
    POSTGRES_USER: sonar
    POSTGRES_PASSWORD: "{{ sonar_db_password }}"
    POSTGRES_DB: sonar
  volumes:
    - postgres_data:/var/lib/postgresql/data
  networks:
    - devops
```

**Why PostgreSQL?**
- **Reliability**: ACID compliance for code quality data
- **Performance**: Optimized for read-heavy workloads
- **Scalability**: Can handle large codebases
- **Community**: Extensive ecosystem and support
- **Integration**: Excellent SonarQube integration

#### SonarQube Integration
```yaml
sonarqube:
  image: sonarqube:latest
  container_name: sonarqube
  environment:
    - SONAR_JDBC_URL=jdbc:postgresql://postgres:5432/sonar
    - SONAR_JDBC_USERNAME=sonar
    - SONAR_JDBC_PASSWORD={{ sonar_db_password }}
    - SONAR_WEB_CONTEXT=/sonar
  depends_on:
    - postgres
  ports:
    - "9000:9000"
  networks:
    - devops
```

**Why `depends_on`?**
- **Startup Order**: Ensures database is ready before starting SonarQube
- **Connection Errors**: Prevents connection errors during startup
- **Dependency Management**: Docker Compose handles service dependencies
- **Reliability**: More reliable service startup

### 4. **Prometheus + Grafana**

#### Prometheus Configuration
```yaml
# prometheus.yml.j2
global:
  scrape_interval: 15s
  evaluation_interval: 15s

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
- **Monitoring**: Track application performance and health
- **Alerting**: Proactive issue detection and notification
- **Capacity Planning**: Resource utilization trends and planning
- **Troubleshooting**: Historical data for problem analysis
- **Business Intelligence**: Understand system usage patterns

#### Grafana Dashboard
```yaml
grafana:
  image: grafana/grafana:latest
  container_name: grafana
  environment:
    - GF_SECURITY_ADMIN_PASSWORD={{ grafana_admin_password }}
    - GF_SERVER_SERVE_FROM_SUB_PATH=true
    - GF_SERVER_ROOT_URL=%(protocol)s://{{ bastion_public_ip }}/grafana
  volumes:
    - grafana_data:/var/lib/grafana
  ports:
    - "3000:3000"
  networks:
    - devops
```

**Why Sub-path Configuration?**
- **Reverse Proxy**: Enables routing through Nginx
- **URL Consistency**: Consistent URL structure across services
- **Single Domain**: All services accessible through one domain
- **Professional Appearance**: Clean, organized service URLs

### 5. **Nginx Reverse Proxy**

#### Configuration Template
```nginx
# nginx.conf.j2
server {
    listen 80;
    server_name _;

    # Jenkins (runs with --prefix=/jenkins)
    location /jenkins/ {
        proxy_pass http://{{ app_private_ip }}:8080/jenkins/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_http_version 1.1;
        proxy_request_buffering off;
        proxy_read_timeout 300s;
        proxy_connect_timeout 75s;
    }

    # SonarQube (runs at /sonar thanks to SONAR_WEB_CONTEXT)
    location /sonar/ {
        proxy_pass http://{{ app_private_ip }}:9000/sonar/;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 300s;
        proxy_connect_timeout 75s;
    }

    # Grafana (configured with GF_SERVER_ROOT_URL=/grafana)
    location /grafana/ {
        proxy_pass http://{{ app_private_ip }}:3000/grafana/;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 300s;
        proxy_connect_timeout 75s;
    }
}
```

**Why Reverse Proxy?**
- **Single Entry Point**: One domain for all services
- **SSL Termination**: Centralized SSL management
- **Load Balancing**: Can distribute traffic across multiple instances
- **Security**: Hide internal service details and network structure
- **Professional Appearance**: Clean, organized service URLs

**Why Proxy Headers?**
- **Host**: Preserves original request hostname
- **X-Real-IP**: Passes client's real IP address for logging and security
- **X-Forwarded-For**: Maintains request chain for proper logging
- **X-Forwarded-Proto**: Preserves original protocol (HTTP/HTTPS)

## Security & Best Practices

### 1. **UFW Firewall Configuration**

#### Bastion Host Rules
```yaml
# roles/security/tasks/main.yml
- name: Allow SSH on bastion
  community.general.ufw:
    rule: limit          # Rate limiting
    port: "22"
    proto: tcp
  when: inventory_hostname in groups['bastion']

- name: Allow HTTP/HTTPS on bastion
  community.general.ufw:
    rule: allow
    port: "{{ item }}"
    proto: tcp
  with_items: [80, 443]
  when: inventory_hostname in groups['bastion']
```

**Why Rate Limiting for SSH?**
- **Brute Force Protection**: Prevents automated password guessing attacks
- **Connection Limits**: Limits connection attempts per time period
- **Resource Protection**: Protects against automated scanning tools
- **Security Enhancement**: Adds layer of protection beyond authentication

#### App Server Rules
```yaml
- name: Allow SSH on app (only from bastion)
  community.general.ufw:
    rule: allow
    port: "22"
    proto: tcp
    src: "{{ hostvars[groups['bastion'][0]].ansible_host }}"
  when: inventory_hostname in groups['app']

- name: Allow Jenkins/Sonar/Grafana ports (only from bastion)
  community.general.ufw:
    rule: allow
    port: "{{ item }}"
    proto: tcp
    src: "{{ hostvars[groups['bastion'][0]].ansible_host }}"
  with_items:
    - 8080   # Jenkins
    - 9000   # SonarQube
    - 3000   # Grafana
  when: inventory_hostname in groups['app']
```

**Why Source IP Restriction?**
- **Principle of Least Privilege**: Only bastion host can access app server
- **Attack Surface Reduction**: Minimizes potential attack vectors
- **Network Segmentation**: Enforces public/private network separation
- **Security Compliance**: Meets security best practices

### 2. **SSH Security Hardening**

```yaml
# roles/common/tasks/main.yml
- name: Disable root SSH login safely
  ansible.builtin.lineinfile:
    path: /etc/ssh/sshd_config
    regexp: '^PermitRootLogin'
    line: 'PermitRootLogin no'
    create: no
    backrefs: no
  notify: Restart ssh

- name: Ensure PubkeyAuthentication on
  ansible.builtin.lineinfile:
    path: /etc/ssh/sshd_config
    regexp: '^PubkeyAuthentication'
    line: 'PubkeyAuthentication yes'
  notify: Restart ssh

- name: Ensure PasswordAuthentication off
  ansible.builtin.lineinfile:
    path: /etc/ssh/sshd_config
    regexp: '^PasswordAuthentication'
    line: 'PasswordAuthentication no'
  notify: Restart ssh
```

**Why These SSH Settings?**
- **No Root Login**: Prevents direct root access (security best practice)
- **Key-based Auth**: More secure than passwords (cannot be guessed)
- **No Password Auth**: Eliminates password-based attacks
- **Security Compliance**: Meets industry security standards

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
- **Encryption**: Secrets are encrypted using AES256 encryption
- **Version Control**: Can safely commit encrypted files to source control
- **Access Control**: Only users with vault password can decrypt secrets
- **Audit Trail**: Track who has access to secrets
- **Security Compliance**: Meets security and compliance requirements

## Monitoring & Observability

### 1. **Prometheus Metrics Collection**

#### Service Discovery
```yaml
# prometheus.yml.j2
scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'jenkins'
    static_configs:
      - targets: ['jenkins:8080']
    metrics_path: /prometheus

  - job_name: 'postgres'
    static_configs:
      - targets: ['postgres:5432']

  - job_name: 'grafana'
    static_configs:
      - targets: ['grafana:3000']
    metrics_path: /metrics
```

**What Metrics Are Collected?**
- **Jenkins**: Build success/failure rates, queue length, executor usage, build times
- **PostgreSQL**: Connection count, query performance, lock statistics, database size
- **Grafana**: Dashboard rendering times, user activity, plugin usage
- **System**: CPU, memory, disk usage, network statistics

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
- **Rich Visualizations**: Charts, graphs, tables, heatmaps
- **Alerting**: Threshold-based notifications and alerts
- **Dashboard Sharing**: Team collaboration and knowledge sharing
- **Plugin Ecosystem**: Extensible functionality and integrations
- **User Management**: Role-based access control

## CI/CD Pipeline

### 1. **Jenkins Pipeline Capabilities**

#### What Jenkins Provides:
- **Build Automation**: Compile, test, package applications
- **Pipeline as Code**: Jenkinsfile for version-controlled pipelines
- **Plugin Ecosystem**: Integration with various tools and services
- **Distributed Builds**: Scale across multiple build agents
- **Job Management**: Organize and schedule build jobs

#### Typical CI/CD Flow:
```
Code Commit → Jenkins Build → Tests → SonarQube Analysis → Deploy
```

**Benefits:**
- **Automation**: Reduces manual intervention and human error
- **Consistency**: Same process every time
- **Speed**: Faster feedback and deployment
- **Quality**: Automated testing and validation

### 2. **SonarQube Code Quality**

#### Quality Gates:
- **Code Coverage**: Minimum test coverage requirements
- **Code Duplication**: Maximum duplicate code allowed
- **Technical Debt**: Maintainability index and debt ratio
- **Security Hotspots**: Vulnerability detection and analysis
- **Code Smells**: Code quality issues and best practices

#### Benefits:
- **Early Detection**: Catch issues before they reach production
- **Quality Metrics**: Quantifiable code quality measurements
- **Team Standards**: Consistent coding practices across team
- **Technical Debt**: Track and reduce maintenance burden
- **Security**: Identify security vulnerabilities early

## Common Viva Questions

### 1. **Architecture & Design Questions**

#### Q: Why did you choose a bastion host architecture?
**A**: The bastion host architecture provides security through controlled access. The bastion acts as a single entry point to the private network, limiting direct access to private resources. This reduces the attack surface and follows the principle of least privilege. Only the bastion host is accessible from the internet, and all access to private resources goes through it.

#### Q: Explain the network segmentation in your design.
**A**: We use a two-tier network architecture:
- **Public Tier**: Bastion host with public IP, accessible from internet
- **Private Tier**: App servers with private IPs, not directly accessible
- **Security Groups**: Restrictive access policies for each tier
- **NAT Gateway**: Enables private instances to access internet for updates

#### Q: How does your reverse proxy work?
**A**: Nginx on the bastion host acts as a reverse proxy, routing traffic to backend services:
- `/jenkins` → Jenkins on port 8080
- `/sonar` → SonarQube on port 9000
- `/grafana` → Grafana on port 3000
- `/graph` → Prometheus on port 9090

This provides a single entry point, enables SSL termination, and hides internal service details.

### 2. **Ansible & Automation Questions**

#### Q: Why did you choose Ansible over other automation tools?
**A**: Ansible is agentless (no software installation required), uses YAML (human-readable), and has excellent AWS integration. It's also idempotent, meaning it's safe to run multiple times. The declarative approach makes it easy to understand and maintain, and the large community provides extensive support and modules.

#### Q: Explain the role structure in your project.
**A**: We organize tasks into logical roles:
- **common**: Basic system configuration (users, SSH, packages)
- **docker**: Docker installation and configuration
- **security**: Firewall rules and security hardening
- **nginx**: Reverse proxy setup and configuration
- **stack**: Application deployment using Docker Compose

This modular approach makes the code reusable, maintainable, and easy to understand.

#### Q: How do you handle secrets in your Ansible setup?
**A**: We use a two-layer approach:
1. **Ansible Vault**: Encrypts sensitive variables using AES256
2. **AWS SSM Parameter Store**: Stores actual credentials with encryption at rest

This ensures no secrets are hardcoded in the codebase and provides centralized secret management with audit trails.

### 3. **Security & Best Practices Questions**

#### Q: What security measures have you implemented?
**A**: Multiple layers of security:
- **Network Security**: UFW firewall with restrictive rules
- **SSH Hardening**: No root login, key-based auth, no passwords
- **Access Control**: Source IP restrictions, principle of least privilege
- **Secret Management**: Encrypted storage, no hardcoded credentials
- **Container Security**: Non-root users, isolated networks, official images

#### Q: How do you ensure the security of your containers?
**A**: Container security measures:
- **Official Images**: Use verified, official Docker images
- **Non-root Users**: Services run as non-privileged users
- **Volume Isolation**: Data separated from application code
- **Network Isolation**: Internal Docker network for service communication
- **Regular Updates**: Keep base images and dependencies updated

### 4. **Monitoring & Observability Questions**

#### Q: What monitoring capabilities does your stack provide?
**A**: Comprehensive monitoring with:
- **Prometheus**: Metrics collection from all services
- **Grafana**: Visualization dashboards and alerting
- **Service Metrics**: Jenkins, PostgreSQL, Grafana performance data
- **System Metrics**: CPU, memory, disk, network utilization
- **Custom Dashboards**: Tailored views for different stakeholders

#### Q: How do you handle alerting and notifications?
**A**: Grafana provides alerting capabilities:
- **Threshold-based Alerts**: Set limits for key metrics
- **Notification Channels**: Email, Slack, PagerDuty integration
- **Escalation Policies**: Different alert levels and responses
- **Dashboard Alerts**: Visual indicators of system health

### 5. **Scalability & Maintenance Questions**

#### Q: How would you scale this infrastructure?
**A**: The containerized approach makes scaling straightforward:
- **Horizontal Scaling**: Add more app servers behind load balancer
- **Service Scaling**: Scale individual services using Docker Compose
- **Auto-scaling**: Use AWS Auto Scaling Groups for dynamic scaling
- **Load Balancing**: Distribute traffic across multiple instances
- **Database Scaling**: Read replicas, connection pooling

#### Q: How do you handle updates and maintenance?
**A**: Maintenance strategies:
- **Blue-Green Deployment**: Zero-downtime updates
- **Rolling Updates**: Update services one at a time
- **Health Checks**: Verify service health before and after updates
- **Rollback Capability**: Quick rollback to previous versions
- **Automated Testing**: Validate updates before production

### 6. **DevOps Process Questions**

#### Q: How does your CI/CD pipeline work?
**A**: The pipeline includes:
- **Code Commit**: Developers commit to version control
- **Automated Build**: Jenkins builds and tests the application
- **Quality Gates**: SonarQube analyzes code quality
- **Automated Testing**: Unit, integration, and acceptance tests
- **Deployment**: Automated deployment to target environments

#### Q: What DevOps principles does your project demonstrate?
**A**: Key DevOps principles demonstrated:
- **Automation**: Infrastructure and deployment automation
- **Infrastructure as Code**: Version-controlled infrastructure
- **Continuous Integration**: Automated testing and validation
- **Monitoring**: Proactive issue detection and resolution
- **Collaboration**: Cross-functional team cooperation
- **Security**: Security built into the pipeline

### 7. **Troubleshooting Questions**

#### Q: How would you troubleshoot a service failure?
**A**: Systematic troubleshooting approach:
1. **Check Service Status**: `docker ps -a`, `systemctl status`
2. **Review Logs**: `docker logs <container>`, application logs
3. **Verify Connectivity**: Network connectivity, firewall rules
4. **Check Resources**: CPU, memory, disk space
5. **Validate Configuration**: Configuration files, environment variables
6. **Test Endpoints**: Health checks, service endpoints

#### Q: What are common issues and how do you resolve them?
**A**: Common issues and solutions:
- **SSH Connection**: Check security groups, key permissions, ProxyJump
- **Docker Issues**: Verify Docker service, container logs, resource limits
- **Service Failures**: Check dependencies, configuration, resource availability
- **Network Issues**: Validate firewall rules, routing, DNS resolution

This comprehensive guide covers all the key concepts, implementation details, and common viva questions you'll need for your DevOps viva. Focus on understanding the "why" behind each design decision and be prepared to explain how the different components work together to create a complete DevOps infrastructure.

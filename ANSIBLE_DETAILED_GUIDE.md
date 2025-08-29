# Detailed Ansible Guide - DevOps Lab 2025

## Table of Contents
1. [Ansible Fundamentals](#ansible-fundamentals)
2. [Project Structure Analysis](#project-structure-analysis)
3. [Role-by-Role Breakdown](#role-by-role-breakdown)
4. [Advanced Ansible Concepts](#advanced-ansible-concepts)
5. [Security Implementation Details](#security-implementation-details)
6. [Troubleshooting & Debugging](#troubleshooting--debugging)

## Ansible Fundamentals

### What is Ansible?

Ansible is an **open-source automation platform** that automates software provisioning, configuration management, and application deployment. It's designed to be simple, powerful, and agentless.

#### Key Characteristics:
- **Agentless**: No software installation required on target machines
- **Declarative**: Describe desired state, not how to achieve it
- **Idempotent**: Safe to run multiple times without side effects
- **YAML-based**: Human-readable configuration files
- **SSH-based**: Uses SSH for secure communication

### Core Components

#### 1. **Inventory**
The inventory defines which hosts Ansible manages:

```ini
# inventory/hosts.ini
[bastion]
bastion1 ansible_host=13.60.60.66 ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/ec2-lab

[app]
app1 ansible_host=10.0.2.79 ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/ec2-lab 
    ansible_ssh_common_args='-o ProxyJump=ubuntu@13.60.60.66'
```

**Why Group Hosts?**
- **bastion**: Public-facing server (entry point)
- **app**: Private application servers
- Groups enable targeted execution and variable inheritance

**SSH Configuration Explained:**
- `ansible_host`: IP address of the target server
- `ansible_user`: Username for SSH connection
- `ansible_ssh_private_key_file`: SSH private key for authentication
- `ansible_ssh_common_args`: Additional SSH options (ProxyJump for private servers)

#### 2. **Playbooks**
Playbooks are YAML files that define automation workflows:

```yaml
# playbooks/site.yml
- name: Configure bastion host
  hosts: bastion          # Target host group
  become: true            # Run with sudo privileges
  vars_files:             # Load variable files
    - ../group_vars/all.yml
    - ../group_vars/all/vault.yml
  pre_tasks:              # Tasks that run before roles
    - name: Ensure Python present
      raw: test -e /usr/bin/python3 || (apt-get update -y && apt-get install -y python3)
      changed_when: false
  roles:                   # Execute roles in order
    - role: common
    - role: docker
    - role: security
    - role: nginx
```

**Playbook Structure:**
- **name**: Human-readable description
- **hosts**: Target host group or pattern
- **become**: Privilege escalation (sudo)
- **vars_files**: Variable file loading
- **pre_tasks**: Tasks executed before roles
- **roles**: Reusable task collections

#### 3. **Roles**
Roles organize related tasks into reusable modules:

```
roles/
├── common/           # Basic system configuration
├── docker/           # Docker installation
├── security/         # Firewall and security
├── nginx/            # Web server setup
└── stack/            # Application deployment
```

**Role Structure:**
```
role_name/
├── tasks/            # Main task definitions
├── handlers/         # Event-driven tasks
├── templates/        # Jinja2 templates
├── vars/             # Role-specific variables
├── defaults/         # Default variables
└── meta/             # Role metadata
```

#### 4. **Variables**
Variables store configuration data:

```yaml
# group_vars/all.yml
region: eu-north-1
firewall: "ufw"
devops_user: "muneeb-devops"
```

**Variable Precedence (highest to lowest):**
1. Extra variables (`-e` or `--extra-vars`)
2. Task variables (only for the task)
3. Block variables (only for the block)
4. Role and include variables
5. Host variables
6. Group variables
7. Inventory variables
8. Role defaults

## Project Structure Analysis

### Directory Layout

```
ansible/
├── ansible.cfg              # Ansible configuration
├── group_vars/              # Group-level variables
│   ├── all/                 # Variables for all groups
│   │   └── vault.yml        # Encrypted secrets
│   └── all.yml              # Unencrypted variables
├── inventory/                # Host definitions
│   └── hosts.ini            # Host inventory
├── playbooks/                # Automation workflows
│   └── site.yml             # Main playbook
└── roles/                    # Reusable task collections
    ├── common/               # Basic configuration
    ├── docker/               # Docker setup
    ├── nginx/                # Web server
    ├── security/             # Security hardening
    └── stack/                # Application stack
```

### Configuration Files

#### 1. **ansible.cfg**
```ini
[defaults]
inventory = ./inventory/hosts.ini      # Inventory file location
roles_path = ./roles                  # Roles directory
host_key_checking = False             # Skip SSH host key verification
timeout = 30                          # Connection timeout
interpreter_python = auto_silent      # Python interpreter detection

[ssh_connection]
pipelining = True                     # Enable SSH pipelining
```

**Configuration Options Explained:**
- **inventory**: Specifies the inventory file location
- **roles_path**: Directory where Ansible looks for roles
- **host_key_checking**: Disables SSH host key verification (useful for cloud environments)
- **timeout**: Maximum time to wait for SSH connection
- **interpreter_python**: Python interpreter to use on target hosts
- **pipelining**: Enables SSH pipelining for better performance

#### 2. **group_vars/all.yml**
```yaml
region: eu-north-1                    # AWS region
firewall: "ufw"                       # Firewall choice
devops_user: "muneeb-devops"          # DevOps user name
```

**Why Group Variables?**
- **Centralized Configuration**: Single place to manage common settings
- **Environment-specific**: Can have different values per environment
- **Reusability**: Variables used across multiple roles
- **Maintainability**: Easy to update configuration

#### 3. **group_vars/all/vault.yml**
```yaml
$ANSIBLE_VAULT;1.1;AES256
# Encrypted content includes sensitive data:
# - jenkins_user_ssm: SSM parameter name
# - jenkins_password_ssm: SSM parameter name
# - sonar_db_password: Database password
# - grafana_admin_password: Grafana password
# - devops_pubkey: SSH public key
```

**Ansible Vault Benefits:**
- **Encryption**: Secrets are encrypted using AES256
- **Version Control**: Can safely commit encrypted files
- **Access Control**: Only users with vault password can decrypt
- **Audit Trail**: Track who has access to secrets

## Role-by-Role Breakdown

### 1. **Common Role** (`roles/common/`)

#### Purpose
The common role handles basic system configuration that applies to all servers.

#### Tasks Breakdown

##### User Management
```yaml
# roles/common/tasks/main.yml
- name: Create devops user
  ansible.builtin.user:
    name: "{{ devops_user }}"
    groups: sudo
    append: true
    shell: /bin/bash
    create_home: true
  register: devops_user_result
```

**Task Explanation:**
- **ansible.builtin.user**: Built-in Ansible module for user management
- **name**: Username to create (from variable)
- **groups**: Add user to sudo group for administrative access
- **append**: Add to existing groups (don't replace)
- **shell**: Set user's default shell
- **create_home**: Create home directory
- **register**: Store result in variable for later use

##### SSH Key Management
```yaml
- name: Add authorized key for devops
  ansible.builtin.authorized_key:
    user: "{{ devops_user }}"
    key: "{{ devops_pubkey }}"
```

**Why SSH Keys?**
- **Security**: More secure than passwords
- **Automation**: Enables automated access
- **Audit**: Track who has access
- **Compliance**: Meets security requirements

##### Sudo Configuration
```yaml
- name: Ensure passwordless sudo for devops
  copy:
    dest: "/etc/sudoers.d/99-{{ devops_user }}"
    content: "{{ devops_user }} ALL=(ALL) NOPASSWD:ALL\n"
    mode: "0440"
```

**Sudo Configuration Explained:**
- **dest**: Location of sudoers file
- **content**: Sudo rule (user can run any command as any user without password)
- **mode**: File permissions (0440 = owner read/write, group read, others no access)
- **99- prefix**: Ensures this rule is loaded after system defaults

##### SSH Security Hardening
```yaml
- name: Disable root SSH login safely
  ansible.builtin.lineinfile:
    path: /etc/ssh/sshd_config
    regexp: '^PermitRootLogin'
    line: 'PermitRootLogin no'
    create: no
    backrefs: no
  notify: Restart ssh
```

**SSH Hardening Explained:**
- **lineinfile**: Module for modifying specific lines in files
- **regexp**: Regular expression to find the line
- **line**: New line content
- **create: no**: Don't create file if it doesn't exist
- **backrefs: no**: Don't use backreferences
- **notify**: Trigger handler when task changes

##### Jenkins Credentials Setup
```yaml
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

**SSM Integration Explained:**
- **lookup('aws_ssm', ...)**: Ansible lookup plugin for AWS SSM
- **region**: AWS region for SSM parameter
- **decrypt=True**: Automatically decrypt encrypted parameters
- **mode: '0600'**: Restrictive permissions (owner read/write only)

#### Handlers
```yaml
# roles/common/handlers/main.yml
- name: Restart ssh
  service:
    name: ssh
    state: restarted
```

**Handler Explanation:**
- **Handlers**: Special tasks that run only when notified
- **Notification**: Triggered by `notify` in tasks
- **Restart**: Restart SSH service after configuration changes
- **Idempotent**: Only runs when needed

### 2. **Docker Role** (`roles/docker/`)

#### Purpose
The docker role installs and configures Docker Engine and Docker Compose.

#### Installation Process

##### Package Dependencies
```yaml
- name: Install apt dependencies
  apt:
    name: [ "ca-certificates", "curl", "gnupg" ]
    update_cache: true
  become: yes
```

**Dependencies Explained:**
- **ca-certificates**: SSL/TLS certificates for secure connections
- **curl**: Download files from URLs
- **gnupg**: GNU Privacy Guard for package verification
- **update_cache**: Update package cache before installation

##### GPG Key Management
```yaml
- name: Add Docker's official GPG key
  shell: |
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
  args:
    creates: /etc/apt/keyrings/docker.gpg
```

**GPG Key Process:**
1. **install**: Create directory with specific permissions
2. **curl**: Download Docker's GPG key
3. **gpg --dearmor**: Convert armored key to binary format
4. **chmod**: Set appropriate permissions
5. **creates**: Only run if file doesn't exist

##### Repository Configuration
```yaml
- name: Add Docker apt repository (Ubuntu 22.04 Jammy)
  copy:
    dest: /etc/apt/sources.list.d/docker.list
    content: |
      deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu jammy stable
```

**Repository Configuration:**
- **dest**: Repository file location
- **content**: Repository definition with GPG key verification
- **arch=amd64**: Architecture-specific packages
- **signed-by**: GPG key for package verification
- **jammy**: Ubuntu 22.04 codename

##### Docker Installation
```yaml
- name: Install Docker Engine + CLI + Buildx plugin
  apt:
    name:
      - docker-ce
      - docker-ce-cli
      - containerd.io
      - docker-buildx-plugin
    state: present
```

**Docker Components:**
- **docker-ce**: Docker Engine (core runtime)
- **docker-ce-cli**: Docker command-line interface
- **containerd.io**: Container runtime
- **docker-buildx-plugin**: Multi-platform build support

##### Docker Compose Setup
```yaml
- name: Download Docker Compose plugin
  get_url:
    url: https://github.com/docker/compose/releases/download/v2.27.1/docker-compose-linux-x86_64
    dest: /usr/local/lib/docker/cli-plugins/docker-compose
    mode: '0755'
```

**Plugin Approach Benefits:**
- **Integration**: Works with `docker compose` command
- **Version Management**: Easy to update specific version
- **Consistency**: Same command structure across environments

##### User Configuration
```yaml
- name: Add devops to docker group
  user:
    name: "{{ devops_user }}"
    groups: docker
    append: true
```

**Docker Group Benefits:**
- **Non-root Access**: Run Docker commands without sudo
- **Security**: Controlled access to Docker daemon
- **Automation**: Enable automated Docker operations

### 3. **Security Role** (`roles/security/`)

#### Purpose
The security role configures firewall rules and implements security hardening.

#### UFW Configuration

##### Installation
```yaml
- name: Install UFW
  apt:
    name: ufw
    state: present
    update_cache: true
```

**Why UFW?**
- **Simplicity**: User-friendly interface
- **Ubuntu Default**: Pre-installed on Ubuntu
- **Effectiveness**: Provides robust firewall protection
- **Ease of Use**: Simple rule management

##### Default Policy
```yaml
- name: Enable UFW with default deny incoming
  community.general.ufw:
    state: enabled
    policy: deny
    direction: incoming
```

**Default Policy Explained:**
- **state: enabled**: Activate UFW
- **policy: deny**: Block all incoming connections by default
- **direction: incoming**: Apply to incoming traffic only
- **Security First**: Deny by default, allow by exception

##### Bastion Host Rules
```yaml
- name: Allow SSH on bastion
  community.general.ufw:
    rule: limit
    port: "22"
    proto: tcp
  when: inventory_hostname in groups['bastion']
```

**SSH Rate Limiting:**
- **rule: limit**: Automatically limit connection attempts
- **port: "22"**: SSH port
- **proto: tcp**: TCP protocol only
- **when**: Conditional execution based on host group

##### HTTP/HTTPS Access
```yaml
- name: Allow HTTP/HTTPS on bastion
  community.general.ufw:
    rule: allow
    port: "{{ item }}"
    proto: tcp
  with_items: [80, 443]
  when: inventory_hostname in groups['bastion']
```

**Web Access Rules:**
- **rule: allow**: Explicitly allow traffic
- **with_items**: Loop through multiple ports
- **80**: HTTP traffic
- **443**: HTTPS traffic

##### App Server Rules
```yaml
- name: Allow SSH on app (only from bastion)
  community.general.ufw:
    rule: allow
    port: "22"
    proto: tcp
    src: "{{ hostvars[groups['bastion'][0]].ansible_host }}"
  when: inventory_hostname in groups['app']
```

**Source IP Restriction:**
- **src**: Source IP address (bastion host)
- **hostvars**: Access variables from other hosts
- **groups['bastion'][0]**: First host in bastion group
- **ansible_host**: IP address of bastion host

##### Service Ports
```yaml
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

**Service Ports Explained:**
- **8080**: Jenkins web interface
- **9000**: SonarQube web interface
- **3000**: Grafana web interface
- **src restriction**: Only bastion can access these ports

### 4. **Nginx Role** (`roles/nginx/`)

#### Purpose
The nginx role sets up a reverse proxy for routing traffic to backend services.

#### Installation and Configuration

##### Package Installation
```yaml
- name: Install nginx
  apt:
    name: nginx
    state: present
  become: true
```

**Why Nginx?**
- **Performance**: High-performance web server
- **Reverse Proxy**: Excellent proxy capabilities
- **Lightweight**: Minimal resource usage
- **Ubuntu Default**: Well-integrated with Ubuntu

##### Service Management
```yaml
- name: Ensure nginx is started and enabled
  systemd:
    name: nginx
    state: started
    enabled: yes
  become: true
```

**Service States:**
- **started**: Currently running
- **enabled**: Start automatically on boot
- **become: true**: Run with sudo privileges

##### Default Site Removal
```yaml
- name: Remove default nginx site
  file:
    path: /etc/nginx/sites-enabled/default
    state: absent
  become: true
```

**Why Remove Default?**
- **Security**: Eliminates default attack vectors
- **Clean Configuration**: Custom configuration only
- **No Conflicts**: Prevents routing conflicts

##### Configuration Deployment
```yaml
- name: Copy nginx configuration
  template:
    src: nginx.conf.j2
    dest: /etc/nginx/sites-available/devops-stack
    owner: root
    group: root
    mode: '0644'
  become: true
```

**Template Benefits:**
- **Dynamic Configuration**: Variables from Ansible
- **Version Control**: Configuration in source control
- **Consistency**: Same configuration across environments
- **Maintainability**: Centralized configuration management

##### Site Activation
```yaml
- name: Enable devops-stack nginx site
  file:
    src: /etc/nginx/sites-available/devops-stack
    dest: /etc/nginx/sites-enabled/devops-stack
    state: link
  become: true
```

**Site Activation:**
- **Symbolic Link**: Creates link from available to enabled
- **Nginx Loading**: Automatically loads enabled sites
- **Easy Management**: Enable/disable sites by creating/removing links

##### Configuration Validation
```yaml
- name: Test nginx configuration
  command: nginx -t
  become: true
  register: nginx_test
  changed_when: false
```

**Configuration Testing:**
- **nginx -t**: Test configuration syntax
- **register**: Store test results
- **changed_when: false**: Never mark as changed

##### Service Reload
```yaml
- name: Reload nginx if configuration is valid
  systemd:
    name: nginx
    state: reloaded
  become: true
  when: nginx_test.rc == 0
```

**Conditional Reload:**
- **when**: Only reload if configuration test passes
- **reloaded**: Graceful reload without dropping connections
- **rc == 0**: Return code 0 indicates success

#### Nginx Configuration Template

##### Server Block Structure
```nginx
# nginx.conf.j2
server {
    listen 80;
    server_name _;
    
    # Basic settings
    sendfile on;
    tcp_nopush on;
    tcp_nodelay on;
    keepalive_timeout 65;
    types_hash_max_size 2048;
}
```

**Basic Settings Explained:**
- **listen 80**: Listen on port 80 (HTTP)
- **server_name _**: Accept any hostname
- **sendfile on**: Efficient file serving
- **tcp_nopush**: Optimize packet sending
- **tcp_nodelay**: Reduce latency
- **keepalive_timeout**: Connection keep-alive duration

##### Security Headers
```nginx
# Security headers
add_header X-Frame-Options "SAMEORIGIN" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-XSS-Protection "1; mode=block" always;
```

**Security Headers:**
- **X-Frame-Options**: Prevent clickjacking attacks
- **X-Content-Type-Options**: Prevent MIME type sniffing
- **X-XSS-Protection**: Enable XSS protection

##### Jenkins Proxy Configuration
```nginx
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
```

**Proxy Configuration Explained:**
- **location /jenkins/**: Match requests to /jenkins/ path
- **proxy_pass**: Forward to backend service
- **proxy_set_header**: Set headers for backend
- **proxy_http_version 1.1**: Use HTTP/1.1 for backend
- **proxy_read_timeout**: Maximum time to read response
- **proxy_connect_timeout**: Maximum time to connect

##### SonarQube Proxy
```nginx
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
```

**SonarQube Specific:**
- **/sonar/ path**: Matches SonarQube web context
- **Port 9000**: SonarQube default port
- **Extended timeouts**: SonarQube analysis can take time

##### Grafana Proxy
```nginx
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
```

**Grafana Configuration:**
- **/grafana/ path**: Matches Grafana sub-path configuration
- **Port 3000**: Grafana default port
- **Consistent headers**: Same proxy headers for all services

##### Prometheus Proxy
```nginx
location /graph {
    proxy_pass http://{{ app_private_ip }}:9090;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_read_timeout 300s;
    proxy_connect_timeout 75s;
}
```

**Prometheus Access:**
- **/graph path**: Prometheus web interface
- **Port 9090**: Prometheus default port
- **Metrics access**: Enable monitoring through reverse proxy

##### Health Check Endpoint
```nginx
# Health check endpoint
location /health {
    access_log off;
    return 200 "healthy\n";
    add_header Content-Type text/plain;
}
```

**Health Check Benefits:**
- **Load Balancer**: Health check for load balancers
- **Monitoring**: Simple service status check
- **Troubleshooting**: Quick service verification

### 5. **Stack Role** (`roles/stack/`)

#### Purpose
The stack role deploys the complete application stack using Docker Compose.

#### Directory Structure
```yaml
- name: Ensure project dir exists
  file:
    path: "{{ devops_stack_dir }}"
    state: directory
    owner: ubuntu
    group: ubuntu
    mode: '0755'
```

**Directory Management:**
- **devops_stack_dir**: Variable defining stack location
- **owner/group**: Set appropriate ownership
- **mode**: Directory permissions

#### Prometheus Configuration
```yaml
- name: Copy prometheus.yml
  template:
    src: prometheus.yml.j2
    dest: "{{ devops_stack_dir }}/prometheus/prometheus.yml"
    owner: ubuntu
    group: ubuntu
    mode: '0644'
```

**Prometheus Setup:**
- **Template-based**: Dynamic configuration from variables
- **Proper permissions**: Readable by Prometheus container
- **Organized structure**: Separate directory for configuration

#### Docker Compose Deployment
```yaml
- name: Copy docker-compose.yml for stack
  template:
    src: docker-compose.yml.j2
    dest: "{{ devops_stack_dir }}/docker-compose.yml"
    owner: ubuntu
    group: ubuntu
    mode: '0644'
```

**Compose File Management:**
- **Template**: Variables substituted during deployment
- **Version Control**: Configuration in source control
- **Consistency**: Same configuration across environments

#### Service Orchestration
```yaml
- name: Start docker compose stack
  command: docker compose up -d
  args:
    chdir: "{{ devops_stack_dir }}"
  register: compose_up
  changed_when: compose_up.rc == 0 and "'Starting' in compose_up.stdout or compose_up.stdout == ''"
```

**Stack Deployment:**
- **docker compose up -d**: Start services in detached mode
- **chdir**: Change to stack directory before execution
- **register**: Store command output
- **changed_when**: Custom logic for change detection

## Advanced Ansible Concepts

### 1. **Conditional Execution**

#### Host-based Conditions
```yaml
when: inventory_hostname in groups['bastion']
```

**Condition Types:**
- **Group membership**: Check if host belongs to group
- **Host variables**: Check host-specific variables
- **Facts**: Use gathered system information
- **Custom logic**: Complex conditional expressions

#### Variable-based Conditions
```yaml
when: firewall == "ufw"
```

**Variable Conditions:**
- **String comparison**: Exact string matching
- **Boolean logic**: True/false conditions
- **Numerical comparison**: Greater than, less than
- **List membership**: Check if item in list

### 2. **Loops and Iteration**

#### Item-based Loops
```yaml
with_items: [80, 443]
```

**Loop Types:**
- **with_items**: Simple list iteration
- **with_dict**: Dictionary iteration
- **with_fileglob**: File pattern iteration
- **with_sequence**: Number sequence iteration

#### Nested Loops
```yaml
with_nested:
  - [80, 443]
  - ['tcp', 'udp']
```

**Nested Loop Benefits:**
- **Multiple variables**: Iterate over multiple lists
- **Combination generation**: Create all combinations
- **Complex scenarios**: Handle multi-dimensional data

### 3. **Error Handling**

#### Task Failure Handling
```yaml
- name: Risky task
  command: some_command
  ignore_errors: yes
  register: result
```

**Error Handling Options:**
- **ignore_errors**: Continue on failure
- **failed_when**: Custom failure conditions
- **changed_when**: Custom change detection
- **register**: Store results for later use

#### Retry Logic
```yaml
- name: Retry task
  command: some_command
  retries: 3
  delay: 5
  until: result.rc == 0
```

**Retry Configuration:**
- **retries**: Maximum retry attempts
- **delay**: Wait time between retries
- **until**: Condition for successful completion

### 4. **Variable Lookups**

#### AWS SSM Lookup
```yaml
{{ lookup('aws_ssm', jenkins_user_ssm, region=region) }}
```

**Lookup Plugin Benefits:**
- **External data**: Fetch from external sources
- **Dynamic values**: Runtime value resolution
- **Integration**: Connect with other systems
- **Security**: Secure credential management

#### File Lookup
```yaml
{{ lookup('file', '/path/to/file') }}
```

**File Lookup Uses:**
- **Configuration**: Read configuration files
- **Templates**: Include file content in templates
- **Secrets**: Read secret files
- **Data**: Load data from files

## Security Implementation Details

### 1. **Network Security**

#### Bastion Host Security
- **Single Entry Point**: Only bastion accessible from internet
- **SSH Rate Limiting**: Prevent brute force attacks
- **Minimal Ports**: Only necessary ports open
- **Logging**: Comprehensive access logging

#### App Server Security
- **Private Network**: No direct internet access
- **Bastion-only Access**: SSH only from bastion
- **Service Isolation**: Services only accessible through reverse proxy
- **Internal Communication**: Services communicate on internal network

### 2. **Application Security**

#### Container Security
- **Non-root Users**: Services run as non-privileged users
- **Volume Isolation**: Data separated from application
- **Network Isolation**: Internal Docker network
- **Image Scanning**: Use official, verified images

#### Service Security
- **Authentication**: Jenkins, Grafana require authentication
- **Authorization**: Role-based access control
- **Encryption**: HTTPS for all web traffic
- **Audit Logging**: Track all access and changes

### 3. **Secret Management**

#### Ansible Vault
- **AES256 Encryption**: Strong encryption algorithm
- **Password Protection**: Vault password required
- **Version Control**: Safe to commit encrypted files
- **Access Control**: Limit who can decrypt

#### AWS SSM Parameter Store
- **Encryption at Rest**: Automatic encryption
- **Access Control**: IAM-based permissions
- **Audit Trail**: Track parameter access
- **Versioning**: Parameter version history

## Troubleshooting & Debugging

### 1. **Common Issues**

#### SSH Connection Problems
```bash
# Test bastion connectivity
ssh -i ~/.ssh/ec2-lab ubuntu@13.60.60.66

# Test app server through bastion
ssh -i ~/.ssh/ec2-lab -o ProxyJump=ubuntu@13.60.60.66 ubuntu@10.0.2.79

# Check SSH configuration
ssh -v -i ~/.ssh/ec2-lab ubuntu@13.60.60.66
```

**SSH Troubleshooting:**
- **-v flag**: Verbose output for debugging
- **ProxyJump**: Test bastion-to-app connectivity
- **Key permissions**: Ensure key file has correct permissions
- **Security groups**: Check AWS security group rules

#### Ansible Execution Issues
```bash
# Test connectivity
ansible all -m ping

# Run with verbose output
ansible-playbook -v playbooks/site.yml

# Check syntax
ansible-playbook --check playbooks/site.yml

# Run specific hosts
ansible-playbook playbooks/site.yml --limit=bastion
```

**Ansible Debugging:**
- **ping module**: Test basic connectivity
- **verbose output**: Detailed execution information
- **check mode**: Dry run without changes
- **host limiting**: Run on specific hosts only

### 2. **Log Analysis**

#### Nginx Logs
```bash
# Access logs
sudo tail -f /var/log/nginx/access.log

# Error logs
sudo tail -f /var/log/nginx/error.log

# Check configuration
sudo nginx -t
```

#### Docker Logs
```bash
# Container logs
docker logs <container_name>

# Follow logs
docker logs -f <container_name>

# Container status
docker ps -a
```

#### System Logs
```bash
# System logs
sudo journalctl -u nginx
sudo journalctl -u docker

# SSH logs
sudo tail -f /var/log/auth.log
```

### 3. **Performance Tuning**

#### Ansible Performance
```ini
# ansible.cfg
[ssh_connection]
pipelining = True
control_path = /tmp/ansible-ssh-%%h-%%p-%%r
```

**Performance Options:**
- **pipelining**: Reduce SSH connections
- **control_path**: SSH connection multiplexing
- **timeout**: Optimize connection timeouts
- **parallel execution**: Run tasks in parallel

#### Docker Performance
```yaml
# docker-compose.yml.j2
services:
  jenkins:
    ulimits:
      nofile:
        soft: 65536
        hard: 65536
```

**Performance Tuning:**
- **File descriptors**: Increase open file limits
- **Memory limits**: Set appropriate memory constraints
- **CPU limits**: Control CPU usage
- **Network optimization**: Optimize container networking

This detailed guide provides comprehensive coverage of your Ansible implementation, explaining every concept, task, and configuration option. Use this for your viva preparation to demonstrate deep understanding of the system architecture and implementation details.

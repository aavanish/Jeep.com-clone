# Jeep.com Portfolio Project — Step 1: Infrastructure Setup

## What this builds (all within AWS Free Tier)

```
Internet
   │
Route 53 (DNS)
   │
CloudFront (CDN) ──── S3 Bucket (React frontend)
   │
Application Load Balancer
   │
Public Subnet ── Jenkins EC2 (t2.micro) ── Docker ── ECR
   │
NAT Gateway
   │
Private Subnets ── RDS PostgreSQL (db.t3.micro)
```

---

## Prerequisites (one-time setup)

### 1. Install Terraform
```bash
# Ubuntu/Debian
sudo apt-get update && sudo apt-get install -y gnupg software-properties-common
wget -O- https://apt.releases.hashicorp.com/gpg | gpg --dearmor | \
  sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
  https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
  sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt-get install terraform

# Verify
terraform version   # Should show >= 1.5.0
```

### 2. Configure AWS CLI
```bash
aws configure
# Enter:
# AWS Access Key ID: (from IAM console)
# AWS Secret Access Key: (from IAM console)
# Default region: us-east-1
# Default output format: json
```

### 3. Generate SSH Key (to SSH into Jenkins)
```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/jeep-portfolio -N ""
cat ~/.ssh/jeep-portfolio.pub   # Copy this — you'll need it below
```

### 4. Find your public IP
```bash
curl ifconfig.me
# e.g. 203.0.113.45
# Your your_ip_cidr will be: 203.0.113.45/32
```

---

## Deploying the Infrastructure

### Step 1: Navigate to the dev environment
```bash
cd terraform/environments/dev
```

### Step 2: Create terraform.tfvars (your personal config)
```bash
cat > terraform.tfvars << 'EOF'
project_name   = "jeep-portfolio"
environment    = "dev"
aws_region     = "us-east-1"

# Networking
vpc_cidr              = "10.0.0.0/16"
public_subnet_cidr    = "10.0.1.0/24"
private_subnet_cidr   = "10.0.2.0/24"
private_subnet_cidr_2 = "10.0.3.0/24"

# EC2 — Jenkins
jenkins_instance_type = "t2.micro"
jenkins_ami           = "ami-0c7217cdde317cfec"
your_ip_cidr          = "YOUR_IP_HERE/32"     # ← paste your IP
ssh_public_key        = "ssh-rsa AAAA..."     # ← paste your public key

# RDS
db_name     = "jeepconfig"
db_username = "jeepdbadmin"

# S3
s3_bucket_name = "jeep-portfolio-frontend-YOURNAME"   # ← must be globally unique
EOF
```

### Step 3: Set DB password as environment variable (never in tfvars)
```bash
export TF_VAR_db_password="StrongP@ssword123!"
```

### Step 4: Initialize Terraform
```bash
terraform init
# Downloads AWS provider plugin (~50MB)
```

### Step 5: Preview what will be created
```bash
terraform plan
# Review: should show ~20 resources to create
# Key things to verify: instance_type = t2.micro, db.t3.micro
```

### Step 6: Apply (creates everything)
```bash
terraform apply
# Type: yes
# Takes ~10-15 minutes (RDS takes the longest)
```

### Step 7: See your outputs
```bash
terraform output
# jenkins_url  = "http://X.X.X.X:8080"
# jenkins_ssh  = "ssh -i ~/.ssh/jeep-portfolio ubuntu@X.X.X.X"
# website_url  = "https://XXXX.cloudfront.net"
# ecr_repo_url = "XXXXXXXXX.dkr.ecr.us-east-1.amazonaws.com/..."
```

---

## Accessing Jenkins (first time)

```bash
# SSH into Jenkins server
ssh -i ~/.ssh/jeep-portfolio ubuntu@YOUR_JENKINS_IP

# Get the initial admin password
sudo cat /var/lib/jenkins/secrets/initialAdminPassword

# Open browser: http://YOUR_JENKINS_IP:8080
# Paste the password above to unlock Jenkins
# Install suggested plugins
# Create admin user
```

---

## STOP: Avoiding unexpected AWS charges

When you're done working for the day:
```bash
# Destroy everything (saves money)
terraform destroy

# Or just STOP the EC2 (keeps infra but no compute charges)
aws ec2 stop-instances --instance-ids $(terraform output -raw jenkins_instance_id)
```

**FREE TIER LIMITS TO WATCH:**
- EC2 t2.micro: 750 hrs/month (enough for ~31 days continuous)
- RDS db.t3.micro: 750 hrs/month
- S3: 5GB storage
- CloudFront: 1TB transfer/month
- NAT Gateway: NOT free — $0.045/hr (~$32/month). **Destroy when not in use.**

---

## What's next (Week 2)

With this infrastructure running, next we:
1. Dockerize the Python vehicle configurator API
2. Push it to ECR
3. Write the Jenkinsfile pipeline
4. Deploy to the EC2 instance

---

## Interview talking points from this step

> "I wrote modular Terraform code splitting the infrastructure into VPC,
> compute, database, and storage modules — mirroring how a real platform
> team would structure IaC for separation of concerns."

> "The Jenkins server uses an IAM Instance Profile instead of stored
> credentials — so there are zero long-lived AWS secrets on disk."

> "CloudFront sits in front of S3 with an Origin Access Control policy,
> meaning the S3 bucket has zero public access — CloudFront is the only
> allowed reader."

> "RDS lives in private subnets and its security group only allows
> inbound connections from the Jenkins EC2 security group — not the
> internet."

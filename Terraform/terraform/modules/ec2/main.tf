# ============================================================
# MODULE: EC2 — JENKINS CI/CD SERVER
# ============================================================
# This is your Jenkins server — the heart of the CI/CD pipeline.
# On Jeep.com, Jenkins would be running on a much larger instance
# (possibly EKS itself), but the LOGIC is identical.
#
# FREE TIER: t2.micro = 750 hours/month free for 12 months
# ============================================================

# ── SECURITY GROUP ───────────────────────────────────────────
# A security group is a virtual firewall controlling what traffic
# can reach your Jenkins EC2 instance
resource "aws_security_group" "jenkins" {
  name        = "${var.project_name}-jenkins-sg"
  description = "Controls access to Jenkins EC2 instance"
  vpc_id      = var.vpc_id

  # SSH access — only from YOUR IP (set your_ip_cidr in variables.tf)
  ingress {
    description = "SSH from your IP only"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.your_ip_cidr]
  }

  # Jenkins Web UI — port 8080
  # INTERVIEW TIP: "In production we'd put Jenkins behind an ALB with
  # HTTPS on port 443, not expose port 8080 directly"
  ingress {
    description = "Jenkins Web UI"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = [var.your_ip_cidr]
  }

  # All outbound traffic allowed — Jenkins needs to pull from GitHub,
  # push to ECR, and run kubectl against EKS
  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-jenkins-sg"
  }
}

# ── IAM ROLE FOR JENKINS EC2 ─────────────────────────────────
# INTERVIEW GOLD: "Instead of storing AWS credentials on the Jenkins
# server (a security risk), we attach an IAM Role to the EC2 instance.
# Jenkins automatically assumes this role — no secrets stored anywhere."
# This is called Instance Profile and it's what Jeep.com uses too.
resource "aws_iam_role" "jenkins" {
  name = "${var.project_name}-jenkins-role"

  # Trust policy: only EC2 service can assume this role
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

# Permissions: Jenkins needs to push Docker images to ECR and read secrets
resource "aws_iam_role_policy" "jenkins_permissions" {
  name = "${var.project_name}-jenkins-policy"
  role = aws_iam_role.jenkins.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # ECR: authenticate, push, and pull Docker images
        Sid    = "ECRAccess"
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage"
        ]
        Resource = "*"
      },
      {
        # S3: deploy the React frontend to the static website bucket
        Sid    = "S3FrontendDeploy"
        Effect = "Allow"
        Action = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject", "s3:ListBucket"]
        Resource = [
          "arn:aws:s3:::${var.s3_bucket_name}",
          "arn:aws:s3:::${var.s3_bucket_name}/*"
        ]
      },
      {
        # Secrets Manager: Jenkins reads the DB password during deployments
        Sid      = "SecretsAccess"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = "*"
      }
    ]
  })
}

# Instance profile wraps the IAM role so EC2 can use it
resource "aws_iam_instance_profile" "jenkins" {
  name = "${var.project_name}-jenkins-profile"
  role = aws_iam_role.jenkins.name
}

# ── KEY PAIR ─────────────────────────────────────────────────
# You generate this locally: ssh-keygen -t rsa -b 4096 -f ~/.ssh/jeep-portfolio
# Then paste the PUBLIC key here
resource "aws_key_pair" "jenkins" {
  key_name   = "${var.project_name}-key"
  public_key = var.ssh_public_key
}

# ── EC2 INSTANCE (JENKINS SERVER) ────────────────────────────
resource "aws_instance" "jenkins" {
  ami                    = var.jenkins_ami
  instance_type          = var.jenkins_instance_type   # t2.micro — free tier
  subnet_id              = var.public_subnet_id
  vpc_security_group_ids = [aws_security_group.jenkins.id]
  iam_instance_profile   = aws_iam_instance_profile.jenkins.name
  key_name               = aws_key_pair.jenkins.key_name

  # 8GB root volume — free tier allows up to 30GB
  root_block_device {
    volume_size = 20    # 20GB — enough for Docker images + Jenkins workspace
    volume_type = "gp2" # gp2 is free tier eligible (gp3 is not)
  }

  # User data: runs ONCE on first boot to install Jenkins + Docker
  # INTERVIEW TIP: "In production we'd bake a custom AMI with Packer
  # so instances boot pre-configured in seconds — not minutes waiting for apt"
  user_data = <<-EOF
    #!/bin/bash
    set -e

    echo "=== Updating system packages ==="
    apt-get update -y
    apt-get upgrade -y

    echo "=== Installing Java (Jenkins requires Java 17) ==="
    apt-get install -y openjdk-17-jdk

    echo "=== Installing Jenkins ==="
    curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key | \
      tee /usr/share/keyrings/jenkins-keyring.asc > /dev/null
    echo deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] \
      https://pkg.jenkins.io/debian-stable binary/ | \
      tee /etc/apt/sources.list.d/jenkins.list > /dev/null
    apt-get update -y
    apt-get install -y jenkins

    echo "=== Installing Docker ==="
    apt-get install -y ca-certificates curl gnupg
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
      gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
      https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
      tee /etc/apt/sources.list.d/docker.list > /dev/null
    apt-get update -y
    apt-get install -y docker-ce docker-ce-cli containerd.io

    echo "=== Adding jenkins user to docker group ==="
    usermod -aG docker jenkins

    echo "=== Installing AWS CLI v2 ==="
    curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
    apt-get install -y unzip
    unzip awscliv2.zip
    ./aws/install

    echo "=== Starting Jenkins ==="
    systemctl enable jenkins
    systemctl start jenkins

    echo "=== Bootstrap complete. Jenkins available at port 8080 ==="
  EOF

  tags = {
    Name = "${var.project_name}-jenkins"
    Role = "CI-CD-Server"
  }
}

# ── OUTPUTS ──────────────────────────────────────────────────
output "jenkins_public_ip" {
  value       = aws_instance.jenkins.public_ip
  description = "SSH: ssh -i ~/.ssh/jeep-portfolio ubuntu@<this_ip> | Jenkins UI: http://<this_ip>:8080"
}

output "jenkins_instance_id" {
  value = aws_instance.jenkins.id
}

output "jenkins_security_group_id" {
  value = aws_security_group.jenkins.id
}

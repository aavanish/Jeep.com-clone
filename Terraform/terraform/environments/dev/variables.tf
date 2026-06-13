# ============================================================
# JEEP.COM PORTFOLIO PROJECT — DEV ENVIRONMENT VARIABLES
# All resources stay within AWS Free Tier limits
# ============================================================

variable "project_name" {
  description = "Used to prefix all resource names so everything is identifiable"
  type        = string
  default     = "jeep-portfolio"
}

variable "environment" {
  description = "Environment tag applied to every resource"
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "Region where all resources are created. us-east-1 has the widest free-tier support"
  type        = string
  default     = "us-east-1"
}

# ── VPC ──────────────────────────────────────────────────────
variable "vpc_cidr" {
  description = "CIDR block for the entire VPC. /16 gives us 65,536 IPs — plenty of room to subnet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Public subnet where the Jenkins EC2 instance and ALB will live"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "Private subnet for RDS — not reachable from the internet"
  type        = string
  default     = "10.0.2.0/24"
}

# Required by RDS to have a subnet group — needs 2 AZs minimum
variable "private_subnet_cidr_2" {
  description = "Second private subnet in a different AZ — RDS subnet groups require at least 2 AZs"
  type        = string
  default     = "10.0.3.0/24"
}

variable "availability_zone_1" {
  type    = string
  default = "us-east-1a"
}

variable "availability_zone_2" {
  type    = string
  default = "us-east-1b"
}

# ── EC2 (Jenkins) ────────────────────────────────────────────
variable "jenkins_instance_type" {
  description = "t2.micro is free tier eligible (750 hrs/month). Do NOT change to t3 — not free tier"
  type        = string
  default     = "t2.micro"
}

variable "jenkins_ami" {
  description = "Ubuntu 22.04 LTS in us-east-1. Jenkins runs well on Ubuntu"
  type        = string
  default     = "ami-0c7217cdde317cfec"
}

variable "your_ip_cidr" {
  description = "Your home IP in CIDR format (e.g. 203.0.113.10/32). Only YOUR IP can SSH to Jenkins"
  type        = string
  # Replace this with your actual IP: curl ifconfig.me
  default     = "0.0.0.0/0"
}

# ── RDS (PostgreSQL) ─────────────────────────────────────────
variable "db_name" {
  description = "Database name inside PostgreSQL"
  type        = string
  default     = "jeepconfig"
}

variable "db_username" {
  description = "Master username for RDS. Never use 'admin' — AWS reserves it"
  type        = string
  default     = "jeepdbadmin"
}

variable "db_password" {
  description = "IMPORTANT: Pass this via TF_VAR_db_password env variable — never hardcode passwords"
  type        = string
  sensitive   = true
}

# ── S3 ───────────────────────────────────────────────────────
variable "s3_bucket_name" {
  description = "S3 bucket names must be globally unique. Add your name/initials to make it unique"
  type        = string
  default     = "jeep-portfolio-frontend-yourname"
}

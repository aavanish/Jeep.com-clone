# ============================================================
# MAIN ENTRY POINT — WIRES ALL MODULES TOGETHER
# ============================================================
# This is what you run: terraform apply
# Order of creation: VPC → EC2 + RDS + ECR + S3 (in parallel)
# Terraform figures out the dependency order from the references
# ============================================================

# ── MODULE 1: NETWORKING ─────────────────────────────────────
module "vpc" {
  source = "../../modules/vpc"

  project_name          = var.project_name
  environment           = var.environment
  vpc_cidr              = var.vpc_cidr
  public_subnet_cidr    = var.public_subnet_cidr
  private_subnet_cidr   = var.private_subnet_cidr
  private_subnet_cidr_2 = var.private_subnet_cidr_2
  availability_zone_1   = var.availability_zone_1
  availability_zone_2   = var.availability_zone_2
}

# ── MODULE 2: JENKINS EC2 ────────────────────────────────────
module "ec2" {
  source = "../../modules/ec2"

  project_name        = var.project_name
  vpc_id              = module.vpc.vpc_id          # Output from VPC module
  public_subnet_id    = module.vpc.public_subnet_id
  jenkins_ami         = var.jenkins_ami
  jenkins_instance_type = var.jenkins_instance_type
  your_ip_cidr        = var.your_ip_cidr
  ssh_public_key      = var.ssh_public_key
  s3_bucket_name      = var.s3_bucket_name

  depends_on = [module.vpc]
}

# ── MODULE 3: RDS POSTGRESQL ─────────────────────────────────
module "rds" {
  source = "../../modules/rds"

  project_name              = var.project_name
  vpc_id                    = module.vpc.vpc_id
  private_subnet_ids        = module.vpc.private_subnet_ids
  jenkins_security_group_id = module.ec2.jenkins_security_group_id
  db_name                   = var.db_name
  db_username               = var.db_username
  db_password               = var.db_password

  depends_on = [module.vpc, module.ec2]
}

# ── MODULE 4: S3 + CLOUDFRONT ────────────────────────────────
module "s3" {
  source = "../../modules/s3"

  project_name   = var.project_name
  s3_bucket_name = var.s3_bucket_name
}

# ── MODULE 5: ECR ────────────────────────────────────────────
module "ecr" {
  source = "../../modules/ecr"

  project_name = var.project_name
}

# ── FINAL OUTPUTS ────────────────────────────────────────────
# Run: terraform output   — to see all of these after apply
output "jenkins_url" {
  value       = "http://${module.ec2.jenkins_public_ip}:8080"
  description = "Open this URL to access your Jenkins dashboard"
}

output "jenkins_ssh" {
  value       = "ssh -i ~/.ssh/jeep-portfolio ubuntu@${module.ec2.jenkins_public_ip}"
  description = "Run this command to SSH into your Jenkins server"
}

output "website_url" {
  value       = module.s3.cloudfront_url
  description = "Your live portfolio website — share in interviews!"
}

output "ecr_repo_url" {
  value       = module.ecr.ecr_repository_url
  description = "Use this in your Jenkinsfile to push Docker images"
}

output "db_endpoint" {
  value       = module.rds.rds_endpoint
  description = "PostgreSQL connection endpoint for your Python API"
  sensitive   = true
}

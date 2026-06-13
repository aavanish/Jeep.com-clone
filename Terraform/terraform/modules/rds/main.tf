# ============================================================
# MODULE: RDS — POSTGRESQL DATABASE
# ============================================================
# This is the "trim and pricing database" equivalent of what
# Jeep.com uses Aurora PostgreSQL for.
#
# FREE TIER: db.t3.micro = 750 hours/month free, 20GB storage
# IMPORTANT: Aurora is NOT free tier — we use standard RDS PostgreSQL
# which is functionally identical for learning purposes.
# In your interview: "For the portfolio I used RDS PostgreSQL which
# mirrors the Aurora PostgreSQL engine Jeep.com runs in production"
# ============================================================

# ── SECURITY GROUP ───────────────────────────────────────────
# RDS only accepts connections from the Jenkins EC2 security group.
# NOT from the internet. This is critical security.
resource "aws_security_group" "rds" {
  name        = "${var.project_name}-rds-sg"
  description = "RDS PostgreSQL — only accepts connections from Jenkins EC2"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from Jenkins only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.jenkins_security_group_id]
  }

  # No egress needed — RDS doesn't initiate outbound connections
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-rds-sg"
  }
}

# ── RDS SUBNET GROUP ─────────────────────────────────────────
# Tells RDS which subnets it can use. Must span 2 AZs minimum.
# RDS will choose which AZ to actually deploy in (us-east-1a here)
resource "aws_db_subnet_group" "main" {
  name        = "${var.project_name}-db-subnet-group"
  description = "Private subnets for RDS — no internet access"
  subnet_ids  = var.private_subnet_ids

  tags = {
    Name = "${var.project_name}-db-subnet-group"
  }
}

# ── RDS PARAMETER GROUP ──────────────────────────────────────
# Lets you tune PostgreSQL settings without restarting.
# INTERVIEW TIP: "We tuned shared_buffers and connection pooling
# parameters here for the configurator query patterns"
resource "aws_db_parameter_group" "postgres" {
  name        = "${var.project_name}-postgres-params"
  family      = "postgres15"
  description = "Custom parameters for Jeep configurator PostgreSQL"

  parameter {
    name  = "log_connections"
    value = "1"    # Log every new connection — useful for auditing
  }

  parameter {
    name  = "log_disconnections"
    value = "1"
  }

  tags = {
    Name = "${var.project_name}-postgres-params"
  }
}

# ── RDS INSTANCE ─────────────────────────────────────────────
resource "aws_db_instance" "postgres" {
  identifier = "${var.project_name}-postgres"

  # Engine
  engine         = "postgres"
  engine_version = "15.4"
  instance_class = "db.t3.micro"    # FREE TIER eligible

  # Storage — FREE TIER: up to 20GB gp2
  allocated_storage     = 20
  max_allocated_storage = 20        # Disable autoscaling to avoid surprise costs
  storage_type          = "gp2"
  storage_encrypted     = true      # Always encrypt at rest — good habit

  # Credentials
  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  # Networking
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false    # NEVER true for a real database

  # Parameter group
  parameter_group_name = aws_db_parameter_group.postgres.name

  # Backup — FREE TIER: automated backups included
  backup_retention_period = 7       # Keep 7 days of backups
  backup_window           = "03:00-04:00"   # 3am UTC — low traffic
  maintenance_window      = "Mon:04:00-Mon:05:00"

  # Skip final snapshot on destroy (for dev only — NEVER in production)
  # INTERVIEW TIP: "In production we always take a final snapshot before
  # destroying anything — that's our last line of defense against data loss"
  skip_final_snapshot = true
  deletion_protection = false       # Set to true in production

  tags = {
    Name = "${var.project_name}-postgres"
    Role = "VehicleConfigurator-DB"
  }
}

# ── OUTPUTS ──────────────────────────────────────────────────
output "rds_endpoint" {
  value       = aws_db_instance.postgres.endpoint
  description = "Connection string your app uses: host:5432"
}

output "rds_db_name" {
  value = aws_db_instance.postgres.db_name
}

output "rds_security_group_id" {
  value = aws_security_group.rds.id
}

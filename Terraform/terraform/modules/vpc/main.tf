# ============================================================
# MODULE: VPC — NETWORKING FOUNDATION
# ============================================================
# WHAT THIS BUILDS (and why it mirrors Jeep.com):
#
#  Internet
#      │
#  Internet Gateway          ← the "front door" to AWS
#      │
#  Public Subnet             ← Jenkins EC2 lives here (needs internet to pull GitHub)
#      │
#  NAT Gateway               ← lets private resources reach internet (download packages)
#      │
#  Private Subnet (x2)       ← RDS lives here (NEVER exposed to internet)
#
# This is exactly the pattern Jeep.com uses:
#   - ALB + AEM Dispatcher in public subnets
#   - EKS worker nodes + Aurora in private subnets
# ============================================================

# ── VPC ──────────────────────────────────────────────────────
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true   # required so EC2 instances get DNS names
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# ── INTERNET GATEWAY ─────────────────────────────────────────
# Without this, nothing in the VPC can reach the internet at all
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# ── PUBLIC SUBNET ────────────────────────────────────────────
# Jenkins EC2 will sit here. map_public_ip_on_launch=true means
# every EC2 launched here gets a public IP automatically
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.availability_zone_1
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-subnet-1"
    Tier = "Public"
  }
}

# ── PRIVATE SUBNETS (x2) ─────────────────────────────────────
# RDS lives here. Two subnets in different AZs are REQUIRED
# for an RDS subnet group (even if we only use one AZ for free tier)
resource "aws_subnet" "private_1" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = var.availability_zone_1

  tags = {
    Name = "${var.project_name}-private-subnet-1"
    Tier = "Private"
  }
}

resource "aws_subnet" "private_2" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidr_2
  availability_zone = var.availability_zone_2

  tags = {
    Name = "${var.project_name}-private-subnet-2"
    Tier = "Private"
  }
}

# ── ELASTIC IP FOR NAT GATEWAY ───────────────────────────────
# NAT Gateway needs a static public IP.
# FREE TIER WARNING: EIP charges apply when NOT attached to a running instance.
# Always destroy with: terraform destroy when not in use.
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${var.project_name}-nat-eip"
  }
}

# ── NAT GATEWAY ──────────────────────────────────────────────
# Sits in the PUBLIC subnet. Lets private subnet resources (like RDS)
# reach the internet for software updates — but internet CAN'T reach them.
# INTERVIEW TIP: "We use a NAT Gateway so our database can pull security
# patches without being exposed to the public internet"
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  depends_on = [aws_internet_gateway.main]

  tags = {
    Name = "${var.project_name}-nat-gw"
  }
}

# ── ROUTE TABLES ─────────────────────────────────────────────

# Public route table: all outbound traffic (0.0.0.0/0) goes to the Internet Gateway
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# Private route table: all outbound traffic goes to NAT Gateway
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-private-rt"
  }
}

# Associate route tables with subnets
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private_1" {
  subnet_id      = aws_subnet.private_1.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_2" {
  subnet_id      = aws_subnet.private_2.id
  route_table_id = aws_route_table.private.id
}

# ── OUTPUTS ──────────────────────────────────────────────────
# Other modules (EC2, RDS) reference these outputs to know which subnet to use
output "vpc_id"            { value = aws_vpc.main.id }
output "public_subnet_id"  { value = aws_subnet.public.id }
output "private_subnet_ids" {
  value = [aws_subnet.private_1.id, aws_subnet.private_2.id]
}

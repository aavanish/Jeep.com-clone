# ============================================================
# MODULE: ECR — ELASTIC CONTAINER REGISTRY
# ============================================================
# ECR is your private Docker Hub inside AWS.
# Jenkins builds Docker images and pushes them here.
# Your app then pulls from here to run containers.
#
# FREE TIER: 500MB/month private storage free
# ============================================================

resource "aws_ecr_repository" "configurator" {
  name                 = "${var.project_name}/configurator-api"
  image_tag_mutability = "MUTABLE"   # Allows overwriting 'latest' tag

  # Scan images for CVEs automatically on every push
  # INTERVIEW TIP: "ECR's built-in scanning caught a critical vulnerability
  # in our base Python image before it reached production"
  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name    = "${var.project_name}-configurator-ecr"
    Service = "VehicleConfiguratorAPI"
  }
}

# ── LIFECYCLE POLICY ─────────────────────────────────────────
# CRITICAL for free tier: automatically deletes old images.
# Without this, every Jenkins build pushes a new image and
# you'll quickly exceed 500MB free tier storage.
# This policy keeps only the last 5 images and removes untagged ones.
resource "aws_ecr_lifecycle_policy" "configurator" {
  repository = aws_ecr_repository.configurator.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Remove untagged images immediately (dangling images waste space)"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 1
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep only last 5 tagged images — free tier safe"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v", "build-"]
          countType     = "imageCountMoreThan"
          countNumber   = 5
        }
        action = { type = "expire" }
      }
    ]
  })
}

# ── OUTPUTS ──────────────────────────────────────────────────
output "ecr_repository_url" {
  value       = aws_ecr_repository.configurator.repository_url
  description = "Jenkins uses this URL to tag and push Docker images"
}

output "ecr_repository_name" {
  value = aws_ecr_repository.configurator.name
}

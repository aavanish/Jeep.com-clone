# ============================================================
# MODULE: S3 — STATIC WEBSITE HOSTING (React Frontend)
# ============================================================
# This hosts your React vehicle configurator UI — the equivalent
# of Jeep.com's static assets (images, JS bundles, CSS).
# CloudFront sits in front to cache and serve it globally.
#
# FREE TIER: S3 = 5GB storage, 20,000 GET requests/month free
# CloudFront = 1TB data transfer + 10M requests/month free
# ============================================================

# ── S3 BUCKET ────────────────────────────────────────────────
resource "aws_s3_bucket" "frontend" {
  bucket = var.s3_bucket_name

  tags = {
    Name    = "${var.project_name}-frontend"
    Purpose = "React vehicle configurator UI"
  }
}

# Block ALL public access via bucket policy or ACLs.
# CloudFront will be the ONLY thing that can read this bucket.
# INTERVIEW TIP: "We never make S3 buckets public. CloudFront uses
# an Origin Access Control (OAC) to privately fetch from S3"
resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning — so you can roll back a bad frontend deploy
resource "aws_s3_bucket_versioning" "frontend" {
  bucket = aws_s3_bucket.frontend.id
  versioning_configuration {
    status = "Enabled"
  }
}

# ── CLOUDFRONT ORIGIN ACCESS CONTROL ─────────────────────────
# OAC is the modern way to let CloudFront privately access S3.
# (OAI is the legacy approach — OAC is what AWS recommends now)
resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = "${var.project_name}-oac"
  description                       = "OAC for Jeep configurator frontend"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# ── CLOUDFRONT DISTRIBUTION ──────────────────────────────────
resource "aws_cloudfront_distribution" "frontend" {
  enabled             = true
  default_root_object = "index.html"
  comment             = "${var.project_name} vehicle configurator"

  # Origin = the S3 bucket
  origin {
    domain_name              = aws_s3_bucket.frontend.bucket_regional_domain_name
    origin_id                = "S3-${var.s3_bucket_name}"
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id
  }

  # Default cache behavior — how CloudFront handles requests
  default_cache_behavior {
    target_origin_id       = "S3-${var.s3_bucket_name}"
    viewer_protocol_policy = "redirect-to-https"   # Always HTTPS
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true   # Gzip/Brotli compression — faster load times

    # Cache TTL settings — how long CloudFront caches the files
    # For JS/CSS with hashed filenames: cache forever (they change name on update)
    # For index.html: short cache (needs to pick up new asset filenames)
    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }

    min_ttl     = 0
    default_ttl = 86400     # 1 day
    max_ttl     = 31536000  # 1 year (for hashed assets)
  }

  # Handle React Router — if CloudFront gets a 403/404, serve index.html
  # This is what makes React SPA routing work with CloudFront
  custom_error_response {
    error_code         = 403
    response_code      = 200
    response_page_path = "/index.html"
  }

  custom_error_response {
    error_code         = 404
    response_code      = 200
    response_page_path = "/index.html"
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"   # No geo-blocking (Jeep sells globally)
    }
  }

  # FREE TIER: Use default CloudFront certificate (*.cloudfront.net domain)
  # In production: attach your ACM certificate for jeep.com
  viewer_certificate {
    cloudfront_default_certificate = true
    # In production:
    # acm_certificate_arn      = var.acm_certificate_arn
    # ssl_support_method       = "sni-only"
    # minimum_protocol_version = "TLSv1.2_2021"
  }

  tags = {
    Name = "${var.project_name}-cf-distribution"
  }
}

# ── S3 BUCKET POLICY ─────────────────────────────────────────
# Allows ONLY CloudFront (via OAC) to read from the bucket
resource "aws_s3_bucket_policy" "frontend" {
  bucket = aws_s3_bucket.frontend.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "AllowCloudFrontServicePrincipal"
      Effect = "Allow"
      Principal = {
        Service = "cloudfront.amazonaws.com"
      }
      Action   = "s3:GetObject"
      Resource = "${aws_s3_bucket.frontend.arn}/*"
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = aws_cloudfront_distribution.frontend.arn
        }
      }
    }]
  })
}

# ── OUTPUTS ──────────────────────────────────────────────────
output "cloudfront_url" {
  value       = "https://${aws_cloudfront_distribution.frontend.domain_name}"
  description = "Your portfolio website URL — share this in interviews!"
}

output "s3_bucket_name" {
  value = aws_s3_bucket.frontend.bucket
}

output "cloudfront_distribution_id" {
  value       = aws_cloudfront_distribution.frontend.id
  description = "Used in Jenkins pipeline to invalidate cache after deploy"
}

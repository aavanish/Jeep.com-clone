# Additional variables referenced by modules

variable "ssh_public_key" {
  description = "Your SSH public key content. Generate with: ssh-keygen -t rsa -b 4096 -f ~/.ssh/jeep-portfolio"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID — passed from VPC module output"
  type        = string
  default     = ""
}

variable "public_subnet_id" {
  description = "Public subnet ID — passed from VPC module output"
  type        = string
  default     = ""
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs — passed from VPC module output"
  type        = list(string)
  default     = []
}

variable "jenkins_security_group_id" {
  description = "Security group ID of Jenkins EC2 — passed from EC2 module output"
  type        = string
  default     = ""
}

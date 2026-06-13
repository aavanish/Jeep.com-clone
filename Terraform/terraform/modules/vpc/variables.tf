# VPC module variables
variable "project_name" { type = string }
variable "environment" { type = string }
variable "vpc_cidr" { type = string }
variable "public_subnet_cidr" { type = string }
variable "private_subnet_cidr" { type = string }
variable "private_subnet_cidr_2" { type = string }
variable "availability_zone_1" { type = string }
variable "availability_zone_2" { type = string }

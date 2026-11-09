variable "name" {
  type    = string
  default = "lab01"
}

variable "vpc_cidr" {
  type = string
}

variable "public_subnet_cidr" {
  type = string
}

variable "private_subnet_cidr" {
  type = string
}

variable "az" {
  description = "Availability Zone cho 2 subnet"
  type        = string
}

variable "flow_log_destination_arn" {
  description = "ARN CloudWatch Log Group nhận VPC Flow Logs"
  type        = string
}

variable "flow_log_role_arn" {
  description = "ARN IAM Role cho dịch vụ VPC Flow Logs"
  type        = string
}

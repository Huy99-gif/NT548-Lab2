variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Tiền tố đặt tên cho tài nguyên"
  type        = string
  default     = "lab02"
}

variable "my_ip" {
  description = "IP public của bạn dạng CIDR, ví dụ 1.2.3.4/32 (dùng cho SG của Public EC2)"
  type        = string

  validation {
    condition     = can(cidrhost(var.my_ip, 0)) && var.my_ip != "0.0.0.0/0"
    error_message = "my_ip phải là CIDR hợp lệ (vd 1.2.3.4/32) và không được là 0.0.0.0/0."
  }
}

variable "key_name" {
  description = "Tên Key Pair đã tạo sẵn trên AWS"
  type        = string
}

variable "ami_id" {
  description = "AMI ID của Ubuntu 24.04 (us-east-1)"
  type        = string
  default     = "ami-02a9cdd4e98bc3c78" # Thay bằng AMI ID mới nhất nếu cần
}

variable "instance_type" {
  description = "Loại instance"
  type        = string
  default     = "t3.micro"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.0.2.0/24"
}

variable "instance_profile_name" {
  description = "Instance profile có sẵn trong AWS Sandbox/Learner Lab (không tạo IAM role mới)"
  type        = string
  default     = "LabInstanceProfile"
}

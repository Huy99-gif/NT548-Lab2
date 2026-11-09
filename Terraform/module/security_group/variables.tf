variable "name" {
  type    = string
  default = "lab01"
}

variable "vpc_id" {
  type = string
}

variable "my_ip" {
  description = "IP được phép SSH vào Public EC2, dạng CIDR (x.x.x.x/32)"
  type        = string
}

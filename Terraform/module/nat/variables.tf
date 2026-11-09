variable "name" {
  type    = string
  default = "lab01"
}

variable "public_subnet_id" {
  description = "NAT Gateway phải nằm ở Public Subnet"
  type        = string
}

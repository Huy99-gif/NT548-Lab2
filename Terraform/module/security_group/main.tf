# Dùng aws_vpc_security_group_*_rule (rule tách rời) để 2 SG tham chiếu lẫn nhau
# mà không bị vòng phụ thuộc, đồng thời siết egress (Checkov CKV_AWS_382).

# ---------------- Public EC2 SG ----------------
resource "aws_security_group" "public_ec2" {
  #checkov:skip=CKV2_AWS_5:SG được gắn vào EC2 ở module ec2 qua output sg_id (Checkov không theo dõi được qua ranh giới module)
  name        = "${var.name}-public-ec2-sg"
  description = "Public EC2: SSH from my IP only"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-public-ec2-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "public_ssh_from_my_ip" {
  security_group_id = aws_security_group.public_ec2.id
  description       = "SSH from my IP"
  //cidr_ipv4         = var.my_ip
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_egress_rule" "public_https" {
  security_group_id = aws_security_group.public_ec2.id
  description       = "HTTPS out (apt, SSM, curl)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "public_http" {
  security_group_id = aws_security_group.public_ec2.id
  description       = "HTTP out (apt)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "public_ssh_to_private" {
  security_group_id            = aws_security_group.public_ec2.id
  description                  = "SSH to Private EC2"
  referenced_security_group_id = aws_security_group.private_ec2.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
}

# ---------------- Private EC2 SG ----------------
resource "aws_security_group" "private_ec2" {
  #checkov:skip=CKV2_AWS_5:SG được gắn vào EC2 ở module ec2 qua output sg_id (Checkov không theo dõi được qua ranh giới module)
  name        = "${var.name}-private-ec2-sg"
  description = "Private EC2: SSH from Public EC2 SG only"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-private-ec2-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "private_ssh_from_public" {
  #checkov:skip=CKV_AWS_24:Rule chỉ nhận SSH từ Security Group của Public EC2 (referenced_security_group_id), không có CIDR 0.0.0.0/0
  security_group_id            = aws_security_group.private_ec2.id
  description                  = "SSH from Public EC2 SG"
  referenced_security_group_id = aws_security_group.public_ec2.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
}

resource "aws_vpc_security_group_egress_rule" "private_https" {
  security_group_id = aws_security_group.private_ec2.id
  description       = "HTTPS out via NAT (apt, SSM, curl)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "private_http" {
  security_group_id = aws_security_group.private_ec2.id
  description       = "HTTP out via NAT (apt)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

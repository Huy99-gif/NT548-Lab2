resource "aws_instance" "this" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.sg_id]
  key_name               = var.key_name
  iam_instance_profile   = var.iam_instance_profile

  # Bảo mật / tuân thủ Checkov
  ebs_optimized = true # CKV_AWS_135
  monitoring    = true # CKV_AWS_126

  # Bảo mật: bắt buộc IMDSv2
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  # Bảo mật: mã hóa ổ đĩa
  root_block_device {
    encrypted   = true
    volume_size = 8
  }

  tags = { Name = var.name }
}

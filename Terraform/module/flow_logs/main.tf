data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  log_group_name = "/aws/vpc/${var.name}-flow-logs"
  log_group_arn  = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:${local.log_group_name}"
}

# ---- KMS key mã hóa log group (CKV_AWS_158, CKV_AWS_7 bật rotation) ----
data "aws_iam_policy_document" "kms" {
  #checkov:skip=CKV_AWS_109:Key policy mặc định cho phép account root quản trị key
  #checkov:skip=CKV_AWS_111:Key policy mặc định cho phép account root quản trị key
  #checkov:skip=CKV_AWS_356:Trong key policy, Resource "*" nghĩa là chính key này
  statement {
    sid       = "EnableRootAccount"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid = "AllowCloudWatchLogs"
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:Describe*",
    ]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.name}.amazonaws.com"]
    }

    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = [local.log_group_arn]
    }
  }
}

resource "aws_kms_key" "logs" {
  description             = "${var.name} VPC flow logs"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  policy                  = data.aws_iam_policy_document.kms.json

  tags = { Name = "${var.name}-flow-logs-key" }
}

resource "aws_kms_alias" "logs" {
  name          = "alias/${var.name}-flow-logs"
  target_key_id = aws_kms_key.logs.key_id
}

# ---- CloudWatch Log Group (CKV_AWS_338: giữ >= 365 ngày) ----
resource "aws_cloudwatch_log_group" "flow" {
  name              = local.log_group_name
  retention_in_days = 365
  kms_key_id        = aws_kms_key.logs.arn

  tags = { Name = "${var.name}-flow-logs" }
}

# ---- IAM Role cho VPC Flow Logs ----
# AWS Sandbox/Learner Lab không cho tạo IAM role -> dùng LabRole có sẵn
data "aws_iam_role" "lab" {
  name = "LabRole"
}

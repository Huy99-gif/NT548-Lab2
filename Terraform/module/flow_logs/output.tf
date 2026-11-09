output "log_group_name" {
  value = aws_cloudwatch_log_group.flow.name
}

output "log_group_arn" {
  value = aws_cloudwatch_log_group.flow.arn
}

output "role_arn" {
  value = aws_iam_role.flow.arn
}

output "kms_key_arn" {
  value = aws_kms_key.logs.arn
}

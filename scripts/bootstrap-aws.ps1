<#
  Chạy MỘT LẦN trên máy cá nhân (đã `aws configure`) để chuẩn bị cho GitHub Actions:
    1. S3 bucket chứa Terraform state
    2. OIDC provider của GitHub trong IAM
    3. IAM Role cho GitHub Actions assume (không cần lưu Access Key trong GitHub)

  Ví dụ:
    .\scripts\bootstrap-aws.ps1 -GitHubRepo "tai-khoan/NT548-Lab2" -BucketName "nt548-lab2-tfstate-<mã-ngẫu-nhiên>"
#>
param(
  [Parameter(Mandatory = $true)][string]$GitHubRepo,   # dạng owner/repo
  [Parameter(Mandatory = $true)][string]$BucketName,   # tên bucket phải duy nhất toàn cầu
  [string]$Region = "us-east-1",
  [string]$RoleName = "github-actions-nt548-lab2"
)

$ErrorActionPreference = "Stop"
$account = aws sts get-caller-identity --query Account --output text
Write-Host "AWS Account: $account"

# ---- 1. S3 bucket cho state ----
Write-Host "==> Tạo S3 bucket $BucketName"
if ($Region -eq "us-east-1") {
  aws s3api create-bucket --bucket $BucketName --region $Region | Out-Null
} else {
  aws s3api create-bucket --bucket $BucketName --region $Region --create-bucket-configuration LocationConstraint=$Region | Out-Null
}
aws s3api put-bucket-versioning --bucket $BucketName --versioning-configuration Status=Enabled
$encFile = Join-Path $env:TEMP "s3-enc.json"
[System.IO.File]::WriteAllText($encFile, '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}', (New-Object System.Text.UTF8Encoding($false)))
aws s3api put-bucket-encryption --bucket $BucketName --server-side-encryption-configuration "file://$encFile"
aws s3api put-public-access-block --bucket $BucketName --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# ---- 2. OIDC provider (bỏ qua nếu đã có) ----
$oidcArn = "arn:aws:iam::${account}:oidc-provider/token.actions.githubusercontent.com"
$exists = aws iam list-open-id-connect-providers --query "OpenIDConnectProviderList[?Arn=='$oidcArn'].Arn" --output text
if (-not $exists) {
  Write-Host "==> Tạo OIDC provider"
  aws iam create-open-id-connect-provider `
    --url https://token.actions.githubusercontent.com `
    --client-id-list sts.amazonaws.com `
    --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1 | Out-Null
} else {
  Write-Host "==> OIDC provider đã tồn tại"
}

# ---- 3. IAM Role ----
$trust = @"
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "$oidcArn" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": { "token.actions.githubusercontent.com:aud": "sts.amazonaws.com" },
      "StringLike":   { "token.actions.githubusercontent.com:sub": "repo:${GitHubRepo}:*" }
    }
  }]
}
"@
$trustFile = Join-Path $env:TEMP "trust-policy.json"
[System.IO.File]::WriteAllText($trustFile, $trust, (New-Object System.Text.UTF8Encoding($false)))

Write-Host "==> Tạo IAM Role $RoleName"
aws iam create-role --role-name $RoleName --assume-role-policy-document "file://$trustFile" | Out-Null
# Lab: dùng AdministratorAccess cho đơn giản. Thực tế nên thu hẹp quyền (EC2, VPC, IAM, KMS, Logs, S3 state).
aws iam attach-role-policy --role-name $RoleName --policy-arn arn:aws:iam::aws:policy/AdministratorAccess

$roleArn = "arn:aws:iam::${account}:role/$RoleName"
Write-Host ""
Write-Host "=========== HOÀN TẤT ==========="
Write-Host "Secret  AWS_ROLE_ARN     = $roleArn"
Write-Host "Variable TF_STATE_BUCKET = $BucketName"
Write-Host "Thêm các giá trị này vào GitHub: Settings > Secrets and variables > Actions"

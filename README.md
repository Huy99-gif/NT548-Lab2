# NT548 – Bài tập thực hành 02 (Phần 1: Terraform + GitHub Actions + Checkov, Phần 3: Jenkins CI/CD)

### Quản lý và triển khai hạ tầng AWS với Terraform, tự động hóa bằng GitHub Actions, kiểm tra bảo mật bằng Checkov

> Repo này kế thừa hạ tầng của Bài tập 01 (VPC, Route Tables, NAT Gateway, EC2, Security Groups) và bổ sung CI/CD.
> Phần 2 (CloudFormation + CodePipeline) sẽ được thêm sau. Phần 3 (Jenkins CI/CD cho ứng dụng microservices) nằm trong thư mục [`Phan3-Jenkins/`](Phan3-Jenkins/), xem mục 9.

**Nhóm thực hiện:**

| STT | Họ và tên | MSSV |
|---|---|---|
| 1 | Đào Quốc Huy | 24520655 |
| 2 | Lê Văn An    | 24520051 |

## 1. Tổng quan quy trình CI/CD

```mermaid
flowchart LR
    DEV[Push / Pull Request] --> CK[Checkov scan]
    DEV --> FV[terraform fmt + validate]
    CK --> PL[terraform plan]
    FV --> PL
    PL -->|push main| AP["terraform apply<br/>(chờ duyệt Environment production)"]
    AP --> AWS[(AWS)]
```

| Job | Khi nào chạy | Việc làm |
|---|---|---|
| `checkov` | PR + push main | Quét `Terraform/` bằng Checkov, upload SARIF lên tab **Security**. Có check FAILED thì dừng pipeline |
| `validate` | PR + push main | `terraform fmt -check`, `init -backend=false`, `validate` |
| `plan` | Sau khi 2 job trên đạt | Đăng nhập AWS Sandbox bằng key tạm (có session token), tạo S3 bucket state nếu chưa có, `terraform plan`, hiển thị plan ở trang Summary |
| `apply` | Push vào `main` / chạy tay | Chờ người duyệt (Environment `production`), apply đúng file plan đã tạo |
| `Terraform Destroy` | Chạy tay (workflow riêng) | Gõ `destroy` để xác nhận, dọn hạ tầng |

Tài khoản là **AWS Sandbox (Learner Lab)** nên không tạo được OIDC provider/IAM role. Pipeline xác thực bằng **credentials tạm thời** (Access Key + Secret + Session Token) lưu trong GitHub Secrets; các key này đổi mỗi lần Start Lab. Terraform state lưu ở **S3** (có khóa state `use_lockfile`) vì runner của GitHub bị xóa sau mỗi lần chạy.

## 2. Cấu trúc thư mục

```
.
├── .checkov.yaml                      # Cấu hình Checkov
├── .github/workflows/
│   ├── terraform.yml                  # Checkov -> validate -> plan -> apply
│   └── terraform-destroy.yml          # Dọn hạ tầng (chạy tay)
├── Phan3-Jenkins/                     # Phần 3: ứng dụng microservices + Jenkinsfile + SonarQube + K8s
└── Terraform/
    ├── main.tf, variables.tf, outputs.tf, providers.tf
    ├── terraform.tfvars.example       # Mẫu biến khi chạy local
    ├── backend.hcl.example            # Mẫu cấu hình backend khi chạy local
    └── module/
        ├── vpc/                       # VPC, subnet, IGW, Default SG
        ├── nat/                       # EIP + NAT Gateway
        ├── route_tables/              # Public -> IGW, Private -> NAT
        ├── security_group/            # SG cho public/private EC2
        ├── ec2/                       # EC2 (dùng cho cả 2 instance)
        └── flow_logs/                 # (mới) VPC Flow Logs + KMS + CloudWatch
```

## 3. Các thay đổi so với Bài 01 để đạt Checkov

| Check Checkov | Xử lý |
|---|---|
| CKV_AWS_382 (egress `0.0.0.0/0` mọi port) | Chỉ mở egress TCP 80/443; Public EC2 mở thêm 22 tới Private SG. SG dùng rule tách rời (`aws_vpc_security_group_*_rule`) |
| CKV2_AWS_11 (VPC Flow Logs) | Thêm module `flow_logs` ghi vào CloudWatch Logs, dùng `LabRole` có sẵn làm role cho Flow Logs |
| CKV_AWS_158, CKV_AWS_7, CKV_AWS_338 | Log group mã hóa KMS, bật key rotation, giữ log 365 ngày |
| CKV2_AWS_41 (EC2 có IAM role) | Gắn `LabInstanceProfile` có sẵn của Sandbox (không tạo IAM role mới vì Sandbox chặn) |
| CKV_AWS_135, CKV_AWS_126 | `ebs_optimized = true`, `monitoring = true` |
| CKV_AWS_79, CKV_AWS_8 | Giữ nguyên từ Bài 01: IMDSv2 bắt buộc, EBS mã hóa |
| CKV_AWS_130 (subnet tự cấp public IP) | **Skip có lý do** trong code: đề yêu cầu Public EC2 truy cập được từ Internet |

> Lưu ý chi phí: NAT Gateway và Elastic IP tính phí theo giờ, `monitoring = true` và Flow Logs/KMS cũng phát sinh phí nhỏ. Nhớ **destroy** sau khi chụp báo cáo.

## 4. Chuẩn bị

### 4.1. Yêu cầu

- Tài khoản **AWS Sandbox / Learner Lab**, region `us-east-1`
- Key Pair tên `lab01-key` (hoặc tên khác) tạo **trong tài khoản sandbox**: EC2 → Key Pairs → Create key pair
- IP public của bạn dạng `x.x.x.x/32` (chạy `curl ifconfig.me`)
- Terraform `>= 1.10` (chỉ cần nếu chạy local)

### 4.2. Tạo repo GitHub và đẩy mã nguồn

```powershell
git init
git add .
git commit -m "Lab 2 - Terraform + GitHub Actions + Checkov"
git branch -M main
git remote add origin https://github.com/<username>/NT548-Lab2.git
git push -u origin main
```

### 4.3. Lấy credentials từ Learner Lab (làm lại mỗi lần Start Lab)

1. **Start Lab**, chờ chấm xanh, bấm **AWS Details → AWS CLI: Show**.
2. Copy 3 giá trị `aws_access_key_id`, `aws_secret_access_key`, `aws_session_token`.
3. Cập nhật vào GitHub Secrets (cách nhanh bằng GitHub CLI):

```powershell
gh secret set AWS_ACCESS_KEY_ID     --repo <username>/NT548-Lab2
gh secret set AWS_SECRET_ACCESS_KEY --repo <username>/NT548-Lab2
gh secret set AWS_SESSION_TOKEN     --repo <username>/NT548-Lab2
```

### 4.4. Cấu hình GitHub

Vào **Settings → Secrets and variables → Actions**:

| Loại | Tên | Giá trị |
|---|---|---|
| Secret | `AWS_ACCESS_KEY_ID` | Lấy ở bước 4.3 |
| Secret | `AWS_SECRET_ACCESS_KEY` | Lấy ở bước 4.3 |
| Secret | `AWS_SESSION_TOKEN` | Lấy ở bước 4.3 |
| Secret | `MY_IP` | IP của bạn, dạng `x.x.x.x/32` |
| Variable | `TF_STATE_BUCKET` | Tên S3 bucket (duy nhất toàn cầu, ví dụ `nt548-lab2-tfstate-24520655`). Pipeline tự tạo nếu chưa có |
| Variable | `KEY_NAME` | Tên Key Pair, ví dụ `lab01-key` |
| Variable | `AWS_REGION` | `us-east-1` (tùy chọn, mặc định là `us-east-1`) |

Vào **Settings → Environments → New environment** tạo `production`, bật **Required reviewers** (chọn chính bạn) để có bước duyệt trước khi apply.

> Lưu ý Sandbox: key hết hạn khi lab hết giờ. Nếu job báo `ExpiredToken` / `InvalidClientTokenId` thì Start Lab lại, cập nhật 3 secret rồi **Re-run jobs**. Sandbox không tạo được IAM role/user, OIDC nên code dùng sẵn `LabRole` và `LabInstanceProfile`.

## 5. Chạy pipeline

1. Tạo nhánh mới, sửa code Terraform, mở **Pull Request** vào `main`: chạy `checkov`, `validate`, `plan`. Xem plan ở trang **Summary** của run.
2. Merge PR: pipeline chạy lại và dừng ở job `apply` chờ duyệt. Bấm **Review deployments → Approve** để apply.
3. Xem kết quả Checkov: tab **Actions** (log `Run Checkov`) và tab **Security → Code scanning** (nếu repo bật được).
4. Xóa hạ tầng: **Actions → Terraform Destroy → Run workflow**, gõ `destroy`.

### Demo Checkov bắt lỗi (chụp báo cáo)

Tạo nhánh thử, sửa `module/security_group/main.tf` cho rule SSH của Public EC2 thành `cidr_ipv4 = "0.0.0.0/0"` (hoặc bỏ `encrypted = true` ở module `ec2`), mở PR: job `checkov` **fail** và chặn plan/apply. Đóng PR sau khi chụp ảnh.

## 6. Chạy local (tùy chọn)

```powershell
cd Terraform
Copy-Item terraform.tfvars.example terraform.tfvars      # sửa my_ip, key_name
Copy-Item backend.hcl.example backend.hcl                # sửa tên bucket
# Dán 3 biến AWS_* của Learner Lab vào PowerShell trước ($env:AWS_ACCESS_KEY_ID=..., $env:AWS_SECRET_ACCESS_KEY=..., $env:AWS_SESSION_TOKEN=...)
terraform init -backend-config=backend.hcl
terraform fmt -recursive
terraform validate
terraform plan
terraform apply

# Checkov local
pip install checkov
checkov --config-file ..\.checkov.yaml
```

> Luôn chạy `terraform fmt -recursive` trước khi commit, vì CI kiểm tra format.

## 7. Kiểm tra kết quả triển khai

Dùng lại bộ test case TC1 đến TC14 trong README Bài 01 (kiểm tra VPC, subnet, IGW, NAT, route table, SG, EC2, SSH qua jump host, test âm). Test case bổ sung cho Bài 02:

| TC | Nội dung | Kết quả mong đợi |
|---|---|---|
| TC15 | Pipeline trên PR | `checkov`, `validate`, `plan` đều xanh |
| TC16 | Checkov bắt lỗi | Mở PR có rule SSH `0.0.0.0/0`: job `checkov` fail, `plan` không chạy |
| TC17 | Duyệt apply | Job `apply` ở trạng thái Waiting, sau khi Approve thì tạo tài nguyên thành công |
| TC18 | Remote state | `aws s3 ls s3://<bucket>/lab02/` có `terraform.tfstate` |
| TC19 | Flow Logs | `aws logs describe-log-groups --log-group-name-prefix /aws/vpc/lab02` có log group, `kmsKeyId` khác rỗng |
| TC20 | Destroy | Workflow Terraform Destroy thành công, NAT Gateway ở trạng thái `deleted` |

## 8. Dọn dẹp sau cùng

Sau Terraform Destroy, nếu không dùng nữa thì xóa bucket state:

```powershell
aws s3 rb s3://<bucket> --force
```

## 9. Phần 3: Jenkins CI/CD cho ứng dụng microservices

Mã nguồn nằm trong [`Phan3-Jenkins/`](Phan3-Jenkins/), hướng dẫn cài đặt và chạy chi tiết ở [`Phan3-Jenkins/README.md`](Phan3-Jenkins/README.md).

**Ứng dụng:** 3 microservice (`frontend` Java 17 Spring Boot, `user-service` Java 17 Spring Boot, `product-service` Python Flask) và PostgreSQL 16 chạy trên Docker. Toàn bộ chạy **local** trên Docker Desktop (Kubernetes loại kind, 1 node); Jenkins và SonarQube chạy bằng container.

**Pipeline (`Phan3-Jenkins/Jenkinsfile`):**

| Stage | Nội dung |
|---|---|
| Checkout | Lấy mã nguồn từ GitHub |
| Test (3 stage) | `mvn test` cho 2 service Java, `pytest` cho service Python (chạy trong container tạm) |
| SonarQube Analysis | Quét chất lượng mã nguồn bằng `sonar-scanner-cli` |
| Build Docker images | Build 3 image, gắn tag theo số build |
| Trivy Scan (optional) | Quét lỗ hổng HIGH/CRITICAL, bật bằng tham số `RUN_TRIVY` |
| Deploy to Kubernetes | `kubectl apply -f k8s/`, chờ `rollout status` |

**Tạo job Jenkins:** New Item -> Pipeline -> Pipeline script from SCM -> Git, Repository URL là repo này, branch `*/main`, **Script Path: `Phan3-Jenkins/Jenkinsfile`**. Cần credential `sonar-token` (Secret text) và file kubeconfig đặt trong `jenkins_home` (xem README của thư mục).

**Kiểm tra kết quả:**

```powershell
kubectl get pods
kubectl get deploy -o wide
kubectl port-forward svc/frontend 8000:8000    # mở http://localhost:8000
```

> Workflow GitHub Actions của Phần 1 chỉ chạy khi thay đổi `Terraform/**`, `.checkov.yaml` hoặc chính file workflow, nên mã nguồn Phần 3 không kích hoạt pipeline Terraform.

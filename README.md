<<<<<<< HEAD
# NT548 – Bài tập thực hành 02 (Phần 1: Terraform + GitHub Actions + Checkov)

### Quản lý và triển khai hạ tầng AWS với Terraform, tự động hóa bằng GitHub Actions, kiểm tra bảo mật bằng Checkov

> Repo này kế thừa hạ tầng của Bài tập 01 (VPC, Route Tables, NAT Gateway, EC2, Security Groups) và bổ sung CI/CD.
> Phần 2 (CloudFormation + CodePipeline) và Phần 3 (Jenkins) sẽ được thêm sau.
=======
# NT548 – Bài tập thực hành 02: CI/CD cho hạ tầng và ứng dụng

> Môn: NT548 – Lab 02
> Repo: https://github.com/Huy99-gif/NT548-Lab2
>>>>>>> e6d9dee (Fix readme)

**Nhóm thực hiện:**

| STT | Họ và tên | MSSV |
|---|---|---|
| 1 | Đào Quốc Huy | 24520655 |
| 2 | Lê Văn An | 24520051 |

## Mục lục

- [1. Tổng quan](#1-tổng-quan)
- [2. Cấu trúc thư mục](#2-cấu-trúc-thư-mục)
- [3. Phần 1: Terraform + GitHub Actions + Checkov](#3-phần-1-terraform--github-actions--checkov)
- [4. Phần 2: CloudFormation + CodePipeline](#4-phần-2-cloudformation--codepipeline)
- [5. Phần 3: Jenkins CI/CD cho ứng dụng microservices](#5-phần-3-jenkins-cicd-cho-ứng-dụng-microservices)
- [6. Lưu ý chung](#6-lưu-ý-chung)

## 1. Tổng quan

Bài thực hành gồm 3 phần, mỗi phần xây dựng một quy trình CI/CD khác nhau:

| Phần | Nội dung | Công cụ | Thư mục | Trạng thái |
|---|---|---|---|---|
| 1 | Quản lý và triển khai hạ tầng AWS bằng IaC, tự động hóa và kiểm tra bảo mật | Terraform, GitHub Actions, Checkov | `Terraform/`, `.github/workflows/` | Hoàn thành |
| 2 | Triển khai hạ tầng AWS bằng CloudFormation với pipeline trên AWS | CloudFormation, CodePipeline | _(sẽ bổ sung)_ | Chưa thực hiện |
| 3 | Tự động build, test, quét chất lượng/bảo mật và deploy ứng dụng microservices | Jenkins, SonarQube, Trivy, Docker, Kubernetes | `Phan3-Jenkins/` | Hoàn thành |

Hạ tầng ở Phần 1 kế thừa từ Bài tập 01 (VPC, Route Tables, NAT Gateway, EC2, Security Groups) và bổ sung CI/CD cùng các biện pháp bảo mật để đạt Checkov.

## 2. Cấu trúc thư mục

```
.
├── .checkov.yaml                      # Cấu hình Checkov
├── .github/workflows/
│   ├── terraform.yml                  # Checkov -> validate -> plan -> apply
│   └── terraform-destroy.yml          # Dọn hạ tầng (chạy tay)
├── Terraform/                         # Phần 1
│   ├── main.tf, variables.tf, outputs.tf, providers.tf
│   ├── terraform.tfvars.example       # Mẫu biến khi chạy local
│   ├── backend.hcl.example            # Mẫu cấu hình backend khi chạy local
│   └── module/
│       ├── vpc/                       # VPC, subnet, IGW, Default SG
│       ├── nat/                       # EIP + NAT Gateway
│       ├── route_tables/              # Public -> IGW, Private -> NAT
│       ├── security_group/            # SG cho public/private EC2
│       ├── ec2/                       # EC2 (dùng cho cả 2 instance)
│       └── flow_logs/                 # (mới) VPC Flow Logs + KMS + CloudWatch
└── Phan3-Jenkins/                     # Phần 3
    ├── frontend/                      # Spring Boot + index.html, Dockerfile, test
    ├── user-service/                  # Spring Boot + JPA, Dockerfile, test
    ├── product-service/               # Flask + SQLAlchemy, Dockerfile, test (pytest)
    ├── postgres/init.sql              # Tạo user và database cho từng service
    ├── k8s/                           # Manifest Kubernetes (Deployment, Service, Secret, PVC...)
    ├── docker-compose.yml             # Chạy nhanh toàn bộ hệ thống không cần Kubernetes
    ├── Jenkinsfile                    # Pipeline CI/CD
    └── sonar-project.properties
```

---

## 3. Phần 1: Terraform + GitHub Actions + Checkov

Quản lý và triển khai hạ tầng AWS với Terraform, tự động hóa bằng GitHub Actions, kiểm tra bảo mật bằng Checkov.

### 3.1. Quy trình CI/CD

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

> Workflow của Phần 1 chỉ chạy khi thay đổi `Terraform/**`, `.checkov.yaml` hoặc chính file workflow, nên mã nguồn Phần 3 không kích hoạt pipeline Terraform.

<<<<<<< HEAD
```
.
├── .checkov.yaml                      # Cấu hình Checkov
├── .github/workflows/
│   ├── terraform.yml                  # Checkov -> validate -> plan -> apply
│   └── terraform-destroy.yml          # Dọn hạ tầng (chạy tay)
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
=======
### 3.2. Các thay đổi so với Bài 01 để đạt Checkov
>>>>>>> e6d9dee (Fix readme)

| Check Checkov | Xử lý |
|---|---|
| CKV_AWS_382 (egress `0.0.0.0/0` mọi port) | Chỉ mở egress TCP 80/443; Public EC2 mở thêm 22 tới Private SG. SG dùng rule tách rời (`aws_vpc_security_group_*_rule`) |
| CKV2_AWS_11 (VPC Flow Logs) | Thêm module `flow_logs` ghi vào CloudWatch Logs, dùng `LabRole` có sẵn làm role cho Flow Logs |
| CKV_AWS_158, CKV_AWS_7, CKV_AWS_338 | Log group mã hóa KMS, bật key rotation, giữ log 365 ngày |
| CKV2_AWS_41 (EC2 có IAM role) | Gắn `LabInstanceProfile` có sẵn của Sandbox (không tạo IAM role mới vì Sandbox chặn) |
| CKV_AWS_135, CKV_AWS_126 | `ebs_optimized = true`, `monitoring = true` |
| CKV_AWS_79, CKV_AWS_8 | Giữ nguyên từ Bài 01: IMDSv2 bắt buộc, EBS mã hóa |
| CKV_AWS_130 (subnet tự cấp public IP) | **Skip có lý do** trong code: đề yêu cầu Public EC2 truy cập được từ Internet |

> Chi phí: NAT Gateway và Elastic IP tính phí theo giờ; `monitoring = true`, Flow Logs và KMS cũng phát sinh phí nhỏ. Nhớ **destroy** sau khi chụp báo cáo.

### 3.3. Chuẩn bị

**Yêu cầu**

- Tài khoản **AWS Sandbox / Learner Lab**, region `us-east-1`.
- Key Pair tên `lab01-key` (hoặc tên khác) tạo **trong tài khoản sandbox**: EC2 → Key Pairs → Create key pair.
- IP public của bạn dạng `x.x.x.x/32` (chạy `curl ifconfig.me`).
- Terraform `>= 1.10` (chỉ cần nếu chạy local).

**Đẩy mã nguồn lên GitHub**

```powershell
git init
git add .
git commit -m "Lab 2 - Terraform + GitHub Actions + Checkov"
git branch -M main
git remote add origin https://github.com/<username>/NT548-Lab2.git
git push -u origin main
```

**Lấy credentials từ Learner Lab (làm lại mỗi lần Start Lab)**

1. **Start Lab**, chờ chấm xanh, bấm **AWS Details → AWS CLI: Show**.
2. Copy 3 giá trị `aws_access_key_id`, `aws_secret_access_key`, `aws_session_token`.
3. Cập nhật vào GitHub Secrets (cách nhanh bằng GitHub CLI):

```powershell
gh secret set AWS_ACCESS_KEY_ID     --repo <username>/NT548-Lab2
gh secret set AWS_SECRET_ACCESS_KEY --repo <username>/NT548-Lab2
gh secret set AWS_SESSION_TOKEN     --repo <username>/NT548-Lab2
```

**Cấu hình GitHub**

Vào **Settings → Secrets and variables → Actions**:

| Loại | Tên | Giá trị |
|---|---|---|
| Secret | `AWS_ACCESS_KEY_ID` | Lấy ở bước trên |
| Secret | `AWS_SECRET_ACCESS_KEY` | Lấy ở bước trên |
| Secret | `AWS_SESSION_TOKEN` | Lấy ở bước trên |
| Secret | `MY_IP` | IP của bạn, dạng `x.x.x.x/32` |
| Variable | `TF_STATE_BUCKET` | Tên S3 bucket (duy nhất toàn cầu, ví dụ `nt548-lab2-tfstate-24520655`). Pipeline tự tạo nếu chưa có |
| Variable | `KEY_NAME` | Tên Key Pair, ví dụ `lab01-key` |
| Variable | `AWS_REGION` | `us-east-1` (tùy chọn, mặc định là `us-east-1`) |

Vào **Settings → Environments → New environment** tạo `production`, bật **Required reviewers** (chọn chính bạn) để có bước duyệt trước khi apply.

> Key hết hạn khi lab hết giờ. Nếu job báo `ExpiredToken` / `InvalidClientTokenId` thì Start Lab lại, cập nhật 3 secret rồi **Re-run jobs**. Sandbox không tạo được IAM role/user, OIDC nên code dùng sẵn `LabRole` và `LabInstanceProfile`.

### 3.4. Chạy pipeline

1. Tạo nhánh mới, sửa code Terraform, mở **Pull Request** vào `main`: chạy `checkov`, `validate`, `plan`. Xem plan ở trang **Summary** của run.
2. Merge PR: pipeline chạy lại và dừng ở job `apply` chờ duyệt. Bấm **Review deployments → Approve** để apply.
3. Xem kết quả Checkov: tab **Actions** (log `Run Checkov`) và tab **Security → Code scanning** (nếu repo bật được).
4. Xóa hạ tầng: **Actions → Terraform Destroy → Run workflow**, gõ `destroy`.

**Demo Checkov bắt lỗi (chụp báo cáo)**

Tạo nhánh thử, sửa `module/security_group/main.tf` cho rule SSH của Public EC2 thành `cidr_ipv4 = "0.0.0.0/0"` (hoặc bỏ `encrypted = true` ở module `ec2`), mở PR: job `checkov` **fail** và chặn plan/apply. Đóng PR sau khi chụp ảnh.

### 3.5. Chạy local (tùy chọn)

```powershell
cd Terraform
Copy-Item terraform.tfvars.example terraform.tfvars      # sửa my_ip, key_name
Copy-Item backend.hcl.example backend.hcl                # sửa tên bucket
# Dán 3 biến AWS_* của Learner Lab vào PowerShell trước:
# $env:AWS_ACCESS_KEY_ID=...; $env:AWS_SECRET_ACCESS_KEY=...; $env:AWS_SESSION_TOKEN=...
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

### 3.6. Kiểm tra kết quả triển khai

Dùng lại bộ test case TC1 đến TC14 của Bài 01 (kiểm tra VPC, subnet, IGW, NAT, route table, SG, EC2, SSH qua jump host, test âm). Test case bổ sung cho Bài 02:

| TC | Nội dung | Kết quả mong đợi |
|---|---|---|
| TC15 | Pipeline trên PR | `checkov`, `validate`, `plan` đều xanh |
| TC16 | Checkov bắt lỗi | Mở PR có rule SSH `0.0.0.0/0`: job `checkov` fail, `plan` không chạy |
| TC17 | Duyệt apply | Job `apply` ở trạng thái Waiting, sau khi Approve thì tạo tài nguyên thành công |
| TC18 | Remote state | `aws s3 ls s3://<bucket>/lab02/` có `terraform.tfstate` |
| TC19 | Flow Logs | `aws logs describe-log-groups --log-group-name-prefix /aws/vpc/lab02` có log group, `kmsKeyId` khác rỗng |
| TC20 | Destroy | Workflow Terraform Destroy thành công, NAT Gateway ở trạng thái `deleted` |

### 3.7. Dọn dẹp

Sau Terraform Destroy, nếu không dùng nữa thì xóa bucket state:

```powershell
aws s3 rb s3://<bucket> --force
```
<<<<<<< HEAD
=======

---

## 4. Phần 2: CloudFormation + CodePipeline

_Sẽ được bổ sung sau._

---

## 5. Phần 3: Jenkins CI/CD cho ứng dụng microservices

Dùng Jenkins để tự động hóa build, test và deploy ứng dụng microservices trên Docker và Kubernetes, tích hợp **SonarQube** (chất lượng mã nguồn) và **Trivy** (bảo mật). Mã nguồn nằm trong [`Phan3-Jenkins/`](Phan3-Jenkins/).

### 5.1. Kiến trúc ứng dụng

| Thành phần | Công nghệ | Cổng | Vai trò |
|---|---|---|---|
| `frontend` | Java 17, Spring Boot | 8000 | Trang web hiển thị dữ liệu, gọi hai backend |
| `user-service` | Java 17, Spring Boot, JPA | 5001 | API người dùng (`/users`), lưu vào `users_db` |
| `product-service` | Python 3.12, Flask, SQLAlchemy | 5002 | API sản phẩm (`/products`), lưu vào `products_db`, gọi `user-service` để lấy tên chủ sở hữu |
| `postgres` | PostgreSQL 16 (Docker) | 5432 | Một server, hai database riêng (`users_db`, `products_db`), mỗi service một user riêng |

Luồng gọi: `frontend` → `user-service` và `product-service`; `product-service` → `user-service`; hai backend → `postgres`.

### 5.2. Yêu cầu môi trường

Môi trường đã dùng để thực hiện: Windows, Docker Desktop. Toàn bộ chạy **local** (không dùng AWS).

- **Docker Desktop** (WSL2), bật **containerd image store** (Settings → General).
- **Kubernetes** trong Docker Desktop: Settings → Kubernetes → Enable, chọn cluster type **kind**, 1 node.
- **kubectl** trên máy.
- **Jenkins** (cổng 8080) và **SonarQube** (cổng 9000) chạy bằng container. Container Jenkins cần:
  - Có Docker CLI và `kubectl`.
  - Mount `/var/run/docker.sock` để điều khiển Docker engine của máy.
  - Thư mục `jenkins_home` mount ra ổ đĩa của máy (bind mount).
- Plugin Jenkins: Pipeline, Git, Credentials Binding, JUnit.

### 5.3. Chạy nhanh bằng Docker Compose (không cần Kubernetes)

```powershell
git clone https://github.com/Huy99-gif/NT548-Lab2.git
cd NT548-Lab2\Phan3-Jenkins
docker compose up --build
```

Mở `http://localhost:8000`: thấy hai bảng Users và Products là chạy đúng.

Ghi chú:
- Nếu cổng 5432 trên máy đã bị chiếm, đổi mapping cổng của `postgres` trong `docker-compose.yml` (ví dụ `"5433:5432"`). Các service gọi nhau qua mạng nội bộ nên không bị ảnh hưởng.
- `postgres/init.sql` chỉ chạy lần đầu khi volume còn rỗng. Muốn tạo lại từ đầu: `docker compose down -v`.

### 5.4. Cấu hình Jenkins

**a) Cho Jenkins truy cập cluster Kubernetes**

1. Copy kubeconfig của máy vào thư mục home của Jenkins:
   ```powershell
   New-Item -ItemType Directory -Force <jenkins_home>\.kube
   Copy-Item $HOME\.kube\config <jenkins_home>\.kube\config -Force
   ```
2. Lấy cổng API server: `kubectl config view --minify` (dòng `server: https://127.0.0.1:<cổng>`).
3. Trong container Jenkins, `127.0.0.1` là chính nó nên phải đổi sang `host.docker.internal`:
   ```powershell
   docker exec <jenkins-container> kubectl --kubeconfig /var/jenkins_home/.kube/config config unset clusters.docker-desktop.certificate-authority-data
   docker exec <jenkins-container> kubectl --kubeconfig /var/jenkins_home/.kube/config config set-cluster docker-desktop --server=https://host.docker.internal:<cổng> --insecure-skip-tls-verify=true
   docker exec <jenkins-container> kubectl --kubeconfig /var/jenkins_home/.kube/config get nodes
   ```
   Thấy node ở trạng thái `Ready` là xong. Cổng API có thể đổi nếu tạo lại cluster, khi đó chạy lại lệnh `set-cluster` với cổng mới.

**b) Cấu hình SonarQube**

1. Mở `http://localhost:9000`, đăng nhập, vào My Account → Security, tạo token.
2. Trong Jenkins: Manage Jenkins → Credentials → Add Credentials, loại **Secret text**, dán token, ID đặt đúng là `sonar-token`.

**c) Tạo job**

New Item → **Pipeline** → Pipeline script from SCM → Git:
- Repository URL: `https://github.com/Huy99-gif/NT548-Lab2.git`
- Credentials: để `- none -` nếu repo Public. Nếu repo **Private**, thêm credential loại *Username with password* (username GitHub, password là Personal Access Token có quyền `repo`) rồi chọn ở đây.
- Branch: `*/main`
- Script Path: `Phan3-Jenkins/Jenkinsfile`

### 5.5. Pipeline (`Jenkinsfile`)

| Stage | Nội dung |
|---|---|
| Checkout | Lấy mã nguồn từ GitHub |
| Test user-service / frontend | `mvn test` trong container `maven:3.9-eclipse-temurin-17` |
| Test product-service | `pytest` trong container `python:3.12-slim` |
| SonarQube Analysis | Quét mã nguồn bằng `sonar-scanner-cli`, đọc `sonar-project.properties` |
| Build Docker images | Build 3 image, gắn tag theo số build (`:$BUILD_NUMBER`) và `:latest` |
| Trivy Scan (optional) | Quét lỗ hổng HIGH/CRITICAL của 3 image, chỉ chạy khi tick `RUN_TRIVY` |
| Deploy to Kubernetes | Đổi tag trong manifest, `kubectl apply -f k8s/`, chờ `rollout status` |

Tham số khi chạy (Build with Parameters):
- `RUN_TRIVY`: bật quét Trivy (mặc định tắt, lần đầu phải tải cơ sở dữ liệu lỗ hổng nên lâu).
- `ENFORCE_QUALITY_GATE`: bật để pipeline fail nếu SonarQube Quality Gate không đạt (mặc định tắt).

Cách chạy: vào job → **Build with Parameters** → **Build**. Lần đầu mất khoảng 30-40 phút vì phải tải image và thư viện; các lần sau chỉ vài phút nhờ cache.

### 5.6. Kiểm tra kết quả triển khai

**Trên Kubernetes**

```powershell
kubectl get pods
kubectl get deploy -o wide
kubectl get svc
```

Bốn pod (`frontend`, `postgres`, `product-service`, `user-service`) phải ở trạng thái `Running 1/1`, image của ba service có tag trùng số build của Jenkins.

**Trang web**

```powershell
kubectl port-forward svc/frontend 8000:8000
```

Mở `http://localhost:8000`: thấy bảng Users và Products (cột Owner có tên người).

**Dữ liệu trong PostgreSQL**

```powershell
kubectl exec deploy/postgres -- psql -U user_svc -d users_db -c "SELECT * FROM users;"
kubectl exec deploy/postgres -- psql -U product_svc -d products_db -c "SELECT * FROM products;"
```

**SonarQube:** mở `http://localhost:9000`, project `microservices-demo` hiển thị kết quả phân tích (bug, vulnerability, code smell, Quality Gate).

**Trivy:** mở Console Output của build (đã tick `RUN_TRIVY`), tìm phần log stage Trivy để xem bảng lỗ hổng của từng image.

**Kết quả test:** trang build trong Jenkins → **Test Result**.

---

## 6. Lưu ý chung

- **Phần 1:** credentials Learner Lab đổi mỗi lần Start Lab; nhớ cập nhật GitHub Secrets và destroy hạ tầng sau khi chụp báo cáo để tránh phát sinh chi phí.
- **Phần 3:** mật khẩu database trong `postgres/init.sql`, `docker-compose.yml` và `k8s/postgres.yaml` là mật khẩu mẫu dùng cho bài lab, ba nơi phải khớp nhau. Không dùng cho môi trường thật.
- **Phần 3:** image được build và dùng ngay trên Docker engine của máy (cluster kind dùng chung), nên pipeline không đẩy image lên registry. Nếu chạy trên cluster ở máy khác thì cần thêm stage push image và credential registry.
- **Phần 3:** pipeline dùng file kubeconfig đặt sẵn trong `jenkins_home` (`/var/jenkins_home/.kube/config`), không đưa file này vào repo.
>>>>>>> e6d9dee (Fix readme)

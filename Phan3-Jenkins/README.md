# Microservices Demo - CI/CD với Jenkins, SonarQube, Trivy trên Kubernetes (local)

Bài thực hành NT548 - Lab 02, câu 3: dùng Jenkins để tự động hóa build, test và deploy ứng dụng microservices trên Docker và Kubernetes, tích hợp SonarQube (chất lượng mã nguồn) và Trivy (bảo mật).

Thư mục này là **Phần 3** của repo https://github.com/Huy99-gif/NT548-Lab2 (đường dẫn: `Phan3-Jenkins/`).

## 1. Kiến trúc ứng dụng

| Thành phần | Công nghệ | Cổng | Vai trò |
|---|---|---|---|
| `frontend` | Java 17, Spring Boot | 8000 | Trang web hiển thị dữ liệu, gọi hai backend |
| `user-service` | Java 17, Spring Boot, JPA | 5001 | API người dùng (`/users`), lưu vào `users_db` |
| `product-service` | Python 3.12, Flask, SQLAlchemy | 5002 | API sản phẩm (`/products`), lưu vào `products_db`, gọi `user-service` để lấy tên chủ sở hữu |
| `postgres` | PostgreSQL 16 (Docker) | 5432 | Một server, hai database riêng (`users_db`, `products_db`), mỗi service một user riêng |

Luồng gọi: `frontend` -> `user-service` và `product-service`; `product-service` -> `user-service`; hai backend -> `postgres`.

## 2. Cấu trúc thư mục

```
Phan3-Jenkins/
├── frontend/           # Spring Boot + trang index.html, Dockerfile, test
├── user-service/       # Spring Boot + JPA, Dockerfile, test
├── product-service/    # Flask + SQLAlchemy, Dockerfile, test (pytest)
├── postgres/init.sql   # Tao user va database cho tung service (docker compose)
├── k8s/                # Manifest Kubernetes (Deployment, Service, Secret, PVC...)
├── docker-compose.yml  # Chay nhanh toan bo he thong khong can Kubernetes
├── Jenkinsfile         # Pipeline CI/CD
└── sonar-project.properties
```

## 3. Yêu cầu môi trường

Môi trường đã dùng để thực hiện: Windows, Docker Desktop.

- **Docker Desktop** (WSL2), bật **containerd image store** (Settings -> General).
- **Kubernetes** trong Docker Desktop: Settings -> Kubernetes -> Enable, chọn cluster type **kind**, 1 node.
- **kubectl** trên máy.
- **Jenkins** và **SonarQube** chạy bằng container (Jenkins cổng 8080, SonarQube cổng 9000). Container Jenkins cần:
  - Có Docker CLI và `kubectl`.
  - Mount `/var/run/docker.sock` để điều khiển Docker engine của máy.
  - Thư mục `jenkins_home` mount ra ổ đĩa của máy (bind mount).
- Plugin Jenkins: Pipeline, Git, Credentials Binding, JUnit.

## 4. Chạy nhanh bằng Docker Compose (không cần Kubernetes)

```powershell
git clone https://github.com/Huy99-gif/NT548-Lab2.git
cd NT548-Lab2\Phan3-Jenkins
docker compose up --build
```

Mở `http://localhost:8000`: thấy hai bảng Users và Products là chạy đúng.

Ghi chú:
- Nếu cổng 5432 trên máy đã bị chiếm, đổi mapping cổng của `postgres` trong `docker-compose.yml` (ví dụ `"5433:5432"`). Các service gọi nhau qua mạng nội bộ nên không bị ảnh hưởng.
- `postgres/init.sql` chỉ chạy lần đầu khi volume còn rỗng. Muốn tạo lại từ đầu: `docker compose down -v`.

## 5. Cấu hình Jenkins để chạy pipeline

**5.1. Cho Jenkins truy cập cluster Kubernetes**

1. Copy kubeconfig của máy vào thư mục home của Jenkins:
   ```powershell
   New-Item -ItemType Directory -Force <jenkins_home>\.kube
   Copy-Item $HOME\.kube\config <jenkins_home>\.kube\config -Force
   ```
2. Lấy cổng API server: `kubectl config view --minify` (dòng `server: https://127.0.0.1:<cổng>`).
3. Trong container Jenkins, 127.0.0.1 là chính nó nên phải đổi sang `host.docker.internal`:
   ```powershell
   docker exec <jenkins-container> kubectl --kubeconfig /var/jenkins_home/.kube/config config unset clusters.docker-desktop.certificate-authority-data
   docker exec <jenkins-container> kubectl --kubeconfig /var/jenkins_home/.kube/config config set-cluster docker-desktop --server=https://host.docker.internal:<cổng> --insecure-skip-tls-verify=true
   docker exec <jenkins-container> kubectl --kubeconfig /var/jenkins_home/.kube/config get nodes
   ```
   Thấy node ở trạng thái `Ready` là xong. Lưu ý: cổng API có thể đổi nếu tạo lại cluster, khi đó chạy lại lệnh `set-cluster` với cổng mới.

**5.2. Cấu hình SonarQube**

1. Mở `http://localhost:9000`, đăng nhập, vào My Account -> Security, tạo token.
2. Trong Jenkins: Manage Jenkins -> Credentials -> Add Credentials, loại **Secret text**, dán token, ID đặt đúng là `sonar-token`.

**5.3. Tạo job**

New Item -> **Pipeline** -> Pipeline script from SCM -> Git:
- Repository URL: `https://github.com/Huy99-gif/NT548-Lab2.git`
- Credentials: để `- none -` nếu repo Public. Nếu repo **Private**, thêm credential loại *Username with password* (username GitHub, password là Personal Access Token có quyền `repo`) rồi chọn ở đây.
- Branch: `*/main`
- Script Path: `Phan3-Jenkins/Jenkinsfile`

## 6. Pipeline (`Jenkinsfile`)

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

Cách chạy: vào job -> **Build with Parameters** -> **Build**. Lần đầu mất khoảng 30-40 phút vì phải tải image và thư viện; các lần sau chỉ vài phút nhờ cache.

## 7. Kiểm tra kết quả triển khai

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

**Kết quả test:** trang build trong Jenkins -> **Test Result**.

## 8. Lưu ý

- Mật khẩu database trong `postgres/init.sql`, `docker-compose.yml` và `k8s/postgres.yaml` là mật khẩu mẫu dùng cho bài lab, ba nơi phải khớp nhau. Không dùng cho môi trường thật.
- Image được build và dùng ngay trên Docker engine của máy (cluster kind dùng chung), nên pipeline này không đẩy image lên registry. Nếu chạy trên cluster nằm ở máy khác thì cần thêm stage push image và credential registry.
- Pipeline dùng file kubeconfig đặt sẵn trong `jenkins_home` (`/var/jenkins_home/.kube/config`), không đưa file này vào repo.

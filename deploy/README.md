# Hướng dẫn Deploy Pilot 2 EC2 (Docker Multi-Stage)

Kiến trúc tách 2 EC2:
- **EC2 BE (`16.179.162.60`)**: SQL Server 2022 (`127.0.0.1:1433`), Qdrant (`127.0.0.1:6333`), Java Spring Boot (`8080`), Python AI Service (`8001`).
- **EC2 FE (`32.237.76.176`)**: Flutter Web Release + Nginx Reverse Proxy (`80`, tùy chọn `443` với Caddy khi có domain).

---

## 1. Cấu hình AWS Security Group

- **EC2 BE (`16.179.162.60`):**
  - `TCP 22` (SSH): chỉ IP máy bạn.
  - `TCP 8080` & `TCP 8001`: **chỉ cho phép từ `32.237.76.176/32`** (EC2 FE). Không mở `1433` hay `6333` ra Internet.
- **EC2 FE (`32.237.76.176`):**
  - `TCP 22` (SSH): chỉ IP máy bạn.
  - `TCP 80` (HTTP) & `TCP 443` (HTTPS): `0.0.0.0/0`.

---

## 2. Chuẩn bị `.env.be` & Deploy từ PowerShell

1. Tạo `deploy/.env.be` từ `deploy/.env.be.example` và điền mật khẩu SQL, `JWT_SECRET`, `OPENROUTER_API_KEY`, `WEATHERAPI_KEY`, MoMo key.
2. Deploy EC2 BE:
   ```powershell
   .\deploy\deploy-be.ps1 -KeyPath "C:\path\to\key.pem"
   ```
   *(Nếu EC2 dùng Amazon Linux thay vì Ubuntu, thêm `-User ec2-user`.)*
3. Deploy EC2 FE:
   ```powershell
   .\deploy\deploy-fe.ps1 -KeyPath "C:\path\to\key.pem"
   ```

---

## 3. Khôi phục CSDL SQL Server & Nạp Qdrant lần đầu trên EC2 BE

1. Backup DB `appDatSan` ở máy local ra file `appDatSan.bak` rồi copy lên EC2 BE vào `~/datsan-be/deploy/backups/appDatSan.bak`.
2. Restore trong container `datsan-mssql`:
   ```bash
   sudo docker exec -it datsan-mssql /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P '<MSSQL_PASSWORD>' -C -Q \
     "RESTORE DATABASE appDatSan FROM DISK='/var/opt/mssql/backups/appDatSan.bak' WITH REPLACE, MOVE 'appDatSan' TO '/var/opt/mssql/data/appDatSan.mdf', MOVE 'appDatSan_log' TO '/var/opt/mssql/data/appDatSan_log.ldf'"
   ```
3. Nạp dữ liệu vào Qdrant từ bên trong container `datsan-ai`:
   ```bash
   sudo docker exec -it datsan-ai python -m app.ingest.run_ingest
   ```

---

## 4. Khi gắn Domain + HTTPS (khuyên dùng cho Mic & Vị trí trên trình duyệt)

1. Trỏ bản ghi DNS `A` của domain (VD `datsan.yourdomain.com`) về IP **`32.237.76.176`**.
2. Sửa `deploy/Caddyfile.example` thành `~/datsan-fe/deploy/Caddyfile`, đổi `ports` của `frontend` trong `docker-compose.fe.yml` thành `expose: ["80"]`, rồi chạy:
   ```bash
   sudo docker compose -f deploy/docker-compose.fe.yml --profile ssl up -d
   ```
   Caddy sẽ tự cấp chứng chỉ SSL Let's Encrypt miễn phí và chuyển HTTP → HTTPS.

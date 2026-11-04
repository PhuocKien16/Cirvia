# Hướng dẫn Chạy Dự án Cirvia trên Windows (IntelliJ IDEA & CLI)

Tài liệu này hướng dẫn chi tiết cách cấu hình môi trường, khởi động cơ sở dữ liệu MySQL, và chạy 3 ứng dụng trong hệ thống Cirvia: **Backend Spring Boot** (bằng IntelliJ IDEA hoặc Maven CLI), **Web Admin Vue 3**, và **Mobile App Flutter Android**.

---

## 1. Khởi chạy Backend bằng IntelliJ IDEA (Phương án chính)

### 1.1. Mở dự án trong IntelliJ IDEA
1. Mở IntelliJ IDEA -> Chọn **File** -> **Open...**
2. Điều hướng và chọn tệp `backend/pom.xml` (hoặc chọn thư mục gốc `Cirvia` rồi đợi IntelliJ tải Maven module `backend`).
3. Chọn **Open as Project**.
4. Cấu hình SDK & Maven trong IntelliJ:
   - Vào **File** -> **Project Structure** -> **Project**:
     - **SDK**: Chọn **JDK 17** (khớp với cấu hình `<java.version>17</java.version>` trong `pom.xml`, hoặc JDK 21/25).
     - **Language level**: `17 - Sealed types, always-strict floating-point, etc.`
   - Vào **Settings / Preferences** -> **Build, Execution, Deployment** -> **Build Tools** -> **Maven**:
     - Đảm bảo dùng **Bundled Maven** (có sẵn trong IntelliJ).

### 1.2. Cấu hình Biến môi trường (Environment Variables) trong IntelliJ
> [!IMPORTANT]
> **Spring Boot KHÔNG tự động nạp file `.env`**. File `backend/.env.example` chỉ có tính chất tham khảo. Bạn cần thiết lập các biến môi trường trực tiếp trong cấu hình chạy (Run Configuration) của IntelliJ IDEA.

1. Vào menu **Run** -> **Edit Configurations...**
2. Tìm hoặc tạo mới mục **Spring Boot** (hoặc **Application**) cho class `vn.cirvia.CirviaApplication`:
   - **Main class**: `vn.cirvia.CirviaApplication`
   - **Environment variables**: Nhấn biểu tượng thư mục hoặc nhập chuỗi sau:
     ```text
     DB_URL=jdbc:mysql://localhost:3306/cirvia?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=UTF-8;DB_USERNAME=root;DB_PASSWORD=;JWT_SECRET=cirviaSecureSecretKeyMustBeAtLeast32BytesLengthForHmacSha256!;SEED_DEMO_DATA=true;WEB_ALLOWED_ORIGIN=http://localhost:5173
     ```
     *(Lưu ý: Thay `DB_PASSWORD` bằng mật khẩu MySQL của bạn nếu có; `SEED_DEMO_DATA=true` để tự động tạo tài khoản Admin/User mẫu trong môi trường dev).*
3. Nhấn **Apply** và **OK**.

### 1.3. Khởi tạo Cơ sở dữ liệu MySQL
1. Bật dịch vụ MySQL Server (bằng XAMPP Control Panel hoặc dịch vụ MySQL của Windows).
2. Mở MySQL client (MySQL Workbench, phpMyAdmin, DBeaver, hoặc MySQL CLI) và tạo database:
   ```sql
   CREATE DATABASE IF NOT EXISTS cirvia CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   ```
3. Khi khởi chạy `CirviaApplication.main()`, Flyway sẽ tự động thực hiện:
   - `V1__init_auth_schema.sql`: Khởi tạo bảng `users` và `user_sessions`.
   - `V2__add_session_indexes.sql`: Tạo index cho `token_hash` và `revoked_at`.
   - `DataInitializer`: Tạo tài khoản admin `admin@cirvia.vn` và user `user@cirvia.vn` (vì đã bật `SEED_DEMO_DATA=true`).

### 1.4. Chạy và Kiểm tra Health
- Nhấn nút **Run** (Shift + F10) hoặc **Debug** (Shift + F9) `CirviaApplication` trong IntelliJ.
- Mở trình duyệt hoặc terminal kiểm tra:
  - **Health API**: `http://localhost:8080/api/v1/health`
    ```json
    {
      "status": "UP",
      "application": "Cirvia"
    }
    ```
  - **Swagger UI**: `http://localhost:8080/swagger-ui.html`

---

## 2. Phương án Bổ sung: Chạy Backend bằng Maven CLI

Nếu không dùng IntelliJ, bạn có thể chạy bằng dòng lệnh:
```powershell
cd E:\HOCTAP\26-27\DACS4\Cirvia\backend

# Thiết lập biến môi trường trong session PowerShell:
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
$env:Path = "$env:JAVA_HOME\bin;" + $env:Path
$env:DB_URL = "jdbc:mysql://localhost:3306/cirvia?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=UTF-8"
$env:DB_USERNAME = "root"
$env:DB_PASSWORD = ""
$env:JWT_SECRET = "cirviaSecureSecretKeyMustBeAtLeast32BytesLengthForHmacSha256!"
$env:SEED_DEMO_DATA = "true"

# Chạy backend:
mvn spring-boot:run
```

---

## 3. Khởi chạy Web Admin (Vue 3 + PrimeVue 4)

### 3.1. Cài đặt & Chạy
Yêu cầu Node.js v20+ / npm v10+.
```powershell
cd E:\HOCTAP\26-27\DACS4\Cirvia\web-admin
npm install
npm run dev
```
Trình duyệt sẽ mở tại `http://localhost:5173`.

### 3.2. Chế độ Hoạt động (VITE_DATA_MODE)
Tạo file `web-admin/.env`:
- **Chế độ API thật (Kết nối Backend Spring Boot)**:
  ```env
  VITE_API_BASE_URL=http://localhost:8080/api/v1
  VITE_DATA_MODE=api
  ```
- **Chế độ Mock (Độc lập, không cần Backend / MySQL)**:
  ```env
  VITE_API_BASE_URL=http://localhost:8080/api/v1
  VITE_DATA_MODE=mock
  ```

### 3.3. Kiểm thử Phân quyền trên Web Admin
1. **Đăng nhập Admin**:
   - `admin@cirvia.vn` / `Admin@Cirvia2026!` -> Đăng nhập thành công, vào Dashboard, kiểm tra API Health `UP`.
2. **Đăng nhập User thông thường**:
   - `user@cirvia.vn` / `User@Cirvia2026!` -> Bị từ chối quyền (*"Tài khoản không có quyền quản trị viên (ADMIN)"*).
3. **Đăng xuất (Logout)**:
   - Thu hồi phiên trên backend và xóa sạch phiên lưu ở client.

---

## 4. Khởi chạy Mobile App (Flutter Android)

### 4.1. Cài đặt & Chạy
Mở terminal tại thư mục `mobile/`:
```powershell
cd E:\HOCTAP\26-27\DACS4\Cirvia\mobile
```

### 4.2. Khởi chạy trên thiết bị / máy ảo
- **Chế độ Mock (Offline testing)**:
  ```powershell
  flutter run --dart-define=DATA_MODE=mock
  ```
- **Chế độ API thật (Máy ảo Android Emulator)**:
  *(Máy ảo Android ánh xạ localhost máy tính qua địa chỉ `10.0.2.2`)*:
  ```powershell
  flutter run --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1
  ```
- **Chế độ API thật (Thiết bị thật kết nối qua Wi-Fi)**:
  *(Thay IP máy tính của bạn, ví dụ `192.168.1.15`)*:
  ```powershell
  flutter run --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://192.168.1.15:8080/api/v1
  ```

### 4.3. Kiểm thử trên Mobile
- **Phục hồi phiên**: Mở app tự động xác thực token với `/auth/me`, nếu phiên hợp lệ sẽ vào thẳng Bảng tin.
- **Xác thực**: Đăng ký tài khoản mới (vai trò `USER`), đăng nhập, kiểm tra trạng thái Health `UP`.
- **Đăng xuất**: Xóa phiên an toàn và chuyển về màn hình đăng nhập.

---

## 5. Kiểm tra Cấu trúc Toàn dự án
Bất cứ lúc nào, bạn có thể chạy script kiểm tra:
```powershell
powershell -ExecutionPolicy Bypass -File scripts\check_structure.ps1
```
Output: `Architecture scaffold OK. Modular structure and files verified.`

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
> Spring Boot không tự nạp `.env` hoặc `.env.example`. Từ FIX-T25B, Cirvia chủ động import `backend/.env.local` khi chạy từ thư mục gốc, hoặc `.env.local` khi chạy từ backend; profile `test` không import file này. File local dùng dạng `NAME=value`, không bọc key trong dấu nháy và không đưa vào Git. Biến môi trường của IDE/process có ưu tiên cao hơn file local. Cấu hình `cirvia` hiện có đã chứa các biến DB/JWT cần thiết.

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
  - `V3`–`V5`: Bảng bài viết/bình luận, báo cáo và quan hệ kết bạn.
  - `V6`: Cho phép trạng thái `REMOVED` khi hủy kết bạn. Backend nhận diện server
    thực tế và chọn bản MySQL (`db/vendor/mysql`) hoặc MariaDB cục bộ
    (`db/vendor/mariadb`), kể cả khi URL dùng `jdbc:mysql:`. Không cần đổi driver.
   - `DataInitializer`: Tạo tài khoản admin `admin@cirvia.vn` và user `user@cirvia.vn` (vì đã bật `SEED_DEMO_DATA=true`).

Nếu gặp `Detected failed migration to version 6`:

- Đọc lỗi Flyway đầu tiên trước chuỗi lỗi Tomcat/JWT/JPA. MariaDB dùng
  `DROP CONSTRAINT`, còn bản V6 MySQL dùng `DROP CHECK`.
- Dừng backend, backup đầy đủ schema + data và kiểm tra `SELECT VERSION()`,
  `flyway_schema_history`, `SHOW CREATE TABLE friendships`. Nếu V6 lỗi vì cú pháp
  và schema vẫn nguyên V5, thử phục hồi bản backup vào database riêng trước.
- Chỉ sau khi kiểm tra không có thay đổi dở dang và V1–V5 không lệch checksum,
  dùng thao tác Flyway `repair` một lần với cả location chung và đúng vendor
  location, rồi migrate. Không chạy repair tự động, không xóa database, không
  sửa checksum migration thành công và không tắt validation để bỏ qua lỗi.
- Với build tăng dần từ bản cũ: xóa **riêng output cũ**
  `backend/target/classes/db/migration/V6__allow_removed_friendship_status.sql`
  nếu còn, rồi build lại để tránh trùng version. Không xóa V6 ở source vendor.
  Không dùng `mvn clean` khi `target` đang chứa database kiểm thử cần giữ.
- Lần lỗi trên database `cirvia` ngày 11/11/2026 đã được sao lưu và phục hồi;
  xem [báo cáo sửa V6](reports/FIX-FLYWAY-V6-IMPLEMENTATION.md). Có thể chạy lại
  cấu hình IntelliJ hiện có, không cần thay biến môi trường cho dialect.

### 1.4. Chạy và Kiểm tra Health

Hibernate nhận diện dialect theo server thực tế; MariaDB cục bộ qua MySQL
Connector/J được chọn `MariaDBDialect`, MySQL chính thức vẫn dùng MySQL.
Không cần thay JDBC driver hoặc Flutter URL vì lựa chọn dialect này.

Nếu bấm **Kết bạn** gặp `SQL syntax ... near 'share'` / `FOR SHARE`:

- Đây là truy vấn khóa đọc sinh theo MySQL dialect trong khi server là MariaDB,
  không phải lỗi nút Flutter. Xác nhận bằng `SELECT VERSION()`.
- Dùng source có `HibernateDialectConfiguration`; cấu hình mặc định không còn
  cố định `hibernate.dialect=MySQLDialect`. Nếu Run Configuration/biến môi trường
  có `spring.jpa.properties.hibernate.dialect` hoặc `spring.jpa.database-platform`
  ép MySQL trên MariaDB, bỏ override đó để backend nhận diện server.
- **Stop rồi Run lại backend** trong IntelliJ để nạp cấu hình/class mới, sau đó
  thử lại lời mời. Không cần xóa dữ liệu, repair Flyway hoặc bỏ cơ chế khóa.
- Backend trả thông báo chung cho lỗi 500; chi tiết SQL chỉ nằm trong server log.
  Xem [quyết định sửa dialect](decisions/0011-hibernate-database-dialect.md).

- Cấu hình `cirvia` hiện tại dùng program argument `--server.port=8888`. Chạy một lượt backend trên cổng này; dừng lượt cũ trước khi Run lại. `application.yml` dùng cổng mặc định 8080 khi không có override. Các URL client cần khớp cổng backend thực tế.
- Chọn cấu hình **`cirvia`**, rồi nhấn **Run** (Shift + F10) hoặc **Debug** (Shift + F9). Một cấu hình `CirviaApplication` mới tạo chỉ có main class chưa thay thế được các biến DB/JWT và program argument của `cirvia`.
- Mở trình duyệt hoặc terminal kiểm tra:
  - **Health API với cấu hình hiện tại**: `http://localhost:8888/api/v1/health`
    ```json
    {
      "status": "UP",
      "application": "Cirvia"
    }
    ```
  - **Swagger UI với cấu hình hiện tại**: `http://localhost:8888/swagger-ui.html`

### 1.5. Lỗi ApplicationContext khi chạy thêm một backend

`Error starting ApplicationContext` và tên logger `LoggingFailureAnalysisReporter` là thông báo tổng quát. Đọc tiếp khối **Description / Action** hoặc nguyên nhân **Caused by** trong cùng lượt chạy để xác định lỗi.

Nếu có `Port 8888 was already in use`, kiểm tra process đang lắng nghe:

```powershell
netstat -ano -p tcp | Select-String ':8888\s+.*LISTENING'
```

Cột cuối là PID. Đối chiếu PID với backend Cirvia đang chạy, dừng lượt đó bằng **Stop** trong IDE hoặc dừng đúng process Cirvia được xác định, rồi Run lại cấu hình `cirvia`. APK dev hiện trỏ tới `10.0.2.2:8888`, vì vậy giữ cổng 8888 khi chuyển quyền chạy từ terminal sang IDE.

Ngày 15/11/2026 đã phát hiện bản Task 16 chạy nền chiếm cổng 8888, trong khi IntelliJ cũng dùng 8888. Đã dừng process nền đó, kiểm tra backend khởi động và health UP bằng cấu hình DB/Gmail hiện có, sau đó dừng lượt kiểm tra để bàn giao cổng cho IntelliJ. MySQL vẫn chạy. Nếu lỗi còn xuất hiện sau Run lại, lấy toàn bộ khối **Description / Action / Caused by** của lượt mới và che thông tin nhạy cảm trước khi chia sẻ.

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
# Tạo cấu hình local nếu chưa có; giữ nguyên cấu hình riêng đã tồn tại.
if (-not (Test-Path .env.local)) { Copy-Item .env.example .env.local }
npm run dev
```
Trình duyệt sẽ mở tại `http://localhost:5173`.

### 3.2. Chế độ Hoạt động (VITE_DATA_MODE)
Đặt cấu hình phát triển trong `web-admin/.env.local` (đã được Git ignore).
Vite không tự đọc `.env.example`; cần sao chép như bước 3.1 hoặc tạo `.env.local`.
- **Chế độ API thật (Kết nối Backend Spring Boot)**:
  ```env
  VITE_API_BASE_URL=http://localhost:8888/api/v1
  VITE_DATA_MODE=api
  ```
- **Chế độ Mock (Độc lập, không cần Backend / MySQL)**:
  ```env
  VITE_API_BASE_URL=http://localhost:8888/api/v1
  VITE_DATA_MODE=mock
  ```

URL mẫu và URL dự phòng của client khớp backend IntelliJ hiện tại ở cổng **8888**.
Nếu chạy backend CLI không override (cổng mặc định **8080**), đặt
`VITE_API_BASE_URL=http://localhost:8080/api/v1` trong cấu hình local cho lượt chạy đó.
Biến môi trường của terminal và file theo mode như `.env.development` hoặc
`.env.development.local` có thể ghi đè `.env.local`; kiểm tra chúng nếu URL vẫn sai.
**Dừng rồi chạy lại `npm run dev` sau khi sửa `.env*`**, sau đó tải lại trang.
Các biến `VITE_*` được đưa vào frontend, chỉ dùng cho cấu hình public; không đặt
API key, token hoặc mật khẩu trong đó.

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
  flutter run --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1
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
# Tasks 17–18: Quên/Đổi mật khẩu (V11 đã triển khai DB dev chính)

Người dùng đã duyệt "Duyệt V11 và triển khai" ngày 15/11/2026. [V11](../../backend/src/main/resources/db/migration/V11__password_recovery.sql) được chuyển nguyên byte vào Flyway chính và đã áp dụng thành công; backend 8888 cùng APK emulator đã cập nhật. Toàn bộ 5 users/40 session rows khớp fingerprint trước/sau migration. Không sửa comment PROPOSED còn trong SQL đã áp dụng: đó là nội dung đã duyệt, không phải trạng thái triển khai hiện tại. Xem [ADR 0016](decisions/0016-password-recovery-and-change.md) và [báo cáo Task 17–18](reports/task17-18-password-recovery-and-change.md).

`PASSWORD_RECOVERY_ENABLED=true` đã được đặt trong process đang chạy và Run Configuration `cirvia` của IntelliJ; `SEED_DEMO_DATA=false`. Tái sử dụng toàn bộ Gmail SMTP/STARTTLS và `REGISTRATION_OTP_SECRET` hiện có; không cần Gmail account, App Password hay secret thứ hai. Môi trường khác vẫn mặc định flag false; Spring không tự đọc `.env.example`.

Lượt triển khai đầu chạy bằng JAR ngoài nút Run của IntelliJ. Khi người dùng Run thêm backend, cổng 8888 vẫn do JAR PID 14600 giữ; đã dừng đúng JAR, người dùng Run lại thành công và health của backend IntelliJ PID 9416 là UP. Chạy configuration `cirvia` từ thư mục gốc Cirvia, không chạy đồng thời hai backend trên 8888. Nếu một phiên triển khai JAR tương tự vẫn chạy, helper cục bộ bên dưới kiểm tra PID/JAR/cổng trước khi dừng; nó không dừng backend IntelliJ. Helper và evidence nằm trong target bị gitignore; không phải script cài đặt cho máy khác. Trạng thái handoff/health thực tế nằm trong báo cáo Task 17–18.

```powershell
# Từ thư mục gốc Cirvia, chỉ khi cần chuyển backend đang chạy về IntelliJ:
powershell -NoProfile -ExecutionPolicy Bypass -File backend/target/task1718/stop-deployed-main.ps1
# Sau khi helper báo đã dừng đúng backend, bấm Run configuration cirvia trong IntelliJ.
```

Luồng: Login → Quên mật khẩu → nhập email → nhập OTP → đặt mật khẩu mới → Login. Đổi mật khẩu: Cá nhân → Cài đặt & quyền riêng tư → Bảo mật tài khoản → Đổi mật khẩu. Cả hai thành công đều thu hồi mọi phiên cũ tại server và yêu cầu đăng nhập lại. Mật khẩu mới tối thiểu 8 ký tự, tối đa 72 byte UTF-8 theo BCrypt. Cirvia vẫn không lưu mật khẩu gốc.

Recovery trả thông báo **tiếp nhận yêu cầu**, không bảo đảm mail đã gửi: chỉ account ACTIVE khớp đúng email chuẩn hóa được gửi mã, unknown/inactive không bị lộ qua response. Worker gửi SMTP ngoài transaction giữ khóa và không kích hoạt mã chưa gửi. Kiểm tra Inbox/Spam và dùng resend sau cooldown 60 giây. OTP và reset grant có hiệu lực 5 phút; grant chỉ ở memory. Lượt kiểm tra inbox Task 17–18 phải ghi riêng với Task 16; không gửi OTP/password/grant qua chat.

Nếu đăng ký nhận OTP nhưng chưa mở màn nhập mã: API đăng ký hiện chờ SMTP hoàn tất rồi trả receipt. Bản Flutter đã sửa dùng thời gian chờ riêng tối đa 45 giây cho đăng ký/gửi lại mã, có chỉ báo đang xử lý; các request khác vẫn 15 giây. Nếu vẫn hết hạn mà chưa nhận receipt, form dừng loading và hướng dẫn chờ mã/yêu cầu cũ hết hạn 5 phút rồi đăng ký lại. Backend giữ nguyên password/yêu cầu còn hiệu lực khi bấm lại. Email đã có tài khoản vẫn nhận phản hồi chung để bảo vệ thông tin tài khoản; việc bấm nút không tạo user trùng. Dùng Đăng nhập hoặc Quên mật khẩu; màn OTP có lối Đăng nhập hiển thị cho mọi email.

# Task 16: cấu hình đăng ký OTP (V10 đã triển khai trên DB dev chính)

Provider đã chọn: **Gmail SMTP / port 587 / STARTTLS**. Làm theo [hướng dẫn Gmail App Password và biến môi trường Windows](GMAIL_SMTP_WINDOWS.md); email nhận được nhập trực tiếp trong form, không cấu hình recipient cố định.

Người dùng đã duyệt V10 và policy giữ nguyên tài khoản cũ; Flyway đã áp dụng V10 vào DB dev chính ngày 14/11/2026. Đọc [ADR 0015](decisions/0015-email-otp-registration.md) và [báo cáo triển khai](reports/task16-deployment.md). SQL đang ở `backend/src/main/resources/db/migration/V10__email_otp_registration.sql`; không sửa migration đã chạy. API **8888** và APK tương ứng đã nâng đồng bộ. Không dùng form đăng ký mới với backend cũ (contract 201/UserDto cũ tạo user ngay). API chạy từ thư mục gốc Cirvia để giữ uploads; trước khi Run trong IDE cần dừng đúng process Cirvia hiện dùng 8888.

Thiết lập các biến dưới đây trong process/IDE hoặc secret store. Spring không tự đọc `.env.example`. Không đưa giá trị secret vào Git, log hoặc chat:

```text
REGISTRATION_ENABLED=true
REGISTRATION_OTP_SECRET=<secret độc lập, ít nhất 32 byte, do người vận hành cấp>
SMTP_HOST=<host của provider>
SMTP_PORT=587
SMTP_USERNAME=<tài khoản SMTP>
SMTP_PASSWORD=<app password hoặc SMTP credential>
SMTP_FROM=<địa chỉ gửi được provider cho phép>
SMTP_STARTTLS=true
SMTP_SSL_ENABLED=false
```

Mặc định registration OFF, TLS bắt buộc trên port 587, timeout SMTP 5 giây cho connect/read/write, mail debug OFF. Với provider dùng implicit TLS port 465: cấu hình `SMTP_PORT=465`, `SMTP_STARTTLS=false`, `SMTP_SSL_ENABLED=true`. Không tắt cả hai loại TLS khi gửi email thật. JWT secret và OTP secret có trách nhiệm khác nhau; không dùng lại secret sản xuất trong test. Xác minh inbox thật cần email nhận thuộc quyền sử dụng và provider đã cấp quyền gửi. SMTP nhận thư chưa bảo đảm thư vào inbox; kiểm tra Spam và policy provider.

Nhớ đăng nhập: checkbox OFF chỉ giữ phiên trong process; ON lưu token bằng secure storage Task 15. Không lưu password/OTP. Token Task 15 đã lưu vẫn khôi phục được. Quên mật khẩu đã được bật ở Task 17; xem phần Tasks 17–18 phía trên.

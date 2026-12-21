# Cirvia — Ứng dụng Mạng xã hội Tích hợp AI Hỗ trợ Kiểm duyệt Nội dung

**Cirvia** là hệ thống mạng xã hội đa nền tảng được xây dựng trong khuôn khổ **Đồ án Cơ sở 4** (Khoa Khoa học máy tính — Trường Đại học Công nghệ Thông tin và Truyền thông Việt – Hàn, Đại học Đà Nẵng). Hệ thống kết hợp ứng dụng di động Flutter cho người dùng, cổng quản trị Web Admin cho quản trị viên, máy chủ Spring Boot REST/WebSocket, cơ sở dữ liệu MySQL (quản lý schema bằng Flyway), dịch vụ OpenAI Moderation API hỗ trợ phân loại nội dung vi phạm và Firebase Cloud Messaging (FCM) cho thông báo đẩy.

---

## 1. Tính năng chính

### Ứng dụng di động (Cirvia Mobile — Flutter Android)
- **Xác thực & Tài khoản:** Đăng ký xác thực OTP qua email, đăng nhập JWT, quên/đặt lại mật khẩu, đổi mật khẩu, quản lý phiên đăng nhập an toàn, chế độ Sáng/Tối (Light/Dark Mode).
- **Hồ sơ & Kết nối bạn bè:** Trang cá nhân và hồ sơ công khai (ảnh bìa, ảnh đại diện, tiểu sử, thống kê bài viết/bạn bè), tìm kiếm người dùng, gửi/chấp nhận/từ chối/hủy lời mời kết bạn, hủy kết bạn, chặn và bỏ chặn người dùng.
- **Bảng tin & Tương tác:** Đăng/sửa/xóa bài viết kèm nhiều hình ảnh, lưu bài viết (Saved Posts), bình luận phân cấp (reply), bày tỏ cảm xúc (Reactions) cho bài viết & bình luận kèm bảng chọn emoji và danh sách người tương tác.
- **Stories 24h:** Đăng Story ảnh/video tự hết hạn sau 24 giờ, xem danh sách người xem và trả lời Story trực tiếp vào hội thoại riêng.
- **Nhắn tin 1–1 thời gian thực:** Chat qua REST API + WebSocket, gửi văn bản, emoji, hình ảnh, video, tin nhắn thoại (voice message) và chia sẻ bài viết vào hội thoại.
- **Thông báo, Báo cáo & Khiếu nại:** Trung tâm thông báo (phân tách thông báo hệ thống & tin nhắn), nhận thông báo đẩy qua FCM, báo cáo bài viết/bình luận vi phạm, xem thông báo quyết định kiểm duyệt và gửi khiếu nại khôi phục nội dung.

### Cổng quản trị (Cirvia Web Admin — Vue 3 + PrimeVue 4)
- **Dashboard thống kê:** Tổng quan KPI hệ thống và biểu đồ xu hướng hoạt động & kiểm duyệt theo ngày/tháng/năm.
- **Quản lý cộng đồng:** Quản lý tài khoản người dùng (khóa/mở khóa), quản lý bài viết và bình luận.
- **Kiểm duyệt & AI Moderation Center:** Hàng đợi báo cáo vi phạm, theo dõi kết quả phân tích từ OpenAI Moderation API (mô hình AI hỗ trợ — quản trị viên quyết định cuối cùng), xử lý ẩn/xóa mềm/khôi phục nội dung và giải quyết khiếu nại.

---

## 2. Công nghệ sử dụng

| Thành phần | Công nghệ chính |
|---|---|
| **Mobile App** | Flutter, Dart (Android), Clean Architecture, Controller + Repository |
| **Web Admin** | Vue 3, TypeScript, Vite, PrimeVue 4, Pinia, Vue Router, Axios |
| **Backend API** | Java 21, Spring Boot 3.3.5, Spring Security (JWT), Spring Data JPA, WebSocket (STOMP) |
| **Cơ sở dữ liệu** | MySQL / MariaDB, Flyway Migrations (`V1`–`V20`) |
| **Dịch vụ tích hợp** | OpenAI Moderation API, Firebase Cloud Messaging (FCM), Gmail SMTP (OTP) |

---

## 3. Kiến trúc tổng thể & Cấu trúc thư mục

```text
Cirvia/
├── backend/              # Spring Boot REST API, WebSocket, JPA, Flyway migrations
│   ├── src/main/java/vn/cirvia/
│   ├── src/main/resources/db/migration/
│   └── .env.example      # Mẫu biến môi trường (không chứa khóa thật)
├── mobile/               # Ứng dụng di động Flutter Android (cirvia_mobile)
│   ├── lib/
│   ├── assets/
│   └── test/
├── web-admin/            # Giao diện quản trị Vue 3 + Vite + PrimeVue 4
│   ├── src/
│   └── package.json
├── docs/                 # Tài liệu kiểm thử, AI moderation và thông báo
├── project/              # Tài liệu kiến trúc, ADR, hợp đồng API và hướng dẫn cài đặt
└── scripts/              # Script kiểm tra cấu trúc dự án
```

---

## 4. Yêu cầu môi trường (Prerequisites)

- **Java JDK 21** và Maven Wrapper (`mvnw.cmd`)
- **MySQL 8.x** (hoặc MariaDB tương thích)
- **Flutter SDK** (Dart 3.x) và **Android SDK / Emulator**
- **Node.js 20+** và **npm**

---

## 5. Hướng dẫn cài đặt và khởi chạy

### 5.1. Cơ sở dữ liệu MySQL & Flyway
1. Khởi động MySQL và tạo database `cirvia` (UTF-8 `utf8mb4`).
2. Khi chạy Backend, Flyway sẽ tự động áp dụng các file migration trong `backend/src/main/resources/db/migration/`.

### 5.2. Cấu hình biến môi trường
Sao chép mẫu cấu hình và điền thông tin cục bộ (file `.env.local` và chứng chỉ bí mật đã được loại trừ trong `.gitignore`):

```powershell
Copy-Item backend\.env.example backend\.env.local
```

Các biến môi trường quan trọng (khai báo trong `backend/.env.local` hoặc biến môi trường hệ thống — **không commit khóa thật lên Git**):
- `DB_URL`, `DB_USERNAME`, `DB_PASSWORD` — kết nối MySQL
- `JWT_SECRET` — khóa ký JWT
- `MAIL_USERNAME`, `MAIL_PASSWORD` — cấu hình Gmail SMTP gửi OTP
- `OPENAI_API_KEY` — khóa OpenAI Moderation API (tùy chọn khi chạy kiểm duyệt AI)
- `FIREBASE_CREDENTIALS_PATH` — đường dẫn tới tệp Firebase Admin Service Account đặt **bên ngoài repository**

### 5.3. Chạy Backend (Spring Boot)
```powershell
cd backend
.\mvnw.cmd spring-boot:run
```
Mặc định Backend lắng nghe tại `http://localhost:8888`.

### 5.4. Chạy Web Admin (Vue 3 + Vite)
```powershell
cd web-admin
npm ci
npm run dev
```

### 5.5. Chạy Mobile App (Flutter Android)
Đặt tệp `google-services.json` (cấu hình Firebase Android client) vào `mobile/android/app/` nếu chạy tính năng FCM, sau đó chạy:
```powershell
cd mobile
flutter pub get
flutter run --dart-define=CIRVIA_API_BASE_URL=http://10.0.2.2:8888
```

Xem thêm hướng dẫn chi tiết trên Windows tại [project/docs/RUN_GUIDE_WINDOWS.md](project/docs/RUN_GUIDE_WINDOWS.md).

---

## 6. Thông tin Đồ án

- **Đề tài:** Xây dựng ứng dụng mạng xã hội Cirvia tích hợp trí tuệ nhân tạo hỗ trợ kiểm duyệt nội dung
- **Môn học:** Đồ án Cơ sở 4 — Khoa Khoa học máy tính, Trường ĐH CNTT & TT Việt – Hàn (VKU)
- **Sinh viên thực hiện:** Nguyễn Phước Kiên — Lớp 24SE3
- **Giảng viên hướng dẫn:** ThS. Ngô Lê Quân

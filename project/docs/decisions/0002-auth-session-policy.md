# ADR 0002: Cơ chế Phiên đăng nhập & Thu hồi Xác thực (D01)

## Trạng thái
Đã chốt (Accepted).

## Ngữ cảnh
Dự án Cirvia có 2 loại client (Flutter Android Mobile và Vue 3 Web Admin) cùng kết nối vào một modular monolith Spring Boot REST API.
Hệ thống cần cơ chế phiên đáp ứng các yêu cầu:
1. Xác thực người dùng và phân quyền rõ rệt (USER trên mobile, ADMIN trên web-admin).
2. Khi người dùng bấm Logout, phiên làm việc phải được thu hồi ngay lập tức tại backend; token cũ không được phép tiếp tục truy cập API.
3. Không tin cậy dữ liệu phân quyền (role) lưu trữ ở phía client/trình duyệt. Mọi quyền truy cập phải được thẩm định từ server.
4. Bảo mật dữ liệu phiên: không lưu token nhạy cảm dưới dạng bản rõ trong cơ sở dữ liệu hoặc trong SharedPreferences không mã hóa trên mobile.
5. Kiểm tra thời gian thực trạng thái tài khoản (`ACTIVE` vs `SUSPENDED`).

## Quyết định Kiến trúc (D01)

### 1. Cơ chế Token & Quản lý Phiên phía Backend
- Sử dụng Bearer Token (JWT ký bằng HMAC-SHA256) kết hợp với bảng lưu vết phiên `user_sessions`.
- Mỗi phiên đăng nhập thành công sinh một token JWT và một bản ghi `user_sessions` chứa:
  - `id`: UUID phiên.
  - `user_id`: Khóa ngoại trỏ về `users(id)`.
  - `token_hash`: Băm SHA-256 của chuỗi JWT (đảm bảo không lưu token bí mật dạng plain-text vào database).
  - `expires_at`: Thời điểm hết hạn của phiên.
  - `revoked_at`: Thời điểm thu hồi phiên (NULL khi phiên đang hoạt động).
- **Thu hồi phiên khi Logout**:
  - Endpoint `POST /api/v1/auth/logout` băm token hiện tại và cập nhật `revoked_at = NOW()`.
  - Bộ lọc `JwtAuthenticationFilter` kiểm tra chữ ký JWT, sau đó truy vấn kiểm tra `token_hash` trong `user_sessions`. Nếu bản ghi không tồn tại hoặc `revoked_at != null` hoặc tài khoản bị `SUSPENDED`, yêu cầu bị từ chối ngay lập tức với mã HTTP `401 Unauthorized` hoặc `403 Forbidden`.

### 2. Quản lý Phiên trên Web Admin (Vue 3)
- Token lưu tạm thời trong `sessionStorage` (hoặc bộ nhớ ứng dụng), xóa sạch khi đóng tab hoặc logout.
- Khi ứng dụng khởi động hoặc tải lại trang, Web Admin gọi ngay `GET /api/v1/auth/me` để xác thực phiên với server:
  - Nếu thành công và `role == 'ADMIN'`, người dùng được truy cập dashboard.
  - Nếu token hết hạn, bị thu hồi (401), hoặc tài khoản không phải `ADMIN` (403), Web Admin tự động dọn sạch phiên và chuyển về màn hình đăng nhập.
  - Tuyệt đối không đọc role từ local storage để quyết định mở khóa giao diện quản trị nếu chưa được server xác thực.

### 3. Quản lý Phiên trên Mobile (Flutter)
- Mobile khôi phục phiên khi mở lại app bằng cách gọi `GET /api/v1/auth/me` với timeout xác định (10 giây) và xử lý ngoại lệ mất kết nối mạng.
- Token được lưu trữ qua lớp trừu tượng `SecureSessionStorage` (sử dụng Keystore/EncryptedSharedPreferences trên Android qua thư viện an toàn, tránh lưu plain text trong SharedPreferences).
- Nếu server trả về 401 (phiên bị thu hồi/hết hạn) hoặc 403 (tài khoản bị khóa), app tự động dọn dẹp phiên và chuyển người dùng về màn hình đăng nhập.

### 4. Cấu hình Bí mật & Dữ liệu Demo
- Môi trường chạy thật bắt buộc phải cung cấp biến môi trường `JWT_SECRET` với độ dài tối thiểu 32 ký tự (256-bit). Nếu thiếu, ứng dụng chặn khởi động để phòng chống rò rỉ.
- Tài khoản Admin và User demo chỉ được khởi tạo khi bật biến `app.bootstrap.seed-demo=true` (hoặc profile `dev`/`test`), không tự động tạo mật khẩu cố định trên môi trường production.


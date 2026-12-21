# User Management — T22

Luồng: `UsersView` → `useAdminUsers`/`createAdminUsersState` → `AdminUsersRepository` → `AdminUsersApiRepository` → HTTP client dùng chung. View không gọi HTTP.

- API thật: `GET /api/v1/admin/users` trả đầy đủ `UserDto[]`. Search/filter/page size 10/20/50 và phân trang thực hiện trên toàn bộ tập đã tải; chi tiết dùng cùng DTO an toàn.
- `PATCH /api/v1/admin/users/{id}/status` theo [policy đã duyệt](../../../../project/docs/decisions/0024-t22-admin-account-status-proposal.md): ADMIN chỉ quản lý USER, không chính mình hoặc ADMIN khác; thu hồi phiên khi chuyển trạng thái. Không đổi role/email/password/schema.
- UI chỉ bật mutation nếu OpenAPI của server đang chạy khai báo PATCH; thiếu capability vẫn cho đọc với thông báo rõ. Chỉ cập nhật sau phản hồi xác nhận; chặn gửi trùng và refresh chạy đồng thời với mutation.
- Cache dùng chung Dashboard/Users, xóa khi đổi phiên, logout hoặc mất quyền; bỏ phản hồi muộn thuộc phiên cũ. Lỗi mạng có thử lại, không giữ rows/số liệu nhạy cảm cũ khi tải thất bại.
- Dùng `UserAvatar`, `UserStatusTag`, `AdminLoadError` và PrimeVue. T22 cần `VITE_DATA_MODE=api`; không có repository mock cho các số liệu quản trị.

Backend mặc định 8080; IntelliJ `cirvia` hiện override **8888**. Đặt `VITE_API_BASE_URL` khớp cổng backend trước khi chạy Vite. Thử mutation T22 chỉ trên H2 theo phê duyệt hiện tại, không trên MySQL chia sẻ.

Xem [báo cáo và giới hạn kiểm thử](../../../../project/docs/reports/t22-web-admin-dashboard-users.md).

# T22 — đề xuất khóa/mở khóa tài khoản

Trạng thái: **đã được người dùng duyệt ngày 17/11/2026**: “Duyệt API/policy, test H2; chưa thao tác MySQL thật”. Baseline chỉ có `GET /api/v1/admin/users` trả toàn bộ `UserDto[]`; `UserLockService` là pessimistic row locking, không phải khóa tài khoản.

Phần đọc T22 không cần API mới: thống kê tổng/ACTIVE/SUSPENDED/ADMIN từ toàn bộ danh sách; search/filter/pagination trên tập đầy đủ ở client; chi tiết dùng các field thực của UserDto. Không tạo thống kê bài/report hoặc trend.

## Hợp đồng xin duyệt

- `PATCH /api/v1/admin/users/{id}/status`, chỉ ADMIN qua security matcher hiện có và kiểm tra service.
- Request: `{ "status": "ACTIVE" | "SUSPENDED" }`; response 200: `UserDto` hiện có. Input thiếu/sai: 400, target không tồn tại: 404, USER/anonymous/protected target: 401/403 theo chính sách HTTP hiện có.
- Policy mới cần duyệt: không cho đổi trạng thái chính mình hoặc bất kỳ ADMIN nào; chỉ quản lý USER. Không thêm role/edit email/reset password/delete/bulk action.
- Transaction khóa row user bằng cơ chế hiện có. Suspend cập nhật `users.status=SUSPENDED` và revoke toàn bộ phiên đang hoạt động; unlock về ACTIVE nhưng không khôi phục token cũ. Login/JWT hiện đã từ chối tài khoản SUSPENDED. Trạng thái yêu cầu đã tồn tại trả 200, không tạo tác dụng phụ lặp.
- Không thêm bảng, cột hoặc Flyway. Dùng `users.status` và cơ chế revoke `user_sessions` hiện có; phân chia qua service công khai, không đưa nghiệp vụ vào HTTP controller/entity.
- Kiểm thử H2/MockMvc: ADMIN/USER/anonymous, self/ADMIN protection, suspend/unlock/idempotency/invalid/missing target, revoke token cũ và không tự sống lại sau unlock. Không đổi tài khoản thật trên DB dev.

Triển khai endpoint/policy theo phạm vi đã duyệt, chỉ test mutation bằng H2. Revoke cả khi chuyển sang ACTIVE để token của tài khoản SUSPENDED từ trước không sống lại. Test mutation trên DB MySQL chia sẻ cần duyệt riêng tài khoản test cụ thể. Web kiểm tra capability bằng OpenAPI của server đang chạy; nếu endpoint chưa được nạp, khóa/mở khóa chưa khả dụng với giải thích rõ, không giả thành công.

# 0004 — Tìm kiếm người dùng và nối hồ sơ công khai

Ngày: 11/11/2026. Phạm vi Task 08, tiếp nối Task 07 đang có trong workspace.

- Thêm `GET /api/v1/users/search?q=&page=0&size=20` trong module users. Controller gọi service, repository JPA phân trang tại database và chiếu thẳng sang DTO bốn trường công khai: id, displayName, bio, avatarId. Không tải credential để lập kết quả, không tính số bài cho từng kết quả.
- User không có username; không suy username từ email. Chỉ tìm chuỗi con trong displayName, không phân biệt hoa/thường, strip khoảng trắng, escape `%`, `_`, `!`. Chỉ ACTIVE, loại chính người tìm. Giữ JWT/SecurityConfig hiện có; anonymous hiện bị filter trả 403.
- Blank trả trang rỗng không truy vấn danh sách; từ khóa khác rỗng dài 2–50 UTF-16 code units; size 1–50, page 0–10000. Thứ tự lower(displayName), id để ổn định khi trùng tên. Offset pagination vẫn có thể thay đổi khi có ghi đồng thời; client loại ID trùng.
- Đồng bộ trạng thái công khai: hồ sơ và bài viết tại `/users/{id}` và `/users/{id}/posts` trả 404 khi target SUSPENDED hoặc không tồn tại. Không đổi endpoint hồ sơ cá nhân, auth hay các module khác.
- Không thay database, không thêm/sửa Flyway. V1 có unique email và index email, chưa có index display_name/status. B-tree thông thường không giải quyết được `lower(display_name) LIKE '%keyword%'`; không thêm index gây cảm giác đã tối ưu. Blank/minimum length, phân trang, giới hạn size/offset và projection giảm truy vấn không cần thiết và dung lượng trả về, nhưng truy vấn substring/count vẫn có thể quét users. Cần đánh giá EXPLAIN và tải thực tế trước khi mở rộng; FULLTEXT thay semantics tìm chuỗi con nên nằm ngoài Task 08.
- Flutter thêm feature `user_search` (domain/data/presentation), inject API repository qua DI, dùng ApiClient hiện có. Controller debounce 400 ms, tăng generation ngay khi đổi từ khóa/refresh/logout/dispose để bỏ response cũ, ngăn tải thêm trùng và loại ID trùng.
- `/search` mở từ Khám phá ở Feed/Profile, không sửa BottomNavBar. Card mở `/public-profile` đã có, giữ route tìm kiếm trên stack. Không tạo màn hồ sơ thứ hai. Controller DI giữ kết quả khi trở lại và clear cùng session hiện có.
- Dùng ProfileAvatar và AppTheme chung; trạng thái trống/tải/lỗi/thử lại, pull-to-refresh và nút Xem thêm. Không có mock repository hay dữ liệu mẫu trong runtime.

File ảnh hưởng: backend users DTO/repository/service/controller và test; OpenAPI; mobile user_search, DI, router, hai chỗ mở Khám phá; Flutter tests; báo cáo Task 08. Không đổi dependency, cấu hình auth, web-admin hay migration.

Kiểm chứng: integration API qua đăng ký/đăng nhập hai tài khoản thật, truy vấn DB thật ở môi trường kiểm thử riêng khi có; Flutter controller/widget/repository tests; analyze, build APK, hồi quy backend. Kết quả thực chạy và giới hạn môi trường ghi trong báo cáo Task 08.

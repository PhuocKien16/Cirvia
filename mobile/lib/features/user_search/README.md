# user_search — Task 08

Task 11: backend lọc cả hai chiều block trong query và count. Controller nhận relationship revisions để bỏ response cũ và refresh sau chặn/bỏ chặn; không dùng lọc UI làm lớp quyền. Profile mở trực tiếp vẫn được backend bảo vệ riêng.

`presentation/screens` và `widgets` hiển thị trạng thái/card, mở route `/public-profile` hiện có. `presentation/controllers` debounce 400 ms, quản lý trang và bỏ phản hồi cũ. `domain` chứa public model và repository interface; `data` ánh xạ DTO và gọi ApiClient. Repository được inject từ ServiceLocator, không gọi HTTP trong UI.

Runtime chỉ dùng API thật `GET /users/search?q=&page=0&size=20`; không có fixture/mock người dùng. User không có username. Tìm theo displayName từ 2–50 ký tự, kết quả không gồm chính người tìm và tài khoản SUSPENDED. Avatar dùng ProfileAvatar chung. Controller giữ kết quả khi trở lại từ hồ sơ, clear khi session kết thúc. Tải thêm bằng nút Xem thêm; kéo xuống để làm mới.

Hợp đồng: `project/contracts/openapi.yaml`. Quyết định và giới hạn truy vấn substring: `project/docs/decisions/0004-user-search.md`. Kiểm thử controller/repository/widget: `mobile/test/user_search_test.dart`; fixture chỉ tồn tại trong test.

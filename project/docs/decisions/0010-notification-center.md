# 0010 — Task 12: trung tâm thông báo và nút lời mời

Ngày 13/11/2026. Phạm vi: Flutter presentation/controller tích hợp REST hiện có; bổ sung kiểm thử backend, không đổi nghiệp vụ friendship/blocking.

## Hiện trạng đã kiểm tra

Đã đọc README, ARCHITECTURE, CHANGE-POLICY, AGENTS root/backend/mobile, prompt Task 12, hợp đồng API và triển khai Task 10A/11. Branch `main` có nhiều thay đổi chưa commit từ các task trước; giữ nguyên.

Mô tả chuông không hoạt động trong prompt không còn hoàn toàn đúng với source hiện tại: Task 10A đã gắn chuông Feed/Profile, badge thật, danh sách, read endpoint và điều hướng theo request/version. Khoảng trống còn lại là refresh ngay sau khi quay về từ các route khác, gộp truy vấn trùng, trình bày đầy đủ thông tin và hai nút chia đều kích thước. Không xây lại notification/friendship.

MySQL kiểm thử 8.4.13 trên loopback:3308, database `cirvia_task11_ui_20261112`: Flyway V1–V8 đều success; `friend_notifications` có recipient/actor/request/version/type/created_at/read_at, unique event và index inbox/unread. Hai loại thật là FRIEND_REQUEST, FRIEND_ACCEPTED. Task 12 không thêm migration, không áp dụng lên database chính.

## Quyết định

- Dùng nguyên repository, DTO/model và các endpoint `/api/v1/friends/notifications`, `/unread-count`, `/{id}/read`, `/api/v1/friends/requests/{id}`. JWT và ownership vẫn do backend kiểm tra; sender lấy danh tính hiện tại từ User, không snapshot trong Flutter.
- Bell/center quan sát route hiện tại qua ModalRoute và lifecycle. Refresh khi xuất hiện, quay về, resume, hành động hoặc kéo làm mới; chỉ poll 30 giây khi hiện và active. Không thay router hay thêm push/WebSocket.
- Controller gộp count và list refresh đang chạy. Sau một hành động đã commit, list dùng generation mới; count vô hiệu kết quả cũ và xếp một lần đọc mới, không chạy count song song. Logout đổi session và bỏ kết quả phiên trước. Lỗi không tạo số 0 giả; giữ count server gần nhất kèm thông báo lỗi, count chưa biết thì ẩn badge.
- Mở center không đánh dấu tất cả đã đọc. Tap gọi read cho đúng notification ID, sau thành công mới điều hướng theo requestId/requestVersion. Request screen GET lại trạng thái thật; stale/canceled/blocked không có Accept/Reject. Backend hiện có tự resolve pending read khi accept/reject/cancel/block.
- Card dùng avatar chung/theme chung, tên hiện tại, loại, nội dung Việt, thời gian tương đối và tooltip thời gian tuyệt đối, trạng thái đọc, notification ID/request ID. Unread mint kèm chấm, read nền trắng. Giữ error/retry/loading/pagination/refresh hiện có.
- Accept trước Reject: hai Expanded cùng chiều rộng, gap 12, Row stretch cùng chiều cao, cùng shape/theme và padding. Vùng progress được giữ chỗ; cả hai disabled lúc xử lý. Chiều cao tăng theo text scaling, kiểm thử 360px ở 100/150/200%.

## Tác động và kiểm chứng

Không đổi API, schema, migration, auth, DI, router, dependency, Android config, Web Admin hay module xã hội khác. Thêm kiểm thử race/session/count/navigation/layout ở Flutter và kiểm thử inbox không read-all, read đúng một item, danh tính hiện tại, ownership/blocking/persistence ở backend. Kết quả chạy thực tế và bằng chứng MySQL/APK nằm tại [báo cáo Task 12](../reports/TASK-12-NOTIFICATION-CENTER-IMPLEMENTATION.md).

REST có độ trễ theo thời điểm refresh/poll; không thông báo khi app đóng. Hai endpoint list/count có thể phản ánh hai thời điểm gần nhau khi người dùng khác đang thay đổi dữ liệu; action/manual refresh sẽ đọc lại server.

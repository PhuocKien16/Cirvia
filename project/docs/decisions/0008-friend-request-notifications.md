# 0008 — Thông báo lời mời kết bạn (Task 10A)

Ngày 12/11/2026. Đây là task integration, cho phép thay backend, controller/repository và DI/router mobile trong phạm vi kết bạn. Không đổi API mutation Task 09/10, auth, dependencies, Web Admin hoặc migrations V1–V6.

## Nguyên nhân và tác động

Đã kiểm tra Friendship, repository/service/controller, JWT principal, DTO/mapper Flutter và đường dẫn hiện có. Incoming filter dùng addressee đúng; outgoing dùng requester; send lấy requester từ JWT và receiverId từ target. Không tìm thấy lỗi lưu người nhận hoặc lọc API trong luồng đã kiểm chứng. Điểm thiếu là chuông Feed/Profile chỉ hiện snackbar với chấm đỏ cố định; notifications/notices mới có README. Màn lời mời có sẵn từ Search/Profile/Friends nhưng Feed không dẫn tới nó; các màn bạn bè/lời mời chưa refresh khi app resume.

Tái sử dụng luồng hiện tại, thêm module thông báo tối thiểu và đường mở một incoming request theo ID/version. Không sinh quan hệ hoặc mock runtime mới.

## Database và phê duyệt

Người dùng đã duyệt V7 **chỉ trên database kiểm thử riêng, chưa áp dụng database chính** trong hội thoại ngày 12/11/2026. [SQL đề xuất được duyệt](0008-friend-request-notifications.sql); migration active ở `backend/src/main/resources/db/migration/V7__create_friend_notifications.sql`.

V7 thêm `friend_notifications`: recipient/actor/request FK, request_version, type, created_at/read_at, unique(request, version, type), indexes inbox/unread. Backfill một thông báo từ mỗi PENDING hiện có bằng requester/addressee/updated_at thật; không tạo lịch sử chấp nhận cho quan hệ đã accepted trước V7. Không cập nhật/xóa User, Post hoặc Friendship và không sửa Flyway cũ. Không tự chạy backend mới trên database chính: Flyway sẽ áp dụng V7 khi database đó được triển khai sau này.

Send ghi notification sau saveAndFlush Friendship, trong cùng transaction đang khóa hai User/canonical row. Retry PENDING vẫn 409, không thêm notification; unique event là lớp bảo vệ cuối. Accept/reject/cancel đánh dấu read thông báo pending theo **phiên bản lượt gửi**, và accept tạo FRIEND_ACCEPTED cho người gửi trong cùng transaction. Không có job/push/email.

## API và quyền

Giữ nguyên các API send/incoming/outgoing/accept/reject/cancel/relationship/friends/unfriend. Thêm:

- `GET /api/v1/friends/requests/{id}`: chỉ recipient ACTIVE đọc incoming hiện tại; người ngoài/người gửi 404; processed 409.
- `GET /api/v1/friends/notifications?page=0&size=20`: inbox JWT principal, actor DTO công khai, newest createdAt/ID, page 0–10000, size 1–50.
- `GET /api/v1/friends/notifications/unread-count`: count persisted độc lập số trang đã tải.
- `POST /api/v1/friends/notifications/{id}/read`: recipient-scoped, idempotent, giữ read_at đầu tiên; người ngoài 404.

Đặt các endpoint dưới `/friends` để dùng chính sách authenticated/401 hiện có mà không đổi SecurityConfig. Không nhận actor/recipient từ client để xác định quyền. Omit notifications của actor suspended theo policy ACTIVE hiện tại. Public fields không có email, role, credential hoặc session. DTO actionable đối chiếu trạng thái, version và participants hiện tại. Một request ID được tái sử dụng sau resend không khiến thông báo cũ trở thành lời mời mới.

## Flutter

Repository thật → controller → màn/widgets. DI inject controller thông báo và clear cùng session. Feed/Profile dùng NotificationBell chung, badge count thật; load khi mở/resume/quay về, pull refresh Feed, poll 30 giây khi route đang hiện. Notifications screen có pagination/deduplicate/error/retry/empty/read. Không fetch trong build.

Tap thông báo request → route `/incoming-request` với (ID, version) → GET incoming cụ thể và so khớp version trước khi hiện FriendRequestCard hiện có. Không tìm request trong trang đầu hoặc tin state của notification. Read thất bại hiện lỗi tiếng Việt, cho retry; backend vẫn quyết định quyền và mutation. Thông báo chấp nhận mở public profile đọc trạng thái mới. FriendRequestController/FriendsController dùng cơ chế revision sẵn có để refresh lists/count sau accept; bổ sung invalidation detail khi xử lý/conflict và khi logout. Friends/requests/profile refresh khi resume. Theme mint, avatar, cards và navigation hiện tại được giữ.

## Kiểm chứng

Integration tests dùng A/B/C đăng ký/đăng nhập JWT thật, MockMvc + JPA/database thật; kiểm tra pending/incoming/outgoing, ownership/401/404/403, read idempotent, duplicate/reverse/concurrent retry, accept/reject/cancel/resend, version cũ, notification count và hai friends list. Flutter tests fixture chỉ trong test, kiểm tra repository mapping/JWT, controller races/logout/errors/pagination và navigation bell → notification → specific request → accept → friends.

MySQL riêng kiểm chứng V1–V7 fresh và upgrade V6 có dữ liệu, backfill, hash dữ liệu giữ nguyên, HTTP thật, APK và restart. Báo cáo `project/docs/reports/TASK-10A-INCOMING-NOTIFICATIONS-IMPLEMENTATION.md` ghi lệnh/kết quả/giới hạn cuối cùng.

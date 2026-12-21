# Task 10A — Incoming friend requests và thông báo trong ứng dụng

Ngày thực hiện: 12/11/2026. Phạm vi integration Flutter + Spring Boot + MySQL theo prompt `project/prompts/mobile/community/10-friends-management.md`.

## 1. Nguyên nhân

Không phát hiện lỗi lưu hoặc lọc incoming trong luồng được kiểm tra: send lưu requester từ JWT, addressee từ receiverId; incoming lọc addressee/PENDING và outgoing lọc requester/PENDING. Flutter mapping trùng hợp đồng thật. A/B/C qua JWT và SQL đã xác nhận sender, receiver, status, timestamp và hai chiều danh sách.

Thiếu tích hợp nhìn thấy từ Home: chuông Feed/Profile chỉ hiện snackbar “đang được phát triển” với chấm đỏ cố định. Backend notifications và Flutter notices chỉ có README, không có dữ liệu thông báo hoặc unread/read API. Màn lời mời đã có nhưng chỉ truy cập qua Search/Profile/Friends, và chưa tải lại khi app resume. Vì vậy không quy lỗi cho receiver ID hoặc DTO khi chưa có bằng chứng.

## 2. Backend và API

Giữ Friendship, canonical pair, JWT, lock/version, policy reject → REJECTED và tất cả mutation/list Task 09/10. Không xây lại friendship module. Send/respond gọi FriendNotificationService trong cùng transaction:

- Send tạo FRIEND_REQUEST cho addressee, tham chiếu ID + version của lượt gửi thật.
- Accept/reject/cancel tự resolve notification pending thành đã đọc. Accept tạo FRIEND_ACCEPTED cho requester.
- Retry trùng hoặc ngược chiều vẫn 409, không thêm thông báo. Concurrent retry được test: một 201, ba 409, đúng một notification. Unique constraint request/version/type bảo vệ ở DB.
- Notification DTO tính `actionable` theo Friendship hiện tại; thông báo cũ không biến thành lời mời pending khi canonical row được gửi lại. Read atomic/idempotent, không ghi đè read_at đầu tiên.

API thêm, được mô tả trong OpenAPI:

| API | Mục đích/quyền |
| --- | --- |
| GET `/api/v1/friends/requests/{id}` | Chỉ recipient mở pending request cụ thể. Người gửi/người ngoài 404; processed 409. |
| GET `/api/v1/friends/notifications?page=&size=` | Inbox theo JWT, DTO actor công khai, phân trang DB. |
| GET `/api/v1/friends/notifications/unread-count` | Tổng chưa đọc thật, không phụ thuộc số trang đã tải. |
| POST `/api/v1/friends/notifications/{id}/read` | Chỉ recipient, 204 kể cả đã đọc; người ngoài 404. |

Tái sử dụng `/friends/requests`, `/incoming`, `/outgoing`, `/accept`, `/reject`, DELETE cancel, `/relationship/{userId}`, GET `/friends`, DELETE unfriend. Endpoint mới nằm dưới `/friends` để dùng 401/authentication hiện có; không sửa SecurityConfig/auth. Không cho recipientId/actorId giả đổi chủ sở hữu, không trả email/role/credential/session. Actor suspended bị loại khỏi inbox/count theo policy ACTIVE.

## 3. Flutter

Thêm notices repository/controller/màn thông báo/bell; inject qua DI và clear cùng session. UI không gọi HTTP. Bell chung dùng trên Feed và Profile, badge số thật; tải khi mở/resume/quay lại, pull refresh Feed, poll 30 giây trên route hiện tại. Không push/email/realtime.

Tap notification → mark read ở server → `/incoming-request` nhận (requestId, requestVersion) → GET request thật và kiểm tra version → FriendRequestCard hiện có với avatar/tên/thời gian/Chấp nhận/Từ chối. Không giả định lời mời nằm ở trang đầu. Request cũ/processed/resend có thông báo tiếng Việt và đường tới danh sách mới nhất, không đưa action lên lượt gửi khác. Notification accepted mở public profile đọc trạng thái mới.

Sau accept, detail bỏ action, incoming/outgoing tải lại; revision hiện có cập nhật friends list/count. Các màn lời mời/bạn bè/profile tải lại khi resume. Controller giữ chống thao tác trùng, lỗi/retry, pagination/deduplicate, bỏ response cũ và response của phiên đã logout. Giữ mint/theme/cards/avatar và navigation hiện có; không đổi màn không liên quan hoặc Web Admin.

## 4. Migration và phê duyệt

Người dùng duyệt: **V7 chạy trên database kiểm thử riêng; chưa áp dụng database chính**. Bản SQL được duyệt ở `project/docs/decisions/0008-friend-request-notifications.sql`; migration là `backend/src/main/resources/db/migration/V7__create_friend_notifications.sql`.

V7 chỉ thêm friend_notifications và indexes/FK/unique/check; backfill từ PENDING thật. Không sửa migration V1–V6, không reset/xóa dữ liệu, không tạo mock friends/notifications. Không backfill acceptance history đã xảy ra trước V7.

MySQL Community 8.4.13 riêng trên loopback:3308:

- `cirvia_task10a_verify_20261112`: lượt suite MySQL đầu, V1–V7 fresh.
- `cirvia_task10a_final_20261112`: suite MySQL cuối, 37 tests.
- `cirvia_task10a_ui_20261112`: sao từ database kiểm thử V6 Task 10, giữ 3 user/1 post/2 friendship cũ. Tạo thêm A/B/C bằng API register/login; A gửi B bằng HTTP trên jar V6 trước khi nâng cấp.
- V7 success=1, Hibernate validate thành công; backfill đúng một notification cho request ID 3, requester 4/addressee 5/version 0.
- Dump dữ liệu users/friendships/posts trước/sau V7 có SHA-256 giống nhau. Database ứng dụng chính không bị truy cập hoặc áp dụng V7 trong task này.

## 5. Kiểm tra thật qua HTTP, APK và restart

1. A/B/C được đăng ký/đăng nhập thật. SQL request A → B có requester/addressee đúng, PENDING, created_at/updated_at thật; B incoming và A outgoing đều lấy được request.
2. APK bằng B: Feed hiển thị badge 1 → Thông báo hiển thị “Task10A A đã gửi lời mời kết bạn” → tap mở đúng incoming ID 3/version 0, có avatar/tên/thời gian và hai nút.
3. B bấm Chấp nhận trên APK: màn bỏ hai nút và báo đã xử lý; SQL ID 3 = ACCEPTED/version 1. HTTP cả A và B trả FRIENDS, mỗi list có đúng người kia, totalFriends=1; pending biến mất. Mở Bạn bè trên APK thấy Task10A A và count 1.
4. Notification gửi B đã read; A có FRIEND_ACCEPTED từ B, cùng request ID và phiên bản lượt gửi. Không chỉ dựa widget fixture để kết luận persistence.
5. HTTP A gửi C: C inbox có đúng request; C reject → REJECTED, outgoing/incoming pending biến mất và unread pending tự resolve.
6. Cold restart MySQL riêng và backend, rồi force-stop/cài lại APK cuối bằng `adb install -r` và mở lại, giữ dữ liệu app. HTTP A/B vẫn count 1/FRIENDS; SQL giữ ACCEPTED và REJECTED. Feed B tải lại unread 0, Profile/Friends tải lại count và bạn thật.

Bằng chứng cục bộ (ignored, không commit):

- `mobile/build/task10a-notifications.png`
- `mobile/build/task10a-incoming.png`
- `mobile/build/task10a-accepted.png`
- `mobile/build/task10a-friends.png`
- `mobile/build/task10a-restarted-profile.png`
- `mobile/build/task10a-restarted-friends.png`
- `backend/target/task10a-data-before-v7.sql`, `task10a-data-after-v7.sql`, `task10a-before-v7.txt`
- `backend/target/task10a-mysql-reports/`, `task10a-final-mysql.log`, `task10a-final-h2.log`

## 6. Lệnh và kết quả thực chạy

Maven executable: `C:/Users/ADMIN/.m2/wrapper/dists/apache-maven-3.9.9-bin/4nf9hui3q3djbarqar9g711ggc/apache-maven-3.9.9/bin/mvn.cmd`.

| Kiểm tra | Kết quả |
| --- | --- |
| `flutter test --no-pub` | PASS 76 tests, gồm 9 tests thông báo mới. Lượt cuối sau sửa lifecycle/lint cũng PASS. |
| `flutter analyze --no-pub` | Exit 1, đúng 27 info lint cũ; không error/warning hoặc diagnostic trong phần mới. |
| `flutter build apk --debug --no-pub` | PASS, APK cuối `mobile/build/app/outputs/flutter-apk/app-debug.apk`. |
| Maven `-q -DskipTests compile` | PASS. |
| Maven `-q -DskipTests package` | PASS sau dừng jar V6 đang khóa file output trên Windows. |
| Maven H2 `test -Dspring.test.mockmvc.print=NONE` | 37 tests: 35 pass, 2 skipped dành riêng MySQL, 0 failure/error. |
| Maven MySQL (override bên dưới) | 37 pass, 0 skipped/failure/error. |
| Parse OpenAPI bằng SnakeYAML có sẵn | PASS unique keys/local refs/operation IDs và 13 friend operations có security. |
| `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_structure.ps1` | PASS Architecture scaffold OK. |
| `git diff --check` | PASS; Git có thông báo chuyển LF/CRLF, không lỗi whitespace. |
| SQL/Flyway/hash/backfill/HTTP/APK/restart | PASS theo các kết quả cụ thể ở trên. |

MySQL suite cuối, từ root, executable Maven như trên:

```powershell
& $task10aMvn -q -f backend/pom.xml -l backend/target/task10a-final-mysql.log test `
  '-Dspring.datasource.url=jdbc:mysql://127.0.0.1:3308/cirvia_task10a_final_20261112' `
  '-Dspring.datasource.username=root' `
  '-Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver' `
  '-Dspring.jpa.hibernate.ddl-auto=validate' `
  '-Dspring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect' `
  '-Dspring.flyway.enabled=true' `
  '-Dspring.test.mockmvc.print=NONE'
```

Các lỗi trong quá trình kiểm tra đã giải quyết: fixture HTTP tiếng Việt thiếu charset UTF-8; package output bị jar V6 giữ file trên Windows; emulator cần quyền ghi runtime ~/.android và chuyển bàn phím sang English để nhập tài khoản không bị tự đổi dấu; khởi động MySQL quá sớm khi lần shutdown cũ chưa nhả file, đã đợi shutdown hoàn tất và mở lại thành công. Một lệnh Flutter chuyển output vào file bị treo, đã dừng lệnh và chạy lại trực tiếp thành công. Hai lint mới và duplicate dispose khi thêm lifecycle đã được sửa trước lượt analyze/test/build cuối. Không sửa guard/rule/snapshot để qua kiểm tra.

## 7. File thay đổi riêng Task 10A

Backend mới:

- `backend/src/main/java/vn/cirvia/notifications/entity/FriendNotification.java`
- `backend/src/main/java/vn/cirvia/notifications/repository/FriendNotificationRepository.java`
- `backend/src/main/java/vn/cirvia/notifications/service/FriendNotificationService.java`
- `backend/src/main/java/vn/cirvia/notifications/controller/FriendNotificationController.java`
- `backend/src/main/java/vn/cirvia/notifications/dto/FriendNotificationDto.java`
- `backend/src/main/resources/db/migration/V7__create_friend_notifications.sql`
- `backend/src/test/java/vn/cirvia/notifications/FriendNotificationIntegrationTest.java`

Backend cập nhật: `friends/service/FriendRequestService.java`, `friends/controller/FriendRequestController.java`, `friends/README.md`, `notifications/README.md` dưới `backend/src/main/java/vn/cirvia/`.

Mobile mới:

- `mobile/lib/features/notices/domain/models/friend_notification_model.dart`
- `mobile/lib/features/notices/domain/repositories/friend_notification_repository.dart`
- `mobile/lib/features/notices/data/repositories/friend_notification_api_repository.dart`
- `mobile/lib/features/notices/presentation/controllers/friend_notification_controller.dart`
- `mobile/lib/features/notices/presentation/screens/notifications_screen.dart`
- `mobile/lib/features/notices/presentation/widgets/notification_bell.dart`
- `mobile/lib/features/friend_requests/presentation/screens/incoming_request_screen.dart`
- `mobile/test/friend_notification_test.dart`

Mobile cập nhật:

- `mobile/lib/app/di/service_locator.dart`, `mobile/lib/app/router/app_router.dart`
- `mobile/lib/features/notices/README.md`
- `mobile/lib/features/friend_requests/domain/repositories/friend_request_repository.dart`
- `mobile/lib/features/friend_requests/data/repositories/friend_request_api_repository.dart`
- `mobile/lib/features/friend_requests/presentation/controllers/friend_request_controller.dart`
- `mobile/lib/features/friend_requests/presentation/screens/friend_requests_screen.dart`
- `mobile/lib/features/friends/presentation/screens/friends_screen.dart`
- `mobile/lib/features/feed/presentation/screens/feed_screen.dart`
- `mobile/lib/features/profile/presentation/screens/profile_screen.dart`
- `mobile/test/friend_request_test.dart` (fixture hỗ trợ endpoint detail mới, không nới assertion cũ).

Hợp đồng/tài liệu: `project/contracts/openapi.yaml`, quyết định `0008-friend-request-notifications.md`, SQL đề xuất cùng tên, báo cáo này.

## 8. Git diff và giới hạn

Riêng task: 34 đường dẫn, 18 mới và 16 cập nhật so với workspace đầu task. Workspace vốn có nhiều thay đổi Task 07–10/Flyway và untracked files. `git diff --stat` toàn workspace cuối: 33 tracked files changed, 2275 insertions(+), 972 deletions(-), không tính untracked; đây không phải số dòng riêng Task 10A. Không reset/stage/commit/push, không sửa/xóa thay đổi sẵn có ngoài task.

Chưa áp dụng V7 database chính theo phạm vi đã duyệt. Muốn chạy bản backend mới với database đó cần triển khai V7 cùng mã sau phê duyệt riêng; đây không phải lỗi kiểm thử còn tồn tại. Không có phần chức năng Task 10A bỏ dở trong phạm vi database kiểm thử.

Chưa chạy điện thoại vật lý, benchmark lớn hoặc hơn 20 thông báo trên APK. Pagination/retry/duplicates đã có controller/API/MySQL tests. Cập nhật giữa thiết bị theo poll 30 giây hoặc mở/resume/refresh, không realtime/push. Offset pagination có thể dịch chuyển khi dữ liệu đổi; client loại ID trùng và refresh. Giữ 27 info lint/toolchain warnings cũ, không nâng dependency.

Khi kết thúc đã dừng backend, MySQL và emulator kiểm thử do task khởi chạy; giữ database/bằng chứng cục bộ, không reset hoặc xóa dữ liệu.

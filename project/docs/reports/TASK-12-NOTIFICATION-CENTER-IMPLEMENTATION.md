# Task 12 — Notification Center & Friend Request UI Polish

Ngày 13/11/2026; branch `main`. Chỉ triển khai Task 12, giữ toàn bộ thay đổi chưa commit của các task trước. Quyết định: [0010](../decisions/0010-notification-center.md).

## 1. Nguyên nhân chuông Feed

Source hiện tại đã có chuông hoạt động từ Task 10A, khác với giả định chuông hoàn toàn inactive trong prompt. Đã có repository thật, unread endpoint, list/read và route notification. Khoảng trống được sửa: refresh ngay khi trở về Feed từ các route khác; không để các bell/screen còn mounted phía sau đồng loạt poll/resume; gộp yêu cầu đồng thời; hiển thị đầy đủ dữ liệu và trạng thái đọc trong center. Không thay Feed, DI hay router.

## 2. Hạ tầng tái sử dụng

Giữ `FriendNotification`/repository/service/controller, bảng MySQL `friend_notifications` V7, blocking V8, `FriendNotificationApiRepository`, model, DI và session clear. Giữ current-user từ JWT, scoped inbox/count/read, unique(friendship_id, request_version, type), request generation và transaction tạo/resolve thông báo. Sender lấy tên/avatar hiện tại từ User. Hai loại thật: FRIEND_REQUEST và FRIEND_ACCEPTED.

Block giữ lịch sử theo Task 11; pending được resolve đã đọc/non-actionable. Nội dung lịch sử chỉ có dữ liệu actor công khai sẵn trong hợp đồng; email, role, password/session không xuất hiện. Không đổi chính sách block.

## 3. API

Không thêm hoặc sửa API/OpenAPI. Tái sử dụng:

| API | Hành vi |
| --- | --- |
| GET `/api/v1/friends/notifications?page=&size=` | Danh sách chỉ recipient JWT, không read-all |
| GET `/api/v1/friends/notifications/unread-count` | Count server thật |
| POST `/api/v1/friends/notifications/{id}/read` | Đúng một ID, ownership, idempotent |
| GET `/api/v1/friends/requests/{id}` | Request hiện hành, đúng người nhận |
| POST `/api/v1/friends/requests/{id}/accept` hoặc `/reject` | Version và quyền được backend kiểm tra |

## 4. Flutter

- `notification_bell.dart`: route visibility/lifecycle, badge đỏ, ẩn 0/unknown, 99+.
- `notifications_screen.dart`: route refresh, card mới, empty state; giữ loading/error/retry/pull refresh/pagination.
- `friend_notification_card.dart` mới: avatar chung, loại, nội dung Việt, thời gian tương đối/tooltip tuyệt đối, read state và notification/request ID. Unread mint + chấm, read trắng, progress giữ kích thước.
- `friend_notification_controller.dart`: gộp count/list refresh, vô hiệu response trước hành động/session cũ, refresh sau read/relationship action.
- `friend_request_card.dart`: chỉnh cặp Accept/Reject dùng chung trên danh sách và request detail.
- README notices, decision 0010 và kiểm thử Flutter/backend; không sửa model/repository/router/auth/theme/package/Android config/backend production.

## 5. Unread và refresh

Chỉ dùng số server; không hardcode/decrement lạc quan. Count chưa biết thì ẩn badge; lỗi giữ lần xác nhận gần nhất, tooltip báo chưa cập nhật, center hiển thị lỗi để thử lại. Gộp count đang chạy; action sau commit bỏ kết quả count cũ và xếp một lần đọc mới, không count song song. Logout clear và session generation chống response cũ khôi phục dữ liệu tài khoản trước.

Refresh lúc bell/center xuất hiện, trở lại route, resume, action và kéo làm mới. Poll 30 giây chỉ khi route hiện và app resumed; route ẩn không poll. Mở center không đọc cả danh sách. Tap chỉ POST read ID đã chọn rồi đọc lại list/count từ REST; readAt lưu MySQL, không phụ thuộc cache Flutter.

## 6. Điều hướng

Tap FRIEND_REQUEST dùng đúng `(requestId, requestVersion)`; `IncomingRequestScreen` GET lại server. Processed/version cũ hiển thị trạng thái an toàn, không có Accept/Reject. Blocked GET detail trả 404; accept với generation đã invalidated trả 409. FRIEND_ACCEPTED mở public profile và lấy trạng thái hiện tại. Read thất bại ở POST thì báo lỗi, không điều hướng như đã thành công. Mở center không tự POST read.

## 7. Cặp nút lời mời

Accept trước Reject, Row stretch với hai Expanded, gap 12, cùng padding/shape/height. Accept mint chữ trắng; Reject outline trung tính. Height thích ứng text scaling; chừa vùng progress cao 4 và disable cả hai khi busy. Test 360px ở scale 1/1.5/2 xác nhận cùng width/height/top, không overflow, rectangle nút/card giữ nguyên trong lúc xử lý. Test ban đầu phát hiện lệch chiều cao ở scale 2; đã sửa bằng stretch, không thay theme chung.

## 8. Database

Không migration/schema/data migration mới. MySQL 8.4.13 loopback:3308: đã kiểm tra trực tiếp `cirvia_task11_ui_20261112` V1–V8 success, SHOW CREATE TABLE và read/type totals. Tạo database riêng `cirvia_task12_verify_20261113` cho integration suite và `cirvia_task12_ui_20261113` từ bản sao Task 11 cho APK. Không reset database cũ, không kết nối/triển khai database chính, không sửa historical migrations.

## 9. Kiểm thử thực tế

| Kiểm tra đã chạy | Kết quả thực tế |
| --- | --- |
| `flutter test --no-pub test/notification_center_test.dart` | 15 PASS: count/session/race/coalescing, badge 0/1/99/99+, route/resume, read/navigation, stale/block và 360px scale 1/1.5/2 |
| `flutter test --no-pub` | 107 PASS, gồm Posts, Comments, Search, Friends và Blocking regression |
| `flutter analyze --no-pub` | Exit 1: 27 info cũ ngoài file Task 12, không warning/error hoặc info mới trong phần sửa |
| `flutter build apk --debug --no-pub` | PASS; `mobile/build/app/outputs/flutter-apk/app-debug.apk`, assembleDebug 110.5 giây |
| Maven `package -Dspring.test.mockmvc.print=NONE` với profile test/H2 | Exit 0, 49 tests: 46 PASS, 3 skipped vì chỉ dành MySQL; failure/error = 0 |
| Maven full `test` với MySQL riêng, Flyway enabled, Hibernate validate | Exit 0, 49/49 PASS, 0 skipped/failure/error; bao gồm concurrency/rollback/security |
| `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_structure.ps1` | PASS, Architecture scaffold OK |
| `git diff --check` | PASS; chỉ có thông báo LF/CRLF của workspace, không whitespace error |

Maven dùng 3.9.9 cài sẵn. MySQL test overrides: URL `jdbc:mysql://127.0.0.1:3308/cirvia_task12_verify_20261113`, driver MySQL, user root của engine test, `spring.jpa.hibernate.ddl-auto=validate`, `spring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect`, `spring.flyway.enabled=true`. Không dùng database chính. Logs: `backend/target/task12-h2-package.log`, `task12-mysql-tests.log`; XML giữ riêng trong `task12-h2-reports`/`task12-mysql-reports`, tổng cuối tại `task12-mysql-summary.json`.

Các lượt H2 ban đầu có một assertion mới sai về block: kỳ vọng ẩn lịch sử rồi kỳ vọng accept trả 404. Đã đối chiếu service/policy Task 11 và sửa test theo lịch sử read/non-actionable, GET 404, stale accept 409. Lượt cuối ở cả H2/MySQL đều qua. Helper HTTP riêng cũng được sửa encoding tên fixture/status send bị block (403); không sửa backend để khớp test.

### APK với REST/MySQL thật, ba tài khoản A/B/C

Emulator API 37, APK vừa build, viewport override 720×1600/density 320 = 360dp; không đổi Android config/source. A=10, B=11, C=12 là tài khoản đăng ký/đăng nhập thật trên DB UI riêng; native APK thao tác tài khoản B, các xác nhận A/C và ownership qua HTTP JWT thật.

1. A→B request #7/version 0; C→B request #8/version 0. B Feed hiện badge **2**. Đổi tên A bằng PATCH thật; thông báo #9 vẫn cùng ID nhưng hiện **Task12 A current**.
2. B mở center: #9 và #10 đều Chưa đọc, mint + chấm, loại/ID/thời gian đầy đủ. SQL sau mở center xác nhận cả hai `read_at IS NULL`, không read-all.
3. Tap #9 mở đúng request #7; SQL chỉ #9 có readAt, #10 còn NULL. Ở 360dp hai nút bounds vật lý `[64,368][348,464]` và `[372,368][656,464]`: cùng 284×96px (142×48dp), gap 12dp, không overflow. Đã xem screenshot trực tiếp.
4. B tap Chấp nhận: request #7 ACCEPTED/version 1; màn detail hết nút action. A/B đều FRIENDS, mỗi danh sách có 1 bạn; APK Friends hiển thị đúng A. A có FRIEND_ACCEPTED #11; B badge còn **1**, center giữ #9 trắng/Đã đọc và #10 mint/Chưa đọc.
5. Force-stop/start APK, phiên secure storage hiện có được khôi phục: Feed vẫn **1**; mở center vẫn #9 đã đọc/#10 chưa đọc. Không clear app hoặc cache để giả persistence.
6. C không xem inbox B qua recipientId giả, không POST read #9 (404), không GET incoming #7 (404). Gửi trùng A→B trả 409, tổng notification của B giữ 2.
7. C block B: request #8 CANCELED/version 1, thông báo #10 tự resolve đã đọc. Blocked incoming GET 404, stale accept 409, gửi mới 403. Tap notification cũ trên APK hiện thông báo không tìm thấy, **không Accept/Reject**; quay Feed badge 0 được ẩn. Giữ lịch sử theo chính sách đã duyệt.

SQL cuối trên DB UI: #9 và #10 có readAt riêng, #11 FRIEND_ACCEPTED của A chưa đọc; friendship #7 ACCEPTED, #8 CANCELED; block 12→11 tồn tại. V1–V8 vẫn success, không V9. DB full integration riêng giữ 52 notification rows, 26 read rows sau suite; đây là dữ liệu test, không số badge runtime. Bằng chứng SQL: `backend/target/task12-final-persistence.txt`; HTTP: `task12-http-setup.txt`, `task12-http-accepted.txt`, `task12-http-block.txt`. Credential/token fixture chỉ ở target ignored, không đưa vào source/report.

Ảnh native giữ trong `mobile/build/` (artifact local, không commit): `task12-b-feed-unread2.png`, `task12-b-center-unread2.png`, `task12-b-request7-buttons360.png`, `task12-b-accepted-request7.png`, `task12-b-center-read-one.png`, `task12-b-restarted-read-persists.png`, `task12-b-blocked-request8.png`, `task12-b-friends-accepted.png`, `task12-b-feed-unread0-after-block.png`. Emulator ban đầu gặp System UI ANR/nhập liệu chậm lúc cold boot; đã phục hồi và chỉ ghi kết quả sau hierarchy mới/SQL xác nhận.

Đã dừng backend, MySQL và emulator do lượt kiểm tra này khởi chạy; khôi phục display override của emulator. Giữ nguyên database/artifact kiểm thử để đối chiếu, không xóa dữ liệu Task 10A/11.

## 10. Giới hạn

REST refresh/poll có độ trễ; không push khi app đóng. Chỉ hai loại backend đang hỗ trợ, không Chat/Voice/FCM/WebSocket. List/count là hai REST snapshot nên có thể lệch tức thời khi account khác đang thao tác; lần refresh tiếp theo lấy lại server. Badge lỗi có thể giữ số cũ và có tooltip trạng thái, không tuyên bố đó là số vừa tải thành công.

Không còn phần triển khai Task 12 bị chặn. 27 lint info cũ và cảnh báo Flutter về Gradle/AGP/Kotlin hiện có vẫn giữ nguyên; không nâng dependency trong task này. A/C được kiểm tra qua JWT HTTP, không có lượt đăng nhập native riêng A/C trong lần này. Avatar dùng widget hiện có; account fixture B nhận thông báo từ A/C không có ảnh nên native hiển thị chữ viết tắt. Không triển khai database chính hay phát hành app.

## 11. Git diff

Workspace đã có nhiều file modified/untracked từ Task 07–11 trước Task 12. Không coi toàn bộ `git diff` là thay đổi Task 12. Đối chiếu hash với bản lưu trước Task 12 trong `backend/target/task12-before`: 10 file code/test/decision/README thay đổi, cộng báo cáo này = 11 file. Danh sách chi tiết và thống kê riêng nằm trong `backend/target/task12-changed-files.txt`, `task12-diff-stats.json`; không stage/commit/push, không xóa thay đổi trước đó.

| Vùng | File Task 12 |
| --- | --- |
| Notices presentation | `friend_notification_controller.dart`, `notification_bell.dart`, `notifications_screen.dart`, `friend_notification_card.dart` (mới) |
| Friend requests presentation | `friend_request_card.dart` |
| Flutter tests | `friend_notification_test.dart`, `notification_center_test.dart` (mới) |
| Backend tests | `backend/src/test/java/vn/cirvia/notifications/FriendNotificationIntegrationTest.java` |
| Docs | `mobile/lib/features/notices/README.md`, `project/docs/decisions/0010-notification-center.md` (mới), báo cáo này (mới) |

Riêng 10 file trước báo cáo: +793/−98 dòng so với trạng thái lúc bắt đầu Task 12; không dùng HEAD làm baseline cho các file mới từ task trước. Không sửa CI/rule/guard/allowlist/snapshot kiểm tra.

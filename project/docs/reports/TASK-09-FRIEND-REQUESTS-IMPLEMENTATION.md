# Task 09 — Friend Request System

Ngày kiểm chứng: **11/11/2026, Asia/Bangkok**. Đã triển khai gửi, nhận, chấp nhận, từ chối, hủy lời mời và trạng thái quan hệ bằng Spring Boot, Flutter Android và **MySQL Community 8.4.13 thật**. Không triển khai Task 10.

## 1. Hiện trạng và phạm vi

- Đã đọc AGENTS gốc/mobile/backend, README, ARCHITECTURE, CHANGE-POLICY, prompt 09, entity User, JWT/SecurityConfig, OpenAPI, toàn bộ migrations V1–V4, Profile/Search và các báo cáo liên quan. Không có friendship/friend request implementation trước Task 09.
- Task 07/08 có nhiều thay đổi chưa commit. Giữ nguyên phần có sẵn; không reset, commit/push, sửa prompt hoặc sửa module ngoài các điểm tích hợp nêu dưới.
- Tái sử dụng UserService, UserPrincipal/JWT, DTO người dùng công khai, ProfileScreen, route public profile, ProfileAvatar, AppTheme, DateFormatter, ApiClient và metadata Page. Không HTTP trong screen/widget; controller được inject repository.
- Chỉ thêm lời mời và trạng thái quan hệ. Không có friends list, unfriend, block, follow, notification, chat hoặc thay đổi Web Admin/Home Feed.

## 2. Database và migration

Đã kiểm tra phiên bản hiện có trước khi đề xuất **V5__create_friendships.sql** trong [quyết định 0005](../decisions/0005-friend-requests.md). Migration chỉ thêm bảng và indexes, không sửa bảng hay records hiện có. Không áp dụng tự động vào database ứng dụng chính trong lượt này.

`friendships` chứa id; requester_id/addressee_id; user_low_id/user_high_id; status; version; created_at/updated_at/responded_at.

- Một cặp không thứ tự có duy nhất một row, kể cả sau từ chối/hủy: `UNIQUE(user_low_id, user_high_id)`.
- FK requester/addressee trỏ User, ON DELETE RESTRICT. CHECK low < high và đúng hai participant bảo đảm không tự kết bạn hoặc ghi nhầm cặp.
- Status chỉ PENDING/ACCEPTED/REJECTED/CANCELED; version không âm. PENDING phải có responded_at null; các trạng thái kết thúc phải có responded_at.
- Index incoming: `(addressee_id, status, updated_at, id)`; outgoing tương ứng requester_id. List phân trang tại DB, thứ tự updatedAt/id giảm dần, size tối đa 50.
- UserService cung cấp khóa User trong transaction đang có. FriendRequestService khóa hai User theo ID tăng dần rồi đọc khóa Friendship. Trường hợp chưa có row cũng được bảo vệ; unique constraint là lớp bảo vệ cuối.
- Chỉ đọc projection participant IDs trước khi chờ khóa ở endpoint action; không cache entity mutable cũ rồi ghi đè state mới sau khi chờ. `@Version` và version client đã đọc bảo vệ các lần gửi lại trên cùng ID.

## 3. State transitions và chính sách gửi lại

| Trạng thái hiện tại | Thao tác được phép | Kết quả |
| --- | --- | --- |
| Chưa có row | A gửi B | PENDING, tạo canonical row, version 0 |
| PENDING | Recipient accept | ACCEPTED, cả hai thấy FRIENDS |
| PENDING | Recipient reject | REJECTED, cả hai thấy NOT_FRIENDS |
| PENDING | Sender cancel | CANCELED, cả hai thấy NOT_FRIENDS |
| REJECTED/CANCELED | Một trong hai người gửi lại | Tái sử dụng row, có thể đổi hướng, PENDING với version mới |
| PENDING/ACCEPTED | Gửi lại cùng/ngược chiều | 409, không tự chấp nhận |
| Đã kết thúc hoặc version cũ | Accept/reject/cancel | 409 nếu đúng participant role; không thay đổi dữ liệu |

Gửi lại được phép ngay, không có cooldown trong Task 09. created_at giữ lần đầu tạo cặp; updated_at là thời điểm lời mời hiện tại/lần thay đổi gần nhất; responded_at được xóa khi gửi lại. UI dùng updated_at cho timestamp lời mời đang chờ. Không có lịch sử mọi lần chuyển trạng thái; nếu cần audit đầy đủ sau này phải thêm event/history table riêng.

## 4. API đã triển khai

| API | Hành vi |
| --- | --- |
| `POST /api/v1/friends/requests` `{receiverId}` | 201, sender luôn lấy từ JWT; cả resend cũng là lượt mời mới trên row cũ. |
| `GET /api/v1/friends/requests/incoming` | Page lời mời PENDING mà principal là người nhận. |
| `GET /api/v1/friends/requests/outgoing` | Page lời mời PENDING mà principal là người gửi. |
| `POST /api/v1/friends/requests/{id}/accept` `{version}` | Recipient xác nhận một lời mời PENDING hiện tại. |
| `POST /api/v1/friends/requests/{id}/reject` `{version}` | Recipient từ chối. |
| `DELETE /api/v1/friends/requests/{id}?version=N` | Sender hủy; không xóa canonical row. |
| `GET /api/v1/friends/relationship/{userId}` | NOT_FRIENDS / REQUEST_SENT / REQUEST_RECEIVED / FRIENDS theo principal. |

Actions trả 200 và relationship đã được backend xác nhận. Relationship DTO có userId (người kia), state, requestId/version; hai trường cuối chỉ có giá trị khi PENDING. List DTO có ID/version, hai public user summaries, status và timestamp, không trả entity JPA. Public user summary chỉ id, displayName, bio, avatarId.

Page 0–10000, size 1–50, mặc định 20. Invalid input/self/version thiếu hoặc sai trả 400; sai vai trò trong cặp trả 403; ngoài cặp hoặc resource/target không truy cập được trả 404; state/version/duplicate/race conflict trả 409. Chỉ ACTIVE được tương tác; list ẩn lời mời khi một participant bị đình chỉ.

**401 riêng feature:** SecurityConfig chỉ bổ sung AuthenticationEntryPoint cho `/api/v1/friends/**`. Ghi JSON 401 trực tiếp để tránh servlet forward `/error` làm đổi mã phản hồi. JWT filter, session, quyền authenticated/admin không đổi; API cũ giữ entry point 403 hiện có. Đã kiểm tra cả MockMvc regression và HTTP thật từ packaged jar: friends anonymous 401, user search anonymous 403.

OpenAPI đã mô tả đủ bảy operations, payloads, response states, version và lỗi; đã parse YAML với unique keys và kiểm tra local references/operation IDs/security của các operations mới.

## 5. Flutter và quản lý trạng thái

- Feature `friend_requests` có domain, data DTO/mapper/API repository, controller, screen và widgets; DI inject repository thật, không mock runtime.
- Profile công khai của người khác có **Kết bạn**, **Đã gửi lời mời**, **Phản hồi lời mời**, **Bạn bè**. Pending mở bottom sheet hủy hoặc accept/reject; FRIENDS chỉ hiển thị trạng thái, không có unfriend.
- Route `/friend-requests` có hai tab **Lời mời đã nhận/đã gửi**, avatar/tên/timestamp, accept/reject/cancel, trạng thái chờ, empty/loading/error/retry, pull-to-refresh và Xem thêm theo metadata thật.
- Mở màn lời mời từ button ở Profile cá nhân hoặc icon có tooltip trong Khám phá. Không sửa bottom navigation hay Feed.
- Không đổi relationship trước response xác nhận. Chặn bấm trùng theo target; sau mutation thành công đồng bộ relationship và refresh cả hai lists, loại ID trùng và bỏ các response phân trang cũ.
- 409 tải lại relationship/lists và hiện thông báo. Nếu không tải lại được, bỏ action state cũ và yêu cầu retry. Khi logout/dispose, response của phiên cũ không được ghi vào state mới.
- Dùng đúng ApiException mà ApiClient phát ra; không refactor hai lớp lỗi có sẵn của toàn dự án trong task này. Thông báo thành công trên card vẫn hiện sau khi card được loại khỏi danh sách.

## 6. Kiểm thử tự động và bảo mật

**7 backend tests mới** trong FriendRequestIntegrationTest dùng đăng ký/đăng nhập thật, Spring Security/controller/service/repository thật:

- A → B, B incoming/A outgoing; chống giả requester/status từ JSON; chỉ recipient accept/reject, chỉ sender cancel; C không thao tác được request của A/B.
- Duplicate/reverse pending/accepted trả 409, không auto-accept. Sau accept, cả hai đọc FRIENDS và request biến mất khỏi pending lists.
- A/C reject, resend, cancel, không accept bản đã kết thúc; resend đảo hướng vẫn một row, created_at giữ nguyên, version tăng; action dùng version cũ không thể xử lý lượt mời mới.
- Phân trang incoming/outgoing với size=1, thứ tự lặp ổn định và không lặp ID giữa hai trang. Account SUSPENDED bị ẩn/không tương tác được.
- Anonymous cả bảy endpoints 401 với mã UNAUTHORIZED; self/invalid receiver, pagination sai và version thiếu/âm bị từ chối. JWT principal là nguồn danh tính duy nhất.
- Bốn gửi đồng thời cùng/ngược chiều: chính xác một 201 và ba 409, một row PENDING. Accept/cancel đồng thời: một 200 và một 409, không ghi đè state thắng, version tăng đúng một lần.
- Test MySQL trực tiếp xác nhận unique (1062), FK (1452), CHECK cặp/self/status/responded_at (3819). Không làm yếu constraint hoặc sửa migration cũ để test pass.

**15 Flutter tests mới** kiểm tra chờ backend xác nhận, chặn bấm nhanh, state/list không thay đổi khi action lỗi, xử lý 409 và reload lỗi, phân trang/deduplicate/retry, response cũ sau refresh/logout/dispose, DTO malformed/ID không khớp, JWT header/payload/HTTP verbs/version, timestamp/metadata, nút profile/bottom sheet, hai tab và empty/error/success states. Repository fixtures/MockClient chỉ tồn tại trong test.

Toàn bộ suite cũ gồm auth, posts/comments/likes, reports, profile/avatar/visibility và user search được chạy lại, không sửa assertion của tests cũ.

## 7. MySQL và Android thật

MySQL 8.4.13 riêng tại loopback:3308, dùng engine kiểm thử đã có trong backend/target, không reset MySQL hoặc thay dữ liệu database ứng dụng.

- Lượt suite cuối: `cirvia_friend_verify_ready_20261111`. Flyway V1–V5 success=1, Hibernate validate thành công, **24/24 backend tests pass**.
- Database UI: `cirvia_friend_ui_20261111`, được sao từ database Task 08 kiểm thử trước V5. Đối chiếu SQL sau V5 và sau các luồng bạn bè: **hai User records và một Post record cũ giữ nguyên toàn bộ các trường đã đối chiếu**. Bảng friendships rỗng trước thử nghiệm.
- Ba tài khoản A/B/C đăng ký/đăng nhập qua API thật. APK thao tác bằng A, B/C gửi lời mời bằng HTTP API đã xác thực; không tạo quan hệ bằng SQL hay mock để làm dữ liệu giao diện.
- APK: A tìm B bằng User Search, mở public profile có bài công khai; gửi B, thấy pending; mở outgoing và hủy. SQL xác nhận CANCELED.
- B gửi A qua API; A mở incoming và accept trên APK. Public profile B hiển thị Bạn bè; cả A/B qua API thấy FRIENDS.
- C gửi A; A reject trên APK; từ profile C gửi lại ngược chiều rồi hủy qua bottom sheet. Chỉ một row cho A/C.
- Sau mở lại Flutter, phiên khôi phục và profile B tải lại FRIENDS từ MySQL. Sau restart packaged backend, cả hai tài khoản vẫn đọc FRIENDS. Không dùng cache Flutter làm bằng chứng persistence.
- Sau kiểm tra hủy, A/C là CANCELED, version 3. Trên APK cuối đã thử C gửi lại và A từ chối để xác nhận success snackbar vẫn hiển thị sau khi card bị loại khỏi list. Trạng thái SQL cuối: A/B ACCEPTED, version 3; A/C REJECTED, version 5. Vẫn chỉ hai canonical rows cho hai cặp.
- Đã dừng backend, emulator và MySQL kiểm thử riêng khi bàn giao. Database/bằng chứng giữ trong target/build; không để các dịch vụ kiểm thử này chạy nền.

Bằng chứng cục bộ (build/target đã ignore, không commit):

- [Profile trước gửi](../../../mobile/build/task09-profile-before.png)
- [Đã gửi lời mời](../../../mobile/build/task09-request-sent.png)
- [Outgoing](../../../mobile/build/task09-outgoing.png)
- [Incoming](../../../mobile/build/task09-incoming.png)
- [Bạn bè đã xác nhận](../../../mobile/build/task09-friends.png)
- [Từ chối](../../../mobile/build/task09-rejected.png)
- [Gửi lại](../../../mobile/build/task09-resent.png)
- [Quan hệ sau restart Flutter](../../../mobile/build/task09-restored-friends.png)
- [Thông báo thành công trên APK cuối](../../../mobile/build/task09-final-success.png)
- [Log H2 cuối](../../../backend/target/friends-h2-final.log)
- [Log MySQL cuối](../../../backend/target/friends-mysql-ready.log)

## 8. Lệnh thực chạy và kết quả

Maven executable: `C:/Users/ADMIN/.m2/wrapper/dists/apache-maven-3.9.9-bin/4nf9hui3q3djbarqar9g711ggc/apache-maven-3.9.9/bin/mvn.cmd`.

| Lệnh / kiểm tra | Kết quả cuối |
| --- | --- |
| `flutter test --no-pub` | PASS **51 tests**, gồm 15 tests mới. |
| `flutter analyze --no-pub` | Exit 1: **27 info lint có sẵn**, không error/warning hoặc diagnostic ở feature/test mới. |
| `flutter build apk --debug --no-pub` | PASS, `mobile/build/app/outputs/flutter-apk/app-debug.apk`. |
| Maven `-q -l target/friends-h2-final.log test -Dspring.test.mockmvc.print=NONE` | 24 tests: **23 pass, 1 skipped** (test constraint dành riêng MySQL), không failure/error. |
| Maven test với tham số MySQL bên dưới | **24 pass, 0 skipped/failure/error**. |
| Maven `-q -DskipTests package` | PASS; packaged jar cuối đã chạy và kiểm tra HTTP thật. |
| Parse OpenAPI bằng SnakeYAML có sẵn, resolve local refs/operation IDs/security | PASS; bảy friend operations. Không thêm package. |
| SQL VERSION/Flyway/records/constraints/concurrent canonical rows | PASS theo các kết quả nêu trên. |
| `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_structure.ps1` | PASS, Architecture scaffold OK. |
| `git diff --check` | PASS; có thông báo LF/CRLF ở pom.xml đã thay đổi từ trước. |

Từ backend, `$task09Mvn` trỏ executable trên:

```powershell
& $task09Mvn -q -l target/friends-mysql-ready.log test `
  '-Dspring.datasource.url=jdbc:mysql://127.0.0.1:3308/cirvia_friend_verify_ready_20261111' `
  '-Dspring.datasource.username=root' `
  '-Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver' `
  '-Dspring.jpa.hibernate.ddl-auto=validate' `
  '-Dspring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect' `
  '-Dspring.flyway.enabled=true' `
  '-Dspring.test.mockmvc.print=NONE'
```

Các lượt thất bại đã xử lý: fixture Flutter dùng cascade/arrow sai; frontend dùng nhầm lớp ApiException nên không nhận 409; test CHECK MySQL dự đoán sai subclass lỗi Spring (đã giữ assert chính xác error code của MySQL); cấu hình entry point ban đầu làm API cũ thành 401 (đã sửa theo regression tests), sau đó HTTP thật phát hiện sendError forward `/error` (đã đổi JSON trực tiếp và xác nhận 401/403 cuối). Có lượt package bị Windows khóa jar đang chạy và một lệnh chạy sai thư mục; đã dừng server kiểm thử, chạy lại từ backend thành công. Helper đọc UI chỉ dùng hierarchy mới, không dùng snapshot/dump cũ làm bằng chứng pass. Không sửa rule/guard/snapshot hoặc tests cũ để vượt kiểm tra.

## 9. Giới hạn và phần chưa triển khai

- Chưa kiểm thử thiết bị Android vật lý hoặc thao tác hơn 20 lời mời trên emulator; phân trang đã có MySQL API size=1 và controller/widget tests. Chưa có benchmark tải lớn. Khóa User theo thứ tự bảo vệ race nhưng sẽ tuần tự hóa các mutations có chung participant.
- Offset pagination có thể dịch chuyển khi dữ liệu đổi đồng thời; client loại ID trùng và refresh sau actions. Không có snapshot/cursor giữa nhiều requests.
- Không realtime/push: nhận thay đổi từ thiết bị khác khi mở lại hoặc refresh. Không có history mọi lượt mời, cooldown resend, friends list/unfriend/block — các phần này nằm ngoài Task 09.
- Analyze còn 27 info lint cũ. Build cảnh báo toolchain Gradle/AGP/Kotlin hiện tại; Flyway cảnh báo MySQL 8.4 mới hơn phiên bản thư viện được kiểm chứng chính thức, nhưng V1–V5 và Hibernate validate thực tế pass. Không nâng dependency trong task.
- Hai lớp ApiException có sẵn của dự án chưa được hợp nhất; feature mới dùng đúng lớp ApiClient. Không mở rộng sang refactor auth/network toàn app.
- Suite cũ có email fixture cố định; full suite cần database kiểm thử riêng mới cho mỗi lượt. Các database thử nghiệm được giữ lại, không xóa records để chạy lại.
- Không còn phần chức năng Task 09 bỏ dở trong phạm vi đã giao. Database ứng dụng chính chưa được agent áp dụng V5; khi chạy backend bình thường, Flyway sẽ sử dụng cấu hình database đã có của dự án.

## 10. File thay đổi và Git diff

**Task 09: 33 đường dẫn, gồm 25 file mới và 8 file cập nhật.**

Backend mới:

- `backend/src/main/java/vn/cirvia/friends/README.md`
- `backend/src/main/java/vn/cirvia/friends/controller/FriendRequestController.java`
- `backend/src/main/java/vn/cirvia/friends/dto/SendFriendRequest.java`
- `backend/src/main/java/vn/cirvia/friends/dto/RespondFriendRequest.java`
- `backend/src/main/java/vn/cirvia/friends/dto/RelationshipDto.java`
- `backend/src/main/java/vn/cirvia/friends/dto/FriendRequestDto.java`
- `backend/src/main/java/vn/cirvia/friends/entity/Friendship.java`
- `backend/src/main/java/vn/cirvia/friends/entity/FriendshipStatus.java`
- `backend/src/main/java/vn/cirvia/friends/repository/FriendshipRepository.java`
- `backend/src/main/java/vn/cirvia/friends/service/FriendRequestService.java`
- `backend/src/main/resources/db/migration/V5__create_friendships.sql`
- `backend/src/test/java/vn/cirvia/friends/FriendRequestIntegrationTest.java`

Mobile mới:

- `mobile/lib/features/friend_requests/README.md`
- `mobile/lib/features/friend_requests/domain/models/friend_request_model.dart`
- `mobile/lib/features/friend_requests/domain/repositories/friend_request_repository.dart`
- `mobile/lib/features/friend_requests/data/dto/friend_request_dto.dart`
- `mobile/lib/features/friend_requests/data/mappers/friend_request_mapper.dart`
- `mobile/lib/features/friend_requests/data/repositories/friend_request_api_repository.dart`
- `mobile/lib/features/friend_requests/presentation/controllers/friend_request_controller.dart`
- `mobile/lib/features/friend_requests/presentation/screens/friend_requests_screen.dart`
- `mobile/lib/features/friend_requests/presentation/widgets/relationship_actions.dart`
- `mobile/lib/features/friend_requests/presentation/widgets/friend_request_card.dart`
- `mobile/test/friend_request_test.dart`

Tài liệu mới:

- `project/docs/decisions/0005-friend-requests.md`
- `project/docs/reports/TASK-09-FRIEND-REQUESTS-IMPLEMENTATION.md`

File cập nhật giới hạn ở tích hợp Task 09:

- `backend/src/main/java/vn/cirvia/common/config/SecurityConfig.java` — chỉ mã phản hồi chưa xác thực riêng API mới.
- `backend/src/main/java/vn/cirvia/users/repository/UserRepository.java` — truy vấn khóa User.
- `backend/src/main/java/vn/cirvia/users/service/UserService.java` — ranh giới khóa/kiểm tra ACTIVE trong transaction.
- `mobile/lib/app/di/service_locator.dart` — inject và clear session.
- `mobile/lib/app/router/app_router.dart` — route và injection cho Profile.
- `mobile/lib/features/profile/presentation/screens/profile_screen.dart` — action quan hệ và entry màn lời mời.
- `mobile/lib/features/user_search/presentation/screens/user_search_screen.dart` — entry màn lời mời.
- `project/contracts/openapi.yaml` — bảy operations và DTO/params/version/error semantics.

`git diff --stat` toàn workspace: **28 tracked files changed, 1920 insertions(+), 913 deletions(-)**. Có cả Task 07/08 từ trước và không tính file untracked, nên đây không phải thống kê riêng Task 09. Không commit/push, nâng dependency, sửa migration lịch sử/CI/guard/Web Admin, hoặc thêm jar/APK/ZIP/runtime uploads vào Git.

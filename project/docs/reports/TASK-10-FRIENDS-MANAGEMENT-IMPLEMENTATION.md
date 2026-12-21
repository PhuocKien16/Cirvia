# Task 10 — Friends List & Friendship Management

Ngày kiểm chứng: **11/11/2026, Asia/Bangkok**. Đã triển khai danh sách, tìm kiếm, mở hồ sơ, hủy kết bạn và đồng bộ trạng thái bằng Flutter, Spring Boot và **MySQL Community 8.4.13 thật**.

## 1. Phạm vi và phần tái sử dụng

- Đã đọc AGENTS gốc/mobile/backend, README, ARCHITECTURE, CHANGE-POLICY, prompt 10, báo cáo Task 08/09, Friendship/Repository/FriendRequestService/DTOs, JWT, routes, Profile/Search, migrations V1–V5 và tests. Nhánh `main`, workspace có thay đổi Task 07–09 chưa commit; giữ nguyên các phần có sẵn.
- Tái sử dụng **Friendship duy nhất của Task 09**, canonical pair, unique/FK/check, @Version, khóa User theo ID tăng dần và transaction. Không tạo Friendship entity/table thứ hai.
- Mở rộng FriendRequestService/Controller hiện có, không tạo service quan hệ cạnh tranh. Tái sử dụng public profile, User Search, FriendRequestController, ApiClient, ProfileAvatar, AppTheme, DateFormatter và BottomNavBar.
- Không block/chat/call/notification/follow, không Web Admin, không redesign Feed, không nâng dependency hoặc thay cơ chế JWT/phiên đăng nhập.

## 2. Database và lifecycle

[Quyết định 0006](../decisions/0006-friends-management.md) được ghi trước khi triển khai schema. Đã kiểm tra V6 còn trống.

**V6__allow_removed_friendship_status.sql** chỉ thay CHECK status để cho phép `REMOVED` bên cạnh bốn trạng thái Task 09. Một ALTER TABLE bỏ constraint status cũ và thêm constraint mở rộng, không sửa migration lịch sử hoặc rewrite records. Các FK, unique pair, CHECK pair/version/responded_at và indexes Task 09 giữ nguyên.

Unfriend: khóa hai User ACTIVE theo ID tăng dần, đọc khóa canonical row, kiểm tra ACCEPTED và version, rồi đổi sang REMOVED. Giữ id, pair, created_at và responded_at của lần chấp nhận vừa kết thúc; updated_at ghi thời điểm hủy, version tăng. Không delete relationship/User/Post.

Sau REMOVED, một trong hai người được gửi lời mời mới theo lifecycle Task 09 trên cùng row. Gửi lại tăng version, xóa responded_at và vẫn cần recipient accept rõ ràng. Relationship version ngăn một dialog/request cũ hủy tình bạn đã được thiết lập lại. Không thêm event/history table; lịch sử chi tiết vẫn theo policy tối giản Task 09.

Chỉ áp dụng V6 trên database kiểm thử riêng và bản sao Task 09, **chưa áp dụng vào database ứng dụng chính**. Khi chạy backend bình thường, Flyway dùng cấu hình database hiện có của dự án.

## 3. API và dữ liệu công khai

| API | Kết quả |
| --- | --- |
| `GET /api/v1/friends?q=&page=0&size=20` | Page bạn ACTIVE đã ACCEPTED của principal, ở cả vai requester/addressee. |
| `DELETE /api/v1/friends/{friendUserId}?version=N` | Hủy accepted pair của principal với target, 200 RelationshipDto NOT_FRIENDS sau khi commit. |
| `GET /api/v1/friends/relationship/{userId}` | Tái sử dụng; FRIENDS nay có version của accepted row, requestId vẫn null. |
| Các API send/accept/reject/cancel | Tái sử dụng; REMOVED gửi lại được, không auto-accept. |

FriendDto chỉ có `userId, displayName, bio, avatarId, friendsSince, version`. friendsSince là thời điểm chấp nhận của tình bạn hiện tại. Không username vì User không có trường này; không email, password hash, role, account restrictions hoặc session/token.

Response list có `content, totalElements, totalPages, number, size, totalFriends`. totalElements là tổng khớp tìm kiếm; **totalFriends là tổng accepted ACTIVE không phụ thuộc từ khóa/số trang đã tải**. Không suy count từ số cards hoặc lọc toàn bộ Users ở Flutter.

Query theo displayName, strip, không phân biệt hoa/thường, chuỗi con literal, escape !/%/_. Blank xem tất cả; khác blank dài 2–50 UTF-16 code units như Task 08. Page 0–10000, size 1–50. Thứ tự friendsSince/id giảm dần.

Lỗi được kiểm soát: 400 cho input/self/version/pagination sai; 401 cho không xác thực; 404 cho target/quan hệ không truy cập được; 409 cho không ACCEPTED hoặc version/state đã thay đổi. Actor luôn từ JWT, không nhận acting user ID. SecurityConfig chỉ mở rộng entry point 401 Task 09 cho đúng root `/api/v1/friends`; API cũ giữ hành vi, đã kiểm tra user search anonymous vẫn 403.

## 4. Hiệu năng và tính nhất quán

- JPA projection lấy thẳng public fields của người kia; không đọc rồi lọc toàn bộ users/friendships trong bộ nhớ và không N+1 để dựng card.
- Phân trang tại DB, sử dụng phạm vi participant/status và indexes incoming/outgoing sẵn có. Không thêm index trùng chỉ để thay đổi EXPLAIN trên dataset nhỏ.
- Query không có từ khóa dùng totalElements làm totalFriends; khi có từ khóa thêm count accepted không lọc, trong cùng read transaction. Một list request có tối đa select trang + count lọc + count tổng, không tăng theo số card.
- EXPLAIN trên database UI hai quan hệ: table friendships chọn ALL cho hai rows, candidate indexes là idx_friendship_incoming/outgoing, Using where/Using filesort; hai Users joins dùng PRIMARY eq_ref. Đây là kiểm tra plan ở dữ liệu nhỏ, **không phải benchmark hoặc bằng chứng tốc độ ở dữ liệu lớn**.
- FriendsController giữ metadata/count và state, debounce 400 ms, bỏ response cũ ngay khi đổi query, phân trang loại ID trùng, không fetch theo build. Count ở hồ sơ lấy GET size=1 khi cần, không tải toàn bộ danh sách.
- Revision của relationship đã xác nhận làm mới list/count. Accepted cache chỉ merge nếu per-target read/mutation epoch không đổi. Count-only request mới hơn không bị trang cũ ghi đè. Logout/dispose bỏ response của phiên cũ.
- Dùng chung mutation lock với FriendRequestController; 409 tải lại relationship/lists, không báo thành công. Lỗi thông thường giữ list/count để retry. Không đổi state trước response backend.

## 5. Flutter đã triển khai

- Route `/friends`, màn **Bạn bè**: số bạn thực tế, input tìm kiếm/xóa, cards avatar/tên/bio/thời điểm kết bạn, loading/empty/no-results/error/retry, pull-to-refresh và Xem thêm.
- Empty state đúng tiếng Việt, có CTA Khám phá người dùng. Dùng BottomNavBar chung, không đổi cấu trúc bottom navigation.
- Card mở public profile hiện có. More menu có **Hủy kết bạn**, dialog “Bạn có chắc chắn muốn hủy kết bạn với người dùng này?”, Hủy/Xác nhận. Chỉ sau backend success mới bỏ row, cập nhật count và hiển thị snackbar.
- Profile cá nhân có button Bạn bè kèm count thực; count chưa biết không hiển thị số 0 giả. Khám phá có entry Bạn bè và Lời mời dùng icons khác nhau.
- Profile công khai giữ RelationshipActions của Task 09, chỉ gắn options unfriend khi FRIENDS. Sau hủy trở lại Kết bạn; gửi lại và accept cập nhật lại Bạn bè/count. Các tests read-only component Task 09 vẫn được giữ nguyên.
- Điều hướng back giữ query/results; quay lại list và mở lại màn lời mời sẽ refresh dữ liệu thật. Không mock repository/runtime data.

## 6. Kiểm thử bảo mật và backend

**6 tests mới** trong FriendsManagementIntegrationTest, dùng JWT thật từ register/login và repository/database thật:

1. A/B accepted, cả hai list đúng người kia; pending C không bị lẫn, người ngoài không tìm được dữ liệu trong list của mình; DTO có đúng sáu fields công khai; partial/case/trim/literal wildcard search và global count độc lập no-results.
2. Hai vai đều có thể unfriend; canonical row/created_at/acceptance time được giữ, version tăng; cả hai list/count/state đổi. Resend/reaccept dùng cùng ID; unfriend với version cũ trả 409 và không xóa tình bạn mới.
3. Pagination size=1 với hai accepted friends ở cả hai vai, không trùng giữa trang, thứ tự lặp ổn định, filtered total khác global count đúng.
4. C không xóa A–B dù gửi actingUserId giả; self/invalid IDs/query/page/size/version bị từ chối; anonymous 401; suspended account theo policy ACTIVE hiện có, không thêm blocking.
5. Unfriend hai chiều đồng thời: một 200/một 409. Unfriend và resend đồng thời chỉ tạo kết quả REMOVED hoặc PENDING hợp lệ, không duplicate/corrupt canonical row.
6. MySQL V6 nhận REMOVED, vẫn reject UNKNOWN và thiếu responded_at bằng CHECK error code 3819.

Chạy lại nguyên suite Task 08/09/community: auth/JWT, search, public profile/avatar/visibility, send/accept/reject/cancel, posts/comments/likes, reports và constraints Task 09. Không sửa assertion tests cũ.

## 7. MySQL thật và APK

MySQL Community **8.4.13** chạy riêng trên loopback:3308 bằng engine kiểm thử đã có. Không reset MySQL, không chạm database ứng dụng chính.

- `cirvia_friends10_verify_20261111`: full suite, Flyway V1–V6 success=1 và Hibernate validate thành công.
- `cirvia_friends10_ui_20261111`: sao từ database UI Task 09 còn ở V5. Sau V6, SQL đối chiếu **hai Friendship rows và ba User records giống nguyên bản**. Sau các thao tác Task 10, ba User và một Post cũ vẫn giữ nguyên các trường đã đối chiếu; chỉ quan hệ kiểm thử được đổi bằng API.
- A/B/C đăng nhập qua HTTP API thật. Ban đầu A–B accepted; C gửi A, A accept qua API để A có hai bạn thật. Không insert quan hệ bằng SQL/mock.
- HTTP thật: A/B list hai chiều, search TASK08 chỉ B nhưng global count vẫn hai; size=1 có hai trang khác ID. C thử xóa A–B nhận 404. GET friends anonymous 401, user search anonymous 403.
- APK bằng A: Profile count 2 → Friends List hai cards → search TASK08 một kết quả, global count 2 → mở đúng public profile B → mở dialog rồi Hủy giữ nguyên dữ liệu → xác nhận unfriend từ list, B biến mất, count 1, C còn nguyên.
- API của B refresh thấy list/count 0 và NOT_FRIENDS. SQL A–B REMOVED version 4, giữ responded_at của accepted record Task 09.
- Force-stop/mở lại Flutter: Profile count 1, list chỉ C, profile B có Kết bạn. Đây là đọc lại backend/MySQL, không dùng cache làm bằng chứng persistence.
- A gửi lại trên APK; B nhận/accept qua HTTP. Cả hai list đúng, A count 2/B count 1; profile B refresh về Bạn bè, profile cá nhân A count 2. Incoming/outgoing sau refresh không còn request đã accept.
- Unfriend với version 3 cũ sau reaccept nhận 409. SQL cuối vẫn chỉ hai canonical rows: A–B ACCEPTED version 6, A–C ACCEPTED version 7.
- APK cuối đã được cài lại, force-stop/mở mới và tải lại đúng hai bạn qua entry Khám phá. Khi bàn giao đã dừng backend, emulator và MySQL kiểm thử riêng; database/bằng chứng giữ trong target/build, không để các dịch vụ kiểm thử này chạy nền.

Bằng chứng cục bộ, không commit build/runtime artifacts:

- [Danh sách hai bạn](../../../mobile/build/task10-friends-list.png)
- [Kết quả lọc và tổng bạn độc lập](../../../mobile/build/task10-filtered.png)
- [Dialog xác nhận](../../../mobile/build/task10-confirmation.png)
- [Còn một bạn sau hủy](../../../mobile/build/task10-remaining.png)
- [Count sau mở lại app](../../../mobile/build/task10-restarted-profile.png)
- [Danh sách sau mở lại app](../../../mobile/build/task10-restarted-list.png)
- [Public profile NOT_FRIENDS](../../../mobile/build/task10-not-friends-profile.png)
- [Gửi lại lời mời](../../../mobile/build/task10-future-request.png)
- [Profile sau reaccept](../../../mobile/build/task10-reaccepted-profile.png)
- [Count đã đồng bộ lại](../../../mobile/build/task10-resynced-own-profile.png)
- [Outgoing sau accept](../../../mobile/build/task10-outgoing-after-accept.png)
- [Danh sách trên APK cuối](../../../mobile/build/task10-final-list.png)
- [H2 log](../../../backend/target/friends-management-h2.log)
- [MySQL log](../../../backend/target/friends-management-mysql.log)

## 8. Lệnh và kết quả thực chạy

Maven executable: `C:/Users/ADMIN/.m2/wrapper/dists/apache-maven-3.9.9-bin/4nf9hui3q3djbarqar9g711ggc/apache-maven-3.9.9/bin/mvn.cmd`.

| Kiểm tra | Kết quả |
| --- | --- |
| `flutter test --no-pub` | PASS **67 tests**, gồm 16 tests Task 10 mới. |
| `flutter analyze --no-pub` | Exit 1: **27 info lint cũ**, không error/warning hoặc diagnostic trong phần mới. |
| `flutter build apk --debug --no-pub` | PASS, cả lượt cuối sau chỉnh icon entry. APK tại mobile/build/app/outputs/flutter-apk/app-debug.apk. |
| Maven `-q -DskipTests compile` | PASS. |
| Maven `-q -l target/friends-management-h2.log test -Dspring.test.mockmvc.print=NONE` | 30 tests: **28 pass, 2 skipped** (hai kiểm tra constraint dành riêng MySQL), 0 failure/error. |
| Maven MySQL với tham số bên dưới | **30 pass**, 0 skipped/failure/error. |
| Maven `-q -DskipTests package` | PASS; packaged jar đã dùng cho HTTP/APK. |
| Parse OpenAPI bằng SnakeYAML có sẵn, unique keys/refs/operation IDs/security | PASS, chín friend operations, không thêm package. |
| `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_structure.ps1` | PASS, Architecture scaffold OK. |
| `git diff --check` | PASS, có thông báo LF/CRLF ở pom.xml từ trước Task 10. |
| SQL VERSION/Flyway/preservation/constraints/EXPLAIN và HTTP/APK | PASS theo các kết quả cụ thể ở trên. |

Từ backend, `$task10Mvn` trỏ executable trên:

```powershell
& $task10Mvn -q -l target/friends-management-mysql.log test `
  '-Dspring.datasource.url=jdbc:mysql://127.0.0.1:3308/cirvia_friends10_verify_20261111' `
  '-Dspring.datasource.username=root' `
  '-Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver' `
  '-Dspring.jpa.hibernate.ddl-auto=validate' `
  '-Dspring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect' `
  '-Dspring.flyway.enabled=true' `
  '-Dspring.test.mockmvc.print=NONE'
```

Tests Flutter mới bao gồm debounce/global-vs-filtered count, stale query/page/count và per-target epoch, accept/unfriend cross-controller, chờ xác nhận/chống trùng/giữ data khi lỗi/409, logout, DTO/URL/JWT/version/public timestamp, dialog cancel/confirm, profile state, route/back và count chưa biết không bị thay bằng 0.

Các lỗi trong quá trình kiểm tra: analyze ban đầu có thêm info lint ở mã mới, đã thêm braces và còn đúng 27 info cũ; một SQL audit ad-hoc bị quote sai nên báo unknown column, đã chạy lại thành công; một UI assertion quay back hai lần quá nhanh nên còn ở Search, đã dùng hierarchy mới và chờ đúng route để xác nhận count 2. Không có test suite failure còn tồn tại. Không sửa rule/guard, snapshot hoặc tests cũ để đạt pass.

## 9. Giới hạn và phần chưa hoàn thành

- Chưa chạy thiết bị Android vật lý hoặc hơn 20 bạn trên emulator. Pagination đã kiểm tra bằng MySQL API size=1, controller nhiều trang/deduplicate/retry; UI dùng metadata và nút Xem thêm. Chưa benchmark lớn.
- Offset pagination có thể dịch chuyển khi quan hệ thay đổi đồng thời; client loại ID trùng và refresh. Không có realtime/push, cập nhật từ thiết bị khác sau refresh/mở lại theo yêu cầu.
- Policy hiện có chỉ hiển thị/tương tác ACTIVE; không có blocking rule để mở rộng, không triển khai Task 11. REMOVED giữ canonical row/last acceptance time theo policy Task 09, không lịch sử mọi sự kiện.
- Analyze còn 27 info lint cũ và build cảnh báo toolchain Gradle/AGP/Kotlin. Flyway cảnh báo MySQL 8.4 mới hơn phiên bản thư viện kiểm chứng chính thức nhưng V1–V6/validate thực tế pass. Không nâng dependencies.
- Suite cũ có một số email fixture cố định, cần DB kiểm thử mới khi chạy lại toàn suite; không xóa records để lặp test.
- Không còn chức năng Task 10 bỏ dở trong phạm vi đã giao. Chưa tự triển khai migration vào database chính; các giới hạn kiểm thử/hiệu năng được ghi rõ ở trên.

## 10. File thay đổi và Git diff

**Task 10: 32 đường dẫn — 18 file mới, 14 file cập nhật** trên workspace đã có thay đổi Task 07–09.

Backend mới:

- `backend/src/main/java/vn/cirvia/friends/dto/FriendDto.java`
- `backend/src/main/java/vn/cirvia/friends/dto/FriendsPageDto.java`
- `backend/src/main/resources/db/migration/V6__allow_removed_friendship_status.sql`
- `backend/src/test/java/vn/cirvia/friends/FriendsManagementIntegrationTest.java`

Mobile mới:

- `mobile/lib/features/friends/README.md`
- `mobile/lib/features/friends/domain/models/friend_model.dart`
- `mobile/lib/features/friends/domain/repositories/friends_repository.dart`
- `mobile/lib/features/friends/data/dto/friend_dto.dart`
- `mobile/lib/features/friends/data/mappers/friend_mapper.dart`
- `mobile/lib/features/friends/data/repositories/friends_api_repository.dart`
- `mobile/lib/features/friends/presentation/controllers/friends_controller.dart`
- `mobile/lib/features/friends/presentation/screens/friends_screen.dart`
- `mobile/lib/features/friends/presentation/widgets/friend_card.dart`
- `mobile/lib/features/friends/presentation/widgets/friends_count_button.dart`
- `mobile/lib/features/friends/presentation/widgets/unfriend_menu.dart`
- `mobile/test/friends_management_test.dart`

Tài liệu mới:

- `project/docs/decisions/0006-friends-management.md`
- `project/docs/reports/TASK-10-FRIENDS-MANAGEMENT-IMPLEMENTATION.md`

File đã có được cập nhật:

- `backend/src/main/java/vn/cirvia/friends/entity/FriendshipStatus.java`
- `backend/src/main/java/vn/cirvia/friends/repository/FriendshipRepository.java`
- `backend/src/main/java/vn/cirvia/friends/service/FriendRequestService.java`
- `backend/src/main/java/vn/cirvia/friends/controller/FriendRequestController.java`
- `backend/src/main/java/vn/cirvia/friends/README.md`
- `backend/src/main/java/vn/cirvia/common/config/SecurityConfig.java`
- `mobile/lib/features/friend_requests/presentation/controllers/friend_request_controller.dart`
- `mobile/lib/features/friend_requests/data/mappers/friend_request_mapper.dart`
- `mobile/lib/features/friend_requests/presentation/widgets/relationship_actions.dart`
- `mobile/lib/app/di/service_locator.dart`
- `mobile/lib/app/router/app_router.dart`
- `mobile/lib/features/profile/presentation/screens/profile_screen.dart`
- `mobile/lib/features/user_search/presentation/screens/user_search_screen.dart`
- `project/contracts/openapi.yaml`

`git diff --stat` toàn workspace: **28 tracked files changed, 2056 insertions(+), 913 deletions(-)**. Bao gồm Task 07–09, không tính untracked files, nên không coi là thống kê riêng Task 10. Không commit/push; không đưa APK/jar/runtime uploads/database artifacts vào Git; không sửa migration cũ, dependency/lockfile, CI/guard hoặc Web Admin.

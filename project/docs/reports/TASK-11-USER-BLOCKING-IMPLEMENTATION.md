# Task 11 — Chặn và bỏ chặn người dùng

Ngày 12/11/2026. **Hoàn thành Task 11 trong phạm vi đã duyệt**, kiểm chứng bằng tests, HTTP/MySQL thật và APK. Phạm vi Flutter Android + Spring Boot/MySQL theo `project/prompts/mobile/community/11-user-blocking.md`. Người dùng đã duyệt migration V8 **chỉ trên database kiểm thử riêng** và chính sách tương tác tối thiểu trong hội thoại. Database chính chưa triển khai.

## 1. Hệ thống đã kiểm tra

Đã đọc AGENTS root/backend/mobile, README, ARCHITECTURE, CHANGE-POLICY, requirements và OpenAPI. Branch main có sẵn thay đổi Task 07–10A/Flyway và untracked files; không reset hoặc ghi đè các phần ngoài task.

Đã kiểm tra User/Friendship, UserService/repository/controller, FriendRequestService/repository (không có FriendsService riêng), Task 10A notification services/repository/controller, Post/Like/Comment/Report services, JWT principal/security, tất cả migrations V1–V7 và hai biến thể V6 MySQL/MariaDB. Flutter kiểm tra DI/router, public profile, search/friends/requests/notices controllers/repositories/screens.

Preflight chạy lại 40 tests Flutter liên quan bạn bè/thông báo: PASS. Spring Boot friend/notification suites: 17 tests, 15 pass/2 MySQL-only skipped, không failure/error. MySQL histories kiểm thử có V7 success=1, chưa có user_blocks; persisted ACCEPTED/REJECTED và notification Task 10A vẫn tồn tại. Không chỉ dựa báo cáo Task 10A để kết luận.

## 2. Chính sách đã triển khai

- Block có hướng; A→B và B→A độc lập. JWT actor sở hữu chiều chặn; không nhận blockerId từ body hoặc query để xác định quyền.
- Có block ở bất kỳ chiều nào: cấm gửi/accept lời mời, loại nhau khỏi ordinary search/friends/pending/count bằng truy vấn backend, cấm đọc full profile và endpoint bài theo user. Profile không truy cập được trả 404 chung. Relationship trả UNAVAILABLE và chỉ cờ blockedByMe của chính caller, không trả blockedByThem/lý do chặn.
- PENDING → CANCELED, ACCEPTED → REMOVED trên canonical Friendship cũ; không tạo quan hệ thứ hai. Giữ created_at, giữ thời điểm accepted khi REMOVED, tăng version; pending notification Task 10A được resolve/read trong cùng transaction. Thông báo lịch sử được giữ và không cấp lại quyền hoặc action pending.
- Unblock chỉ xóa chiều do caller sở hữu, idempotent. Không phục hồi bạn bè/pending; chiều ngược còn block vẫn hạn chế. Cho bỏ block target sau đó bị SUSPENDED; block mới yêu cầu cả hai ACTIVE. Không tự suspend người bị chặn.
- Theo chính sách đã duyệt, feed/bài/bình luận công khai vẫn xem được với visibility rules cũ. Không thêm lọc feed hoặc xóa nội dung. Cấm like mới/bình luận trên bài người kia và reply nhắm người kia, kể cả bài của C. Kiểm tra cả tác giả comment được chọn và tác giả root thực tế trước khi flatten reply.
- Vẫn cho unlike, thao tác trên nội dung của chính mình theo quyền cũ và báo cáo nội dung còn xem được. Giữ post/comment/like/report/audit có sẵn khi block. C không bị cấm tương tác toàn cục chỉ vì A/B có mặt trong cùng luồng.

Quyết định, SQL và rủi ro được ghi tại `project/docs/decisions/0009-user-blocking-proposal.md` và file SQL cùng tên. Không triển khai Task 12/chat/call/push hoặc loại notification mới.

## 3. Backend và transaction

Thêm module blocking gồm entity/DTO/repository, BlockPolicyService, UserBlockService và controller. BlockPolicyService không phụ thuộc UserService/PostService. UserLockService nằm trong users, dùng khóa User theo ID tăng dần và được dùng chung bởi friendship/block/like/comment để tránh vòng phụ thuộc và race.

Block transaction: khóa User → tạo/confirm block → khóa/đổi canonical Friendship → flush version → resolve pending notification. Nếu notification thất bại, cả block/friendship/read marker rollback; đã kiểm chứng bằng lỗi chủ động trong integration test, không chỉ mock response controller. Duplicate block 200 giữ created_at cũ, DELETE lặp 204 chỉ tác động chiều caller.

Like/comment có thể đọc Post trước khi khóa User. Ở MySQL REPEATABLE READ, SELECT block thông thường lúc đó có thể dùng snapshot cũ. Kiểm tra ghi dùng `currentBetween` với PESSIMISTIC_READ **sau** sorted User locks, nhìn thấy block đã commit. Test giữ social write sau post SELECT, commit block ở thread khác, rồi thả write để xác nhận 403 và không có Like/Comment mới.

Search/friends/count/pending dùng NOT EXISTS cho cả hai chiều block trong query và count tại DB. Profile/user posts và incoming detail có server check riêng. Notification Task 10A tái sử dụng `resolved` và live status/version nên pending cũ không còn actionable; không tạo hệ thống thông báo mới.

## 4. API

| API | Kết quả chính |
| --- | --- |
| POST `/api/v1/users/{userId}/block` | 200 RelationshipDto, idempotent, caller từ JWT; self/ID sai 400, target missing/inactive 404, contention 409. |
| DELETE `/api/v1/users/{userId}/block` | 204 khi xóa hoặc đã không tồn tại chiều của caller; không phục hồi friendship, không xóa reverse block. |
| GET `/api/v1/users/me/blocked?page=0&size=20` | Page thật của caller: userId/displayName/avatarId/blockedAt; page 0–10000, size 1–50. |
| GET `/api/v1/friends/relationship/{userId}` | Tái sử dụng; thêm UNAVAILABLE và boolean blockedByMe, không thêm endpoint quan hệ song song. |

Giữ API mutation Task 09/10, requestId/version và trạng thái cũ. Các endpoint mới yêu cầu JWT và trả 401 khi thiếu xác thực. SecurityConfig chỉ mở rộng entry-point 401 cho đúng block paths; anonymous search vẫn 403 như trước, không thay token/session hoặc authorization mặc định. OpenAPI cập nhật thực tế và đã kiểm tra YAML/refs/IDs/security.

DELETE thành công nhưng GET relationship sau đó trả 404 vì target bị suspend vẫn có nghĩa chiều của caller đã được gỡ; Flutter hiển thị target unavailable với blockedByMe=false, không suy ra đã kết bạn lại. Không có mock trạng thái runtime.

## 5. Flutter và đồng bộ

BlockingApiRepository inject BlockingController, controller dùng chung mutation lock FriendRequestController. Chỉ xác nhận thành công sau server, bỏ response cũ khi refresh/logout. Feature blocking có confirmation, pagination/deduplicate, loading/empty/error/retry và clear cùng session.

Public Profile thêm menu Chặn/Bỏ chặn và màn hạn chế chung. ProfileController nghe quan hệ/phiên: xóa identity/posts cache khi UNAVAILABLE, 404 hoặc session clear, không cho response cũ phục hồi nội dung đã bị hạn chế. Profile menu tài khoản có entry **Tài khoản đã chặn**; cards dùng avatar thật/tên/ID/thời gian và confirmation Bỏ chặn. Theme mint/cards/avatar chung được giữ.

Search nghe confirmed revision để bỏ trang cũ và tải lại backend sau chặn/bỏ chặn. Friends/count/notices tái sử dụng observers Task 09–10A; pending detail bỏ action sau restriction. Backend vẫn quyết định quyền khi client gọi API trực tiếp.

Comments screen gửi đúng ID comment người dùng chọn, không chỉ root hiển thị, để backend kiểm tra tác giả trước khi flatten. Like trên chi tiết bài gửi trạng thái gốc vào controller; lỗi 403 like/comment hiển thị tiếng Việt, rollback lượt thích và giữ draft bình luận. Feed cũng hiện lỗi like. Những sửa này phục vụ trực tiếp chính sách block đã duyệt; không thay thiết kế feed.

## 6. Migration MySQL và bảo toàn dữ liệu

Đã kiểm tra lại Flyway history database đích kiểm thử ở V7 và source chưa có V8 trước khi thêm `backend/src/main/resources/db/migration/V8__create_user_blocks.sql`. Không sửa V1–V7 hoặc repair checksum.

V8 chỉ CREATE user_blocks: bigint ID, blocker/blocked FK RESTRICT, created_at TIMESTAMP(6), UNIQUE có hướng, CHECK không tự chặn, list/reverse indexes. Không backfill, ALTER hoặc UPDATE/DELETE dữ liệu cũ. DDL có metadata-lock/privilege risk nên chỉ chạy ở DB được duyệt; không tự DROP khi rollback.

MySQL Community 8.4.13 riêng trên loopback:3308:

- `cirvia_task11_verify_20261112`: lượt full suite đầu, đã phát hiện lỗi setup spy của test và giữ log.
- `cirvia_task11_final_20261112`: full suite cuối 47 tests PASS, V1–V8 success=1/Hibernate validate.
- `cirvia_task11_ui_20261112`: bản sao DB kiểm thử Task 10A ở V7, nâng lên V8. Trước khi tạo tài khoản Task 11, hash dump users/friendships/friend_notifications/posts/comments/post_likes/reports trước và sau V8 giống nhau, user_blocks rỗng.

Database gốc Task 10A và database ứng dụng chính không áp dụng V8 trong task này. Không reset MySQL hoặc xóa dữ liệu người dùng. Tài khoản/quan hệ/nội dung kiểm thử mới được tạo qua REST register/login/send/accept/post/comment/like/report, không insert mock data vào app.

## 7. Kiểm tra bảo mật và hồi quy

10 integration tests Task 11 với JWT thật/MockMvc/JPA/DB thật:

1. Accepted A–B → REMOVED khi block; timestamps giữ đúng; cả hai search/profile/user posts/friends/count hạn chế, C còn quyền; unblock không phục hồi và resend dùng cùng canonical ID/version mới.
2. Pending ở cả hai chiều → CANCELED; thông báo read/non-actionable, accept cũ bị từ chối và incoming/outgoing rỗng; unblock không phục hồi pending.
3. A/B block độc lập; POST/DELETE idempotent, createdAt giữ nguyên, hai trang không trùng; C không xóa chiều của A kể cả gửi blockerId giả; unblock target suspend được.
4. Post/comment/like/report rows không đổi khi block; shared content vẫn đọc; like/comment/reply trực tiếp và reply qua root đều bị cấm; C/báo cáo/unlike/xóa nội dung của chính mình tiếp tục đúng quyền.
5. JWT, self/ID/target/pagination sai, suspended policy và legacy search authentication.
6. Bốn POST block đồng thời chỉ một directional row; block/unblock giữ unique và reverse direction.
7. Block chạy đồng thời send/accept không để lại PENDING/ACCEPTED sau khi hoàn tất.
8. Like và comment không vượt chặn bằng snapshot Post cũ trước khi block commit.
9. Notification failure rollback block, friendship/version và read marker cùng nhau; sau bỏ fault, block thành công.
10. MySQL V8 unique/FK/no-self constraints; reverse direction vẫn hợp lệ.

16 tests Flutter mới kiểm tra lock/confirmation/errors/logout, reverse restriction, pagination/retry/stale pages, friends/count/pending detail, search invalidation, profile cache/session/404, API/JWT/DTO/DELETE readback, dialog cancel/confirm, empty state, reply target và lỗi like/comment qua widget thật. Fixtures chỉ nằm trong test.

## 8. HTTP/APK/restart

HTTP thật: tạo A/B/C, A–B accepted và A→C pending. A block C trả UNAVAILABLE/blockedByMe; notification pending thật read/non-actionable, C không thể xóa chiều do A tạo bằng DELETE chiều ngược. Đã giữ post/comment/like/report thật để đối chiếu bảo toàn khi block.

APK cuối đã cài và chạy trên emulator Android:

1. Đăng nhập A, search Task11 chỉ hiện B vì C đang bị A chặn; mở đúng public profile B với quan hệ Bạn bè và bài công khai thật.
2. Menu Tùy chọn tài khoản → Chặn người dùng → dialog xác nhận Task11 B → Chặn. Màn chuyển thành “Không thể xem hồ sơ này”, có Bỏ chặn. HTTP hai chiều UNAVAILABLE, gửi lời mời 403, count friends=0. Profile cá nhân trên APK cũng hiển thị Bạn bè (0).
3. Mở Profile menu → Tài khoản đã chặn: đúng Task11 B/C, avatar/tên/ID/thời gian thật. SQL hash dump post/comment/like/report trước và sau block trên APK giống nhau. Shared published post vẫn GET được, direct like API trả 403.
4. Bỏ chặn B từ danh sách qua dialog: B biến mất, C còn; snackbar xác nhận không tự khôi phục bạn bè. HTTP A–B NOT_FRIENDS, count=0; không có thao tác accept ngầm.
5. Force-stop app, dừng/mở lại backend cùng MySQL database, mở lại APK: Profile vẫn count 0, Tài khoản đã chặn vẫn chỉ C. HTTP sau backend restart xác nhận đúng C, không dựa cache để kết luận persistence.
6. B gửi lời mời mới qua REST sau unblock: cùng canonical ID 5, version 3. A mở thông báo mới trên APK → lời mời → Chấp nhận → Xem bạn bè: hiện Task11 B, “1 bạn bè”. HTTP cả hai FRIENDS/count=1. SQL cuối ID 5 ACCEPTED/version 4, ID 6 (A–C) CANCELED/version 1, block A→C còn nguyên. Đây là kết bạn lại bằng lượt mời/accept mới, không phục hồi khi unblock.

Bằng chứng APK: `mobile/build/task11-search.png`, `task11-block-confirmation.png`, `task11-blocked-profile.png`, `task11-blocked-list.png`, `task11-unblock-confirmation.png`, `task11-after-unblock.png`, `task11-restarted-profile.png`, `task11-restarted-blocked-list.png`, `task11-reaccepted.png`, `task11-reestablished-friends.png`. Các ID ở phần này là dữ liệu kiểm thử nhận từ API, không hardcode trong app.

Artifacts cục bộ ignored: `backend/target/task11-*.log`, `task11-mysql-reports/`, `task11-data-before-v8.sql`, `task11-data-after-v8.sql`, `task11-content-before-block.sql`, `task11-changed-files.json`; `mobile/build/task11-*.png`. Fixture/token/session chỉ ở target kiểm thử ignored, không đưa vào Git/log báo cáo.

## 9. Lệnh thực chạy

Maven executable: `C:/Users/ADMIN/.m2/wrapper/dists/apache-maven-3.9.9-bin/4nf9hui3q3djbarqar9g711ggc/apache-maven-3.9.9/bin/mvn.cmd`.

| Kiểm tra | Kết quả |
| --- | --- |
| Maven `-q -f backend/pom.xml -DskipTests compile` | PASS. |
| Maven `-q -f backend/pom.xml -DskipTests package` | PASS; jar dùng cho HTTP riêng. |
| Full Maven H2 `test -Dspring.test.mockmvc.print=NONE` | 47 tests: 44 pass, 3 MySQL-only skipped, 0 failure/error. |
| Full Maven MySQL với overrides dưới đây | 47 pass, 0 skipped/failure/error. |
| `flutter test --no-pub` | PASS 92 tests, gồm 16 Task 11 mới. |
| `flutter analyze --no-pub` | Exit 1 với đúng 27 info lint cũ, không error/warning hoặc diagnostic mới. |
| `flutter build apk --debug --no-pub` | PASS, APK tại mobile/build/app/outputs/flutter-apk/app-debug.apk. |
| SnakeYAML có sẵn: unique keys/refs/operation IDs/security | PASS, 13 friend operations và 3 block operations. |
| `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_structure.ps1` | PASS. |
| `git diff --check` | PASS; chỉ có thông báo LF/CRLF của Git. |
| SQL upgrade/hash, real JWT/HTTP, APK và restart | PASS theo các kết quả cụ thể trên. |

MySQL suite cuối, từ root:

```powershell
& $task11Mvn -q -f backend/pom.xml -l backend/target/task11-final-mysql.log test `
  '-Dspring.datasource.url=jdbc:mysql://127.0.0.1:3308/cirvia_task11_final_20261112' `
  '-Dspring.datasource.username=root' `
  '-Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver' `
  '-Dspring.jpa.hibernate.ddl-auto=validate' `
  '-Dspring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect' `
  '-Dspring.flyway.enabled=true' `
  '-Dspring.test.mockmvc.print=NONE'
```

Lỗi kiểm tra đã giải quyết: đặt spy qua Spring transactional proxy chạm MANDATORY khi chưa có transaction; đã dùng ultimate target spy và chạy lại H2/MySQL thành công, giữ nguyên assertions. Một số lệnh Flutter ghép bị treo chưa tạo output, đã dừng và chạy trực tiếp thành công. Emulator có offline/System UI ANR sau cold boot và lần đầu còn APK Task 10A; đã chờ boot ổn định, cài lại APK mới và hoàn tất luồng trên đúng bản Task 11. Không sửa rule/guard/snapshot hoặc hạ yêu cầu test.

## 10. File thay đổi và Git diff

Backend mới:

- `backend/src/main/java/vn/cirvia/blocking/README.md`
- `backend/src/main/java/vn/cirvia/blocking/entity/UserBlock.java`
- `backend/src/main/java/vn/cirvia/blocking/dto/BlockedUserDto.java`
- `backend/src/main/java/vn/cirvia/blocking/repository/UserBlockRepository.java`
- `backend/src/main/java/vn/cirvia/blocking/service/BlockPolicyService.java`
- `backend/src/main/java/vn/cirvia/blocking/service/UserBlockService.java`
- `backend/src/main/java/vn/cirvia/blocking/controller/UserBlockController.java`
- `backend/src/main/java/vn/cirvia/users/service/UserLockService.java`
- `backend/src/main/resources/db/migration/V8__create_user_blocks.sql`
- `backend/src/test/java/vn/cirvia/blocking/UserBlockingIntegrationTest.java`

Backend cập nhật (dưới `backend/src/main/java/vn/cirvia/`): `friends/README.md`, `friends/dto/RelationshipDto.java`, `friends/service/FriendRequestService.java`, `friends/repository/FriendshipRepository.java`, `users/service/UserService.java`, `users/repository/UserRepository.java`, `users/controller/UserController.java`, `posts/service/PostService.java`, `likes/service/LikeService.java`, `comments/service/CommentService.java`, `common/config/SecurityConfig.java`.

Mobile mới:

- `mobile/lib/features/blocking/README.md`
- `mobile/lib/features/blocking/domain/models/blocked_user_model.dart`
- `mobile/lib/features/blocking/domain/repositories/blocking_repository.dart`
- `mobile/lib/features/blocking/data/repositories/blocking_api_repository.dart`
- `mobile/lib/features/blocking/presentation/controllers/blocking_controller.dart`
- `mobile/lib/features/blocking/presentation/screens/blocked_users_screen.dart`
- `mobile/lib/features/blocking/presentation/widgets/block_user_action.dart`
- `mobile/test/user_blocking_test.dart`

Mobile cập nhật (dưới `mobile/lib/`): `app/di/service_locator.dart`, `app/router/app_router.dart`; README của `features/friend_requests`, `features/friends`, `features/user_search`; `features/user_search/presentation/controllers/user_search_controller.dart`; `features/friend_requests/domain/models/friend_request_model.dart`, `data/dto/friend_request_dto.dart`, `data/mappers/friend_request_mapper.dart`, `presentation/controllers/friend_request_controller.dart`, `presentation/widgets/relationship_actions.dart`; `features/profile/presentation/controllers/profile_controller.dart`, `presentation/screens/profile_screen.dart`; `features/posts/presentation/controllers/post_controller.dart`, `presentation/screens/post_detail_screen.dart`; `features/feed/presentation/screens/feed_screen.dart`; `features/comments/presentation/screens/comments_screen.dart`.

Hợp đồng/tài liệu: `project/contracts/openapi.yaml`, hai file `project/docs/decisions/0009-user-blocking-proposal.md/.sql`, báo cáo này. Riêng Task 11 có 50 đường dẫn (21 mới/29 cập nhật) so với trước giai đoạn preflight; baseline cục bộ trước implementation được lưu trong target để phân biệt khỏi thay đổi Task 07–10A. Git diff toàn workspace còn bao gồm các task trước và untracked files, không dùng nó làm thống kê dòng riêng Task 11.

`git diff --stat` toàn workspace cuối: 36 tracked files changed, 2566 insertions(+), 993 deletions(-); bao gồm Task 07–10A và không tính untracked, nên không coi là số dòng riêng Task 11. Thống kê 50 đường dẫn riêng Task 11 đã được đối chiếu bằng hash với baseline trước implementation, cộng hai file đề xuất tạo ở preflight.

Không stage/commit/push, không reset/clean/force push; không sửa package/lockfile, Web Admin, CI/guard hoặc migration lịch sử. SQL dumps/screenshots/jar/APK/database artifacts nằm trong target/build ignored. Khi bàn giao đã dừng backend, MySQL riêng và emulator headless do Task 11 khởi chạy; giữ toàn bộ dữ liệu kiểm thử và không reset database.

## 11. Vấn đề còn lại và mức độ

- **P0:** Không phát hiện vượt JWT/ownership hoặc mất dữ liệu trong kiểm tra đã chạy.
- **P1:** Không còn lỗi chức năng Task 11 đã biết sau tests, HTTP và APK/restart. Chính sách feed là chính sách được người dùng duyệt, không coi việc còn xem bài công khai là lỗi bypass.
- **P2:** 27 info lint/toolchain warnings cũ; chưa test điện thoại vật lý, benchmark lớn hoặc hơn 20 blocked accounts trên APK. Pagination kiểm chứng bằng DB size=1 và controller nhiều trang. Sorted User locks chủ động tuần tự hóa các ghi liên quan; chưa đo throughput tải lớn.
- Không có realtime cho block; dữ liệu từ thiết bị khác được cập nhật khi mở/resume/refresh. Backend vẫn chặn ngay ở request mới; không tin cache/ẩn nút.
- Chưa áp dụng V8 hoặc V7 vào database chính theo phạm vi đã duyệt. Muốn triển khai database đó cần kế hoạch/phê duyệt riêng; không tự chạy backend mới trỏ vào nó.

Chỉ thực hiện Task 11; không bắt đầu Task 12.

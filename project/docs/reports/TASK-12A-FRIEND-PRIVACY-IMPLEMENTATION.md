# Task 12A addendum — Friend Count & Friend List Privacy

Ngày 13/11/2026, branch `main`. Thực hiện nội dung hiện tại của `project/prompts/MOBILE-UI.md`; không suy diễn thêm Saved Posts hay một task redesign khác. Quyết định: [0012](../decisions/0012-friend-list-privacy.md).

## Kết quả

- My Profile có thống kê Bạn bè lấy count server thật, click mở Friends List hiện có.
- Public Profile chỉ nhận/hiện friendsCount khi là owner hoặc ACCEPTED không block. Người ngoài thấy khóa + “Chỉ bạn bè”; backend **bỏ hẳn field** restricted, không trả 0 giả.
- Count có quyền mở Friends List của đúng owner. Reuse cùng screen/card/search/pagination; các item mở Public Profile như trước. Không có UnfriendMenu khi xem danh sách người khác, không biến bạn của owner thành bạn của viewer trong cache.
- Pending/rejected/canceled/removed không cấp quyền. Unfriend/block thu hồi quyền; unblock không tự phục hồi. Clear count/list sau local relationship changes, logout và response 403/404, kể cả lỗi ở trang sau hoặc count đang chạy.

## API và database

Thêm GET `/api/v1/users/{id}/friends?q=&page=&size=`, tái sử dụng FriendsPageDto và service/repository hiện có. Viewer chỉ từ JWT; id là resource owner, không phải danh tính đáng tin cậy của caller. GET `/api/v1/friends` của mình và mutation cũ giữ hợp đồng. Profile DTO thêm optional `friendsCount`, OpenAPI cập nhật cùng source.

Count/list phân trang ở database, lọc ACTIVE/ACCEPTED và block theo cả owner–item, viewer–item. Metadata không tính các item bị chặn với viewer; count profile và totalFriends cùng quy tắc. `totalFriends` không phụ thuộc q, `totalElements` theo q. Authorization không bắc cầu: A được xem B không có nghĩa A được xem friends của C trong list B.

Không schema/migration mới, không sửa historical Flyway. Database riêng mới `cirvia_task12a_maria_20261113` (MariaDB 10.11.16 cổng 3306) và `cirvia_task12a_mysql_20261113` (MySQL 8.4.13 cổng 3308); V1–V8 success. Không dùng `cirvia` chạy tests, không reset database cũ hoặc áp dụng vào database chính. Không sửa cấu hình dialect đã sửa ở lượt trước.

## Flutter và phạm vi UI

DTO/model/mapper giữ nullable count để phân biệt thiếu quyền với số 0 thật. Statistic lấy count own từ FriendsController; public từ ProfileController/backend. Guest friends controller có ownerId bất biến, tạo một lần ở route, dispose khi đóng và clear theo session. Profile controller được giữ ổn định qua route rebuild; relationship revision bỏ count cũ và tải lại metadata thật.

Test Profile thật ở 360px kiểm tra cả owner/accepted/restricted. Các overflow sẵn có trong header/tab và nav chung được sửa bằng giới hạn chiều rộng Flexible/Expanded/ellipsis; giữ theme/token, icon, thứ tự menu và hành vi. Chỉ sửa layout chung mà Profile/Friends đang dùng, không sửa nghiệp vụ Feed hoặc module khác. Không HTTP trong widget, không runtime mock, không thêm dependency/lockfile/CI/guard/allowlist hoặc sửa prompt đầu vào.

## Kiểm tra thực sự đã chạy

| Command / kiểm tra | Kết quả |
| --- | --- |
| `flutter test --no-pub test/friend_privacy_test.dart` | **13/13 PASS**, gồm 3 test màn Profile thật ở 360px và điều hướng owner/public/restricted, mapping zero/missing, guest cache, revocation/race/logout, Guest Friends UI |
| `flutter test --no-pub` | **120/120 PASS**, gồm Profile/Friends/Notifications/Blocking/Search/Posts/Comments regression |
| `flutter analyze --no-pub` | Exit 1 do **27 info có sẵn**, không warning/error hoặc info mới trong logic thêm. Hai deprecation info trong BottomNavBar có sẵn được giữ, không nâng dependency |
| `flutter build apk --debug --no-pub --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1` | PASS; lượt cuối sau sửa lifecycle router 26.1 giây. Artifact `mobile/build/app/outputs/flutter-apk/app-debug.apk` |
| Maven full `test` trên MariaDB riêng | **60/60 PASS**, 0 failures/errors/skipped |
| Maven full `package` trên MySQL riêng | **60/60 PASS**, 0 failures/errors/skipped; JAR build thành công |
| HTTP JWT thật với 3 accounts trên JAR + MySQL riêng | PASS cho owner/stranger/pending/accept/pagination/unfriend/block, chi tiết bên dưới |
| `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_structure.ps1` | PASS |
| Whitespace check riêng file task | **28 file, 0 whitespace issues**, đối chiếu bằng `git diff --no-index --check` với bản trước task/empty cho file mới |

Maven 3.9.9 cài sẵn, offline `-o -q`, profile test; overrides datasource đúng DB riêng, driver MySQL Connector/J, `ddl-auto=validate`, Flyway bật, `hibernate.dialect=` rỗng để kiểm tra dialect thực tế thay H2Dialect trong test profile. Logs `backend/target/task12a-mariadb-tests.log`, `task12a-mysql-tests.log`; XML giữ ở `task12a-mariadb-reports`, `task12a-mysql-reports`; tổng ở `task12a-mariadb-summary.json`, `task12a-mysql-summary.json`.

Hai lỗi test/harness ban đầu đã sửa đúng nguyên nhân: mock HTTP thiếu charset UTF-8 và kỳ vọng anonymous 401 trong khi `/users/**` hiện trả 403. Không thay auth/rule để làm test qua. Test màn Profile 360px bắt các overflow, đã sửa layout rồi chạy lại. Dart formatter trực tiếp với `--suppress-analytics` hoạt động; không sửa Flutter SDK hoặc telemetry settings của người dùng.

`git diff --check` toàn workspace còn báo dòng trắng cuối `project/prompts/MOBILE-UI.md`, là file input không sửa trong lượt này. Không xóa dòng đó để làm sạch check; kiểm tra 28 file task riêng không có lỗi. OpenAPI JSON được Spring sinh từ JAR đã xác nhận có `/api/v1/users/{id}/friends`.

### Smoke HTTP A/B/C và persistence

JAR trên `127.0.0.1:18080` trỏ duy nhất vào DB MySQL riêng, demo seeding tắt. Tạo và đăng nhập ba account thật A=120, B=121, C=122 qua REST; không log token/password.

1. A xem own profile nhận `friendsCount: 0` thật; C xem B không có property friendsCount, direct friends endpoint với viewerId giả vẫn 403.
2. A→B request #43 PENDING: A không có count và list 403.
3. B accept: count A/B đều 1; A xem list B đúng item A, C vẫn 403.
4. C→B request #44 được accept: count B tăng 2; A truy vấn `size=1&page=1` nhận trang thật number 1, totalPages 2, totalFriends 2 và 1 item.
5. A unfriend B: request trang sau của B trả 403 ngay, profile B của A bỏ count.
6. C block B: profile/list B của C trả 404; owner B vẫn xem được count 0 thật.

SQL cuối xác nhận friendships #43/#44 đều REMOVED/version 2, block 122→121 tồn tại; thông báo cũ vẫn được lưu (B có 2 FRIEND_REQUEST, A/C mỗi người 1 FRIEND_ACCEPTED), Flyway V1–V8 success. Bằng chứng: `backend/target/task12a-http-persistence.txt`; script local ignored `task12a-http-smoke.ps1`/helper. Không đưa credential fixture vào Git.

Backend test mới `FriendPrivacyIntegrationTest` kiểm tra thêm cả hai chiều block, unblock không cấp lại quyền, reject/cancel, current name, không private fields, search literal/metadata/pagination, quyền không bắc cầu và lọc blocked third party ở count/list nhất quán. Test database là MySQL/MariaDB thật; MockMvc chỉ là transport trong suite.

## Giới hạn và sử dụng

Chưa chạy thao tác native APK trên emulator trong lượt này; màn Profile/Friends được chạy bằng widget tests và APK đã compile. 27 lint info/cảnh báo Gradle/AGP/Kotlin cũ còn nguyên. REST không đẩy sự kiện từ tài khoản khác: backend từ chối request kế tiếp ngay sau commit; UI lấy lại khi action/return/resume/manual refresh. Không triển khai push hoặc Saved Posts.

Để dùng ở môi trường đang mở: Stop/Run lại backend để nạp endpoint/DTO mới, rồi chạy lại Flutter với lệnh API cổng 8888 hiện có. Không cần migration mới. Backend/MariaDB của người dùng không bị dừng; đã dừng tiến trình API 18080 và MySQL 3308 do task khởi chạy. Giữ database và artifacts test để đối chiếu. Không còn phần triển khai addendum bị chặn hoặc chưa hoàn thành.

## File và Git

Workspace có nhiều dirty/untracked từ các task trước; giữ nguyên, không stage/commit/push. So hash với `backend/target/task12a-before` để phân biệt task này, không dùng toàn bộ diff HEAD làm diff Task 12A. Inventory ở `backend/target/task12a-changed-files.txt`.

Tổng **28 file** gồm 6 file mới và 22 file có thay đổi so với lúc bắt đầu (bao gồm test, hợp đồng và tài liệu).

- Backend: `friends/service/FriendVisibilityService.java` mới, `FriendRequestService.java`, `friends/repository/FriendshipRepository.java`; `users/service/UserService.java`, `users/controller/UserController.java`, `users/dto/PublicUserProfileDto.java`; test mới `FriendPrivacyIntegrationTest.java` và README friends.
- Mobile: router; Friends repository/interface/controller/screen/card; PublicProfile DTO/mapper/model/controller/screen; widget mới `ProfileFriendsStatistic`; sizing BottomNavBar dùng chung; test mới `friend_privacy_test.dart` và signature fixture trong `friends_management_test.dart`; README friends/profile.
- Contract và tài liệu: `project/contracts/openapi.yaml`, decision 0012 và báo cáo này.

# Task 08 — User Search & Public Profile Integration

Ngày kiểm chứng: **11/11/2026, Asia/Bangkok**. Đã triển khai và kiểm chứng tìm kiếm → hồ sơ công khai → quay lại bằng APK Android, Spring Boot và **MySQL Community 8.4.13 thật**. Không triển khai Task 09/10.

## 1. Hiện trạng và chức năng tái sử dụng

- Đã đọc README, AGENTS gốc/mobile/backend, ARCHITECTURE, CHANGE-POLICY, OpenAPI, prompt 08, entity/repository/service/controller users, DTO profile, navigation, theme, migrations/indexes và báo cáo Task 07.
- Workspace có sẵn thay đổi Task 07 chưa commit, gồm nhiều file chưa track. Giữ các thay đổi này; không reset, commit hay sửa các prompt.
- User có displayName, bio, avatarId, status ACTIVE/SUSPENDED; **không có username** hoặc cờ hồ sơ riêng tư. Không tìm bằng email hoặc suy username từ email.
- Tái sử dụng ProfileScreen, ProfileController, ProfileRepository, ProfileAvatar, AppTheme, ApiClient, metadata Page và route `/public-profile` của Task 07.
- Khám phá ở Feed/Profile trước đây chỉ báo đang phát triển. Nay mở `/search`; BottomNavBar giữ nguyên.

## 2. Hành vi đã triển khai

- Giao diện tiếng Việt, nền sáng, input bo góc, avatar tròn, card tên/tiểu sử theo theme mint có sẵn.
- Từ khóa được trim, debounce 400 ms. Blank hoặc dưới hai ký tự không gọi search API. Có nút xóa, hướng dẫn nhập, trạng thái tải, không có kết quả, lỗi mạng và thử lại.
- Controller tăng generation ngay lúc đổi từ khóa, refresh, clear session hoặc dispose; response cũ không được ghi đè state mới. Không gửi trùng load-more, không tăng trang khi lỗi, loại ID trùng giữa các trang.
- Phân trang bằng nút **Xem thêm**, pull-to-refresh và kết thúc danh sách theo metadata thật. Lỗi tải thêm giữ các kết quả đang có.
- Card mở `/public-profile` với ID thật; màn có sẵn tải profile và bài PUBLISHED bằng repository. Quay lại giữ từ khóa, kết quả và vị trí trong route tìm kiếm.
- Controller tìm kiếm được inject từ DI và clear theo session hiện có. Sau khi khởi động lại app, người dùng có thể tìm kiếm lại; không lưu lịch sử/từ khóa vào bộ nhớ bền vững.
- Không thêm mock repository hoặc dữ liệu người dùng mẫu vào runtime. Fixture chỉ nằm trong test và các tài khoản được đăng ký rõ ràng vào database kiểm thử riêng.

## 3. API và quyền truy cập

| API | Thay đổi / tái sử dụng |
| --- | --- |
| `GET /api/v1/users/search?q=&page=0&size=20` | Mới. DTO chỉ có id, displayName, bio, avatarId. JPA projection và pagination tại database. |
| `GET /api/v1/users/{id}` | Tái sử dụng; bổ sung target phải ACTIVE, nếu không trả 404. |
| `GET /api/v1/users/{id}/posts` | Tái sử dụng danh sách PUBLISHED; kiểm tra target ACTIVE trước khi lấy bài. |
| `GET /api/v1/auth/me` | Tái sử dụng để khôi phục phiên sau mở lại app. |

Search dùng chuỗi con literal trong displayName, không phân biệt hoa/thường, strip khoảng trắng, escape `%`, `_`, `!`. Blank trả trang rỗng mà không chạy truy vấn tìm kiếm. Từ khóa khác rỗng phải dài 2–50 UTF-16 code units; page 0–10000, size 1–50, mặc định 20. Thứ tự `lower(displayName), id` ổn định khi trùng tên. Chỉ trả ACTIVE và loại chính người tìm.

Giữ JWT filter/SecurityConfig hiện có. Anonymous, token bị thu hồi hoặc caller bị đình chỉ bị filter trả **403**; controller vẫn kiểm tra principal. ID của target chỉ định tài nguyên, không cấp quyền. Không thêm endpoint hồ sơ thứ hai. OpenAPI đã mô tả hợp đồng thực tế.

## 4. Database và hiệu năng

- **Không có thay đổi schema hay Flyway migration.** Không reset/xóa dữ liệu ứng dụng.
- MySQL 8.4.13 chạy riêng trên loopback, cổng **3308**, dưới `backend/target/task08-mysql/`; gói ZIP lấy từ CDN MySQL chính thức. Không thay MariaDB/MySQL đang cài của người dùng.
- Database riêng: `cirvia_search_verify_20261111` cho toàn bộ integration suite và `cirvia_search_ui_20261111` cho APK. Tài khoản UI A/B được đăng ký/đăng nhập qua API thật, không seed mock. Database UI có hai User records và một bài công khai của B.
- Khi bàn giao đã dừng backend, emulator và MySQL kiểm thử riêng. Database và bằng chứng vẫn giữ trong target/build để xem lại; không để dịch vụ kiểm thử chạy nền.
- SQL xác nhận `VERSION() = 8.4.13`, Flyway V1–V4 `success=1`; Hibernate `ddl-auto=validate` thành công. Profile/bio/post và sessions đọc lại được sau restart backend và app.
- Đã xem indexes: V1 có email, chưa có display_name/status. Không thêm B-tree cho biểu thức `lower(display_name) LIKE '%keyword%'` vì không giải quyết tìm chuỗi con này.
- EXPLAIN trên database UI chọn `PRIMARY` range do `id <> viewer`, kèm **Using where; Using filesort**. Đây không phải index tìm kiếm tên. Blank/minimum length, phân trang và projection giảm truy vấn/thông tin trả về; substring và count vẫn có thể phải quét nhiều bản ghi.
- Không có benchmark tải lớn. FULLTEXT thay đổi semantics chuỗi con nên không thêm trong Task 08. Xem [quyết định 0004](../decisions/0004-user-search.md).

## 5. Kiểm thử bảo mật và logic

Hai test integration mới chạy qua đăng ký/đăng nhập thật với Spring Security và repository thật, trên cả H2 lẫn MySQL:

- A tìm thấy B qua tên chứa từ khóa ở giữa, chữ hoa/thường và khoảng trắng; không trả chính A hoặc target SUSPENDED.
- Hai target trùng tên vẫn có thứ tự ổn định theo ID; size=1 kiểm tra trang kế tiếp, cuối danh sách, metadata và no-results.
- `%`, `_`, `!` được xử lý literal; từ khóa ngắn/dài, page/size sai giới hạn, không phải số hoặc tràn int trả 400.
- Search DTO được assert chính xác bốn trường công khai; public profile không có email, passwordHash, role, status, token hay sessions.
- Anonymous không truy cập search/profile/posts được; token đã logout và caller bị đình chỉ bị từ chối. Target bị đình chỉ trả 404 cho cả profile và posts.
- Hồi quy toàn bộ profile/avatar/visibility, auth, ownership, posts/comments/likes/reports trong suite hiện có cũng chạy thành công trên MySQL.

Chín test Flutter mới kiểm tra debounce và query ngắn/trống; response thành công/lỗi cũ; clear/logout/dispose; refresh trong khi load-more; loại ID trùng; retry không nhảy trang; encode query và bearer header trong repository; metadata lỗi; UI loading/error/retry/no-results/Xem thêm; route nhận đúng ID và back giữ kết quả. Route trong widget test là test fixture; luồng ProfileScreen thật được kiểm chứng riêng trên emulator.

## 6. Lệnh thực chạy và kết quả

Maven executable:
`C:/Users/ADMIN/.m2/wrapper/dists/apache-maven-3.9.9-bin/4nf9hui3q3djbarqar9g711ggc/apache-maven-3.9.9/bin/mvn.cmd`.

| Lệnh / kiểm tra | Kết quả |
| --- | --- |
| `flutter test --no-pub` | **PASS 36 tests**, gồm 9 test mới. |
| `flutter analyze --no-pub` | Exit 1: **27 info lint có sẵn**, không error/warning; feature/test mới không có diagnostic. Không sửa rule hoặc dùng bypass. |
| `flutter build apk --debug --no-pub` | **PASS**; APK tại `mobile/build/app/outputs/flutter-apk/app-debug.apk`. |
| Maven `-q -l target/search-h2-verification.log test -Dspring.test.mockmvc.print=NONE` | **PASS 17 tests**, H2, test profile hiện có. |
| Maven test với tham số MySQL bên dưới | **PASS 17 tests**, MySQL 8.4.13, Flyway bật và schema validate. |
| Maven `-q -DskipTests package` | **PASS**, tạo executable jar; jar đã được khởi chạy cho lượt retry/restart trên emulator. |
| SQL VERSION / Flyway / user/post persistence / EXPLAIN | **PASS** cho kết quả nêu trong báo cáo; EXPLAIN không phải benchmark. |
| `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_structure.ps1` | **PASS**, Architecture scaffold OK. |
| `git diff --check` | **PASS**, có thông báo LF/CRLF của pom.xml đã thay đổi từ trước. |

Từ thư mục backend, với `$task08Mvn` trỏ đến executable trên:

```powershell
& $task08Mvn -q -l target/search-mysql-verification.log test `
  '-Dspring.datasource.url=jdbc:mysql://127.0.0.1:3308/cirvia_search_verify_20261111' `
  '-Dspring.datasource.username=root' `
  '-Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver' `
  '-Dspring.jpa.hibernate.ddl-auto=validate' `
  '-Dspring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect' `
  '-Dspring.flyway.enabled=true' `
  '-Dspring.test.mockmvc.print=NONE'
```

Lượt package đầu bị từ chối ghi cache `.m2` bởi filesystem sandbox. Chạy lại với quyền ghi cache được công cụ duyệt tự động đã thành công; không đổi pom/dependency của Task 08. Các thử nghiệm helper ban đầu gặp encoding PowerShell 5 và dump UI chưa sẵn sàng; đã sửa helper đọc UTF-8, dùng hierarchy mới cho lượt kiểm chứng cuối. Không sửa assert/rule của suite dự án để vượt kiểm tra.

## 7. Android với API/MySQL thật

Emulator dùng bản AVD kiểm thử riêng trong `mobile/build`, không wipe AVD gốc. APK debug dùng API thật trên host; hai tài khoản kiểm thử thuộc database UI riêng.

Đã thao tác và kiểm tra:

1. Đăng nhập A, từ Feed bấm Khám phá, thấy trạng thái nhập từ khóa.
2. Nhập `TASK08`, thấy B, bio đúng MySQL; không có A trong kết quả.
3. Bấm B, mở đúng ProfileScreen có sẵn, tên/bio và một bài công khai; không có edit của người khác.
4. Back về search, vẫn có `TASK08` và B.
5. Tìm từ không khớp, thấy no-results; nút xóa trở về hướng dẫn nhập.
6. Dừng riêng backend kiểm thử, tìm lại, thấy lỗi kết nối tiếng Việt và Thử lại. Khởi chạy packaged jar cùng database, bấm Thử lại thấy B trở lại.
7. Force-stop/mở lại APK, phiên được khôi phục, mở Khám phá và tìm chuỗi con `08` thành công bằng API thật. Lượt cuối dùng hierarchy mới, kiểm tra cả EditText chứa `08` và target B để tránh nhầm với tên tác giả trên Feed.
8. Pull-to-refresh gọi lại search và giữ kết quả đúng.

Bằng chứng cục bộ, nằm trong thư mục build/target đã được ignore, không commit artifact:

- [Trạng thái trống](../../../mobile/build/task08-empty.png)
- [Kết quả tìm kiếm](../../../mobile/build/task08-results.png)
- [Hồ sơ công khai và bài viết](../../../mobile/build/task08-profile.png)
- [Không có kết quả](../../../mobile/build/task08-no-results.png)
- [Mất kết nối](../../../mobile/build/task08-network-error.png)
- [Tìm lại sau restart](../../../mobile/build/task08-restored.png)
- [Log H2](../../../backend/target/search-h2-verification.log)
- [Log MySQL](../../../backend/target/search-mysql-verification.log)

## 8. Giới hạn còn lại

- Substring/count và offset pagination cần đo tải khi số users lớn. Offset có thể dịch chuyển nếu tên/trạng thái thay đổi đồng thời; client loại ID trùng nhưng không cung cấp snapshot nhất quán giữa nhiều request.
- Chưa kiểm thử thiết bị Android vật lý hoặc thao tác hơn 20 kết quả trên emulator. Phân trang đã được kiểm thử tại MySQL API với size=1 và Flutter controller/widget với nhiều trang, trùng ID và retry.
- `flutter analyze` chưa pass hoàn toàn do 27 info lint cũ. Build có cảnh báo toolchain Gradle/AGP/Kotlin hiện tại; không nâng dependency trong Task 08.
- Flyway hiện tại cảnh báo MySQL 8.4 mới hơn phiên bản được thư viện kiểm chứng chính thức; migration V1–V4 và Hibernate validate thực tế đều pass. Không nâng Flyway trong task này.
- Suite cũ dùng một số email cố định, nên lần chạy toàn bộ tiếp theo cần database kiểm thử riêng mới; không xóa dữ liệu cũ để chạy lại.
- Các vấn đề ngoài Task 08 đã ghi ở báo cáo Task 07 không được sửa trong lượt này. Không còn phần triển khai Task 08 đang bỏ dở; các giới hạn kiểm thử/hiệu năng được nêu riêng ở trên.

## 9. File và Git diff

Task 08 ảnh hưởng **22 đường dẫn: 14 file mới và 8 file được cập nhật trên nội dung có sẵn**. UserController có sẵn ở đầu task nhưng chưa được Git track. Các file dùng chung dưới đây được sửa giới hạn ở tích hợp search/status công khai.

Backend:

- `backend/src/main/java/vn/cirvia/users/dto/UserSearchDto.java` — mới.
- `backend/src/main/java/vn/cirvia/users/repository/UserRepository.java`.
- `backend/src/main/java/vn/cirvia/users/service/UserService.java`.
- `backend/src/main/java/vn/cirvia/users/controller/UserController.java`.
- `backend/src/test/java/vn/cirvia/users/UserSearchIntegrationTest.java` — mới.

Mobile mới:

- `mobile/lib/features/user_search/README.md`.
- `mobile/lib/features/user_search/domain/models/user_search_model.dart`.
- `mobile/lib/features/user_search/domain/repositories/user_search_repository.dart`.
- `mobile/lib/features/user_search/data/dto/user_search_dto.dart`.
- `mobile/lib/features/user_search/data/mappers/user_search_mapper.dart`.
- `mobile/lib/features/user_search/data/repositories/user_search_api_repository.dart`.
- `mobile/lib/features/user_search/presentation/controllers/user_search_controller.dart`.
- `mobile/lib/features/user_search/presentation/screens/user_search_screen.dart`.
- `mobile/lib/features/user_search/presentation/widgets/user_search_card.dart`.
- `mobile/test/user_search_test.dart`.

Tích hợp mobile và tài liệu:

- `mobile/lib/app/di/service_locator.dart`.
- `mobile/lib/app/router/app_router.dart`.
- `mobile/lib/features/feed/presentation/screens/feed_screen.dart`.
- `mobile/lib/features/profile/presentation/screens/profile_screen.dart`.
- `project/contracts/openapi.yaml`.
- `project/docs/decisions/0004-user-search.md` — mới.
- `project/docs/reports/TASK-08-USER-SEARCH-IMPLEMENTATION.md` — mới.

`git diff --stat` toàn workspace khi bàn giao: **27 tracked files changed, 1533 insertions(+), 912 deletions(-)**. Số này gồm phần Task 07 có sẵn và không tính file untracked, nên không được coi là thống kê riêng Task 08. Không commit/push, không thêm artifact build, ZIP MySQL hay runtime uploads vào Git; không sửa auth, manifest/lockfile, migrations, rules/guards, CI hoặc Web Admin trong Task 08.

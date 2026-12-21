# Task 07 — User Profile Management

Ngày kiểm tra: 10/11/2026 (Asia/Bangkok). Nhánh: `main`.

Đã triển khai chức năng trong phạm vi Task 07. **Chưa đánh dấu nghiệm thu hoàn tất** vì chưa kiểm thử trên MySQL 8 thực sự. Máy hiện có MariaDB 10.11.16; kết quả trên MariaDB được ghi riêng, không được coi là kết quả MySQL 8.

## 1. Khả năng có sẵn và trạng thái ban đầu

- Đã đọc README, AGENTS gốc/mobile/backend, ARCHITECTURE, CHANGE-POLICY, tài liệu requirements, OpenAPI và prompt 07.
- Workspace ban đầu có thay đổi Task 07 chưa commit ở UserService, DI, ApiClient, UserModel, AuthController, ProfileController và OpenAPI, cùng các file profile/DTO/test chưa track. Đã tiếp tục trên phần này; không reset hay ghi đè toàn bộ workspace.
- V1 có đủ `display_name VARCHAR(50)`, `bio VARCHAR(300)`, `avatar_id VARCHAR(255)`, `created_at`, `updated_at`.
- Có `GET /auth/me`, `GET /posts/me`, metadata Page, repository bài viết, ImagePicker, upload local và static `/uploads/**`.
- Màn Profile có header mint/card nhưng nút chỉnh sửa chưa hoạt động, chưa nối tải thêm, có username suy từ email và badge không được backend xác nhận. ProfileRepository chưa được inject.
- Chưa thể xác nhận Task 06 hoàn tất: V4 vẫn chứa unique constraint báo cáo theo reporter/target/state; không có V5 trong cây migration. Không mở rộng sang sửa nghiệp vụ báo cáo của Task 06.

## 2. Chức năng đã triển khai

- Sửa tên và tiểu sử với dữ liệu lấy lại từ backend; giới hạn 50/300, bộ đếm, trạng thái tải/lỗi, chống gửi trùng và chỉ thông báo thành công sau response.
- Chọn ảnh thư viện/camera qua ImagePicker hiện có; preview local; kiểm tra đuôi, signature và 5 MiB ở client.
- Backend giải mã JPEG/PNG/WebP, kiểm tra đúng định dạng, tối đa 5 MiB và 20 megapixel. Thêm duy nhất `com.twelvemonkeys.imageio:imageio-webp:3.15.0` để ImageIO đọc WebP; không nâng dependency sẵn có. [Tài liệu thư viện](https://github.com/haraldk/TwelveMonkeys).
- Tái sử dụng local uploads. Tên upload mới chứa ID người tải và UUID; avatar mới chỉ gắn được khi file tồn tại và thuộc người đang đăng nhập. Avatar cũ được giữ nếu upload/update thất bại.
- `avatarId` là tham chiếu tương đối `/uploads/...`; widget chung chuyển thành URL theo API host, không coi ID tùy ý là URL ảnh. Có fallback initial khi thiếu/hỏng ảnh.
- Profile cá nhân hiển thị avatar, tên, bio, ngày tham gia, số bài công khai và danh sách bài chưa xóa. Bài bị ẩn chỉ xuất hiện trong danh sách của chính tác giả và có nhãn riêng; public profile chỉ có bài PUBLISHED.
- Dùng metadata thật, tải thêm, loại ID trùng, xử lý cuối danh sách/retry, làm mới sau thay đổi bài viết, loại response cũ sau refresh/logout. Phản hồi thiếu metadata báo lỗi, không tự suy tổng số.
- Public profile mở từ AuthorIdentity dùng tại Feed/PostCard, chi tiết bài và bình luận. Tái sử dụng ProfileScreen/PostCard, không có edit cho hồ sơ người khác.
- Thay AuthController.currentUser bằng response đã lưu; AuthorIdentity và avatar hiện tại nghe state này. Mở lại app và refresh lấy `/auth/me`.
- Bỏ username suy từ email và badge/thông tin thành viên không có hợp đồng thật.
- Giữ kiến trúc widget → controller → repository → ApiClient. Không HTTP trực tiếp trong widget.

## 3. API mới và API tái sử dụng

| API | Hành vi |
| --- | --- |
| PATCH /api/v1/users/me | Chỉ displayName, bio, avatarId; ID lấy từ principal. Bio/avatar bỏ qua thì giữ, null thì xóa. |
| GET /api/v1/users/{id} | DTO công khai: ID, tên, bio, avatar, ngày tạo, số bài công khai. |
| GET /api/v1/users/{id}/posts | Phân trang PUBLISHED; DTO riêng không có authorEmail. |
| GET /api/v1/auth/me | Tái sử dụng để tải và khôi phục người dùng hiện tại. |
| GET /api/v1/posts/me | Tái sử dụng; chỉ bài của principal, gồm PUBLISHED/HIDDEN, loại DELETED. |
| POST /api/v1/media/upload | Tái sử dụng response {url}; thêm giải mã ảnh và ownership filename. |
| GET /uploads/... | Giữ cách phục vụ static media hiện tại. |

OpenAPI được cập nhật. DTO bài hiện có chỉ thêm visibility; các endpoint cũ vẫn giữ trường tương thích. Kiểm thử backend hiện có, gồm admin reports API, đã chạy lại. Không kiểm thử giao diện Vue Admin trên trình duyệt.

## 4. Database và lưu trữ

- Không tạo bảng profile, không sửa migration lịch sử, không có migration mới.
- Không reset, xóa hoặc cập nhật dữ liệu database ứng dụng `cirvia`.
- Tạo riêng `cirvia_profile_verify_20261110_2225` cho integration/UI và `cirvia_profile_verify_20261110_2246` cho lượt hồi quy sạch cuối.
- Flyway V1–V4 đều success=1; Hibernate `ddl-auto=validate` thành công trên database mới.
- SQL độc lập xác nhận tên, bio và avatar_id của tài khoản kiểm thử sau khi lưu từ APK; mở lại app vẫn đọc được cùng dữ liệu.
- Không chuyển provider hoặc lưu Base64 trong User. Ảnh Base64 rất nhỏ trong test chỉ là fixture WebP giải mã thật.
- Các database kiểm thử được giữ lại. Ảnh upload do UI test tạo được chuyển vào `backend/target/profile-ui-avatar.png` khi dọn test; không đưa runtime uploads vào Git.

## 5. Xác thực, phân quyền và riêng tư

Kiểm thử API dùng hai tài khoản đã đăng ký/đăng nhập qua Spring Boot thật, với repository/database thật:

- Không đăng nhập không cập nhật/đọc public profile/upload được. Filter hiện tại trả 403 cho anonymous; không đổi quy tắc JWT/SecurityConfig.
- Request cập nhật lấy chủ thể từ principal; không có endpoint cập nhật theo ID người khác.
- Thử gửi ID/email/passwordHash/role/status tùy ý không đổi các trường bảo vệ.
- Không gắn được ảnh thuộc tài khoản khác hoặc đường dẫn traversal/file không tồn tại.
- Reject tên/bio sai giới hạn, ảnh giả, ảnh sai đuôi, file rỗng/quá 5 MiB và WebP hỏng có header ảnh.
- Public profile và public profile posts không có email/passwordHash/role/status/session.
- Bài HIDDEN không lộ qua public profile/posts hay chi tiết công khai; DELETED không xuất hiện trong danh sách.
- Các test JWT login/logout/revocation, suspended user, ownership bài/bình luận, like/report hiện có đã qua kiểm tra.

Không đổi router guard, authentication backend, pubspec, lockfile, CI, script hay scope guard.

## 6. Lệnh và kết quả đã chạy

Maven trên máy không có trong PATH; dùng Maven 3.9.9 đã có tại:
`C:/Users/ADMIN/.m2/wrapper/dists/apache-maven-3.9.9-bin/4nf9hui3q3djbarqar9g711ggc/apache-maven-3.9.9/bin/mvn.cmd`.

| Kiểm tra | Kết quả cuối |
| --- | --- |
| flutter analyze --no-pub | Exit 1: 27 info lint ở mã có sẵn; không error/warning. Không sửa rule hoặc dùng bypass để báo pass. |
| flutter test --no-pub | PASS: 27 tests, gồm 7 test ProfileController mới. |
| flutter build apk --debug --no-pub | PASS. APK tại mobile/build/app/outputs/flutter-apk/app-debug.apk. |
| Maven -q -DskipTests compile | PASS. Bản cuối cũng được compile trong lifecycle test. |
| Maven -q -l target/profile-h2-verification.log test -Dspring.test.mockmvc.print=NONE | PASS: 15 tests trên H2, Flyway tắt theo test profile hiện có. |
| Maven test với datasource riêng, Flyway=true, ddl-auto=validate | PASS: 15 tests trên MariaDB 10.11.16 ở database mới 2246. |
| SQL kiểm tra VERSION, flyway_schema_history, users | PASS cho dữ liệu/phiên bản MariaDB và persistence đã nêu. |
| git diff --check | Exit 0; có thông báo LF/CRLF của Git, không có lỗi whitespace. |

Lệnh MariaDB cuối (chạy từ backend, `$mvn` trỏ đến executable ở trên):

```powershell
& $mvn -q -l target/profile-mariadb-final.log test `
  '-Dspring.datasource.url=jdbc:mysql://localhost:3306/cirvia_profile_verify_20261110_2246' `
  '-Dspring.datasource.username=root' `
  '-Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver' `
  '-Dspring.jpa.hibernate.ddl-auto=validate' `
  '-Dspring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect' `
  '-Dspring.flyway.enabled=true' `
  '-Dspring.test.mockmvc.print=NONE'
```

Các lượt thất bại đã xử lý/ghi nhận:

- Lượt đầu analyze/test phát hiện null-safety và kiểu trả về trong test mới; đã sửa, chạy lại thành công.
- Chạy lại full suite trên database 2225 đã có dữ liệu: 5 failures + 1 error do fixture cũ dùng email cố định và trùng unique email. Không xóa dữ liệu hay sửa assert để vượt test. Lượt cuối trên database mới 2246 có 15/15 pass.
- Lệnh Maven có URL chứa dấu & ban đầu bị Windows tách tham số và không chạy test; đã đổi URL trước các lượt kiểm tra hợp lệ.
- Android build cảnh báo phiên bản Gradle/AGP/Kotlin hiện có sẽ hết hỗ trợ ở Flutter tương lai. Build vẫn thành công; không nâng toolchain trong task này.

## 7. Kiểm tra APK với API thật

Emulator Pixel_8_Pro / Android API 37 chạy ẩn, read-only, không lưu thay đổi vào AVD gốc. Backend test dùng database 2225, không phải database ứng dụng.

Đã thao tác thực tế:

1. Cài và đăng nhập APK qua backend thật.
2. Mở hồ sơ và màn edit, xác nhận dữ liệu prefill.
3. Chọn PNG thật từ Android Photo Picker; preview trước lưu.
4. Lưu tên/bio/avatar, nhận thông báo thành công, đối chiếu SQL.
5. Cài APK cuối, force-stop/mở lại app: phiên và hồ sơ được khôi phục; avatar/tên/bio đúng dữ liệu đã lưu.
6. Mở hồ sơ tác giả khác từ Feed: tên/bio, 2 bài công khai, không có nút edit.
7. Dừng riêng backend test rồi bấm lưu trong editor đã tải dữ liệu: lỗi kết nối tiếng Việt, các ô nhập giữ nguyên, nút lưu khả dụng lại; SQL/avatar_id không đổi.

Bằng chứng cục bộ, không commit artifact build:

- [Preview ảnh](../../../mobile/build/profile-preview.png)
- [Hồ sơ sau khi mở lại app](../../../mobile/build/profile-restored.png)
- [Hồ sơ công khai](../../../mobile/build/profile-public.png)
- [Lưu thất bại khi mất kết nối](../../../mobile/build/profile-save-failure.png)
- [H2 log](../../../backend/target/profile-h2-verification.log)
- [MariaDB log cuối](../../../backend/target/profile-mariadb-final.log)

Camera trên thiết bị thật và mọi luồng manual của Scenario C chưa được chạy đầy đủ; create/edit/delete/count/25-post pagination đã có kiểm thử backend/controller.

## 8. Vấn đề còn lại

| Mức | Vấn đề |
| --- | --- |
| P0 | Không phát hiện trong phạm vi các kiểm tra đã chạy. |
| P1 | Chưa xác minh MySQL 8 thực sự. Cần lặp lại migration/security/persistence trên MySQL 8 trước nghiệm thu chính thức. |
| P1 | Chưa thể xác nhận prerequisite Task 06 hoàn tất; nguy cơ constraint lịch sử báo cáo vẫn hiện diện trong V4. Không sửa ngoài Task 07. |
| P2 | Camera/permission trên thiết bị Android vật lý và đầy đủ thao tác manual tạo/sửa/xóa + tải hơn 20 bài chưa được chạy; coverage hiện tại là API/controller và emulator nêu trên. |
| P2 | 27 lint info có sẵn và cảnh báo Android toolchain; analyze chuẩn chưa pass hoàn toàn. |
| P2 | Full integration suite cũ cần database trống/riêng vì email fixture cố định; không an toàn để lặp trên cùng dữ liệu. |
| P2 | Upload thành công nhưng PATCH thất bại có thể để lại media chưa gắn. Giữ avatar cũ đúng yêu cầu; cleanup media lâu dài thuộc policy lưu trữ riêng. |

Không bắt đầu Task 08.

## 9. File và Git diff

Danh sách dưới đây là trạng thái workspace so với HEAD cho phạm vi Task 07, bao gồm phần đã có trước phiên này. Riêng UserModel đã có thay đổi sẵn và được giữ nguyên. Hai prompt 06/07 có sẵn, không được sửa.

Tracked diff tại thời điểm lập báo cáo: **26 files changed, 1391 insertions(+), 908 deletions(-)**. Có thêm các file chưa track trong danh sách. Một phần diff ở view/widget là dart format. Không commit, push hay chỉnh .gitattributes/.gitignore.


- backend/pom.xml
- backend/src/main/java/vn/cirvia/common/exception/GlobalExceptionHandler.java
- backend/src/main/java/vn/cirvia/media/controller/MediaController.java
- backend/src/main/java/vn/cirvia/media/service/MediaStorageService.java
- backend/src/main/java/vn/cirvia/posts/controller/PostController.java
- backend/src/main/java/vn/cirvia/posts/dto/PostResponseDto.java
- backend/src/main/java/vn/cirvia/posts/repository/PostRepository.java
- backend/src/main/java/vn/cirvia/posts/service/PostService.java
- backend/src/main/java/vn/cirvia/users/controller/UserController.java
- backend/src/main/java/vn/cirvia/users/dto/PublicPostResponseDto.java
- backend/src/main/java/vn/cirvia/users/dto/PublicUserProfileDto.java
- backend/src/main/java/vn/cirvia/users/dto/UpdateProfileRequest.java
- backend/src/main/java/vn/cirvia/users/service/UserService.java
- backend/src/main/resources/application.yml
- backend/src/test/java/vn/cirvia/community/CommunityModuleEndToEndIntegrationTest.java
- backend/src/test/java/vn/cirvia/users/ProfileAvatarAndVisibilityIntegrationTest.java
- backend/src/test/java/vn/cirvia/users/UserProfileSecurityIntegrationTest.java
- mobile/lib/app/di/service_locator.dart
- mobile/lib/app/router/app_router.dart
- mobile/lib/core/network/api_client.dart
- mobile/lib/features/auth/domain/models/user_model.dart
- mobile/lib/features/auth/presentation/controllers/auth_controller.dart
- mobile/lib/features/comments/presentation/screens/comments_screen.dart
- mobile/lib/features/feed/presentation/screens/feed_screen.dart
- mobile/lib/features/posts/data/dto/post_dto.dart
- mobile/lib/features/posts/data/mappers/post_mapper.dart
- mobile/lib/features/posts/data/repositories/post_api_repository.dart
- mobile/lib/features/posts/domain/models/post_model.dart
- mobile/lib/features/posts/presentation/screens/post_detail_screen.dart
- mobile/lib/features/posts/presentation/widgets/post_card_widget.dart
- mobile/lib/features/profile/data/dto/public_profile_dto.dart
- mobile/lib/features/profile/data/mappers/public_profile_mapper.dart
- mobile/lib/features/profile/data/repositories/profile_api_repository.dart
- mobile/lib/features/profile/domain/models/public_profile_model.dart
- mobile/lib/features/profile/domain/repositories/profile_repository.dart
- mobile/lib/features/profile/presentation/controllers/profile_controller.dart
- mobile/lib/features/profile/presentation/screens/edit_profile_screen.dart
- mobile/lib/features/profile/presentation/screens/profile_screen.dart
- mobile/lib/features/profile/presentation/widgets/author_identity.dart
- mobile/lib/shared/widgets/profile_avatar.dart
- mobile/test/profile_controller_test.dart
- project/contracts/openapi.yaml
- project/docs/decisions/0003-profile-management.md
- project/docs/reports/TASK-07-PROFILE-IMPLEMENTATION.md

# Task 16 — Email OTP registration, Auth UI và Remember Me

**Cập nhật 15/11/2026:** V10, backend/API 8888 và APK đã được triển khai; người dùng đã nhận OTP Gmail, xác minh và đăng nhập thành công. Bốn users legacy vẫn khớp fingerprint ban đầu. Xem [báo cáo triển khai](task16-deployment.md) để biết kết quả mới nhất. Nội dung bên dưới là bản ghi lịch sử của giai đoạn chuẩn bị trước khi duyệt; các mục chờ duyệt/Gmail trong bản ghi này đã được giải quyết ở báo cáo triển khai.

Ngày thực hiện giai đoạn chuẩn bị: 14/11/2026. **Trạng thái tại thời điểm trước phê duyệt:** code và kiểm thử cục bộ đã triển khai; DB chính và nhận email Gmail thật chưa được kích hoạt/xác nhận. Khi đó cần duyệt V10 + policy legacy, và cấu hình Gmail App Password/OTP secret trước kiểm thử inbox thật.

## 1. Audit và phần tái sử dụng

Đã đọc AGENTS gốc/mobile/backend, README, ARCHITECTURE, CHANGE-POLICY, yêu cầu Task 16, OpenAPI, auth/session Task 15, theme, router và các test hiện có. Branch `main`, HEAD `024c27d`; giữ nguyên workspace bẩn có sẵn từ Tasks 07–15. Đã lưu baseline file/hash riêng trước sửa để tính diff đúng phạm vi.

Luồng cũ: Register tạo ngay User/ACTIVE; Flutter gọi login sau register. BCrypt cost 12, unique email; JWT có `user_sessions` lưu token hash và thu hồi token hiện tại qua logout; chưa có refresh token, OTP hoặc mail provider. Tái sử dụng PasswordEncoder, User/role/status hiện có, private `/auth/me`, session guards/cache cleanup của Task 15, ApiClient, AuthRepository, AppTheme, AppButton/AppTextField và navigation hiện có.

Audit **đọc** DB chính `cirvia` trên 3306: V1–V9 đều thành công; bốn tài khoản, bốn email khác nhau sau chuẩn hóa, tất cả ACTIVE. Không sửa dữ liệu để tạo fixture. Không đổi UserStatus thành UNVERIFIED hoặc cập nhật hàng loạt tài khoản cũ.

## 2. UI và trạng thái auth

- Login/Register/OTP dùng `AuthLayout`: SafeArea, cuộn khi bàn phím mở, giới hạn chiều rộng 460dp cho thiết bị lớn, brand gần đầu và form bo góc theo theme mint hiện có. Không khoảng trống dọc do căn giữa toàn màn hình.
- Login có tiêu đề/mô tả mới; email keyboard/autofill, tắt autocorrect/gợi ý cho email; password mặc định ẩn; checkbox ghi nhớ mặc định OFF; Quên mật khẩu ghi rõ Sắp hỗ trợ, không có action reset giả. Không thêm Google UI/Task 19.
- Register có tên/email/password/confirm theo thứ tự, validation tiếng Việt, hai icon mắt độc lập và loading/disabled chống gửi trùng. Form chỉ chuyển OTP sau API thành công; không tạo local user/token hay mở Feed.
- OTP là một input sáu số hỗ trợ dán toàn bộ, số 0 đầu, backspace và OS autofill. Countdown từ serverTime/resendAvailableAt, có Retry-After khi server giới hạn; server luôn quyết định cooldown. Mã không được lưu ngoài text controller và được xóa khi rời màn.
- Icon mắt cả ba field giữ text/selection, không gọi API, có tooltip tiếng Việt. Gợi ý/tự sửa password vẫn tắt khi đang hiện. Autofill context không tự commit credential.
- Lỗi login giữ input. Logout notice được lấy ra một lần và hiển thị snackbar; lần mở Login sau không có nhãn logout cố định. Giữ restore/offline/invalid-token và navigation stack của Task 15.

**Remember Me chọn phương án A:** OFF giữ JWT trong process, không ghi token/password/email xuống storage; process mới cần đăng nhập. ON dùng secure session storage Task 15. Không có opt-in lưu password gốc, không tự đăng nhập lại bằng password. Token Task 15 đã lưu vẫn tương thích; logout vẫn xóa đúng khóa và cache. `AuthController.login` giữ default cũ cho caller lập trình có sẵn; Login UI luôn truyền lựa chọn checkbox rõ ràng. Mất process ở chế độ OFF không tự thu hồi token trên server: token còn tuân TTL/revocation hiện có, nhưng app không giữ credential để khôi phục nó.

## 3. OTP API, mail và bảo vệ dữ liệu

| Endpoint | Hành vi mới |
|---|---|
| `POST /api/v1/auth/register` | 202 + RegistrationReceipt, chưa tạo User/JWT; gửi thư đến email từ form đã chuẩn hóa |
| `POST /api/v1/auth/register/verify` | Sáu số + registrationId; tạo User/USER/ACTIVE và xóa pending atomically; trả dữ liệu chủ tài khoản đã xác minh, không JWT; về Login |
| `POST /api/v1/auth/register/resend-otp` | Thay mã và trả thời điểm server; không cho gửi sớm/quá quota |

OpenAPI đã cập nhật. Login/me/logout giữ hợp đồng. Ba endpoint OTP không gửi bearer trong Flutter và lỗi OTP không làm logout một phiên khác. Không thêm endpoint đọc OTP hoặc email test cố định. DTO OTP/capability có `toString` redacted, Spring Web/Security giữ INFO và Hibernate bind logging OFF để không ghi code/request payload/hash khi debug nền được bật.

SecureRandom sinh đủ sáu chữ số; TTL 300 giây, tối đa năm lần sai/mã. HMAC-SHA256 gắn với UUID ngẫu nhiên và secret môi trường độc lập tối thiểu 32 byte, so sánh constant-time. Password dùng BCrypt hiện có. Không lưu plaintext password/OTP trong DB, response, preferences, secure storage hoặc logs.

Row lock + unique email bảo vệ verify/register/resend đồng thời. Attempts và quota commit khi lỗi nghiệp vụ để không reset bằng rollback. Quota DB: năm yêu cầu/email/giờ, hai mươi yêu cầu/peer-IP/giờ, kể cả mail lỗi/yêu cầu bị chặn; cooldown resend 60 giây. Không tin X-Forwarded-For của client. Fixed-window có khả năng burst ở ranh giới cửa sổ; cooldown/attempt vẫn áp dụng. Có cleanup theo giờ, xóa tối đa 500 pending đã hết hạn hơn 24 giờ và 500 quota window cũ mỗi lượt; không đụng User/session.

Email đã có User hoặc pending còn hạn nhận cùng response generic và ID không phải capability đang hoạt động; chỉ chủ hộp thư nhận notice giải thích. Không ghi đè password/name của pending đang mở. Làm cùng công việc BCrypt cho email mới/trùng để giảm khác biệt timing. Đăng ký lại cùng email chỉ có thể tạo request mới sau expiry; UI ghi rõ policy. Không trả cờ tồn tại hoặc dữ liệu tài khoản khác.

Provider người dùng chọn: **Gmail SMTP `smtp.gmail.com:587`, STARTTLS**. SMTP adapter thật dùng UTF-8, timeout, debug OFF; secret chỉ từ môi trường. SMTP thất bại/missing config trả 503, không báo đã gửi giả; resend thất bại giữ mã trước nếu đã gửi thành công. SMTP acceptance không bảo đảm inbox delivery; mail và DB commit không phải distributed transaction. `RegistrationTestMailConfiguration` chỉ có trong source test, không nằm trong application JAR; không dùng fake mail trong runtime.

Hướng dẫn Windows: [Gmail App Password và biến môi trường](../GMAIL_SMTP_WINDOWS.md). Người dùng bật Xác minh 2 bước, tạo App Password, nhập secret bằng input ẩn trong terminal; không gửi secret qua chat hoặc commit. Email **nhận** được nhập trực tiếp trong form. Task 19 vẫn là task riêng.

## 4. SQL, legacy policy và trạng thái duyệt

[SQL V10 đã duyệt](../../../backend/src/main/resources/db/migration/V10__email_otp_registration.sql) thêm:

- `pending_registrations`: unique email, display name, BCrypt hash, OTP HMAC, expiry/resend timestamp, attempts, created timestamp; index expiry.
- `registration_rate_limits`: khóa HMAC email/IP, window start và counter; index window.

Không thêm cột vào users/user_sessions; không sửa V1–V9, JWT, role/status hay dữ liệu nghiệp vụ. SQL cố ý nằm ở `db/proposed/`, **ngoài Flyway locations mặc định**, chưa chuyển vào active migration. Backend mới cần hai bảng này trước Hibernate validation; không nâng backend/mobile trên DB chính riêng lẻ vì register đã đổi contract 201/UserDto → 202/receipt.

**Đề xuất policy legacy cần duyệt:** giữ nguyên mọi trạng thái/role/hash/session và quyền đăng nhập hiện có; không tuyên bố tài khoản cũ vừa được email-verified. Main DB vẫn V9/bốn users ở lần kiểm tra sau triển khai code. Chưa apply V10 hoặc restart/nâng API chính.

Đã tạo backup đọc-only bằng mysqldump `--single-transaction --routines --triggers`, file riêng không Git: `backend/target/task16-primary-pre-v10-20261114.sql` (28.359 byte ở thời điểm tạo). Có dữ liệu riêng tư/hash nên không đưa vào report asset/source hoặc in nội dung. Backup dùng cho kế hoạch bảo trì sau duyệt; lấy lại backup mới ngay trước apply để tránh bỏ sót dữ liệu mới.

Rollback ưu tiên triển khai lại backend/mobile cũ, giữ hai bảng additive không dùng; không xóa bảng/history khi còn traffic. MySQL DDL không rollback như transaction nghiệp vụ. Restore backup chỉ trong maintenance window và cần duyệt riêng vì có thể mất các write sau backup. Chi tiết: [ADR 0015](../decisions/0015-email-otp-registration.md).

Theo [mục 6 của Task 16](../../prompts/mobile/community/16-cirvia-email-otp-auth-ui-complete.md), dừng trước apply DB chính để người dùng duyệt SQL, tác động và policy legacy. Lựa chọn Gmail không được hiểu là duyệt migration.

## 5. File thay đổi

| Nhóm file | Thay đổi |
|---|---|
| `mobile/lib/features/auth/presentation/screens/login_screen.dart`, `register_screen.dart` | Layout mới, validation, checkbox, visibility, one-time notice; Register không auto-login |
| `mobile/lib/features/auth/presentation/screens/registration_otp_screen.dart` (mới) | Input/cooldown/resend/verify, back/edit policy |
| `mobile/lib/features/auth/presentation/widgets/auth_layout.dart`, `auth_password_field.dart` (mới) | Layout/heading/message và password field/validators dùng chung trong auth |
| `mobile/lib/features/auth/presentation/controllers/registration_controller.dart` (mới) | Challenge tạm, busy/error/dispose, server timing; không có private user/session |
| `mobile/lib/features/auth/presentation/controllers/auth_controller.dart` | Explicit persistence và consume notice, bỏ register-auto-login |
| `mobile/lib/features/auth/domain/models/registration_challenge.dart` (mới) | Receipt/challenge riêng, không chứa password/OTP |
| `mobile/lib/features/auth/domain/repositories/auth_repository.dart`, `data/repositories/auth_api_repository.dart` | Contract register/verify/resend thật |
| `mobile/lib/features/auth/data/repositories/auth_mock_repository.dart` | Từ chối OTP trong mock thay vì giả đã gửi email |
| `mobile/lib/core/network/api_client.dart`, `api_exception.dart` | Anonymous OTP calls, Retry-After, đọc fieldErrors hiện có |
| `mobile/lib/shared/widgets/app_text_field.dart` | Slot icon, enabled/autofill/action và điều khiển autocorrect; tương thích các caller cũ |
| `mobile/lib/app/router/app_router.dart` | Wiring RegistrationController và success Login argument |
| `backend/src/main/java/vn/cirvia/auth/controller/AuthController.java`, `service/AuthService.java` | Route OTP sang service mới; giữ login/me/logout |
| `backend/src/main/java/vn/cirvia/auth/dto/LoginRequest.java`, `RegisterRequest.java` | Validation message tiếng Việt, email size/Locale.ROOT |
| `backend/src/main/java/vn/cirvia/auth/registration/` (14 file mới) | Pending/rate entity và repository, RegistrationStorage chứa SQL upsert/cleanup, service/transaction, crypto/config, mail interface/SMTP adapter, request/receipt/exception |
| `backend/src/main/java/vn/cirvia/common/config/SecurityConfig.java` | Permit chính xác hai POST OTP mới |
| `backend/src/main/java/vn/cirvia/common/exception/GlobalExceptionHandler.java` | Sanitized OTP/SMTP errors + Retry-After; không log JSON parser payload; generic login error |
| `backend/pom.xml`, `backend/src/main/resources/application.yml`, `backend/.env.example` | Boot-managed mail starter và environment configuration, không upgrade dependency có sẵn |
| SQL dự thảo V10 | Hai bảng additive, chưa active/apply DB chính |
| `backend/src/test/java/vn/cirvia/auth/EmailOtpRegistrationIntegrationTest.java` (mới) | 15 transaction/expiry/quota/concurrency/cleanup/collision test |
| `backend/src/test/java/vn/cirvia/auth/RegistrationAdapterTest.java` (mới) | Crypto/secret/failure và recipient/template thật của SMTP adapter |
| `RegistrationMigrationMySqlTest.java`, `RegistrationTestMailConfiguration.java`, `RegistrationTestSupport.java` (mới, cùng package test auth) | Isolated Flyway/legacy test; mail adapter chỉ test; verified account fixture qua API thật |
| 16 test có sẵn: AuthFlow, CommentReplyDeleteSecurity, CommunityModuleEndToEnd, FriendPrivacy/Request/Management, UserBlocking, FriendNotification, SavedPost, MultiUserInteractionFlow/PermissionsConsistency, PostEditDeleteSecurity, ReportSecurity, ProfileAvatarAndVisibility, UserProfileSecurity, UserSearch | Chỉ cập nhật bước tạo tài khoản fixture thành register → verify theo contract mới; giữ assertion nghiệp vụ/quyền còn lại |
| `backend/src/test/resources/application-test.yml` | Test-only OTP secret/quota và cấu hình fake mail trong source test |
| `mobile/test/auth_registration_test.dart` (mới) | 17 acceptance test + hai capture test bật riêng bằng build define |
| Auth README mobile/backend, OpenAPI, RUN_GUIDE_WINDOWS, ADR 0015, Gmail guide, report/ảnh | Hợp đồng, cấu hình, quyết định, bằng chứng và giới hạn |

Không sửa production Home Feed, PostCard, Profile, Friends, Blocking, Notifications, Vue, migration cũ, Flutter dependencies/lockfile, CI/rule/guard. Những test module khác chỉ đổi setup đăng ký vì contract Task 16 bắt buộc; không nới assertion hoặc thêm bypass để vượt kiểm tra.

## 6. Kiểm tra đã chạy

### Flutter

```powershell
flutter analyze
flutter test --no-pub --reporter expanded
flutter test --no-pub --reporter expanded --dart-define=CAPTURE_AUTH_PREVIEWS=true test/auth_registration_test.dart
flutter build apk --debug --no-pub --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:18080/api/v1
```

- **202 PASS** trong full Flutter suite (185 regression + 17 mới). Log `mobile/build/task16-flutter-final.log`.
- Preview run **19 PASS**, gồm lại 17 acceptance và hai render capture; không cộng trùng thành 221 test. Log `mobile/build/task16-auth-previews.log`.
- Analyzer **0 errors, 0 warnings, 18 infos có sẵn, exit 1**; không báo analyze clean. Baseline 21 infos, ba infos ở Register cũ hết khi thay UI. Log `mobile/build/task16-analyze-final.log`.
- Debug APK **build PASS**, log `mobile/build/task16-build-isolated.log`. Không build release hoặc deploy main.
- Width 360/430/900dp, text 130%, keyboard inset 0/300dp cho cả Login/Register/OTP; không overflow trong test. Validation, ba visibility field, giữ selection/input, duplicate/dispose, server Retry-After, no premature JWT, Remember OFF/ON, one-time logout đều đã kiểm tra.

### Backend và MySQL

Maven executable dùng trên máy: `%USERPROFILE%/.m2/wrapper/dists/apache-maven-3.9.9-bin/4nf9hui3q3djbarqar9g711ggc/apache-maven-3.9.9/bin/mvn.cmd`. Từ `backend`:

```powershell
mvn -o -q -l target/task16-all-h2-final.log test -Dspring.test.mockmvc.print=NONE -Dlogging.level.org.springframework.web=WARN -Dlogging.level.org.hibernate.SQL=INFO
mvn -o -q -l target/task16-auth-h2-final.log package -Dtest=EmailOtpRegistrationIntegrationTest,RegistrationAdapterTest,AuthFlowTest,AccountSessionSafetyIntegrationTest -Dspring.test.mockmvc.print=NONE -Dlogging.level.org.springframework.web=WARN -Dlogging.level.org.hibernate.SQL=INFO
mvn -o -q -l target/task16-package-final.log -DskipTests package

$env:TASK16_MYSQL_URL='jdbc:mysql://127.0.0.1:3308/cirvia_task16_verify_20261114?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC'
mvn -o -q -l target/task16-migration-mysql.log test -Dtest=RegistrationMigrationMySqlTest
```

MySQL auth run dùng `SPRING_DATASOURCE_URL` cùng DB test, root/password rỗng chỉ ở MySQL riêng; `SPRING_FLYWAY_LOCATIONS=classpath:db/migration,classpath:db/proposed`, driver Connector/J, `ddl-auto=validate`, dialect rỗng để auto-detect, Flyway enabled. Lệnh:

```powershell
mvn -o -q -l target/task16-otp-mysql.log test -Dtest=EmailOtpRegistrationIntegrationTest,AuthFlowTest,AccountSessionSafetyIntegrationTest,RegistrationAdapterTest -Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver -Dspring.jpa.hibernate.ddl-auto=validate -Dspring.jpa.properties.hibernate.dialect= -Dspring.flyway.enabled=true -Dapp.bootstrap.seed-demo=true -Dspring.test.mockmvc.print=NONE -Dlogging.level.org.springframework.web=WARN -Dlogging.level.org.hibernate.SQL=INFO
```

- Full H2 regression: **83 PASS, 4 SKIP, 0 failure/error**, 87 discovered. Một skip là MySQL migration có điều kiện; ba skip là MySQL-only concurrency check có sẵn trong Blocking/Friend Request/Friends Management. Không báo bốn mục đó pass trên H2. Log `backend/target/task16-all-h2-final.log`; thống kê `task16-h2-final-results.json`.
- Sau chỉnh sửa auth cuối, nhóm H2 auth chạy lại **26 PASS và package PASS**: OTP 15, adapter 5, AuthFlow 3, Session Safety 3. Có case RNG trả trùng mã trước: server sinh lại, mã cũ không dùng được; vòng lặp được giới hạn và fail closed nếu RNG liên tục trùng. Adapter kiểm tra recipient/template và không stringify OTP/capability. Run package Gmail/TLS/logging trước đó cũng có **8 PASS và package PASS**. Logs `task16-auth-h2-final.log`, `task16-package-gmail-final.log`; run adapter trước đó có 4 PASS ở `task16-mail-adapter-final.log`.
- MySQL auth: **23 PASS**; sau chỉnh timing BCrypt chạy lại OTP/adapter **17 PASS** (cùng các case đã có). Case RNG collision thêm cuối được chạy trên H2; không gán nó là PASS MySQL. Reports ban đầu giữ tại `backend/target/task16-mysql-reports/`; log cuối `task16-otp-mysql-final.log`.
- MySQL Flyway: **1 PASS**, tạo V1–V9 ở DB test mới, chèn fixture legacy, áp V10 rồi xác minh count/role/status/hash/password match không đổi và đủ history V1–V10. Không dùng DB chính; test hard-guard URL riêng port 3308/prefix Task 16.
- Package/compile **PASS**. Không sửa migration cũ để xử lý test.
- **8 HTTP thật PASS** với API loopback 18080/MySQL test: A/B login, private identity khác nhau, registration chưa config trả 503, A logout/revocation và B còn hợp lệ. Kết quả boolean ở `backend/target/task16-http-results.json`; không in token/password.
- Fake mail chỉ trong automated test; adapter unit kiểm tra đúng từng recipient, nội dung tiếng Việt/Cirvia/TTL/cảnh báo và sanitization. **Chưa gửi Gmail thật** vì chưa có App Password/OTP secret trong backend process.

Các lần chạy đầu phát hiện lỗi bản nháp: JPA merge khiến update pending bị đặt trên object chưa managed; fixture UTF-8/shared server; capture renderer cần real async; script nhập emulator cần sửa cách lấy account, ngôn ngữ IME và đóng bàn phím trước checkbox. Đã sửa và chạy lại các kiểm tra liên quan. Không giữ ảnh lỗi dưới tên evidence thành công.

## 7. Ảnh và kiểm tra runtime

Ảnh `before-*`, `after-*`, keyboard, remember/logout/account là PNG nguyên bản từ Android `adb screencap` trên emulator, không chỉnh ảnh. Viewport 360/430dp (1080/1290 pixel, density 480). OTP `otp-widget-test-*` là ảnh **render từ widget test với mail fixture**, không phải bằng chứng đã gửi/nhận Gmail và không chạy mock mail trong Android app.

| Màn/kịch bản | Trước | Sau/bằng chứng |
|---|---|---|
| Login 360dp | [Trước](assets/task16-email-otp-auth/before-login-360.png) | [Sau](assets/task16-email-otp-auth/after-login-360.png) |
| Login 430dp | [Trước](assets/task16-email-otp-auth/before-login-430.png) | [Sau](assets/task16-email-otp-auth/after-login-430.png) |
| Register 360dp | [Trước](assets/task16-email-otp-auth/before-register-360.png) | [Sau](assets/task16-email-otp-auth/after-register-360.png) |
| Register 430dp | [Trước](assets/task16-email-otp-auth/before-register-430.png) | [Sau](assets/task16-email-otp-auth/after-register-430.png) |
| Keyboard thật | — | [Login](assets/task16-email-otp-auth/login-keyboard-360.png), [Register](assets/task16-email-otp-auth/register-keyboard-360.png) |
| OTP, test fixture được ghi nhãn rõ | — | [360dp](assets/task16-email-otp-auth/otp-widget-test-360.png), [430dp](assets/task16-email-otp-auth/otp-widget-test-430.png) |
| Remember OFF, A thật trong DB test | — | [Feed](assets/task16-email-otp-auth/remember-off-a-feed-360.png), [Login sau relaunch](assets/task16-email-otp-auth/remember-off-relaunch-login-360.png) |
| Remember ON, B thật trong DB test | — | [Feed](assets/task16-email-otp-auth/remember-on-b-feed-360.png), [private B](assets/task16-email-otp-auth/account-b-360.png), [B restore](assets/task16-email-otp-auth/remember-on-b-restored-360.png) |
| Logout notice hết sau một lần | — | [Sau logout](assets/task16-email-otp-auth/logout-login-once-360.png), [sau khi notice hết](assets/task16-email-otp-auth/logout-login-notice-cleared-360.png) |
| Register chưa có cấu hình mail | — | [Lỗi thật, không mở OTP](assets/task16-email-otp-auth/registration-unconfigured-360.png) |
| Trả lại tài khoản dev/API chính | — | [Cirvia Demo User đã xác minh](assets/task16-email-otp-auth/restored-main-account-360.png) |

Test accounts chỉ ở database riêng, lấy từ fixture migration/auth đã chạy; login qua API/MySQL thực, không runtime mock. Không dùng mật khẩu cá nhân. Main API 8888/DB 3306 không được nâng để chạy thử OTP; phiên dev ban đầu được giữ dạng encrypted preferences tạm, không đọc/in token.

Native đã xác nhận A/OFF vào Feed; ảnh Login ở lượt mở lại và test process/session bổ sung xác minh không persist token. B/ON vào Feed với identity khác, private account đúng New User, force-stop/mở lại khôi phục B. Logout B về Login; notice biến mất và không có label cố định. Register đã nhập đủ bốn field, API chưa cấu hình trả lỗi thật và không mở OTP. Hai bộ test OTP widget/backend bao phủ các trạng thái email/OTP mà runtime chưa thể thực hiện khi thiếu Gmail credential.

**NOT RUN / chờ đầu vào:** nhận OTP thật từ Gmail, hoàn tất register/verify qua inbox thật trên Android, apply V10/legacy policy vào DB chính, deployment production/release APK, thiết bị vật lý. Sau cấu hình + duyệt, thực hiện checklist inbox thật trong Gmail guide; chỉ đánh dấu PASS khi có bằng chứng. Task 17–20 không triển khai.

## 8. Vấn đề còn lại và bàn giao

- **P0:** chưa phát hiện trong các kiểm tra đã chạy.
- **P1 / điều kiện trước bật tính năng:** Gmail thật chưa được xác minh; schema/policy legacy chưa duyệt/apply DB chính. Không coi đây là feature đã chạy end-to-end trên môi trường chính. Giữ registration disabled ở API test không có credentials và giữ backend/mobile chính tương thích bản cũ.
- **P2:** 18 analyzer infos cũ; cảnh báo Gradle/AGP/Kotlin tương lai và Flyway về MySQL 8.4. Không nâng dependency ngoài mail starter Task 16 để che cảnh báo. SMTP acceptance/DB commit và giới hạn fixed-window/proxy được mô tả trong ADR.

Đã cài lại APK tương thích API chính 8888. Encrypted preferences được restore nhưng không tự khôi phục đăng nhập trong lượt kiểm tra bàn giao; đã đăng nhập lại **tài khoản demo dev có sẵn** bằng luồng/credential local seed hiện hữu, không dùng password cá nhân và không đọc/in token. Đã xác minh đúng Cirvia Demo User/private account và Feed dữ liệu chính. Đây là phiên đăng nhập mới, không tuyên bố giữ nguyên token cũ. Không đổi tên/email/password/status hoặc thu hồi các phiên khác. Bản archive encrypted tạm đã xóa; backup SQL riêng vẫn giữ cho bước duyệt. Emulator đã reset về 2076×2152/density 390. API test 18080/MySQL test 3308 đã tắt; API chính 8888 vẫn UP.

Diff chỉ Task 16 tính với baseline trước task: **69 file văn bản** (40 file có sẵn được sửa, 29 file mới kể cả report) và **21 PNG** (19 screencap emulator, hai widget preview được ghi nhãn). Code/test/docs ngoài report: **+2.479 / −434 dòng**. Giữ nguyên các thay đổi Tasks 07–15 có sẵn. Kiểm tra diff whitespace và liên kết báo cáo không có lỗi. Không stage/commit/push, không đưa APK/JAR/backup/credential/runtime uploads vào Git.

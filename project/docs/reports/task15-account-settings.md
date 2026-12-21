# Task 15 — Account Management & Settings

Ngày kiểm tra: 14/11/2026. Phạm vi: Task 15 theo `project/prompts/mobile/community/15-account-management.md`.

## Audit và phạm vi

Đã đọc AGENTS.md, README, ARCHITECTURE, CHANGE-POLICY, hợp đồng API và hướng dẫn gần các module liên quan. Branch `main`, HEAD `024c27d`. Workspace đã có nhiều thay đổi Task 07–14A trước Task 15; giữ nguyên chúng. Thống kê cuối báo cáo so với bản sao/hash trước Task 15, không lấy toàn bộ dirty diff làm kết quả task này.

Backend đã có JWT ký, `user_sessions` lưu hash token và thời hạn, `/auth/me` riêng tư, `/auth/logout` thu hồi token hiện tại. Không có refresh API hoặc API liệt kê/thu hồi thiết bị. Public profile DTO không chứa email. Một số endpoint cũ trả 403 khi thiếu/hết phiên, các endpoint friends/block/saved trả 401; giữ nguyên hợp đồng này.

Flutter đã có Profile/Edit Profile, Blocked Users, Feed, Likes, Comments, Notifications, Friend Requests/Friends và Saved Posts/PostCard Task 14A. Đã kiểm tra nơi giữ cache và cơ chế invalidation hiện có. Những điểm cần sửa: logout/restore nuốt lỗi secure storage, restore xóa phiên khi lỗi mạng, exception trùng định nghĩa, navigation khi hết phiên chưa tập trung, Comments/Reports chưa chặn completion của phiên cũ.

Tái sử dụng `AppTheme`, Material 3, `ProfileAvatar`, route/form Edit Profile, route/list Blocked Users, `AuthController`, private `UserModel` và repository `/auth/me`; không tạo form hay account API thứ hai. Màn Profile chỉ đổi entry menu thành gear và refresh khi quay lại.

## Giao diện và nguồn dữ liệu

- Settings có sáu hành động thật, chia Tài khoản / Bảo mật / Quyền riêng tư / Ứng dụng. Có SafeArea, danh sách cuộn, màu mint chung và confirmation Hủy/Đăng xuất.
- Thông tin tài khoản đọc `/auth/me`: avatar, tên, email riêng tư, ngày tạo và trạng thái phù hợp. Có loading, missing/empty, error/retry; lỗi nằm đầu trang; lấy lại dữ liệu sau Edit Profile.
- Phiên đăng nhập chỉ mô tả **thiết bị này**, thời điểm kiểm tra thành công và nút kiểm tra thực. Ghi rõ chưa hỗ trợ quản lý thiết bị khác.
- Giới thiệu lấy `FLUTTER_BUILD_NAME`/`FLUTTER_BUILD_NUMBER` do Flutter tạo từ pubspec; bản Android thực hiển thị **0.1.0 (build 1)**. Nút giấy phép mở Flutter LicensePage.
- Không thêm đổi mật khẩu, OTP, Google Auth, xóa tài khoản hoặc action giả. Không sửa Vue hay thiết kế lại Profile/PostCard.

Email không được bổ sung vào public DTO hoặc lấy từ public profile. Test giả `userId` gửi kèm `/auth/me` vẫn nhận chủ thể từ JWT; A và B không đọc được email của nhau qua public profile.

## Logout, hết phiên và cache

Confirm logout bắt đầu gọi endpoint hiện có với bearer cũ, sau đó xóa identity/token trong bộ nhớ, invalidation cache và xóa secure credential trước khi chờ server. Gộp thao tác logout thành một Future. Server thành công chỉ thu hồi **token được gửi**, không thu hồi các phiên khác của cùng tài khoản. Nếu offline/server thất bại, Login nói rõ đã đăng xuất trên thiết bị nhưng chưa xác nhận thu hồi phía server.

Secure storage chỉ xóa ba khóa Cirvia sở hữu, không `deleteAll`. Ghi được tuần tự hóa, token ghi cuối. Delete lỗi thì thử ghi đè rỗng; nếu cả hai lỗi, thông báo rõ, chặn login tài khoản khác và cho thử lại cleanup. Không thêm cache email/profile bền vững.

ApiClient thống nhất GET/POST/PUT/PATCH/DELETE/multipart. Request chụp session revision; response/error của phiên A đến sau logout/login B bị loại. 401 từ request có bearer hoặc 401/403 trực tiếp từ `/auth/me` kết thúc phiên qua một AuthController. Resource 403 xác minh `/auth/me` một lần dùng chung: 200 giữ phiên và giữ lỗi quyền; offline/5xx không xóa token. Probe của A đến muộn không được kết thúc B. Login/register/health không gửi bearer. Không tạo refresh-token flow.

Cold start offline giữ credential nhưng chưa mở private screen trước khi `/auth/me` thành công. Resume kiểm tra lại identity; lỗi mạng không tự logout. Session kết thúc thay toàn bộ navigation stack bằng Login và xóa snackbar cũ. Back/relaunch không mở lại private page.

Composition root dọn Feed, Profile, Comments, Reports, Search, Blocking, Notifications, Friend Requests, Friends, Saved Posts và Flutter image cache. Giữ các session/generation guard hiện có, bổ sung guard tương ứng cho Comments/Reports. API response và controller completion đều không được ghi lại cache A sau khi chuyển B. Không xóa dữ liệu nghiệp vụ trên backend.

## File thay đổi

| File/nhóm | Mục đích |
|---|---|
| `mobile/lib/app/app.dart` | Route boundary, một initial route, redirect khi hết phiên, kiểm tra resume |
| `mobile/lib/app/di/service_locator.dart` | Tái sử dụng cache cleanup, thêm image cleanup và injection phục vụ kiểm tra |
| `mobile/lib/app/router/app_router.dart` | Bốn route Settings/Account/Session/About |
| `mobile/lib/core/network/api_client.dart`, `api_exception.dart` | Một policy lỗi/xác thực, session revision và bảo toàn các HTTP verb |
| `mobile/lib/core/session/secure_session_storage.dart`, `session_manager.dart` | Không nuốt lỗi; xóa đúng khóa, tuần tự hóa lưu/xóa |
| `mobile/lib/features/auth/data/repositories/auth_api_repository.dart` | AuthController sở hữu bearer, acknowledgement logout không bị loại sau local cleanup |
| `mobile/lib/features/auth/presentation/controllers/auth_controller.dart` | Restore/offline/logout/refresh identity và bảo vệ completion |
| `mobile/lib/features/auth/presentation/screens/login_screen.dart` | Trạng thái restore/cleanup, retry/notice, bỏ credential điền sẵn |
| `mobile/lib/features/profile/presentation/screens/profile_screen.dart` | Gear Settings cho own profile; tái sử dụng refresh |
| `mobile/lib/features/comments/presentation/controllers/comment_controller.dart` | Bỏ completion của phiên cũ |
| `mobile/lib/features/reports/presentation/controllers/report_controller.dart` | Bỏ completion của phiên cũ |
| `mobile/lib/features/settings/presentation/screens/` | Bốn màn mới: Settings, Account Information, Current Session, About |
| `mobile/lib/features/settings/presentation/widgets/` | `AccountIdentity`, `SettingsSection`, `SettingsTile` dùng theme/avatar chung |
| `mobile/test/auth_session_test.dart` | 23 test network/session/storage/race |
| `mobile/test/settings_screen_test.dart` | 12 widget test UI/navigation/lifecycle/layout |
| `mobile/test/session_cache_test.dart` | 3 test completion và cache A/B qua composition root thật |
| `mobile/test/support/auth_session_fixture.dart` | Fixture chỉ dùng trong test, không tham gia runtime |
| `backend/src/test/java/vn/cirvia/auth/AccountSessionSafetyIntegrationTest.java` | 3 integration test private data, expiry và thu hồi đúng token |
| `mobile/lib/features/auth/README.md`, `mobile/lib/features/settings/README.md` | Hành vi và giới hạn module |
| [ADR 0014](../decisions/0014-account-session-safety.md), báo cáo này và ảnh bên dưới | Quyết định, bằng chứng và kết quả |

**API/backend production/database/Flyway/dependency/lockfile/CI/rule changes: None.** Backend chỉ thêm test. Không sửa schema hoặc migration đã áp dụng.

## Ảnh thật và kiểm tra emulator

Ảnh PNG nguyên bản từ `adb screencap`, không dựng mock hoặc sửa ảnh. Emulator kiểm tra viewport 360dp/430dp: ảnh 1080×2400/1290×2400 tại density 480. Trước Task 15 chưa có màn Settings; ảnh trước là entry Profile cũ. Các ảnh sau dùng chính Android app và backend thật.

| Kịch bản | Bằng chứng |
|---|---|
| Profile trước | [360dp](assets/task15-account-settings/before-profile-360.png), [430dp](assets/task15-account-settings/before-profile-430.png) |
| Profile sau, gear Settings | [360dp](assets/task15-account-settings/after-profile-360.png), [430dp](assets/task15-account-settings/after-profile-430.png) |
| Settings sáu action | [360dp](assets/task15-account-settings/settings-360.png), [430dp](assets/task15-account-settings/settings-430.png) |
| Tài khoản riêng tư thật | [360dp](assets/task15-account-settings/account-information-360.png), [430dp](assets/task15-account-settings/account-information-430.png) |
| Phiên hiện tại / About | [Phiên](assets/task15-account-settings/current-session-430.png), [Version/build](assets/task15-account-settings/about-cirvia-430.png) |
| Route blocked users thật | [430dp](assets/task15-account-settings/blocked-users-430.png) |
| Hủy logout giữ phiên | [Confirmation](assets/task15-account-settings/logout-confirmation-430.png), [sau Hủy](assets/task15-account-settings/logout-cancelled-430.png) |
| Edit Profile thật cập nhật account A | [Trước](assets/task15-account-settings/account-a-information-360.png), [sau](assets/task15-account-settings/account-a-after-edit-360.png) |
| A có like/saved/unread riêng | [Feed](assets/task15-account-settings/account-a-feed-360.png), [Saved](assets/task15-account-settings/account-a-saved-360.png) |
| A logout → B login, không giữ state A | [B Feed](assets/task15-account-settings/account-b-feed-360.png), [B Saved trống](assets/task15-account-settings/account-b-saved-empty-360.png), [B account](assets/task15-account-settings/account-b-information-360.png) |
| Logout và mở lại app | [A logout](assets/task15-account-settings/logout-a-login-360.png), [B logout](assets/task15-account-settings/logout-b-login-360.png), [B relaunch](assets/task15-account-settings/logout-b-relaunch-360.png) |
| Offline cold start và retry không nhập lại mật khẩu | [Lỗi kết nối](assets/task15-account-settings/offline-restore-360.png), [khôi phục A](assets/task15-account-settings/offline-retry-restored-a-360.png) |
| JWT hết hạn → Login có giải thích | [360dp](assets/task15-account-settings/expired-session-login-360.png) |
| Bàn giao: khôi phục phiên tài khoản chính | [Account thật sau khôi phục](assets/task15-account-settings/restored-main-account-360.png) |

Main API 8888 chỉ dùng đọc dữ liệu tài khoản có sẵn, mở route và Hủy logout. A/B được đăng ký qua API hiện có trong database MySQL **test riêng** trên port 3308, API loopback 18080; không dùng mock runtime. Tên A được sửa qua form thật. A like/save một bài có sẵn; B gửi lời mời cho A để tạo khác biệt unread; B không có like/save của A. Credentials test ở thư mục target bị gitignore, không ghi vào source/report/log. Không sửa tài khoản chính để tạo fixture.

## Kiểm tra thực sự đã chạy

Chạy từ `mobile`:

```powershell
flutter analyze
flutter test --no-pub --reporter expanded
flutter build apk --debug --no-pub --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:18080/api/v1
flutter build apk --debug --no-pub --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1
```

- **Flutter: 185 PASS**, gồm 147 test trước Task 15 và 38 test mới. Log: `mobile/build/task15-all-flutter-tests.log`.
- **Analyze: 0 errors, 0 warnings, 21 infos có sẵn; exit 1**, không báo clean analyze. Baseline 23 infos; đã sửa hai brace infos trong Login đang chỉnh. Log: `mobile/build/task15-analyze.log`.
- APK debug dùng API test và APK cuối dùng API chính đều **build PASS**. Log: `mobile/build/task15-build-isolated.log`, `mobile/build/task15-build-final-main.log`.
- Widget test kiểm tra 360/430dp, text scale 100%/130%, tên/email dài, loading/error/empty/retry/edit, các route thật, own/public entry, license, cancel/confirm, Back/relaunch, offline resume, concurrent expiration và unauthenticated route boundary. Không có overflow phát hiện trong các trường hợp này.
- Session test bao gồm sáu HTTP verb, concurrent 401, resource 403 hợp lệ, probe offline/5xx, response/probe A đến sau B, secure deletion lỗi/fallback/retry, offline restore/logout và chống duplicate logout.
- Cache test dùng composition root thật: A có profile/feed/like/saved/notification/friend state; invalidation dọn toàn bộ; B chỉ nhận state B. Comments/Reports không nhận completion A sau reset.

Maven 3.9.9 offline, từ `backend` (`mvn` là executable Maven đã có trong máy):

```powershell
mvn -o -q -l target/task15-package.log -DskipTests package
mvn -o -q -l target/task15-auth-tests.log test -Dtest=AccountSessionSafetyIntegrationTest,AuthFlowTest,UserProfileSecurityIntegrationTest

$env:SPRING_DATASOURCE_URL='jdbc:mysql://127.0.0.1:3308/cirvia_task14_verify_20261114?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC'
$env:SPRING_DATASOURCE_USERNAME='root'
$env:SPRING_DATASOURCE_PASSWORD=''
mvn -o -q -l target/task15-auth-mysql-tests.log test -Dtest=AccountSessionSafetyIntegrationTest -Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver -Dspring.jpa.hibernate.ddl-auto=validate -Dspring.jpa.properties.hibernate.dialect= -Dspring.flyway.enabled=true -Dapp.bootstrap.seed-demo=false -Dspring.test.mockmvc.print=NONE -Dlogging.level.org.springframework.web=WARN -Dlogging.level.org.springframework.security=WARN -Dlogging.level.org.hibernate.SQL=INFO
```

- **Package/compile PASS**; **H2 targeted 7 PASS**; **MySQL targeted 3 PASS**. V1–V9 trong Flyway history test DB đều thành công, không thêm migration. MySQL surefire XML đã giữ riêng tại `backend/target/task15-mysql-reports/`.
- **17 kiểm tra HTTP/API/MySQL PASS**: real private fields/date, owner từ JWT, public A/B không lộ email, like/saved/unread tách A/B, logout A1 vô hiệu đúng A1 còn A2/B hợp lệ. Script: `backend/target/task15-api-tests.ps1`; kết quả boolean: `backend/target/task15-api-results.json`.
- **2 kiểm tra JWT hết hạn HTTP PASS**: chạy riêng API test với lifetime 2000ms, đợi quá hạn; `/auth/me` trả 403, `/posts/saved` trả 401. Kết quả: `backend/target/task15-expired-api-results.json`. Native tự về Login với thông báo hết phiên, không crash/loop.
- Native: own Profile → Settings → private account/edit/blocked/session/about, Hủy logout, confirm/logout/Back/relaunch, A→B, cold-start offline/retry và expired JWT đều đã thực hiện. Những thao tác network/concurrency/error storage khó tái tạo bằng tay được kiểm tra tự động như mô tả trên.

Trong quá trình làm, các lần kiểm tra ban đầu phát hiện thiếu PATCH forwarding ở bản nháp và lỗi fixture UTF-8/scroll/JPA persistence context. Đã sửa và chạy lại; kết quả cuối ở trên. Không sửa rule/guard/snapshot để vượt kiểm tra.

**NOT RUN:** toàn bộ Maven suite (chỉ chạy nhóm liên quan), release APK, thiết bị Android vật lý và hệ điều hành ngoài Android. Không tuyên bố các mục này đã pass.

## Vấn đề còn lại và bàn giao

- **P0/P1:** chưa phát hiện vấn đề chưa giải quyết trong phạm vi đã kiểm tra. Không coi test hữu hạn là bảo đảm tuyệt đối cho mọi thiết bị/mạng.
- **P2:** 21 analyzer infos cũ; cảnh báo Gradle/AGP/Kotlin về hỗ trợ phiên bản tương lai. Một số avatar/static file của bộ dữ liệu test sao chép từ task trước không còn trên đĩa, backend trả lỗi tài nguyên và widget dùng fallback hiện có; avatar thật của tài khoản chính hiển thị bình thường. Không sửa dữ liệu/feature ngoài Task 15 để che lỗi này.
- Advanced device management và refresh token không có hợp đồng backend; UI thể hiện đúng giới hạn, không có action giả.

Đã cài lại APK trỏ API chính 8888 và khôi phục encrypted preferences ban đầu mà không đọc/in token. Mở lại và xác minh đúng **Cirvia Demo User**, private account và feed thật. Xóa bản archive phiên tạm sau xác minh. Emulator đã trả về physical size 2076×2152/density 390; API test 18080 và MySQL test 3308 đã tắt; API chính 8888 vẫn UP.

Diff Task 15: **28 file văn bản và 27 PNG**, gồm 14 file có sẵn được sửa, 14 file văn bản mới và 27 ảnh mới. Code/test/docs trước báo cáo: **+2.433 / −429 dòng**; báo cáo này tính riêng. Kiểm tra whitespace trên toàn bộ file văn bản Task 15: không có lỗi; các liên kết ảnh/tài liệu đều tồn tại. Không dùng số liệu từ toàn bộ workspace dirty vốn chứa các task trước. Không stage, commit hoặc push.

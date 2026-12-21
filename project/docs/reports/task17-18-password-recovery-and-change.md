# Task 17–18 — Password recovery and change

Ngày: 15/11/2026 (Asia/Bangkok). **Task 17–18 đã triển khai và nghiệm thu trên môi trường dev: Quên/Đổi mật khẩu, đăng ký OTP Gmail, ghi nhớ qua restart và chuyển B→A đều được operator xác nhận, có đối chiếu backend.** V11 đã được duyệt/applied; backend 8888 UP. Không bắt đầu Task 19/20; Google authentication ngoài Cirvia v1.0. [ADR và SQL/policy](../decisions/0016-password-recovery-and-change.md).

## Audit và tái sử dụng

Đã đọc AGENTS gốc/backend/mobile, README, ARCHITECTURE, CHANGE-POLICY, yêu cầu Task 17–18, OpenAPI, Task 16 ADR/report/deployment, mã auth/SMTP/JWT/session, Flutter Auth/Settings. Branch main, HEAD 024c27d. Giữ nguyên dirty workspace Tasks 07–16; baseline/hash và source copy ở `mobile/build/task1718-before` bị gitignore.

DB chính tại audit trước triển khai: MariaDB 10.11.16/3306, cirvia, V1–V10 success, 5 users ACTIVE/5 email unique sau normalize, 40 session rows. Hiện đã ở V11 sau phê duyệt. Không sửa account để làm fixture. Registration chưa có purpose field; dùng bảng password-reset riêng thay vì trộn với pending_registrations. JWT đã được đối chiếu với user_sessions trên mỗi request; tái sử dụng cơ chế này để thu hồi server-side.

Tái sử dụng Gmail SMTP/settings và mail adapter, SecureRandom/HMAC/Clock Task 16, BCrypt cost 12, rate-bucket storage, AuthLayout/AuthPasswordField/validation, session cleanup và cache guards Task 15. Trích AuthOtpField dùng chung registration/recovery; không đổi thiết kế Login/Register/Profile/PostCard.

## Schema và chính sách

SQL đã duyệt và áp dụng: [V11](../../../backend/src/main/resources/db/migration/V11__password_recovery.sql), thêm duy nhất password_reset_requests. Không ALTER/backfill users hoặc sessions. Reuse registration_rate_limits bằng namespace HMAC riêng. SQL chuyển nguyên byte từ proposed, SHA-256 `21437565CF88A55A172BD24C144C3866E273E1D4DD3BDD429F19FA1772E166AF`; giữ nguyên cả comment PROPOSED để không đổi checksum. Phiên cũ chỉ bị thu hồi khi chính account thực hiện reset/change thành công, không phải lúc migration.

Reset grant là CSPRNG 32 byte, prefix pr_, TTL 5 phút, HMAC theo purpose, một lần; không phải JWT. OTP 6 số giữ số 0 đầu, TTL 5 phút, tối đa 5 sai, resend 60s, 5 email/20 peer-IP mỗi giờ. Reset và login dùng cùng user row lock để chặn race cấp JWT bằng mật khẩu cũ. Successful reset đổi hash + revoke tất cả sessions + xóa reset state của account trong một transaction.

API forgot trả **tiếp nhận yêu cầu**, không tuyên bố đã gửi. Send-pending flag là queue bền vững; worker sinh OTP trong memory, gửi qua SMTP rồi lưu HMAC, không lưu plaintext queue/code/token. Unknown/inactive không được gửi mail nhưng nhận cùng receipt/cooldown; SMTP latency/error không làm API phân biệt account. SMTP failure không kích hoạt code chưa gửi và giữ code cũ nếu resend lỗi. UI dùng câu điều kiện và retry, không fake mail-sent success. Chi tiết/giới hạn ở ADR.

## Triển khai sau phê duyệt V11

Người dùng trả lời **"Duyệt V11 và triển khai"**. Đã tạo backup mới trước apply, 32.222 byte, tại `backend/target/task1718/primary-pre-v11-approved-20261115-bc064cbd.sql`; SHA-256 `7437F3EACE9BD3A85FB3634D1CF0715F3113B99412AEF46D558D6B993310246B`. Dump và fingerprint riêng bị gitignore, không đưa email/password hash/token vào report hoặc Git.

| Bước triển khai thực sự đã chạy | Kết quả |
|---|---|
| Đối chiếu approved SQL → active migration | SHA-256 khớp nguyên byte; chỉ V11 mới được kích hoạt |
| V10→V11 từ active location trên schema MariaDB riêng mới | 1 PASS; bảo toàn legacy user/session fixture, package PASS |
| Kiểm tra JAR triển khai | V11 ở db/migration, không còn bản proposed trùng, có controller thật, không có test mail classes |
| Thay đúng backend IntelliJ PID 11912 | JAR mới PID 14600, port 8888, thư mục gốc Cirvia, default profile, seed OFF |
| Flyway trên cirvia | Apply duy nhất V11 thành công, 11 history rows success; Hibernate validate/startup PASS |
| Dữ liệu ngay sau apply, trước operator password tests | Toàn bộ fingerprint 5 users/40 session rows khớp trước migration |
| Cấu hình runtime và IntelliJ | PASSWORD_RECOVERY_ENABLED=true; giữ nguyên secret/SMTP đã cấu hình, không đưa secret vào command line/chat |
| HTTP chính sau deploy | 5 checks PASS: health UP, đủ 5 password paths, change anonymous 401, email sai 400, legacy /me anonymous 403 |
| APK API 8888 | Universal APK đã cài giữ dữ liệu: install -r trên 5554; sau khi chuyển AVD, non-streaming install trên 5556 và pull/hash khớp artifact. IDE sau đó chạy build x86_64 cùng source/API 8888, khác hash universal APK |
| Gmail recovery và change trên Android | PASS theo xác nhận operator hai lần và đối chiếu backend sau thao tác; không chụp/dump UI khi nhập OTP/password |
| Hồi quy Android đăng ký OTP/B/ghi nhớ/chuyển về A | PASS theo operator; đúng một USER/ACTIVE mới, pending của B được tiêu thụ, session B được revoke khi logout |

Bằng chứng cục bộ: `approved-deployment-state.json`, `approved-main-preservation.json`, `approved-main-http.json`, `approved-jar-proof.json`, `approved-migration-package.log` và `api-main.log` trong `backend/target/task1718`. JAR triển khai SHA-256 `34D54FD32F247CBBB40981414EDFA2CA96FFAD517F48DF72E8D051ACB6991E2A`; APK `0E56A9D126DA02A86FFB067CBB26D247649F62A8827C2BF5D03B3640DE1A0337`. Các artifact rollback Task 16 vẫn được giữ riêng.

Lượt triển khai đầu chạy bằng JAR ngoài nút Run IntelliJ. Lúc thử hồi quy cuối, người dùng Run backend mới và báo ApplicationContext failure (PID 19928); cổng 8888 được xác nhận vẫn do JAR triển khai PID 14600 giữ, trong khi Run configuration yêu cầu cùng cổng. Đã kiểm tra DB/JWT/SMTP/OTP/feature flag đầy đủ, dừng đúng PID 14600 qua helper kiểm tra identity và xác nhận cổng trống; không sửa DB hoặc dừng process IDE khác. Người dùng Run lại thành công; tại handoff, IntelliJ PID 9416 chạy port 8888 với health UP và Flyway V11. Người dùng có thể Run lại với PID khác; lúc chẩn đoán lỗi đăng ký, PID là 18016 và health vẫn UP. Evidence `ide-handoff.json`; hướng dẫn/helper ở [RUN_GUIDE_WINDOWS](../RUN_GUIDE_WINDOWS.md). Không tự mở thêm backend giữ 8888 sau handoff.

Sau lượt A, operator trả lời "Cả khôi phục và đổi mật khẩu đều thành công", rồi xác nhận đã thao tác và thấy thông báo thành công. Lần quan sát đầu còn ở bước gửi OTP nên dữ liệu chưa đổi; quan sát sau đó khớp kết quả: vẫn 5 users, đúng một user fingerprint thay đổi và bốn users còn lại giữ nguyên; không tạo/xóa user. Sessions tăng 40→42, không xóa dòng cũ; hai dòng có sẵn và hai dòng mới đã bị revoke tại thời điểm audit cuối, đều thuộc đúng owner đang thử. Reset state đã được tiêu thụ, còn 0 request/grant. Đây là số liệu tại một thời điểm, không suy ra mỗi phiên bị revoke bởi thao tác reset, change hay logout nào. `operator-acceptance.json` lưu tổng số/booleans, không lưu OTP/password/bearer.

Emulator đã đổi kết nối 5554→5556 và có lượt cài từ Android Studio đồng thời, gây một lỗi INSTALL_FAILED_DUPLICATE_PACKAGE. Đã đợi lượt cài kết thúc, cài universal APK bằng --no-streaming và xác minh readback hash. Build IDE x86_64 có cả hai routes Task 17–18, process Flutter Run chỉ định API_BASE_URL=http://10.0.2.2:8888/api/v1. Hash khác vì artifact/ABI khác; không coi hash khác là bằng chứng UI cũ. Các lần ADB offline được kiểm tra/kết nối lại, không wipe/uninstall/clear-data hoặc dừng phiên Flutter của người dùng.

## Phase A — gate trước Phase B

### Sửa lỗi hồi quy đăng ký sau triển khai

Operator báo nhận OTP nhưng Register vẫn chờ, sau đó hiện "Hết thời gian chờ máy chủ" và không mở màn OTP. Backend UP, pending có OTP HMAC, không còn transaction giữ khóa; VM Flutter không pause, controller đã bỏ busy nhưng có lỗi và chưa nhận challenge. Luồng đăng ký Task 16 gửi SMTP đồng bộ trước khi trả receipt; thời hạn HTTP chung 15 giây có thể hết trước response dù email đã được gửi.

Đã thêm override timeout ở ApiClient.post và dùng 45 giây chỉ cho AuthApiRepository.register/resendRegistrationOtp. Login/verify và các request khác vẫn mặc định 15 giây. Form có thông báo đang gửi, khóa submit trùng; hard timeout dừng loading và hướng dẫn chờ yêu cầu cũ hết hạn 5 phút nếu đã nhận mail nhưng mất receipt. Late response sau hard timeout không điều hướng hoặc tạo challenge trên client. Màn OTP dùng nội dung có điều kiện và thêm lối "Đã có tài khoản? Đăng nhập" cho mọi email. Server vẫn chặn duplicate, giữ response trung tính và bảo vệ capability của pending request; không đưa trạng thái tồn tại tài khoản ra public API.

Sáu file code/test của lượt sửa: `mobile/lib/core/network/api_client.dart`; dưới `mobile/lib/features/auth/`: `data/repositories/auth_api_repository.dart`, `presentation/controllers/registration_controller.dart`, `presentation/screens/register_screen.dart`, `presentation/screens/registration_otp_screen.dart`; và `mobile/test/auth_registration_test.dart`. Không sửa backend, schema, API contract, SMTP config, package hay secrets trong lượt sửa này. Snapshot trước sửa ở `mobile/build/task1718-registration-before` bị gitignore.

Test tái hiện response trễ 20 giây FAIL trên code cũ (busy đã false vì deadline 15 giây), log `mobile/build/task1718-registration-red.log`. Sau sửa, 21 registration tests PASS, gồm bốn test mới: response trễ mở OTP; hard deadline 45 giây giải phóng loading/không nhận late receipt; resend trễ; HTTP khác vẫn timeout 15 giây. Một lượt đầu bị lỗi compile do Semantics không có const constructor; đã sửa rồi chạy lại PASS, không suppress hoặc đổi assertions để bỏ lỗi. **Full Flutter 233 PASS** (229 cũ + 4 mới); **flutter analyze: 0 errors/0 warnings/18 infos có sẵn, exit 1**; debug APK API 8888 **build PASS**. Logs: `task1718-registration-fixed.log`, `task1718-registration-full.log`, `task1718-registration-analyze.log`, `task1718-registration-apk.log` dưới mobile/build. Bộ backend trước đó không chạy lại cho lượt sửa chỉ có Flutter này.

Người dùng đổi AVD sang **Pixel_9_Pro**, emulator-5556. APK mới `mobile/build/task1718-registration-timeout-app-debug.apk` đã cài --no-streaming -r Success, giữ dữ liệu, kiểm tra SHA-256 trên thiết bị khớp `A496D9CB706FA34DC792A2CCD5F37B17486C000DA3879B5394E763045AEB4F64`; MainActivity mở thành công. Kernel APK có timeout override, hướng dẫn mới và API 8888. Evidence `registration-fix-state.json`, `registration-apk-proof.json` trong backend/target/task1718. Build vẫn có cảnh báo hỗ trợ tương lai của Gradle 8.14.3/AGP 8.11.1/Kotlin 2.3.10; không nâng các dependency ngoài task. Manual retest sau đó đã PASS theo phần nghiệm thu dưới; không suy ra PASS inbox từ test hoặc build APK.

### Nghiệm thu Android cuối cùng

Sau một báo cáo lặp lại việc vẫn ở Register, đã kiểm tra backend UP, package config Flutter đúng workspace và class repository đang chạy có timeout override. Khi được yêu cầu giữ màn để xem lỗi, operator thử lại và xác nhận đã mở được màn OTP. Lượt đối chiếu này không sửa thêm production code hay tăng timeout lần nữa; không thu được thông báo lỗi cụ thể của lần lặp trước nên không gán thêm nguyên nhân chưa được xác minh.

Operator tiếp tục OTP mới nhất → login B với Ghi nhớ đăng nhập → tắt/mở app → logout B → login A bằng mật khẩu mới và xác nhận **"Đã thử đủ và mọi bước đều đúng"**. Đăng ký OTP/Gmail, khôi phục phiên qua restart và dữ liệu đúng account được ghi PASS theo thao tác operator. Không chụp/dump UI hoặc đọc input/secure storage khi người dùng nhập mã và mật khẩu.

Audit cuối: users **5→6**, đúng **một USER/ACTIVE mới**; pending registration gắn với user mới còn **0**. B có **một session row** và row này đã revoke sau logout; tổng sessions **47**, toàn bộ 40 rows trước V11 vẫn còn. Không xóa account cũ. So với backup trước migration, ba user cũ khớp toàn bộ fingerprint; hai user cũ chỉ đổi **password_hash/updated_at**. Đã đọc/so sánh backup cục bộ ở chế độ read-only để xác nhận email, ID, role, status, display name, bio, avatar và created_at của cả năm user cũ giữ nguyên; không restore hoặc in giá trị cá nhân. Không dùng giả định chỉ một user được thử đổi mật khẩu để đánh giá sai dữ liệu thực tế. Flyway vẫn **V11**, health **UP**.

Evidence: `final-registration-acceptance.json`, `legacy-column-audit.json`, `registration-fix-state.json` trong backend/target/task1718. Lượt xác nhận cuối chỉ cập nhật báo cáo/ADR/auth README; production source giữ nguyên bản đã chạy **233 Flutter tests PASS** và analyze **0 errors/0 warnings/18 infos**, nên không lặp lại build/test không cần thiết. Task kết thúc ở 17–18 trên dev.

| Lượt kiểm tra thực tế | Kết quả |
|---|---|
| H2 focused + Task 16 regression | 41 PASS: recovery 15 + registration 15 + adapter 5 + AuthFlow 3 + Session Safety 3 |
| MySQL 8.4.13/3308 schema riêng, Hibernate validate + Flyway | 43 PASS: thêm recovery SMTP adapter 2 vào cùng bộ 41 |
| MySQL V10→V11 fixture legacy user/session | 1 PASS, giữ password hash/role/status/token hash/revoked state và 11 history rows |
| Flutter recovery + Task 16 registration/auth UI | 30 PASS: 13 recovery + 17 Task 16 |
| Inbox/reset Android thật | PASS sau deployment: operator xác nhận Gmail OTP/reset/relogin, backend ghi nhận account/session thay đổi và reset state được tiêu thụ |

Backend bao phủ unknown/inactive neutrality, không tạo user, leading zero, năm lần sai, expiry, resend/collision/cooldown/quota, SMTP fail, purpose separation, grant expiry/replay/concurrent consumption, identity A/B và JWT cũ bị server từ chối sau reset. Flutter bao phủ flow ba bước, grant gate/expiry/disposal, duplicate/network/503/Retry-After, eye/confirm validation, public route, local session cleanup, width 360/430/900 và keyboard 0/300 ở text 130%.

Lượt Flutter đầu có hai lỗi ở test harness (response tiếng Việt thiếu charset UTF-8; finder chạm tiêu đề trùng tên thay vì nút). Đã sửa harness và chạy lại 30 PASS; không nới assertion/đổi snapshot. Phase B chỉ bắt đầu sau các gate tự động trên PASS, không có P0/P1 failure chưa xử lý. Lúc đó inbox thủ công chưa chạy; sau duyệt/deploy operator đã xác nhận thành công như phần triển khai trên.

Logs bị gitignore: `backend/target/task1718/phase-a-h2.log`, `phase-a-h2-reports/`, `phase-a-migration-mysql.log`, `phase-a-mysql.log`, `phase-a-mysql-reports/`; `mobile/build/task1718-phase-a-flutter-final.log`.

## API thực và quyền

| POST /api/v1/auth/password | Quyền/input | Kết quả |
|---|---|---|
| /forgot | Anonymous, email | 202 neutral receipt: requestId/serverTime/expiresAt/resendAvailableAt/message; không trả email account |
| /forgot/resend | Anonymous, requestId | 202 queued acceptance; cooldown/quota 429 + Retry-After |
| /forgot/verify | Anonymous, requestId + otp | 200 resetToken opaque + serverTime/expiresAt; không phải JWT |
| /reset | Anonymous, resetToken + newPassword | 204; atomically consume grant/reset state + update hash + revoke mọi session cũ của owner |
| /change | JWT/principal, currentPassword + newPassword | 204; xác minh current password, cùng policy hash/revocation, yêu cầu Login lại |

Sai mật khẩu hiện tại là 400, giữ session/hash và input để retry; JWT thiếu/sai/hết hạn/đã revoke là 401 ở /change. /auth/me giữ hành vi legacy 403 cho token invalid. Không dùng userId từ body. Mật khẩu mới ít nhất 8 ký tự và tối đa 72 byte UTF-8, không trùng mật khẩu hiện tại; dùng lại PasswordEncoder của Task 16. Verify/reset recheck trạng thái ACTIVE và HMAC đúng mailbox hiện tại: lookup accent-insensitive không được cấp quyền reset cho mailbox alias; thay email sau verify cũng làm grant cũ không hợp lệ.

## Phase B và hồi quy trước sửa timeout đăng ký

| Kiểm tra | Kết quả thực tế |
|---|---|
| Phase B riêng trên H2 (lock timeout 15s) | 11 PASS |
| Phase B riêng trên MySQL 8.4 | 11 PASS |
| Flutter Phase B + Settings | 26 PASS: 14 mới + 12 Settings |
| Full backend H2 trước ba ca mailbox-binding cuối | 123 discovered: 118 PASS, 5 SKIP, 0 failure/error |
| H2 bổ sung mailbox-binding/config unavailable trên source cuối | 22 PASS: recovery 19 + availability 3 |
| Auth cuối trên MySQL 8.4 schema mới, Flyway + ddl validate | 61 PASS, package PASS: recovery 19 + change 11 + recovery adapter 2 + availability 3 + registration 15 + adapter 5 + AuthFlow 3 + Session Safety 3 |
| Cùng bộ auth trên MariaDB 10.11.16 schema riêng | 61 PASS |
| V10→V11 trên MariaDB cùng engine chính | 1 PASS, bảo toàn user/session fixture và history |
| Full Flutter | 229 PASS (202 regression + 13 recovery + 14 change) |
| Flutter source cuối + Task 15/16 + capture | 64 PASS, gồm 8 capture và các case đã có; không cộng trùng thành 293 |
| flutter analyze cuối | 0 errors, 0 warnings, 18 infos có sẵn; exit 1, không báo analyze clean |
| Debug APK DATA_MODE=api, API 8888 | Build PASS; sau duyệt đã cài nâng cấp lên emulator chính |
| HTTP loopback thật, JAR default profile/MySQL riêng | 16 checks PASS; hai account fixture thật trong MySQL, không runtime mock |
| JAR Task 16 rollback trên schema test đã có V11 | Startup + health UP PASS; không restore/drop/edit history |
| OpenAPI YAML | SnakeYAML parse PASS; 5 password paths, response structure và local refs hợp lệ |
| Hai luồng chính trên Android/Gmail sau deploy | PASS theo operator và owner/session audit; hồi quy manual hai account/registration/remember được tách riêng |

Năm H2 skips: hai migration tests có điều kiện (Task 16 và Task 17–18); ba MySQL-only concurrency cases của Blocking/Friend Request/Friends Management. Không ghi chúng PASS trên H2. Các lần chạy không cộng trùng; full H2 là lượt trước mailbox hardening, rồi H2 focused/MySQL/MariaDB auth được chạy trên source cuối.

Phase B kiểm tra current đúng/sai, weak/equal/oversized/missing fields, expired/forged/revoked/missing JWT, owner A/B, xóa reset grant khi change, giữ grant khi change sai, nhiều session bị revoke, concurrent change và race login/reset. Test race giữ authentication sau khi password đã khớp: reset phải chờ user lock; login JWT đó sau reset bị server từ chối. SMTP chậm được chặn bằng latch trong test: duplicate public request vẫn trả được, chứng minh không giữ row lock qua SMTP.

HTTP thật dùng JAR có SMTP adapter/config thực, profile default, seed OFF và DB `cirvia_task1718_mysql_http_*` trên 3308. Chỉ copy hai user fixture có email `change-*@cirvia.test` từ schema automated test. Login A/B, change A, từ chối old bearer/old password, new password login, B không bị ảnh hưởng, normal JWT không làm reset grant, unknown neutral/no account creation, logout đều PASS. Chỉ gọi forgot cho email **không tồn tại**; đây không phải test Gmail inbox và không gửi mã đến email fixture. API chính 8888 không bị thay thế để chạy các bước này.

Lượt final MySQL đầu dùng lại schema Phase A nên hai fixture email cố định trong AuthFlow trùng dữ liệu cũ (1 failure/1 error). Đã tạo schema test mới và chạy lại đủ 61 PASS; không drop/reset DB hoặc sửa assertion. H2 concurrency đầu gặp default lock timeout 2s trong critical section BCrypt; chạy lại cùng assertions với H2 15s PASS và MySQL/MariaDB PASS. Không hạ BCrypt cost. Preview đầu thiếu font ở test harness; đã nạp Roboto/MaterialIcons và render lại, không chỉnh raster/snapshot để vượt test.

Logs cuối: `backend/target/task1718/full-h2-results.json`, `full-h2-reports/`, `phase-a-mailbox-h2.log`, `mailbox-h2-reports/`, `auth-final-mysql-r2.log`, `auth-final-mysql-reports/`, `migration-mariadb.log`, `auth-final-mariadb.log`, `http-results.json`, `rollback-startup.json`; Flutter: `mobile/build/task1718-flutter-full.log`, `task1718-previews-final.log`, `task1718-analyze-final.log`, `task1718-apk-build.log`.

## Flutter screens, components và ảnh

- LoginScreen: bật entry Quên mật khẩu; clear password controller khi dispose. Giữ UI/Remember Me Task 16.
- ForgotPasswordScreen: một route với ba bước Email/OTP/New password; chỉ chuyển bước sau API success, không đưa grant vào named-route args/storage. Back/edit/dispose bỏ dữ liệu nhạy cảm.
- ChangePasswordScreen: ba field với eye độc lập, next/next/done keyboard, confirm validation; success dùng global session redirect hiện có để tránh hai lượt điều hướng.
- AuthOtpField dùng chung với RegistrationOtpScreen. AuthPasswordField giữ default hiện có, thêm validator password mới và optional keyboard action. AuthLayout/AppButton/AppTextField/AppTheme giữ nguyên.
- SettingsScreen: thêm một tile Đổi mật khẩu dưới Bảo mật tài khoản; các mục Task 15 còn lại giữ nguyên.

**Tám ảnh dưới đây là widget-test preview với fixture, không phải screencap Android hoặc bằng chứng Gmail thật.** Đã xem ảnh sau khi nạp font/icon đúng; ảnh không chứa password/OTP/grant thật. Layout tests kiểm tra 360/430/900dp, keyboard 0/300, text 130%; không phát hiện overflow. Lượt preview trước duyệt chưa có device online. Sau duyệt đã mở lại emulator/cài APK; bằng chứng inbox/Android là xác nhận operator và audit riêng, không suy ra từ ảnh preview.

| Form | 360dp | 430dp |
|---|---|---|
| Quên mật khẩu | [Preview](assets/task17-18-password/forgot-widget-360.png) | [Preview](assets/task17-18-password/forgot-widget-430.png) |
| OTP recovery | [Preview](assets/task17-18-password/recovery-otp-widget-360.png) | [Preview](assets/task17-18-password/recovery-otp-widget-430.png) |
| Đặt lại mật khẩu | [Preview](assets/task17-18-password/reset-widget-360.png) | [Preview](assets/task17-18-password/reset-widget-430.png) |
| Đổi mật khẩu | [Preview](assets/task17-18-password/change-widget-360.png) | [Preview](assets/task17-18-password/change-widget-430.png) |

## Backup, rollback và approval gate

Đã tạo dump chính bằng `mysqldump --single-transaction --routines --triggers`, **32.222 byte**, cùng snapshot riêng cho 5 users/40 session rows trước V11. Backup ban đầu ở `backup-state.json`; backup mới ngay trước apply sau phê duyệt và checksum ở `approved-deployment-state.json`, cùng thư mục `backend/target/task1718`. Dữ liệu/hash riêng bị gitignore và không được in ra. Toàn bộ user/session fingerprints khớp ngay sau migration.

Rollback artifacts: `backend/target/task1718/rollback/task16-backend.jar` (khớp hash backend Task 16), `mobile/build/task1718-before-app-debug.apk` (đã kiểm tra kernel có Task 16 OTP UI/API 8888, không có route Task 17). APK hiện có khác hash ghi ở report Task 16 cũ nên không tuyên bố đây là bản copy byte-identical APK từng cài; marker/code và hash hiện tại được giữ riêng. JAR cũ đã được thử startup thành công trên V11 test. APK rollback chưa reinstall trong task này. Artifact mới: `backend/target/cirvia-backend-0.0.1-SNAPSHOT.jar`, `mobile/build/task1718-after-app-debug.apk`; build output bị gitignore.

Đã thực hiện sau duyệt: backup/fingerprint → chuyển nguyên byte V11 vào active migration → retest isolated migration/package → Flyway apply → đối chiếu account/session không đổi → bật PASSWORD_RECOVERY_ENABLED cùng backend/APK tương thích → operator xác nhận hai luồng chính và đối chiếu owner/session. Rollback ứng dụng dùng artifact cũ và giữ bảng additive/history/password mới/session revocations; không tự restore SQL, drop bảng, repair hoặc sửa migration đã áp dụng. Restore backup cần phê duyệt/bảo trì riêng vì có thể mất writes mới.

## File đổi và phạm vi

| Vùng | File/thay đổi |
|---|---|
| Backend mới | `auth/password/` (entity/repository/DTO/receipt/grant/service/delivery scheduler/controller), `auth/registration/AuthSendRateLimiter.java` |
| Backend tái sử dụng | AuthService login lock, UserRepository lock-by-email, UserSessionRepository revoke-all, RegistrationService dùng rate limiter, RegistrationMailer/SmtpRegistrationMailer thêm recovery template/config check |
| Wiring/config | SecurityConfig đúng bốn public POST + authenticated change/401; application.yml, .env.example thêm flag; không thêm dependency |
| Backend tests | PasswordRecoveryIntegration/Mailer/Availability/MigrationMySqlTest, PasswordChangeIntegrationTest; test mail config thêm capture theo purpose và application-test.yml tắt scheduler để điều khiển delivery trong tests |
| Flutter mới | PasswordRecoveryChallenge/Grant, PasswordRepository/PasswordApiRepository, PasswordRecoveryController/ChangePasswordController, ForgotPasswordScreen/ChangePasswordScreen, AuthOtpField |
| Flutter tích hợp | ApiClient anonymous paths, AuthController cleanup sau password update, ServiceLocator, AppRouter/CirviaApp, Login/RegistrationOtp/AuthPasswordField, Settings và settings test |
| Flutter tests | password_recovery_test.dart, change_password_test.dart; mock chỉ trong test sources |
| Contract/docs | OpenAPI 5 routes/3 schemas; ADR 0016, report này, auth/settings/migration READMEs, RUN_GUIDE_WINDOWS/GMAIL_SMTP_WINDOWS, 8 preview PNG và V11 đã duyệt trong active migrations |

Diff riêng Task 17–18 sau lượt sửa hồi quy so với manifest trước task: **59 file văn bản (32 sửa/27 mới), 8 PNG mới, không xóa file baseline**. V11 mới nằm trong active migrations. Danh sách ở `backend/target/task1718/final-diff.json`; numstat so với source copy trước task ở `task-diff-numstat.json`. Tám tài liệu/README không có local link hỏng; toàn bộ file Task 17–18 không có trailing whitespace, git diff --check theo phạm vi task exit 0; 0 file staged. Toàn repository git diff --check exit 2 do dòng trắng EOF đã có trước task tại `project/prompts/MOBILE-UI.md:58`; hash file này khớp baseline, không sửa prompt ngoài nhiệm vụ để làm check xanh. Không stage/commit/push; không đưa JAR/APK/backup/secret/runtime uploads vào Git. Các thay đổi Tasks 07–16 được giữ lại. Không sửa Vue, Profile/Feed/PostCard/Friends/Blocking/Notifications production, migration cũ, package/lockfile, CI hoặc rule/guard.

Lúc chốt nghiệm thu có thêm file `project/prompts/mobile/community/20-auth-security-performance-addendum.md` do bên ngoài lượt triển khai này tạo. Giữ nguyên file và loại khỏi thống kê diff Task 17–18; chưa đọc/triển khai Task 20.

Audit trước duyệt ở `main-preservation.json` ghi V10/5 users/40 sessions. Audit sau deploy ở `approved-main-preservation.json` xác nhận **V11 đã áp dụng**, toàn bộ 5 users/40 sessions không đổi ngay sau migration và API 8888 UP. API test 18080 và MySQL test 3308 vẫn dừng; toàn bộ schema/test data được giữ lại, không cleanup/drop. V11 hiện ở active và APK mới đã cài. Reset/change sau đó sẽ thay password hash và revoke session đúng nghiệp vụ; không áp dụng tiêu chí fingerprints không đổi cho những thao tác này.

## Commands và phần chưa chạy

Maven trên máy được lấy từ Maven wrapper cache 3.9.9, dùng `-o -q -l target/task1718/<log>.log`; không dùng clean vì target giữ backup và DB test.

```powershell
# H2 full (sau đó focused recovery/availability chạy lại trên source cuối)
mvn -o -q -l target/task1718/full-h2.log test '-Dspring.datasource.url=jdbc:h2:mem:cirviatest;DB_CLOSE_DELAY=-1;MODE=MySQL;LOCK_TIMEOUT=15000' -Dspring.test.mockmvc.print=NONE -Dlogging.level.org.springframework.web=WARN -Dlogging.level.org.hibernate.SQL=INFO
mvn -o -q -l target/task1718/phase-a-mailbox-h2.log test -Dtest=PasswordRecoveryIntegrationTest,PasswordRecoveryAvailabilityTest '-Dspring.datasource.url=jdbc:h2:mem:cirviatest;DB_CLOSE_DELAY=-1;MODE=MySQL;LOCK_TIMEOUT=15000' -Ddebug=false -Dspring.test.mockmvc.print=NONE

# Isolated migration: TASK1718_MYSQL_URL phải có prefix cirvia_task1718_ và port test được guard.
mvn -o -q -l target/task1718/phase-a-migration-mysql.log test -Dtest=PasswordRecoveryMigrationMySqlTest

# MySQL/MariaDB focused run: SPRING_DATASOURCE_URL là schema test riêng;
# Trước duyệt dùng thêm classpath:db/proposed; sau deploy chỉ dùng classpath:db/migration.
mvn -o -q -l target/task1718/auth-final-mysql-r2.log package -Dtest=PasswordRecoveryIntegrationTest,PasswordRecoveryMailerTest,PasswordRecoveryAvailabilityTest,PasswordChangeIntegrationTest,EmailOtpRegistrationIntegrationTest,RegistrationAdapterTest,AuthFlowTest,AccountSessionSafetyIntegrationTest -Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver -Dspring.jpa.hibernate.ddl-auto=validate -Dspring.jpa.properties.hibernate.dialect= -Dspring.flyway.enabled=true -Dapp.bootstrap.seed-demo=true -Ddebug=false -Dspring.test.mockmvc.print=NONE

# Từ mobile
flutter test --no-pub --reporter expanded
flutter test --no-pub --reporter expanded --dart-define=CAPTURE_PASSWORD_PREVIEWS=true test/password_recovery_test.dart test/change_password_test.dart test/auth_registration_test.dart test/settings_screen_test.dart
flutter analyze --no-pub
flutter build apk --debug --no-pub --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1
```

Các command exact theo engine, flags log và schema được lưu trong log/evidence ở trên; MariaDB dùng cùng focused list với goal test, còn package được build trong lượt MySQL. HTTP helper/launcher local chỉ dùng port 18080 và guard schema test, không nạp test profile/adapter.

- **P0/P1:** các automated/HTTP/deployment checks đã hoàn tất không còn failure; hai luồng password và manual registration/Gmail/remember-me/switch cuối cùng đã PASS theo operator và audit backend. Báo cáo lặp trước lượt thành công không có thông báo lỗi cụ thể để xác định thêm nguyên nhân; không tuyên bố đã sửa một lỗi production khác trong lượt đối chiếu cuối.
- **NOT RUN/ngoài phạm vi nghiệm thu dev:** release/production/thiết bị vật lý. Manual hai account, register OTP inbox, remember-me và chuyển về A đã có xác nhận riêng sau Task 17–18, không lấy kết quả Task 16 cũ thay thế.
- **P2/giới hạn:** 18 analyzer infos cũ; whitespace EOF có sẵn ngoài phạm vi task làm global git diff --check exit 2; SMTP/DB commit không atomic và crash sau claim có thể cần resend; fixed-window/peer-IP limits giữ policy đã mô tả; grant ở memory nên interrupted flow cần xác thực lại, không tự khôi phục quyền reset. Không lưu password nên không có credential plaintext cần migrate; clear secure session, private caches/input và cancel autofill. Không triển khai Task 20.

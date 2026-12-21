# D8 — Auth UI Redesign

## Phạm vi và kết quả

D8 chỉ đổi presentation xác thực và thêm hai token màu còn thiếu. Giữ controller, repository, API, JWT/session, router, SMTP, OTP/rate limit, database/Flyway và D1–D7. Không Google Sign-In hoặc task tiếp theo.

| Yêu cầu | Kết quả |
| --- | --- |
| Login: logo giữa, subtitle/heading đúng D8, field trắng, CTA xanh, remember + forgot | PASS — Android 360/393/430dp, test chữ 100/200% và keyboard 0/280dp. |
| Register: cùng logo, heading mới, 4 field thật, mắt riêng, CTA `Đăng ký` | PASS — UI/validation và hồi quy register → OTP. Giữ trường `Tên hiển thị` đúng semantics/model hiện tại thay vì đổi thành họ tên pháp lý. |
| Logo C ba người + chỉ `irvia`, dùng đúng D1 | PASS — reuse nguyên `CirviaWordmark`/asset, chỉ scale cả nhóm lên 54dp và căn giữa. Widget/logo D1 không đổi hash. |
| OTP 6 ô bằng nhau, focus xanh, numeric/paste/edit/autofill | PASS widget tests: một TextFormField thật, 6 cell trình bày; không có auto-submit mới. Native màn OTP đăng ký 430dp đã chụp khi 6 ô trống, focus xanh; người dùng báo đã nhận OTP Gmail. Xác minh đăng ký không được báo tách riêng khỏi chuỗi thao tác được yêu cầu. |
| Forgot / recovery OTP / Reset cùng theme và API hiện có | PASS widget/controller tests; Forgot native đã chụp. Người dùng báo đặt lại mật khẩu thành công, không có lỗi; sau luồng app thực tế đang ở Home Feed đã đăng nhập. Không chụp được form Reset native vì người dùng đã hoàn tất trước lúc chụp. |
| Không mint ở CTA/link/checkbox/cursor/focus/loading auth | PASS source scan + theme tests/native screenshots. |
| Password eyes, validation, pending/duplicate/timeout/error | PASS suites hiện có, gồm SMTP chậm, timeout và response muộn. |
| Remember-me/session/security/navigation | PASS tests + login/logout thật trên QA; hash các lớp auth/session/API/router được bảo toàn. |
| Không overflow 360/393/430dp, chữ lớn/bàn phím | PASS layout tests cho 6 trạng thái; Login/Register/Forgot có ảnh Android thật cả ba width. |

Tham chiếu: `mobile/assets/branding/login.html`, `register.html`, `OTP.html` có layout D8 đã duyệt. Branding D1 là nguồn ưu tiên: giữ nguyên logo chính thức, không vẽ/generate ảnh mới. Khác biệt có chủ đích: giữ nút Back native ở Register; giữ trường displayName và nội dung bảo mật/expiry/backend message đang có. Không tuyên bố pixel-perfect ở mọi font/device.

## Tệp đổi

| Tệp | Mục đích |
| --- | --- |
| `mobile/lib/features/auth/presentation/screens/login_screen.dart` | Brand D1, heading/spacing/form và remember/forgot cùng hàng; scope xanh cả trạng thái restore. |
| `mobile/lib/features/auth/presentation/screens/register_screen.dart` | Brand, heading/placeholder/CTA, form thoáng; giữ đủ field/validator/flow. |
| `mobile/lib/features/auth/presentation/screens/registration_otp_screen.dart` | Mail tile xanh nhạt giữa trang, heading D8, resend trước CTA, giữ challenge/cooldown thật. |
| `mobile/lib/features/auth/presentation/screens/forgot_password_screen.dart` | Theme/icon và ba bước email/code/password đồng nhất; giữ controller và reset navigation. |
| `mobile/lib/features/auth/presentation/widgets/auth_layout.dart` | Opt-in auth theme, brand wrapper mỏng dùng D1, heading/icon dùng chung. D7 dùng mặc định không opt-in. |
| `mobile/lib/features/auth/presentation/widgets/auth_scope.dart` | Theme cục bộ auth: xanh #2563EB, border #CBD5E1, error #DC2626, CTA 48dp/radius12. |
| `mobile/lib/features/auth/presentation/widgets/auth_otp_field.dart` | Một input thật với 6 cell, focus/paste/edit/numeric và lỗi inline; không thay xác minh OTP. |
| `mobile/lib/shared/theme/community_theme.dart` | Chỉ thêm `inputBorderColor`, `destructiveColor`; không đổi giá trị token cũ. |
| `mobile/test/auth_registration_test.dart` | Cập nhật nhãn CTA/guidance được duyệt, giữ các assertions nghiệp vụ. |
| `mobile/test/d8_auth_ui_test.dart` | Responsive, brand centering, OTP editing; ảnh preview fixture có nhãn riêng. |

[10 tệp code/test và hash](assets/d8/changed-files.json). [Hash phạm vi được bảo vệ](assets/d8/protected-scope-verification.json): D1 wordmark/asset, Change Password D7, controllers, ApiClient, SessionManager, router, pubspec/lock và V12 đều không đổi.

## Kiểm thử thực sự đã chạy

- `dart format` các tệp Dart đã đổi: PASS.
- `flutter analyze --no-pub`: 0 errors, 0 warnings, 6 infos cũ ngoài D8 (5 report modal, 1 post_controller_test); exit 1 do infos.
- `flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=CAPTURE_D8_PREVIEWS=true test/auth_registration_test.dart test/auth_session_test.dart test/password_recovery_test.dart test/change_password_test.dart test/d1_home_branding_test.dart test/d7_settings_layout_test.dart test/d8_auth_ui_test.dart`: **108 PASS**, exit 0. Trong đó 9 cases chỉ xuất preview widget fixture; không coi chúng là kiểm chứng Gmail/native.
- `git diff --check` trên các file D8: PASS.
- Android thật trên emulator-5554, Spring/MySQL QA 18081/3308: [baseline 430dp](assets/d8/before430-checks.json), [360dp](assets/d8/after360-checks.json), [393dp](assets/d8/after393-checks.json), [430dp](assets/d8/after430-checks.json) đều PASS. Gồm logo Login/Register, validation, mắt mật khẩu, login sai, login tài khoản A thật và logout về Login mới.

MySQL QA chưa chạy sau lần ngắt nên lượt baseline đầu không login được; [kết quả thất bại](assets/d8/attempt-1-before430-checks.json) được giữ. Chỉ khởi động lại datadir test có sẵn, xác nhận Flyway V12, không import/reseed/migrate DB. Không tự gửi email hoặc tạo tài khoản disposable trong automation; người dùng đã đồng ý tự thử Gmail thật.

## Ảnh thực tế và đối chiếu brand

| Màn | Trước | Sau |
| --- | --- | --- |
| Login 430dp | [Trước](assets/d8/before-login-430.png) | [Sau](assets/d8/after-login-430.png), [lỗi thật, đã xóa input](assets/d8/after-login-error-430.png) |
| Register 430dp | [Trước](assets/d8/before-register-430.png) | [Sau](assets/d8/after-register-430.png), [validation](assets/d8/after-register-validation-430.png) |
| Forgot 430dp | [Trước](assets/d8/before-forgot-430.png) | [Sau](assets/d8/after-forgot-430.png) |
| 360dp | — | [Login](assets/d8/after-login-360.png), [Register](assets/d8/after-register-360.png), [Forgot](assets/d8/after-forgot-360.png) |
| 393dp | — | [Login](assets/d8/after-login-393.png), [Register](assets/d8/after-register-393.png), [Forgot](assets/d8/after-forgot-393.png) |
| OTP / Reset preview fixture | [OTP cũ, widget fixture](assets/task16-email-otp-auth/otp-widget-test-360.png), [Reset cũ, widget fixture](assets/task17-18-password/reset-widget-360.png) | [OTP đăng ký](assets/d8/after-widget-registration-otp-360.png), [OTP recovery](assets/d8/after-widget-recovery-otp-360.png), [Reset](assets/d8/after-widget-reset-360.png) |
| OTP đăng ký Gmail thật, APK thường, Pixel 10 Pro 430dp | — | [6 ô trống, focus xanh, không lộ mã](assets/d8/after-native-registration-otp-430.png) |

[Đối chiếu Home D1 / Login / Register cạnh nhau](assets/d8/brand-comparison.html), dùng ba ảnh Flutter Android thật. Các preview có chữ `widget` dùng fixture trong test và chưa thay thế bằng chứng OTP Gmail/native. Không đưa mã OTP/password vào ảnh báo cáo.

Ảnh bổ sung từ **APK thường đã cài**: [Login](assets/d8/after-normal-login-430.png), [Register](assets/d8/after-normal-register-430.png). AVD thực tế hiện là **Pixel_10_Pro**, serial emulator-5554; tên Medium Phone nhắc trong lời hướng dẫn đầu tiên là nhãn cũ, đã sửa sau khi đọc `adb emu avd name`. [Thiết bị](assets/d8/manual-device.json). Hai lần chụp theo xác nhận OTP ban đầu vẫn cho thấy Login nên không dùng làm bằng chứng OTP. Sau đó đã chụp đúng màn OTP thật, sáu ô trống, trong luồng Gmail của người dùng.

## Bàn giao và giới hạn bằng chứng

- APK thường **PASS**: `flutter build apk --debug --no-pub --target-platform=android-x64 --target=lib/main.dart --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1`, exit 0, Gradle 76.6 giây. Đã cài `vn.cirvia.cirvia_mobile` và đối chiếu SHA256 với base.apk trên emulator: khớp. [Bằng chứng](assets/d8/normal-apk-verification.json). File bàn giao: `mobile/build/app/outputs/flutter-apk/app-debug.apk`.
- Đã chụp OTP đăng ký thật và người dùng báo đã nhận mã. Sau yêu cầu tiếp tục đăng ký/đăng nhập rồi khôi phục, người dùng xác nhận: “đã đặt lại mật khẩu thành công và không có lỗi gì”. App thực tế sau đó ở Home Feed đã đăng nhập. Không suy diễn ảnh Home thành ảnh form Reset hoặc một audit backend riêng cho xác minh đăng ký. [Ghi nhận thủ công](assets/d8/manual-gmail-verification.json).
- Backend chính 8888 đã kiểm tra health UP; không khởi động lại backend chính hoặc sửa cấu hình mail. [Runtime](assets/d8/runtime-verification.json).
- API/MySQL QA do agent khởi chạy đã được dừng sau automation để trả RAM; không xóa schema hoặc dữ liệu. Pixel 10 Pro đã trả về kích thước/density vật lý ban đầu, giữ phiên và app hiện tại.
- Giới hạn: không có ảnh form Reset native vì thao tác đã hoàn tất; ảnh Reset hiện có là Flutter widget fixture và được ghi nhãn rõ. OTP/Reset responsive tại ba width được kiểm tra bằng widget tests; ảnh OTP Gmail thật ở 430dp. Chưa kiểm thử điện thoại vật lý. Không chạy Maven vì không sửa backend.

Triển khai D8 đã bàn giao; kiểm thử tự động và kiểm thử thủ công được ghi theo đúng nguồn bằng chứng ở trên. Không làm task tiếp theo.

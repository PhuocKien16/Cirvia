# D7 — Settings & Account Management

Phạm vi: Flutter presentation D7. Giữ nguyên backend, database/Flyway, API, controller/repository, JWT/session, router, package/lockfile và D1–D6A. Không triển khai D8.

## Thiết kế và chức năng

| Tiêu chí D7 | Kết quả |
| --- | --- |
| Header back + `Cài đặt`, nền #F8FAFC | PASS — Android 360/393/430dp. |
| User card trắng, viền nhẹ, avatar 54dp, tên thật, subtitle và chevron | PASS — dùng currentUser, ProfileAvatar khi có ảnh, fallback icon xanh; mở Edit Profile hiện có. |
| Ba nhãn TÀI KHOẢN / QUYỀN RIÊNG TƯ / ỨNG DỤNG | PASS. |
| Card nhóm trắng bo 16dp, icon tile 38dp #EFF6FF, divider nhẹ | PASS — reuse CommunityPage/CommunityTheme; chỉ scope thêm các màu đỏ/divider D7 chưa có. |
| Thông tin cá nhân / Đổi mật khẩu / Bảo mật tài khoản | PASS — `/edit-profile`, `/change-password`, `/current-session` đang hoạt động. |
| Bạn bè / tài khoản đã chặn | PASS — route D3 và BlockingController hiện có, không đổi quyền. |
| About + footer phiên bản có nguồn | PASS — FLUTTER_BUILD_NAME/NUMBER từ pubspec/build, không hardcode phiên bản. APK/ảnh QA hiện là 0.1.0 (build 1). |
| Logout card trắng viền #FECACA, icon/chữ đỏ #DC2626 | PASS — dialog thật, cancel giữ phiên; confirm dùng AuthController.logout hiện có; Back không mở lại Settings. |
| Đổi mật khẩu: field, focus/eye xanh, loading/error, validation và API cũ | PASS widget/controller tests; native eye/error/session đã thử. Native QA trả 503 do PASSWORD_RECOVERY_ENABLED=false, hiển thị lỗi thật và giữ phiên. Không đổi mật khẩu QA hoặc tài khoản chính. |
| Blocked list thật, loading/empty/error/retry, xác nhận bỏ chặn | PASS tests; native empty/populated, cancel, unblock và GET API đối chiếu tài khoản B biến mất khỏi danh sách. |
| Không mint/teal trong presentation D7 | PASS — scope Theme riêng, không thay theme Login/Register/OTP/Reset. |
| Tên Việt dài, chữ 200%, bàn phím, chạm ≥48dp, cuộn | PASS layout tests 360/393/430dp; Android chụp cả ba width. |
| Không tràn/đè bottom navigation | PASS các lượt layout/native; Settings là subroute có SafeArea và ListView riêng. |
| Không đổi business/backend hoặc view D1–D6A | PASS phạm vi thay đổi. |

`Bảo mật tài khoản` ánh xạ tới màn **phiên hiện tại** đã tồn tại. Màn này vẫn nói rõ không xem/đăng xuất thiết bị khác. Nút `Thông tin tài khoản` được giữ tại màn phiên, nên dữ liệu tài khoản riêng và đường vào cũ không bị bỏ. Không thêm 2FA, lịch sử thiết bị, xóa tài khoản, công tắc giả hoặc API mới.

## Tệp thay đổi

| Đường dẫn | Mục đích |
| --- | --- |
| `mobile/lib/features/settings/presentation/screens/settings_screen.dart` | Bố cục nhóm, summary, route thật, logout card/footer. |
| `mobile/lib/features/settings/presentation/widgets/settings_section.dart` | Tile có icon nền xanh, subtitle, ripple, divider và kích thước thích ứng. |
| `mobile/lib/features/settings/presentation/widgets/account_identity.dart` | Avatar thật/fallback xanh 54dp, tên dài. |
| `mobile/lib/features/settings/presentation/widgets/settings_page.dart` | Scope D7 dùng theme chung, focus/dialog/button/error; không tác động D8. |
| `mobile/lib/features/settings/presentation/screens/account_information_screen.dart` | Áp dụng scope xanh; giữ fetch/error/retry/edit. |
| `mobile/lib/features/settings/presentation/screens/current_session_screen.dart` | Áp dụng scope xanh; giữ kiểm tra phiên, thêm link UI tới account information đã có. |
| `mobile/lib/features/settings/presentation/screens/about_cirvia_screen.dart` | Branding chính thức, scope xanh, chia sẻ nhãn version có nguồn cho footer. |
| `mobile/lib/features/auth/presentation/screens/change_password_screen.dart` | Scope D7 và heading/error đúng màu; giữ validator, controller, dispose và session guard. |
| `mobile/lib/features/blocking/presentation/screens/blocked_users_screen.dart` | Scope xanh, card/empty/error/avatar/tên dài; giữ refresh/pagination/confirm/mutation. |
| `mobile/test/settings_screen_test.dart` | Nhãn/route mới; cuộn kiểm tra đủ 7 hàng tại chữ 200%, thêm 393dp; giữ logout/session regression. |
| `mobile/test/user_blocking_test.dart` | Kiểm tra tên người dùng hiển thị thay vì mã kỹ thuật đã bỏ khỏi UI. |
| `mobile/test/d7_settings_layout_test.dart` | 6 cases width × text scale: password có keyboard inset, blocked tên dài và dialog. |
| `project/docs/reports/d7-settings-account-redesign.md` | Báo cáo D7 và bằng chứng. |

[Danh sách 12 tệp code/test và hash trước/sau](assets/d7/changed-files.json). Incremental diff so với bản đầu D7: SettingsScreen +103/−78, SettingsSection +65/−20, AccountIdentity +16/−5; các màn con chủ yếu đổi scope/theme và format. Không gộp các task cũ chưa commit vào diff D7. Helpers QA chỉ ở thư mục build bị ignore.

## Kiểm tra đã thực hiện

| Lệnh / bằng chứng | Kết quả |
| --- | --- |
| `dart format` 9 tệp presentation và 3 tệp test liên quan | PASS. |
| `flutter analyze --no-pub` trên code cuối | 0 errors, 0 warnings, 6 infos cũ: 5 deprecations trong report modal, 1 prefer_const trong post_controller_test; exit 1 do infos. |
| `flutter test --no-pub --concurrency=1 --reporter expanded test/settings_screen_test.dart test/change_password_test.dart test/user_blocking_test.dart test/d7_settings_layout_test.dart` | **51 PASS**, exit 0. |
| `git diff --check` các đường dẫn D7 | PASS. |
| Android QA trước thay đổi, 430dp | PASS — [checks](assets/d7/before430-checks.json). |
| Android D7 360dp | PASS — [checks](assets/d7/after360-checks.json). |
| Android D7 393dp | PASS — [checks](assets/d7/after393-checks.json). |
| Android D7 430dp + API block/unblock + logout | PASS — [checks](assets/d7/after430-checks.json). |

Ảnh Android dùng APK QA có sẵn và hot restart/reload code D7 qua Flutter, kết nối Spring/MySQL QA cổng 18081 (`cirvia_d6a_qa_20261116_01`). Người dùng A/B là tài khoản test đã có, không hardcode vào UI/runtime repository. Block/unblock dùng API hiện có trên DB QA, không thao tác tài khoản chính. Không rebuild QA, không clean/pub get/nâng dependency.

Lượt 430 đầu bị dừng vì helper đợi CURRENT_PASSWORD_INVALID trong khi backend QA chủ động tắt password management và trả 503. [Bản ghi gián đoạn](assets/d7/attempt-1-after430-status.json) được giữ; lượt sau xác minh đúng lỗi 503 thật, không thay backend hoặc biến lỗi thành thành công. Luồng đổi mật khẩu **thành công trên Android chưa chạy lại trong D7**; success/clear session/duplicate/error đều đạt suite hiện có. Không có thay đổi logic mật khẩu trong D7.

## Ảnh Flutter thực tế

| Màn | Trước | Sau |
| --- | --- | --- |
| Cài đặt 430dp | [Trước](assets/d7/before-settings-top-430.png) | [Sau](assets/d7/after-settings-top-430.png), [logout/footer](assets/d7/after-settings-bottom-430.png) |
| Đổi mật khẩu 430dp | [Trước](assets/d7/before-change-password-430.png) | [Sau](assets/d7/after-change-password-430.png), [lỗi thật, đã xóa nội dung thử](assets/d7/after-change-password-error-430.png) |
| Tài khoản đã chặn 430dp | [Trước](assets/d7/before-blocked-users-430.png) | [Có dữ liệu](assets/d7/after-blocked-populated-430.png), [xác nhận](assets/d7/after-unblock-dialog-430.png), [sau bỏ chặn](assets/d7/after-blocked-after-unblock-430.png) |
| Cài đặt / Password / Blocked 360dp | — | [Cài đặt](assets/d7/after-settings-top-360.png), [Password](assets/d7/after-change-password-360.png), [Blocked](assets/d7/after-blocked-users-360.png) |
| Cài đặt / Password / Blocked 393dp | — | [Cài đặt](assets/d7/after-settings-top-393.png), [Password](assets/d7/after-change-password-393.png), [Blocked](assets/d7/after-blocked-users-393.png) |
| Logout / About / phiên | — | [Dialog](assets/d7/after-logout-dialog-430.png), [About](assets/d7/after-about-430.png), [phiên](assets/d7/after-current-session-430.png) |

Đối chiếu theo cấu trúc, nhãn và mã màu cụ thể của prompt D7. `mobile/assets/branding/setting.html` thực tế chứa trang hội thoại/nội dung D6, không có mẫu Settings D7 tương ứng; không tuyên bố pixel-perfect với một ảnh tham chiếu chưa có. Sai khác có chủ đích: Material icons tương ứng thay cho icon Lucide, user/data/version thật; security chỉ là phiên hiện tại đã hỗ trợ.

## Bàn giao

- APK thường **PASS**: `flutter build apk --debug --no-pub --target-platform=android-x64 --target=lib/main.dart --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1`, exit 0, Gradle 49.8 giây. Đã cài `vn.cirvia.cirvia_mobile` lên emulator-5554 và đối chiếu SHA256 file APK với base.apk trên thiết bị: khớp. [Bằng chứng](assets/d7/normal-apk-verification.json). APK: `mobile/build/app/outputs/flutter-apk/app-debug.apk`.
- Emulator đã về kích thước/density vật lý ban đầu và mở package Cirvia thường. Backend QA do agent chạy đã dừng để trả RAM; DB QA/bằng chứng được giữ. Backend chính 8888 vẫn UP; V12 active/proposed không đổi so với bản đã duyệt. [Kiểm tra runtime](assets/d7/runtime-verification.json).
- Không chạy Maven vì không sửa backend; không chạy lại toàn bộ Flutter suite vì thay đổi chỉ trong D7 và ba nhóm kiểm tra trực tiếp đã đạt.
- Chưa kiểm thử điện thoại vật lý; không báo native password-change success khi môi trường QA đang tắt tính năng đó.
- Không còn lỗi UI overflow được ghi nhận trong các lượt đạt. Không triển khai D8.

D7 COMPLETE — STOP. Await approval before D8.

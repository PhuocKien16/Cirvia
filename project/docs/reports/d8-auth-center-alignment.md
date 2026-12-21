# D8 — sửa trục căn giữa Login / Register / Forgot

Nguyên nhân: `AuthHeading` mặc định dùng `CrossAxisAlignment.start` và `TextAlign.start`; Register không bật `centered`, Forgot chỉ bật cho bước OTP. Login có bản intro chỉnh tay riêng, thiếu khoảng cách cuối giống các heading dùng chung. Logo/icon vốn đã ở giữa nên intro lệch so với chúng.

## Thay đổi

- `mobile/lib/features/auth/presentation/widgets/auth_layout.dart`: `AuthHeading(centered: true)` nhận toàn chiều rộng khả dụng, căn cả Column và từng Text. Thêm cấu hình `formMaxWidth`; mặc định 460dp giữ cho các màn khác, ba màn yêu cầu dùng 440dp.
- `mobile/lib/features/auth/presentation/screens/login_screen.dart`: tái sử dụng heading căn giữa; giữ cỡ mô tả **13dp** từ chỉnh sửa của người dùng; khôi phục gap intro → form 24dp.
- `mobile/lib/features/auth/presentation/screens/register_screen.dart`: bật heading giữa và giới hạn form 440dp; Back vẫn thuộc AppBar riêng.
- `mobile/lib/features/auth/presentation/screens/forgot_password_screen.dart`: căn giữa intro bước email và giữ bước OTP đã căn giữa; form 440dp. Không đổi tiêu đề bước Reset ngoài yêu cầu.
- `mobile/test/d8_auth_centering_test.dart`: 16 cases × 3 màn, gồm SafeArea trái/phải bất đối xứng, 360/393/430/900dp, chữ 100/200%, keyboard 0/280dp; đo tâm Text/logo/icon, nhãn trái và hai mép input/button.

Không thay asset/wordmark D1, controller, repository, validation, route, phiên, OTP/SMTP, backend hoặc database. Các chỉnh sửa trước lượt này được giữ, không khôi phục file về Git HEAD. [Hash bảo vệ phạm vi](assets/d8-center/protected-scope.json).

## Kết quả

- `dart format` 4 file UI + test mới: PASS.
- `flutter test --no-pub --concurrency=1 --reporter expanded test/d8_auth_centering_test.dart test/auth_registration_test.dart test/password_recovery_test.dart test/auth_session_test.dart test/d8_auth_ui_test.dart`: **86 PASS**, exit 0.
- `flutter analyze --no-pub`: 0 errors, 0 warnings; 6 infos cũ ngoài phạm vi (report modal và post_controller_test), exit 1 do infos.
- Android Pixel_10_Pro/emulator-5554, Flutter QA hot restart: cả 3 màn có tâm logo/icon = tâm title = tâm description. Không bù bằng tọa độ/translate hoặc padding lệch.

| Width | Trục và tâm đo được cho cả 3 màn | Bằng chứng |
| --- | --- | --- |
| 360dp | 180.0dp | [JSON](assets/d8-center/checks-360.json) |
| 393dp | 196.5dp | [JSON](assets/d8-center/checks-393.json) |
| 430dp | 215.0dp | [JSON](assets/d8-center/checks-430.json) |

Ảnh trước lấy từ bản D8 đã bàn giao; SHA256 APK đang cài trước lượt sửa khớp bản đó. [Provenance](assets/d8-center/before-provenance.json). Source Login đã có chỉnh tay căn giữa trước lượt này; ảnh trước phản ánh binary D8 đã cài, không giả là ảnh từ source chỉnh tay chưa build.

| Màn 430dp | Trước | Sau |
| --- | --- | --- |
| Login | [Trước](assets/d8/after-login-430.png) | [Sau](assets/d8-center/after-login-430.png) |
| Register | [Trước](assets/d8/after-register-430.png) | [Sau](assets/d8-center/after-register-430.png) |
| Forgot | [Trước](assets/d8/after-forgot-430.png) | [Sau](assets/d8-center/after-forgot-430.png) |

Ảnh khác: [Login 360](assets/d8-center/after-login-360.png), [Register 393](assets/d8-center/after-register-393.png), [Forgot 360](assets/d8-center/after-forgot-360.png). Font lớn/bàn phím/SafeArea lệch kiểm tra bằng widget tests; ảnh native dùng scale mặc định. Không gửi email, tạo tài khoản hoặc chạy lại SMTP trong lượt chỉ sửa căn chỉnh này.

Flutter attach lần đầu lỗi phát hiện VM (`Future already completed`); lần kết nối cổng đã forward bị forward thêm một lần. Đã chuyển sang URI cổng VM gốc trên thiết bị và chụp/đo thành công. Không sửa SDK, dependency hoặc rule để vượt kiểm tra.

APK thường `lib/main.dart`, API dev cổng 8888: build PASS (166,7s), cài cập nhật thành công lên Pixel_10_Pro. Hash SHA256 bản cài khớp APK đã build; đã mở lại app và khôi phục kích thước/density gốc của emulator. [Bằng chứng APK](assets/d8-center/normal-apk-verification.json).

Diff so với source trước lượt sửa: 4 file UI, 307 dòng thêm / 298 dòng bỏ (phần lớn do format lại cây widget), cùng 1 test mới; tái sử dụng `AuthHeading`, `AuthLayout` và wordmark D1. Không có lỗi UI còn ghi nhận trong ma trận đã chạy. Chưa kiểm tra trên điện thoại vật lý; không chạy lại Gmail vì lượt này chỉ chỉnh bố cục. Dừng tại D8, không làm task tiếp theo.

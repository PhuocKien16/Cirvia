# auth

## Task 17–18

Login's `Quên mật khẩu?` opens one public route `/forgot-password`. `ForgotPasswordScreen` presents email → OTP → new-password steps driven by `PasswordRecoveryController` and injected `PasswordRepository`; only a server-issued, memory-only reset grant allows submission. Returning/restarting cannot manufacture authorization. `AuthOtpField` is reused by registration/recovery; new forms reuse `AuthLayout`, `AuthPasswordField`, validators and theme.

`ChangePasswordScreen` is a protected `/change-password` route from Settings. Its controller binds the current identity, sends current/new password only and invokes Task 15 session/cache cleanup after server success. Global session routing returns to a fresh Login with a one-time notice. Public recovery omits bearers; protected requests retain ApiClient's session-revision checks, so late A responses cannot clear B. No password/OTP/grant persistence or automatic login after reset/change. Autofill contexts are cancelled; disposed inputs are cleared.

V11 was explicitly approved and applied to primary dev on 15/11/2026. Backend recovery is enabled and the matching API-8888 APK was installed with `adb install -r`, preserving app data. Use the [Task 17–18 report](../../../../project/docs/reports/task17-18-password-recovery-and-change.md) for actual automated and operator acceptance results. Google authentication is outside Cirvia v1.0 and Task 20 is out of scope.

## Existing auth and Task 16

Registration and resend use a dedicated 45-second HTTP timeout because the existing backend waits for SMTP before returning the receipt. Other requests retain ApiClient's default 15 seconds. Register stays locked during submission; a hard timeout releases loading, rejects late completion and explains the five-minute pending-request expiry when mail arrived without a receipt. The OTP page opens only from a real receipt. Existing-email requests retain the backend's neutral response and cannot create duplicate users; the OTP screen offers the same Login link to everyone and uses conditional delivery wording. See the Task 17–18 report for the delayed-mail regression and manual result.

Final dev acceptance on 15/11/2026: the operator confirmed OTP registration, Login B with Remember Me, app restart, Logout B and Login A with correct account data. Backend audit records exactly one new USER/ACTIVE with consumed pending registration and a revoked B session; all legacy identity/role/status/profile fields are preserved. See the Task 17–18 report for the separate password-flow evidence and remaining tooling limitations.

Feature người dùng. presentation/screens và widgets chỉ hiển thị; presentation/controllers quản lý trạng thái; domain/models và repositories giữ mô hình/interface; data/dto, mappers, repositories thực hiện API/mock.
AuthApiRepository dùng /auth/login, /auth/me và /auth/logout hiện có. AuthController
quản lý phiên, xác minh tài khoản riêng tư và khóa các thao tác trùng. UI không
gọi HTTP hoặc tự quyết định quyền phía server.

Task 15 giữ credential trong SecureSessionStorage, chỉ xóa ba khóa phiên thuộc
Cirvia và dọn controller qua composition root. ApiClient gắn request với phiên,
gộp xác minh legacy 403 qua /auth/me và thông báo auth failure về AuthController.
401 hoặc /auth/me 403 kết thúc phiên; timeout, lỗi mạng và resource 403 đã xác
minh tài khoản còn hợp lệ không tự đăng xuất. Không có refresh-token framework.
CirviaApp thay stack bằng Login khi phiên kết thúc và chặn route riêng tư.

Settings tái sử dụng auth state, Edit Profile và Blocked Users. Logout offline
vẫn xóa credential cục bộ và hiển thị rõ khi chưa xác nhận thu hồi trên server.
# Task 16 — email OTP and explicit Remember Me

Login/Register/OTP use AuthLayout, AuthPasswordField, existing AppButton/AppTextField and AppTheme. The Login checkbox starts OFF and explicitly passes `rememberMe` to AuthController: OFF means process-only JWT; ON uses Task 15 secure session storage. No password or OTP persistence. Existing stored sessions remain compatible; logout clears them. The programmatic login default remains compatible with existing callers.

RegistrationController calls the AuthRepository's register/verify/resend methods. Register returns a temporary challenge, never a User/JWT; OTP verification returns to Login. Mock repository deliberately refuses OTP registration rather than simulating email delivery. Server timestamps and Retry-After control resend display; server enforcement remains authoritative. Independent password eyes retain text/selection and keep suggestions disabled even when visible. Autofill contexts do not automatically commit credentials.

Backend/mobile register contracts must be deployed together. V10 was approved and deployed to the primary development DB on 14/11/2026; the matching APK uses API 8888. Never test the new register form against an older backend that still activates accounts immediately. See ADR 0015, Gmail setup guide and the Task 16 deployment report for live configuration and verification results.

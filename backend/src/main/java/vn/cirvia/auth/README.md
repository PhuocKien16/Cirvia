# auth

## Task 17–18 (V11 deployed to primary dev)

`password/PasswordRecoveryService` owns forgot/verify/reset and authenticated change. `PasswordRecoveryController` exposes four anonymous POSTs under `/auth/password` and protected `/change`; the latter derives identity from the principal. No caller-supplied user ID selects a password owner. All successful password mutations bulk-revoke existing `user_sessions` and delete the owner's reset state atomically. Login takes the same user row lock before password verification/session issuance.

Reuse `SmtpRegistrationMailer`, `RegistrationCrypto` and the extracted `AuthSendRateLimiter`; registration bucket keys/behavior remain compatible. Recovery uses distinct HMAC namespaces and one additive `password_reset_requests` table. SMTP delivery is claimed/finalized in short transactions, with no row lock across SMTP. Receipts mean request acceptance, not email delivery; unknown/inactive or collation-alias addresses never get account reset authority. All sensitive DTOs redact `toString`.

`PASSWORD_RECOVERY_ENABLED` defaults false. V11 was explicitly approved and applied to primary dev on 15/11/2026; the exact approved SQL is now in active Flyway migrations. Backend 8888 and the emulator APK were upgraded together, and the running/saved IntelliJ environments enable recovery. The five users and 40 session rows were unchanged by migration. See [ADR 0016](../../../../../../../project/docs/decisions/0016-password-recovery-and-change.md) and the [Task 17–18 report](../../../../../../../project/docs/reports/task17-18-password-recovery-and-change.md) for automated and operator acceptance results. No new SMTP account/key or normal-login JWT for recovery.

## Existing auth and Task 16

Module nghiệp vụ. Thêm controller, dto, service, entity, repository khi triển khai chức năng cụ thể; không sinh class rỗng chỉ để đủ cây. Service module khác là ranh giới truy cập. Kiểm tra quyền phía server. Test đặt cùng package dưới src/test/java.

Task 16: RegistrationService owns pending email OTP, HMAC verification, quotas and SMTP adapter. AuthService retains login/current-user/current-token logout. `/auth/register` returns 202/RegistrationReceipt, verify returns the verified owner's UserDto without JWT, resend returns updated server timing. User is created only after verification; legacy users are unchanged. All three registration endpoints are anonymous but enforce server validation and capability/rate/attempt limits.

V10 was approved and moved unchanged into active Flyway migrations on 14/11/2026; the primary development DB now has both tables and unchanged legacy users/sessions. Matching backend/mobile were deployed together. Registration defaults disabled for unconfigured environments; the configured primary runtime enables Gmail SMTP. Missing secret/mail fails closed. See ADR 0015 and the Task 16 deployment report for environment and actual test results. No runtime mock mail or OTP-reading endpoint.

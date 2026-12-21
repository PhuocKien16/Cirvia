# ADR 0015 — Email OTP registration and opt-in session persistence

Status: **approved and deployed to the primary development database on 14/11/2026**. The user approved V10 and unchanged legacy-account eligibility in the follow-up request to continue deployment. See [deployment report](../reports/task16-deployment.md) for backup, checks and live email verification status.

## Audit and scope

Read root/mobile/backend AGENTS, README, architecture, change policy, auth contract, Task 15 session implementation and existing auth tests. At Task 16 start, main DB `cirvia` on 3306 has four users, all ACTIVE; normalized email uniqueness count is four. Flyway V1–V9 all succeeded. No existing OTP or mail integration. Existing user status constraint allows ACTIVE/SUSPENDED only. Current JWT has a server-side hash registry, current-token logout and no refresh flow.

Task 16 explicitly authorizes auth integration, new OTP endpoints, SMTP dependency and an additive migration proposal. Preserve prior uncommitted Tasks 07–15 and unrelated modules. No Task 17–20 or Web Admin work.

## Pending registration and approved legacy policy

Use a separate `pending_registrations` table. Never insert a User before OTP verification. Existing User status/role/password/session data remain unchanged. Existing accounts retain their previous login eligibility; do not label them newly email-verified. No bulk update, backfill, email rewrite, deletion or changes to existing migrations.

V10 SQL was held outside active Flyway locations until approval, then moved byte-for-byte to `backend/src/main/resources/db/migration/V10__email_otp_registration.sql`. It adds only pending registration (unique normalized email, BCrypt hash, HMAC, TTL/cooldown/attempts) and `registration_rate_limits` (HMAC email/IP keys and fixed one-hour counters), plus expiry/window indexes. Flyway applied V10 on the primary `cirvia` database; all four existing users and 38 session rows matched their pre-migration fingerprints. No old migration was edited. UI and backend were deployed together because register changes from 201/UserDto to 202/receipt.

Before primary apply: show tested SQL, DB history/user-count evidence, backup location and restore procedure; obtain explicit approval for both the additive schema and keeping legacy accounts eligible. Back up main DB (including sessions and Flyway history) before applying through Flyway. MySQL DDL is not transactionally reversible. Rollback deployment uses the old backend/mobile and leaves the two additive tables unused; do not delete them or edit Flyway history while traffic may use them. Restoring a backup requires a maintenance window and separate authorization because it can discard newer writes.

## OTP and mail

- SecureRandom six-digit string preserving zero prefix; five-minute TTL; five failed attempts per code. HMAC-SHA256 with an independent environment secret (at least 32 bytes), bound to random registration ID; constant-time comparison. Store only BCrypt password hash and code HMAC. No raw code/password in DB, response, storage or logs.
- OTP/capability record DTOs redact `toString`; request-validation diagnostics are kept below INFO by Spring Web logging configuration. Hibernate bind logging is OFF. This avoids leaking codes/hashes/capabilities through framework debug output; SMTP exceptions are sanitized without retaining the transport cause.
- Row locks serialize verify/resend. Successful verify inserts USER/ACTIVE and deletes pending secrets in one transaction; no JWT. Replays fail. Successful resend replaces the code and resets attempts; failed SMTP preserves previous successfully sent code.
- Resend rejects a random code equal to the previous code by checking its existing HMAC and regenerating; a bounded collision loop fails closed. This prevents a rare RNG repeat from making the old six-digit string valid again.
- DB-backed email/IP rate buckets serialize first creation via upsert and row lock. Default five email requests/hour, twenty peer-IP requests/hour; failed SMTP/blocked sends also consume quota. Cooldown sixty seconds is checked server-side. Fixed-window policy can burst at a window boundary; cooldown and attempts remain enforced. Do not trust client X-Forwarded-For. A deployment behind a proxy needs an explicitly trusted peer-address configuration, otherwise limits apply to the proxy address.
- Indexed, bounded hourly cleanup removes at most 500 pending requests expired for over 24 hours and 500 quota windows older than 24 hours per run. It never deletes users or sessions. TTL checks do not rely on cleanup running.
- Duplicate existing or active-pending email gets the same generic 202 shape and an unrelated random request ID; only mailbox owner gets an explanatory notice. Never overwrite an active request's password/name or reveal its ID to a duplicate request. Re-registering the same email can create a new request after expiration. Responses never claim that every email necessarily got a code.
- Real runtime adapter uses Spring Boot Mail with SMTP TLS, timeouts, UTF-8 and debug off. Missing enable flag/secret or unavailable mail returns 503; no fake adapter/fallback in the application. Mail acceptance is not proof of inbox delivery. SMTP and DB commit cannot form a distributed atomic transaction; a commit failure after mail acceptance can require retry/new registration after TTL.
- User selected Gmail SMTP (`smtp.gmail.com:587`, STARTTLS). The recipient is always the registration form email; no fixed test recipient. Gmail App Password and OTP HMAC secret are supplied by the operator's environment. See GMAIL_SMTP_WINDOWS.md. This does not implement Task 19 Google authentication.
- `RegistrationTestMailConfiguration` lives only in test sources/profile and is excluded from the application JAR. Automated tests can capture codes; runtime cannot read codes through an API. No development endpoint or test recipient override.

## Mobile and Remember Me

Reuse ApiClient, AuthRepository, Task 15 auth/session guards, app theme, button/text-field widgets. RegistrationController owns a temporary challenge, not a logged-in user; no auto-login. OTP remains only in its text controller, is cleared on disposal and is never persisted. Countdown uses serverTime/resendAvailableAt with local elapsed time; Retry-After updates client delay, with server still authoritative.

Choose option A only: the Login checkbox defaults OFF. OFF keeps the JWT in process memory after successful login and writes no persistent token or password; process restart requires login. ON uses the existing Keystore-backed secure session storage. The existing persisted Task 15 session remains compatible. All logout/invalid-session paths erase owned keys and user caches as before. Programmatic `AuthController.login` keeps its previous default persistence for compatible existing callers; the UI always passes the explicit checkbox value. No raw-password credential-saving option, new preferences store or silent reauthentication.

Password visibility is independent for all three fields. Login error keeps entered values. Login/Register share top-aligned responsive layout; keyboard scrolls. Logout notice is consumed once by Login and shown as a snackbar, not a permanent page label. Forgot password explicitly says Sắp hỗ trợ with no active fake action.

## Verification

Run Flutter analysis/full tests, backend compile/regression/OTP tests, and Flyway on isolated MySQL/MariaDB. Add coverage for expiry, attempts, resend, email/IP quota, mail failure, leading zero, normalized uniqueness, concurrent verification/registration/resend, no JWT before verification, Remember Me, all visibility fields, keyboard/layouts and one-time notices. Real inbox delivery requires the user's SMTP environment and authorized recipient; record NOT RUN until that evidence exists.

On 15/11/2026 the operator confirmed receiving the Gmail OTP, verifying in the Android app and logging in successfully. Read-only database checks found one new USER/ACTIVE account, no pending registration and a session created for the new account; all four legacy-user fingerprints remained unchanged. No mailbox access, plaintext code collection or credential capture was used. See the deployment report for automated test results and remaining verification limits.

# Task 16 — Triển khai sau phê duyệt

Triển khai: 14/11/2026. Xác nhận email thực: 15/11/2026, múi giờ Asia/Bangkok. Người dùng đã duyệt áp dụng V10 và giữ nguyên trạng thái tài khoản cũ, đồng thời xác nhận cấu hình Gmail trong IntelliJ/PowerShell. Báo cáo này cập nhật [kết quả chuẩn bị Task 16](task16-email-otp-auth.md).

**Bàn giao IntelliJ ngày 15/11/2026:** bản backend chạy nền đã được dừng để người dùng Run cấu hình `cirvia` trên cổng 8888. Lượt kiểm tra khởi động trước bàn giao PASS; cổng đã được giải phóng, MySQL vẫn chạy. Các kết quả triển khai bên dưới ghi nhận các lượt đã kiểm tra, không có nghĩa process nền vẫn chạy sau bàn giao.

## Trạng thái triển khai

- **V10 đã được Flyway áp dụng thành công** vào DB dev chính `cirvia`, MariaDB 10.11.16 qua Connector/J trên port 3306. Không chỉnh V1–V9.
- SQL được chuyển nguyên byte từ `db/proposed` vào [active migration V10](../../../backend/src/main/resources/db/migration/V10__email_otp_registration.sql), đối chiếu SHA-256 với bản đã duyệt. Chỉ thêm hai bảng và các index đã duyệt.
- **Backend mới đã chạy thành công ở 8888**, profile `default`, bootstrap seeding OFF, registration ON, dùng JWT/DB/Gmail cấu hình có sẵn của người dùng. Chạy từ thư mục gốc để giữ uploads. Không tạo secret mới và không đưa SMTP/OTP secret vào source/frontend. Sau đó đã dừng bản chạy nền để bàn giao cổng cho IntelliJ.
- **APK Task 16 đã cài trên emulator**, API `http://10.0.2.2:8888/api/v1`, mode API thật. Sau upgrade vẫn khôi phục phiên cũ, không xóa secure preferences. [Feed sau upgrade](assets/task16-deployment/existing-feed-after-upgrade.png).
- **Gmail SMTP STARTTLS/AUTH PASS** với `smtp.gmail.com:587`; bước preflight không gửi thư. App Password được bỏ dấu cách phân nhóm trong cấu hình IntelliJ cục bộ bị gitignore; không in giá trị secret.
- **Đăng ký → nhận OTP Gmail → xác minh → đăng nhập: PASS theo thao tác và xác nhận của người dùng ngày 15/11/2026.** Backend đối chiếu thấy một tài khoản USER/ACTIVE mới, pending đã xóa và có session của tài khoản mới. Không đọc hộp thư, thu thập password/OTP hoặc chụp lại mã thật.

## Backup và bảo toàn dữ liệu

Backup mới được tạo bằng `mysqldump --single-transaction --routines --triggers` trước triển khai, nằm trong `backend/target/task16-deploy/primary-pre-v10-*.sql` (28.731 byte tại lúc tạo). Tên chính xác, hash và thời điểm ở `backup-state.json` trong cùng thư mục, không Git. Đây là dữ liệu riêng tư, không đưa nội dung backup vào báo cáo.

Sau migration, đã so fingerprint toàn bộ trường của **4 users** (bao gồm email/password hash/role/status/profile/timestamps) và **38 session rows** với baseline. **Không có khác biệt** trước các thao tác auth thử nghiệm tiếp theo. Các bảng cũ và quyền đăng nhập legacy được giữ nguyên; không đặt tài khoản cũ thành UNVERIFIED và không tự tuyên bố chúng vừa email-verified.

Sau lượt đăng ký email thật, kiểm tra lại fingerprint của bốn users legacy vẫn không đổi. DB có tổng cộng năm users và không còn pending registration. Session của tài khoản mới đã được tạo rồi thu hồi theo thao tác logout; không coi session phải bất biến sau người dùng đăng nhập/đăng xuất. Tổng session rows tại lần đối chiếu cuối là 40.

Đã chuẩn bị artifact rollback: backend Task 15 build từ bản sao source trước Task 16 ở `mobile/build/task16-before/backend/target/cirvia-backend-0.0.1-SNAPSHOT.jar`, APK tương thích cũ ở `mobile/build/task16-before-app-debug.apk`. Cả hai bị gitignore. Rollback ứng dụng giữ hai bảng additive; không tự drop bảng, sửa history hoặc restore SQL đè dữ liệu mới. Restore backup cần kế hoạch bảo trì và phê duyệt riêng.

## Kiểm tra thực sự đã chạy trong đợt triển khai

| Kiểm tra | Kết quả |
|---|---|
| Backend rollback package từ baseline Task 15 | PASS |
| Flyway V9 → V10 + tài khoản legacy trên schema MariaDB riêng cùng engine | 1 PASS |
| Auth/OTP trên schema MariaDB riêng, Hibernate validate, Flyway active locations | 26 PASS, package PASS: OTP 15 + adapter 5 + AuthFlow 3 + Session Safety 3 |
| Native APK build API chính 8888 | PASS |
| Gmail SMTP TLS/AUTH bằng config thật | PASS, chưa gửi message trong bước preflight |
| API chính health | UP |
| Ba route register/verify/resend trong OpenAPI live | PASS |
| Avatar hiện có từ uploads | HTTP 200 |
| Fingerprint 4 users / 38 sessions ngay sau migration | PASS, không đổi |
| Upgrade APK giữ phiên đã lưu | PASS trên emulator |
| Inbox OTP / verify / login bằng tài khoản email mới | PASS: người dùng xác nhận thành công; DB có USER/ACTIVE mới, pending đã xóa và session đã tạo |
| Fingerprint bốn users legacy sau lượt OTP thật | PASS, không đổi |
| Migration trong JAR / fake mail ngoài runtime | SHA-256 V10 khớp bản duyệt; không có file V10 proposed hoặc test mail classes |

Các kết quả trước đó vẫn được ghi riêng: 202 Flutter tests PASS, analyzer 18 infos cũ/0 errors/0 warnings, MySQL auth 23 PASS + migration 1 PASS; không cộng trùng các lượt chạy. Không đổi Dart UI ở lượt triển khai này nên chỉ build lại APK với URL chính.

Log/bằng chứng local, không chứa secret được in ra: `backend/target/task16-deploy/migration-mariadb.log`, `auth-mariadb.log`, `mariadb-reports/`, `smtp-preflight-result.json`, `post-migration-verification.json`, `real-email-verification.json`, `api-smoke.json`, `mobile-state.json`, `api-main.log`, `runtime-state.json`; Flutter build log: `mobile/build/task16-deploy-build-main.log`. File `mariadb-reports` có thể giữ thêm suite từ lượt chạy trước; con số 26 chỉ tính đúng bốn suite auth nêu trong bảng, migration được tính riêng.

Lần compile test đầu sau khi thêm kiểm tra MariaDB thiếu import Locale; đã sửa và chạy lại PASS trước khi apply DB chính. Không bỏ test hoặc nới guard để dùng DB chính làm test fixture: test chỉ nhận schema riêng có prefix `cirvia_task16_maria_` trên 3306 hoặc schema Task 16 riêng trên 3308.

## File cập nhật ở đợt này

- Chuyển V10 vào thư mục migration active, không đổi nội dung.
- `RegistrationMigrationMySqlTest.java`: chọn migration V6 theo vendor MySQL/MariaDB và giữ guard chỉ cho schema test riêng.
- ADR 0015, auth README backend/mobile, RUN_GUIDE_WINDOWS, GMAIL_SMTP_WINDOWS và report Task 16: cập nhật trạng thái đã duyệt/triển khai và vị trí SQL.
- Báo cáo này và ảnh feed sau upgrade.
- `.idea/workspace.xml` chỉ sửa định dạng App Password cục bộ, vẫn gitignored; không đưa secret vào diff/source. Script khởi động, log, backup và APK/JAR nằm trong target/build bị gitignore.

Không sửa production Profile/Feed/PostCard/Friends/Blocking/Notifications, không nâng dependency, không làm Task 17–20, không stage/commit/push. Các thay đổi chưa commit từ task trước được giữ nguyên.

Diff riêng đợt triển khai so với manifest trước phê duyệt: **7 file có sẵn được sửa, 1 migration chuyển nguyên byte, 1 report mới và 1 PNG mới**. Manifest đối chiếu và danh sách đường dẫn ở `backend/target/task16-deploy/deployment-diff.json`. Đây là phần bổ sung cho diff Task 16 và bộ ảnh trước/sau trong báo cáo chuẩn bị, không phải tổng dirty diff của Tasks 07–15.

Diff toàn Task 16 so với manifest trước task: **70 file văn bản** (40 file có sẵn được sửa, 30 file mới), **22 PNG** (20 screencap Android, hai widget preview được ghi nhãn), không xóa file baseline. Danh sách ở `backend/target/task16-deploy/task16-final-diff.json`; không có APK/JAR/backup/credential/upload mới trong phạm vi diff này. `git diff --check`, kiểm tra trailing whitespace của file triển khai và liên kết local của bốn tài liệu Task 16 đều không có lỗi; không có file staged.

Ảnh trước/sau và danh sách file/widget tái sử dụng đầy đủ ở [báo cáo chuẩn bị](task16-email-otp-auth.md). Các ví dụ 360dp: [Login trước](assets/task16-email-otp-auth/before-login-360.png), [Login sau](assets/task16-email-otp-auth/after-login-360.png), [Register trước](assets/task16-email-otp-auth/before-register-360.png), [Register sau](assets/task16-email-otp-auth/after-register-360.png). Các ảnh OTP widget test không được dùng làm bằng chứng Gmail thật.

## Kết quả email thật và giới hạn còn lại

Người dùng nhập email trên form Register, nhập mã nhận được trong ứng dụng và trả lời: **“Đã xác minh và đăng nhập thành công”**. Đối chiếu DB xác nhận năm users, trong đó một USER/ACTIVE mới ngoài bốn ID legacy, không còn pending và có một session của tài khoản mới (sau đó đã logout). Đây là bằng chứng thao tác người dùng kết hợp trạng thái backend; không tự đọc nội dung hộp thư hoặc lấy mã từ DB. Xem [Gmail Windows guide](../GMAIL_SMTP_WINDOWS.md) cho cấu hình và checklist.

Trong bước audit cuối, MySQL XAMPP đã dừng trong khi API vẫn trả health UP. Đã khởi động lại MySQL bằng đúng `my.ini` có sẵn, không sửa cấu hình/schema/dữ liệu, rồi truy vấn lại thành công. Health API hiện tại chỉ chứng minh process API chạy; các truy vấn DB riêng ở trên mới đối chiếu được trạng thái dữ liệu.

Không còn bước duyệt V10 hoặc cấu hình Gmail chờ người dùng. Vẫn còn 18 analyzer infos có sẵn; chưa kiểm tra release/production hoặc thiết bị vật lý. Các nhánh OTP sai/hết hạn/resend/quota/concurrency được kiểm tra tự động, không gán thành các lượt thử inbox thủ công. Task 17–20 chưa triển khai.

## Bàn giao cổng chạy cho IntelliJ

Người dùng báo lỗi khởi động `ApplicationContext` ở lượt PID 10476. Đối chiếu tại máy xác nhận backend Task 16 cũ PID 22512 vẫn lắng nghe và health UP trên 8888; run configuration `cirvia` trong IntelliJ cũng có `--server.port=8888`. Phần Description/Action của log người dùng chưa được cung cấp, nhưng xung đột cổng này phải được giải quyết trước khi Run lại.

Đã xác minh đúng command/JAR/PID của process do đợt triển khai tạo rồi dừng process đó. Sau đó chạy thử JAR hiện có bằng cấu hình DB/Gmail từ IntelliJ, seeding OFF: **startup và health UP PASS**. Dừng lượt kiểm tra và xác nhận cổng 8888 không còn listener để người dùng chạy từ IDE. MySQL giữ nguyên. Không sửa source backend, secret, auth policy hoặc migration trong bước xử lý này.

Bằng chứng local bị gitignore: `backend/target/task16-deploy/intellij-handoff.json`, `ide-start-check.log`, `ide-start-check-error.log`. Đã cập nhật [RUN_GUIDE_WINDOWS](../RUN_GUIDE_WINDOWS.md) về cổng 8888, cách xem PID và Description/Action. Không chạy lại Flutter/Maven suite vì chỉ đổi tài liệu và chuyển process vận hành; kiểm tra thực tế ở bước này là khởi động backend, health và giải phóng cổng.

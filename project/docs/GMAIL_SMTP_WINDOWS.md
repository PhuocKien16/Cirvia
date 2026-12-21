# Task 16 — Gmail SMTP trên Windows

Gmail gửi OTP cho địa chỉ người dùng vừa nhập trong form Register. Không có biến cấu hình email nhận, địa chỉ nhận hardcode hoặc chuyển tiếp mọi mã đến một hộp thư test. Backend truyền email đã chuẩn hóa của yêu cầu vào SMTP adapter; Flutter không giữ App Password/OTP secret. Task 19 Google Login/Register chưa triển khai ở đây.

## Tasks 17–18: dùng lại cấu hình này

Quên mật khẩu dùng cùng SMTP transport và OTP HMAC secret với Task 16 nhưng tách purpose/table/reset grant. Không tạo sender hoặc recipient override mới. V11 đã được duyệt và áp dụng trên DB dev chính ngày 15/11/2026; `PASSWORD_RECOVERY_ENABLED=true` đã bật trong backend và Run Configuration IntelliJ. Backend 8888 cùng APK emulator đã cập nhật. API trả neutral request acceptance; đó không phải bằng chứng mail đã gửi/đến inbox. Lượt inbox recovery cần kết quả thao tác người dùng riêng, không suy ra từ Task 16. Đổi mật khẩu khi đã đăng nhập hoạt động độc lập với SMTP. Xem [báo cáo Task 17–18](reports/task17-18-password-recovery-and-change.md) và [ADR 0016](decisions/0016-password-recovery-and-change.md).

## 1. Tạo Gmail App Password

1. Đăng nhập tài khoản Gmail dùng **gửi thư**, mở [Bảo mật tài khoản Google](https://myaccount.google.com/security) và bật Xác minh 2 bước.
2. Mở [Mật khẩu ứng dụng](https://myaccount.google.com/apppasswords), tạo mục tên `Cirvia Backend` và sao chép mật khẩu Google cấp. Dùng App Password này cho SMTP, không dùng mật khẩu đăng nhập Gmail và không gửi nó vào chat/Git. Google yêu cầu bật Xác minh 2 bước; một số tài khoản tổ chức, chỉ dùng security key hoặc Advanced Protection có thể không có tùy chọn này. [Hướng dẫn chính thức của Google](https://support.google.com/accounts/answer/185833?hl=vi).
3. Giữ App Password trong password manager. Nếu đổi mật khẩu Google, App Password có thể bị thu hồi; khi đó tạo/cấu hình lại. Không bật tùy chọn “less secure apps”. [Google App Passwords](https://support.google.com/accounts/answer/185833?hl=vi).

Thông số gửi: `smtp.gmail.com`, cổng **587**, xác thực SMTP và **STARTTLS**. Địa chỉ tài khoản đầy đủ dùng làm username. Luồng này chỉ gửi SMTP, không cần bật POP/IMAP. [Thông số SMTP chính thức](https://support.google.com/mail/answer/7104828). Backend bắt buộc STARTTLS theo cấu hình và kiểm tra server identity; không dùng trust-all certificate.

## 2. Thiết lập biến trong PowerShell

Chuẩn bị một OTP HMAC secret độc lập, ngẫu nhiên, ít nhất 32 byte trong password manager; không dùng lại JWT secret. Script dưới đây hỏi secret bằng input ẩn và chỉ đặt biến của **process PowerShell hiện tại**. Không dùng `setx` để lưu secret thành biến người dùng/máy lâu dài; không dán secret thành command literal hoặc ghi vào `.env.example`.

```powershell
$env:SMTP_HOST = 'smtp.gmail.com'
$env:SMTP_PORT = '587'
$env:SMTP_STARTTLS = 'true'
$env:SMTP_SSL_ENABLED = 'false'
$env:SMTP_USERNAME = Read-Host 'Địa chỉ Gmail dùng gửi OTP'
$env:SMTP_FROM = $env:SMTP_USERNAME

function Set-CirviaSecretForProcess([string]$Name, [string]$Prompt) {
    $cirviaSecureValue = Read-Host $Prompt -AsSecureString
    $cirviaSecretPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($cirviaSecureValue)
    try {
        $cirviaSecretValue = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($cirviaSecretPointer)
        if ($Name -eq 'SMTP_PASSWORD') {
            $cirviaSecretValue = $cirviaSecretValue -replace '\s', ''
        }
        [Environment]::SetEnvironmentVariable($Name, $cirviaSecretValue, 'Process')
    } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($cirviaSecretPointer)
        $cirviaSecureValue.Dispose()
        Remove-Variable cirviaSecretValue -ErrorAction SilentlyContinue
    }
}

Set-CirviaSecretForProcess 'SMTP_PASSWORD' 'Gmail App Password'
Set-CirviaSecretForProcess 'REGISTRATION_OTP_SECRET' 'OTP HMAC secret độc lập, ít nhất 32 byte'

if ([Text.Encoding]::UTF8.GetByteCount($env:REGISTRATION_OTP_SECRET) -lt 32) {
    throw 'OTP secret chưa đủ 32 byte. Nhập lại bằng input ẩn.'
}

# V10/policy legacy đã được duyệt và áp dụng ở DB dev chính ngày 14/11/2026.
# Với DB khác, cần bảo đảm Flyway đã chạy V10 trước khi dùng backend mới.
$env:REGISTRATION_ENABLED = 'true'
```

Giữ `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET`, `PORT` theo [RUN_GUIDE_WINDOWS](RUN_GUIDE_WINDOWS.md); không thay DB/secret đang dùng bằng giá trị minh họa. Spring Boot không tự nạp `.env.example`. Khởi động backend từ **chính terminal đã đặt biến**, ví dụ `cd backend` rồi `mvn spring-boot:run` với Maven đã cấu hình; hoặc thiết lập tương đương trong run configuration cục bộ của IDE. Terminal khác/IDE đang mở không tự nhận biến process vừa đặt. Không bật `mail.debug`, logging HTTP request body hoặc Hibernate bind TRACE.

**V10 và policy legacy đã được duyệt, áp dụng trên DB dev chính ngày 14/11/2026.** Xem [ADR 0015](decisions/0015-email-otp-registration.md) và [báo cáo triển khai](reports/task16-deployment.md). SQL hiện ở `backend/src/main/resources/db/migration/V10__email_otp_registration.sql`. Với DB mới, Flyway phải tạo hai bảng V10 trước Hibernate validation. Đặt `REGISTRATION_ENABLED=true` không thay thế migration.

Trong IntelliJ, đặt `SMTP_PASSWORD` dạng 16 ký tự liền, bỏ các dấu cách phân nhóm khi Google hiển thị App Password; PowerShell helper ở trên cũng bỏ whitespace. Cấu hình cục bộ đã được chuẩn hóa và kiểm tra SMTP STARTTLS/AUTH thành công khi triển khai. API hiện chạy ở **8888**, làm việc từ thư mục gốc Cirvia để giữ đường dẫn `uploads` hiện hữu. Trước khi tự Run backend trong IDE, dừng đúng process Cirvia đang dùng cổng 8888; không chạy hai backend cùng cổng. Không commit `.idea/workspace.xml` hoặc in các biến secret.

## 3. Thử nhận OTP thật

**Đã xác nhận ngày 15/11/2026:** người dùng nhận OTP qua Gmail, xác minh và đăng nhập thành công trên emulator. Backend đối chiếu được tài khoản USER/ACTIVE mới, pending đã xóa và session đã tạo; bốn users legacy không đổi. Xem [báo cáo triển khai](reports/task16-deployment.md). Checklist dưới đây dùng cho các lần kiểm tra tiếp theo; không cần cấu hình lại secret đã hoạt động.

Sau khi backend/schema/config đã sẵn sàng và chạy đúng bản mobile tương ứng:

1. Mở Register; nhập tên, **email nhận do bạn chọn trực tiếp trên form**, mật khẩu và xác nhận. Không gửi password/OTP qua chat.
2. Chọn **Đăng ký & nhận mã xác thực**. Chỉ response thành công mới mở OTP. Nếu mail/config lỗi, app ở form với lỗi thật, không báo đã gửi.
3. Kiểm tra Inbox/Spam của đúng email đã nhập. Thư Cirvia chứa mã sáu số, hiệu lực năm phút; mã có thể bắt đầu bằng 0.
4. Dán đủ sáu số vào app và chọn **Xác nhận**. Thành công đưa về Login, chưa tự cấp JWT; đăng nhập bằng email/mật khẩu vừa tạo.
5. Kiểm tra sai mã, mã hết hạn, dùng lại, resend sau 60 giây và giới hạn năm lần sai. Không spam test: mặc định tối đa năm yêu cầu/email/giờ, hai mươi yêu cầu/IP/giờ, kể cả mail thất bại.

SMTP acceptance chưa chứng minh email đã đến inbox. Lỗi xác thực: kiểm tra Gmail đầy đủ, App Password, Xác minh 2 bước và policy tài khoản tổ chức. Timeout/kết nối: kiểm tra mạng/cổng 587 và STARTTLS; không tắt TLS để vượt lỗi. UI/API cố ý không trả diagnostics nhạy cảm hoặc nội dung email; không yêu cầu user chia sẻ OTP/secret.

Kết thúc terminal test có thể xóa biến secret bằng `Remove-Item Env:SMTP_PASSWORD, Env:REGISTRATION_OTP_SECRET -ErrorAction SilentlyContinue`. Process Java đang chạy giữ bản sao môi trường lúc khởi động; cần dừng đúng backend test khi kết thúc, không dừng dịch vụ chính ngoài phạm vi được duyệt.

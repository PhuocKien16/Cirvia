# T31.10 — FCM verification và hướng dẫn cấu hình

**Ngày 21/11/2026 (UTC+07). Kết luận: kiểm tra code/config và test local đã thực hiện; live push Android vẫn BLOCKED.** Không bắt đầu T32. Đây là lượt kiểm mới, không cộng kết quả lịch sử trong [báo cáo triển khai](T31_10_FCM_REPORT.md) thành test của lượt này.

## Phát hiện và sửa trong phạm vi FCM

1. Android có cả Groovy và Kotlin. Flutter SDK đang cài, `D:/development/flutter/packages/flutter_tools/lib/src/project.dart`, `getGroovyOrKotlin()` ưu tiên file Groovy; `appGradleFile` và `settingsGradleFile` đều dùng resolver này. Vì vậy phiên bản được ưu tiên thực tế là **AGP 8.11.1/Kotlin 2.3.10**, wrapper 8.14.3, Java 17. Kết luận cũ chỉ nhìn `.kts` (9.1.0/2.4.0) chưa đầy đủ.
2. **FAIL cấu hình ban đầu:** Google Services chỉ có trong `.kts`, thiếu ở hai file Groovy được ưu tiên. Đã thêm khai báo plugin **4.4.4** trong `settings.gradle` và apply có điều kiện khi có file local trong `app/build.gradle`. Không đổi applicationId, AGP/Kotlin, dependency/lockfile hoặc DSL.
3. Bổ sung ba biến FCM với mặc định tắt/rỗng và chú thích đường dẫn vào `backend/.env.example`. Không sửa file secrets local hoặc Run Configuration của chủ dự án.
4. Bổ sung assertion vào test Chat hiện có để kiểm delivery còn `PENDING/INTERNAL_RETRY`, attempts 1 sau lỗi gateway, bên cạnh kiểm tin vẫn lưu và gateway được gọi. Không thay logic production Backend.
5. Cập nhật hợp đồng về Gradle và credentials: code đọc JSON từ đường dẫn explicit bằng `GoogleCredentials.fromStream()`, không tự tìm user ADC. Tạo [hướng dẫn Firebase và hai emulator](../notifications/FCM_SETUP_AND_LIVE_VERIFICATION.md).

## Kết quả thực tế của lượt verification

| Hạng mục | Trạng thái | Bằng chứng và giới hạn |
|---|---|---|
| ApplicationId/namespace | PASS | `vn.cirvia.cirvia_mobile`; benchmark có suffix riêng khi bật property |
| Firebase dependencies/manifest/DI/lifecycle/routes | PASS — audit code | Core 5.2.0, Messaging 17.1.0; permission, opt-in, refresh/resume, auth binding, foreground và cold/background tap có nối vào app hiện có |
| Groovy Google Services | FAIL lúc đầu → đã sửa; PASS parse cú pháp | Parse hai file bằng Groovy 3.0.24 trong bộ wrapper hiện có; không evaluate Gradle, không chứng minh native build hoặc resolve plugin thành công |
| Backend H2 lượt đầu | **FAIL: 1/16**, 0 error/skip | 2 gateway unit PASS; 13/14 integration PASS. Ca `chatReplayIsDurableAndFcmFailureCannotRollBackText` không thấy mock gateway `send()` được gọi |
| Chạy riêng ca Chat sau thêm assertion | PASS: **1/1** | H2 riêng, mock FCM; kiểm delivery retry và tin đã commit |
| Backend trên MariaDB riêng | PASS: **16/16**, 0 error/skip | 14 PushIntegrationTest + 2 FirebasePushGatewayTest; DB fixture `cirvia_t3110_e2e_20261121_001`, MariaDB 10.11.16/MySQL driver. Gateway **MOCKED**, không gọi Firebase; không ghi fixture vào DB chính |
| Chạy lại toàn bộ hai suite trên H2 | PASS: **16/16**, 0 error/skip | Sau lượt MariaDB, cùng hai suite và assertion mới; giữ kết quả FAIL ban đầu trong báo cáo |
| Flutter FCM VM test | PASS: **8/8** | Chạy `flutter test --no-pub` trên bản sao `.guard/t31_7/test-project` ở E:. Platform/repository/preferences được mock rõ ràng; không chạy Gradle/Android |
| DB chính — kiểm read-only | PASS | V20 thành công; 0 device token, 0 push event, 0 delivery; không trùng installation/token hash. Số 0 không chứng minh token thật đã đăng ký |
| Git bảo vệ cấu hình | PASS | `google-services.json` và `.env.local` được ignore, không tracked; không tạo/ghi credentials hoặc token. Admin JSON phải để ngoài repository |
| Backend HTTP live trên port 8888 | BLOCKED | GET health và push/status không xác thực đều không thiết lập được kết nối tại thời điểm kiểm. Không thu thập JWT để gọi authenticated status |
| Android native/APK Firebase | BLOCKED | APK 20/11/2026 21:38:51, 102402041 bytes; đọc DEX không thấy FlutterFirebaseMessagingPlugin hoặc FirebaseMessaging native. Không build/install APK mới |
| Hai emulator live | BLOCKED | Có AVD Phone và Pixel_10_Pro_XL với image Google Play; `adb devices -l` trả danh sách rỗng |
| Foreground/background/terminated/notification tap thật | **BLOCKED, chưa chạy** | Các test controller/mock đã qua; chưa có cấu hình, bản Android và hai thiết bị chạy để kiểm OS/SDK thật |
| Bảo toàn `mobile/build` | PASS | Đối chiếu **1746 file**, đường dẫn/kích thước/mtime không đổi so baseline trước verification; không build/run/clean hoặc xóa thư mục |

Các lượt test có phần trùng nhau; không cộng thành số test độc lập. Lần Flutter đầu chạy trong sandbox không tiến triển, đã dừng đúng process đó và chạy lại VM test thành công với quyền process cần thiết trên bản sao. Lần gọi script mirror đầu bị PowerShell execution policy chặn, sau đó chạy bằng invocation cục bộ có `-ExecutionPolicy Bypass`; không sửa policy hệ thống hay script guard. Lượt parse Groovy đầu gặp lỗi quoting của PowerShell; chạy lại bằng file parse riêng đã PASS.

**Giới hạn test còn lại:** chưa xác định nguyên nhân ca Chat thất bại ở lượt H2 đầu; chạy riêng và chạy lại cả suite đều PASS, MariaDB fixture cũng PASS. Chưa có thay đổi production được chứng minh là sửa nguyên nhân đó. Cần tiếp tục theo dõi độ ổn định test; không dùng các lượt mock PASS để thay thế live FCM.

Log riêng lượt này: `.guard/t31_10_verify/backend-tests.log`, `chat-diagnostic.log`, `mysql-push-tests.log`, `h2-repeat.log`, `flutter-tests.log`; baseline và kiểm scope cũng ở thư mục đó. Bằng chứng metadata không chứa token/key: [T31_10_FCM_VERIFICATION_EVIDENCE.json](T31_10_FCM_VERIFICATION_EVIDENCE.json).

## Vòng đời token và điều hướng đã kiểm

- PUT registry yêu cầu JWT, chỉ nhận `token`; owner/session do Backend xác minh. Không có API trả token, DTO toString đã redacted. Đăng ký cùng identity idempotent; refresh/account switch tăng generation khi cần. Một tài khoản có nhiều installation.
- DELETE scope owner + session; phiên cũ không thu hồi đăng ký đã chuyển sang tài khoản mới. Logout/revoke và worker kiểm session ngăn delivery cho phiên hết hiệu lực. UNREGISTERED chỉ vô hiệu đúng generation.
- Flutter chỉ lấy/đăng ký token khi đã cấu hình, opt-in và Android cho phép. Opt-out/delete, token refresh, resume, đổi tài khoản, lỗi mạng đã có test controller; chưa có token refresh SDK thật.
- Foreground dedup hint, tải counter từ Backend, không tạo OS card riêng. Cold tap chờ đúng recipient/login/navigator, resolve bằng REST; post được tải lại và kiểm quyền. Phiên sai/nguồn ẩn không mở dữ liệu cũ. Story reply đi tới Chat, quyền và hạn Story tiếp tục do luồng hiện có kiểm.
- Worker gửi ngoài transaction nguồn, có lease/retry/idempotence; lỗi FCM không rollback Chat. Preview chung và data chỉ gồm `v/eventId/kind/recipientId`. `SENT` nghĩa provider chấp nhận gửi, không phải receipt thiết bị.

## Các blocker và thao tác thủ công

1. **Chủ dự án xác nhận chưa có Firebase Project**, yêu cầu hướng dẫn tạo mới. Mục 2 của hướng dẫn đã có các bước Create project → Project ID → đăng ký Android app **`vn.cirvia.cirvia_mobile`**. Agent không tự tạo project trên tài khoản Google.
2. Tải **`mobile/android/app/google-services.json`** thật; file hiện thiếu. Không cần `firebase_options.dart` với đường initialize hiện tại.
3. Bật FCM HTTP v1, chuẩn bị service-account JSON có quyền gửi trên project đích, lưu ngoài repo; đặt **`CIRVIA_FCM_ENABLED`**, **`CIRVIA_FCM_PROJECT_ID`**, **`GOOGLE_APPLICATION_CREDENTIALS`** cho Backend. Các nguồn local được kiểm đều chưa đặt. Restart Backend và kiểm authenticated GET `/api/v1/push/status`; cả hai boolean true vẫn chưa chứng minh quyền/network/send live.
4. APK hiện có chưa tích hợp Firebase Messaging. Chủ dự án cần tự chuẩn bị hoặc cấp phép riêng bước Android build/run với **`--dart-define=FCM_ENABLED=true`**, giữ DATA_MODE=api và REST host `10.0.2.2:8888`. Agent chưa được phép chạy bước này; không cần clean.
5. Bật hai AVD hiện có, đăng nhập hai tài khoản thật được phép, bật **Cài đặt → Thông báo đẩy** và permission Android. Thực hiện ma trận L01–L15 trong [hướng dẫn](../notifications/FCM_SETUP_AND_LIVE_VERIFICATION.md); ghi riêng PASS/FAIL/BLOCKED từng subtype/trạng thái. Không INSERT thông báo giả vào DB chính.

Không tạo Firebase project/key hay cấp IAM thay chủ dự án. Không gọi FCM/AI thật, không sửa migration hay áp dụng Flyway vào DB chính, không tự xử phạt tài khoản và không chuyển T32. H2 test dựng schema fixture từ SQL hiện có trên DB bộ nhớ riêng; lượt MariaDB dùng DB fixture V20 đã chuẩn bị trước.

## File thay đổi trong lượt này

- `mobile/android/settings.gradle`, `mobile/android/app/build.gradle`: nối Google Services vào bộ Gradle Groovy hiện hành.
- `backend/.env.example`: mẫu ba biến FCM; `backend/src/test/java/vn/cirvia/notifications/PushIntegrationTest.java`: assertion trạng thái retry của Chat.
- `docs/notifications/FCM_INTEGRATION_CONTRACT.md`: sửa thông tin Gradle/credential lookup và liên kết hướng dẫn.
- `docs/notifications/FCM_SETUP_AND_LIVE_VERIFICATION.md`: hướng dẫn Console/credentials/Android và checklist live.
- `docs/testing/T31_10_FCM_VERIFICATION_REPORT.md`, `docs/testing/T31_10_FCM_VERIFICATION_EVIDENCE.json`: báo cáo và metadata đã làm sạch.

Các thay đổi trước verification được giữ nguyên; không sửa app presentation, API contract, WebSocket, database/schema, dependency/lockfile hay các module khác trong lượt này.

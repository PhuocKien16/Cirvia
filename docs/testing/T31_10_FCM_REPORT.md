# Báo cáo T31.9 → T31.10 FCM

Ngày: 21/11/2026. Thực hiện theo prompt AUTO, hoàn thiện T31.9 trước và tiếp tục FCM trong cùng phạm vi. Tài liệu bàn giao T31.9: [T31_9_ENFORCEMENT_HANDOFF.md](T31_9_ENFORCEMENT_HANDOFF.md). Không triển khai T32.

## Trạng thái

**Phần code/integration và kiểm thử local đã triển khai. Push Android qua Firebase thật: BLOCKED bởi cấu hình và native build chưa được cấp/chạy. Không coi mock gateway hoặc Flutter VM test là live push.**

T31.9 bổ sung workflow Admin HIDE/RESTORE, owner appeal, ACCEPT/REJECT, audit/inbox và severe soft-delete tối thiểu 30 ngày. Giữ dữ liệu nguồn, không purge. Web Admin có màn Khiếu nại và thao tác kiểm duyệt; Flutter có Nội dung & khiếu nại và inbox liên quan. Rà soát cuối chặn DELETE Admin cũ bỏ qua active HIDE/hold, khóa nguồn theo thứ tự thống nhất, và giữ quyền báo cáo sau block mà không trả nội dung/tác giả của nguồn không đọc được.

T31.10 dùng sự kiện Chat/Friends/Moderation thật; bổ sung activity inbox cho comment/reaction, registry thiết bị/phiên, hàng đợi và worker có retry/lease. Gửi sau commit, không rollback hành động nguồn khi FCM lỗi. Token không được trả qua API hoặc log. Metadata/preview không có Chat body, URL media hay lý do kiểm duyệt. SDK mặc định tắt; không có lời gọi Firebase thật trong task này.

Flutter xử lý opt-in/permission, token refresh, logout/đổi tài khoản, foreground refresh, cold/background tap và kiểm quyền lại. Counter lấy Backend; Chat unread độc lập với Friends + Content + Activity. Tất cả/Tin nhắn và theme Cirvia Light/Dark được giữ.

## Kiểm thử thực tế

| Kiểm tra | Kết quả | Phạm vi thực sự |
|---|---|---|
| T31.9 workflow/policy/private media | PASS: 50 test | H2/MockMvc, không gọi AI thật |
| T31.9 Reports privacy/review/security ban đầu | PASS: 19 test | Nguồn xóa, hidden/root ẩn, role và snippet |
| Hồi quy Backend rộng T31.9 lần đầu | FAIL: 5/417; 18 SKIPPED | Đã xử lý các lỗi chính sách Report, staged/private media và fixture mật khẩu; không giấu lượt FAIL |
| Chạy lại các suite lỗi T31.9 | PASS: 42, SKIPPED: 2 / 44 | Không có failure/error; không tuyên bố đã chạy lại toàn bộ 417 test |
| FCM ban đầu H2 | PASS: 10/10 | Gateway **MOCKED**, REST/SQL/transaction thật |
| FCM trên MariaDB 10.11.16 qua MySQL driver | PASS: lượt đầu 15/15; lượt cuối **28/28** | Lượt cuối gồm **14 FCM integration trên MariaDB + 2 gateway unit + 12 Reaction integration trên H2**. DB mới `cirvia_t3110_e2e_20261121_001`, migrate V1–V20; chỉ fixture tổng hợp, không copy user data; gateway MOCKED |
| Hồi quy H2 sau FCM | PASS: 65, SKIPPED: 5 / 70 | Enforce/Appeal, private media, Reports, Reaction, Story, FCM; 5 Audio test bị skip vì chưa truyền fixture, được chạy riêng tiếp theo |
| Audio native + Reports/block + gate DELETE cũ và FCM | **PASS: 51, SKIPPED: 2 / 53**, 0 failure/error | Có **4 Audio native PASS** bằng fixture AAC-LC/M4A/video/MP3 và FFmpeg/ffprobe hiện có; **14 workflow/hold PASS**, 9 Reports privacy PASS. Hai skip là ca yêu cầu DB riêng V16 và blocking concurrency, không phải test Android |
| Reaction no-op/retry sau lượt trên | PASS trong lượt 28/28 cuối | So type thực tế trước ghi; PUT không đổi và legacy LIKE không đổi không tạo notification mới, kể cả khi event cũ không còn trong ledger |
| Phân lớp Controller → Service sau refactor status | PASS: 1/1 | Chạy lại Spring context và API token/status/auth/owner injection; Controller không truy cập repository trực tiếp |
| Flutter FCM + owner workflow + Friends + theme | PASS: 34/34 | Bản sao `.guard/t31_7/test-project` trên E:, gateway/platform/repository mock rõ ràng |
| Dart analyze vùng thay đổi | PASS về error/warning: 0/0; 3 INFO | Ba token API FlutterFire còn được hỗ trợ nhưng deprecated; không suppress rule |
| Web Admin Vitest | **PASS: 119/119 ở lượt cuối** | Có 4 test workflow mới, không mock dữ liệu runtime |
| Vue TypeScript + Vite build | **PASS ở lượt cuối** | Có cảnh báo chunk size, không thay giới hạn để vượt kiểm tra |
| Hợp đồng OpenAPI | PASS | YAML/JSON parse, 22 path refs và 36 schema refs được kiểm |
| Android build/clean/run hoặc APK | KHÔNG CHẠY | Theo yêu cầu; `mobile/build` 1746 file được đối chiếu riêng |
| FCM foreground/background/terminated trên thiết bị thật | BLOCKED | Chưa có google-services.json/ADC; chưa build Android có plugin/config |

Các suite có phần trùng nhau; không cộng các dòng thành số test độc lập. REST được kiểm bằng Spring MockMvc, không phải live HTTP/push tới thiết bị. Log nằm ở `.guard/t31_9/` và `.guard/t31_10/`. Lượt MySQL đầu dừng vì PowerShell ErrorActionPreference=Stop biến cảnh báo JVM stderr thành lỗi harness; đã sửa để giữ exit code Maven và chạy lại thành công. Lượt bổ sung Audio/Report đầu ghi nhận 2 failure và 1 error: kiểm quyền bằng exception làm transaction Report rollback, và thiếu fixture video/MP3; đã sửa kiểm quyền boolean, cấp đủ fixture và chạy lại lượt 53 test nêu trên. Lượt Flutter từng bị automatic approval review từ chối do hạn mức duyệt; sau thời điểm khôi phục và yêu cầu tiếp tục của chủ dự án, đã chạy thành công 34/34. Đây không phải bằng chứng có push thật.

Các ca FCM đã kiểm: JWT/owner injection, không trả token, idempotent register, refresh/account switch, revoke đúng phiên, multi-device, retry REST không tạo event trùng, rollback không gửi/persist outbox, logout ngăn gửi, retry tối đa 5 lượt, UNREGISTERED đúng token-generation, hai worker claim một delivery, self notification, nhóm reaction theo actor/target/giờ, reaction no-op và legacy LIKE retry, gỡ reaction, source/parent hidden, block, recipient tap 404, ACCEPT appeal và source restore, Chat replay và lỗi gateway không làm mất tin nhắn.

## Migration và dữ liệu thật

- **V19** đã áp dụng sau backup + restore/checksum trên DB riêng. 26 bảng cũ giữ nguyên tại migration, 5 bảng mới rỗng, validate PASS, replay 0.
- **V20** được standing authorization trong prompt AUTO cho phép bổ sung. Backup `.local-backups/t31_10/cirvia-before-v20-20261121-104732.sql`, **144031 bytes**, SHA-256 `DC6860B86E6B75BDF698EA7CF3916D61CF3B9F041AC432BFA57C5FE5680D7363`. Đã restore vào `cirvia_t3110_validation_20261121_001`, so fingerprint 31 bảng cũ, migrate/validate/replay rồi kiểm backup còn khớp trước áp dụng main.
- Main V20: **31 bảng cũ giữ nguyên tại thời điểm migration**, 3 bảng push mới rỗng; không backfill/ALTER bảng cũ/DROP/xóa user data. Kiểm lại read-only lúc 11:04: V20, pending 0, validate PASS; cả ba bảng push vẫn 0 row. Vendor thực tế lúc đó: `5.5.5-10.11.16-MariaDB`.
- Bằng chứng metadata đã làm sạch: [T31_10_DATABASE_EVIDENCE.json](T31_10_DATABASE_EVIDENCE.json). Không xuất backup hoặc token ra Git/báo cáo. V1–V19 không bị sửa bởi FCM.

## File và API bàn giao

Danh sách file T31.9: [T31_9_CHANGED_FILES.json](T31_9_CHANGED_FILES.json). Danh sách FCM và các sửa T31.9 ở bước bàn giao cuối: [T31_10_CHANGED_FILES.json](T31_10_CHANGED_FILES.json). Bản kê có ghi các file không nằm trong phase snapshot; đó không tự đồng nghĩa file mới trong Git. Giữ toàn bộ thay đổi có sẵn của chủ dự án.

- Backend: `notifications/push/*`, internal notification events, adapter metadata Chat, hook Friends/Comment/Reaction/Content/Auth, V20; T31.9 nằm tại `enforcement/`, `appeals/`, content inbox, source guards và media read authorization.
- Flutter: `features/push/`, integration tại DI/app/router/Settings/Notifications, activity inbox; Android permission, Google services plugin có điều kiện, notification icon. `GeneratedPluginRegistrant.java` được **pub get** sinh cho hai FlutterFire plugin, không phải kết quả Android build.
- Firebase dependencies thêm đúng 7 package FlutterFire liên quan, không upgrade các package Flutter đang có. SDK Admin chỉ phục vụ FCM, không dùng Firebase Auth/Firestore/Storage.
- REST FCM: GET `/push/status`, PUT/DELETE `/push/devices/{installation}`, GET `/push/events/{id}`, GET `/notifications/activity`, GET `/notifications/activity/unread-count`, POST `/notifications/activity/{id}/read`; prefix `/api/v1`.
- Hợp đồng và hướng dẫn đầy đủ: [FCM_INTEGRATION_CONTRACT.md](../notifications/FCM_INTEGRATION_CONTRACT.md), `project/contracts/push.openapi.json`, `project/contracts/enforcement.openapi.json`.

## Checklist live — tất cả còn BLOCKED/chưa thực hiện

Cấu hình thủ công theo mục Thiết lập trong contract: Firebase project của chủ dự án, Android app đúng package, google-services.json local, ADC/service account ngoài Git với quyền gửi phù hợp, Backend env project/enabled, Android build có dart define FCM_ENABLED=true **chỉ khi chủ dự án cho phép build**. Không tự tạo key, truy cập Firebase Console hay cấp quyền tài khoản.

`adb devices`: lúc 01:07 chỉ có emulator-5554; lúc 10:47 không có thiết bị. Cần re-check emulator-5554 và emulator-5556 theo môi trường của chủ dự án; không báo đã test hai emulator khi chúng chưa kết nối. Cần Google Play services/image phù hợp và Android 13+ notification permission.

| Tình huống cần kiểm trên hai thiết bị được cấu hình | Kỳ vọng |
|---|---|
| Foreground, background, đóng bình thường, cold tap | Foreground không tạo card OS trùng; background/closed nhận generic card khi điều kiện cho phép; tap mở đúng nguồn sau auth |
| Text/image/video/voice/shared post và Story reply | Preview chung, đúng conversation; Story hết hạn/không có quyền không lộ media |
| Friends/comment/reaction, đổi/gỡ và self/block | Không tự gửi cho chính mình/blocked; grouping không spam; counts lấy REST |
| Admin HIDE/RESTORE và ACCEPT/REJECT | Chỉ quyết định Admin tạo push kiểm duyệt, không dùng AI flagged; source private không lộ qua preview |
| Denied, opt-out, mất mạng/reconnect, battery restrictions | Không báo đăng ký thành công khi OS chưa cho phép; thu hồi có trạng thái rõ; FCM best-effort |
| Multi-device, logout, refresh token, chuyển account | Owner/session/generation đúng; tap cũ không mở dữ liệu account khác; badge hệ thống/Chat độc lập |

## Giới hạn còn lại

- Live FCM/Android native và tương thích Gradle chưa xác minh. Flutter VM và mock gateway không thay thế được các bước đó.
- Token API trong SDK mới vẫn dùng được nhưng có deprecation; FID/register là hợp đồng khác, chưa tự đổi schema sang FID. Java setToken cũng có cảnh báo deprecation khi compile.
- Không có event bền vững cho xử phạt tài khoản; không tự thêm khóa/xóa tài khoản. Permanent purge và auto-enforcement đều không bật.
- Không thể thu hồi chắc chắn card đã được FCM chấp nhận trước logout/block; không có private content trong card và tap kiểm quyền lại. FCM timeout có thể làm gửi lại; eventId/tag giúp thay card, không hứa exactly-once.
- Không thể thu hồi bản sao media đã tải hoặc URL bên thứ ba quản lý. Local uploads được kiểm quyền trước đọc bytes. Không phát triển ngoài hai task hoặc tự chuyển T32.

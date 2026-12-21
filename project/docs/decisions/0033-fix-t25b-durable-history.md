# FIX-T25B — lịch sử AI bền vững và Admin Center

Ngày 18/11/2026. Phạm vi Backend moderation, hai source adapter posts/comments và Web Admin moderation.
Không sửa Flutter, thiết kế W1, workflow enforcement/appeal hoặc triển khai T27.

## Nguyên nhân được xác nhận

Trước FIX-T25B, `ModerationTrigger` đã gọi OpenAI sau commit qua worker T25A khi cấu hình hợp lệ, nhưng
`ModerationEngine` chỉ giữ `IN_MEMORY_ONLY`. DB MariaDB 10.11.16 có Flyway V1–V12 và không có hai bảng AI.
Controller/OpenAPI runtime không có `/admin/moderation/**`. `ModerationView.vue` chỉ chứa trang thông báo và
không có API repository/composable. Vì vậy key hoạt động trong PowerShell cũng chưa tạo được lịch sử Admin.

Môi trường process/User/Machine và IDE được kiểm tra ban đầu không có OPENAI_API_KEY; enabled mặc định false.
Không suy luận lỗi CORS: các request/preflight Moderation trên Chrome sau khi triển khai đều 200, không failed.

## Phê duyệt và database

Người dùng duyệt rõ: **“Duyệt V13 và áp dụng sau backup”**. DDL của
`V13__moderation_history.sql` khớp đề xuất review 0028, chỉ tạo `moderation_jobs` và `moderation_analyses`.
Full dump trước migration: `backend/target/fix-t25b/backups/cirvia-before-v13.sql` (53.434 bytes), SHA-256
`B93E93C500BEA170B2966B005BB6C043152720CA0B2C0E4E71A7E50E48782BC8`.
Flyway đối chiếu baseline V1–V12, vendor MariaDB và duy nhất pending V13, validate checksum rồi migrate lên V13;
validate V1–V13 sau đó thành công. Không repair, tắt validate, sửa history hoặc áp dụng V14.
Hai bảng có 0 bản ghi ngay sau migration. Backup và log được giữ trong target bị Git ignore.

## Luồng dữ liệu

1. Post create/edit và comment create gọi trigger với ID và text đã lưu/trim. Chưa có API comment edit nên
   không thêm luồng chỉnh sửa bình luận trong task này.
2. Khi schema sẵn sàng, JDBC đăng ký job trong cùng transaction nội dung. Rollback không để lại job và không
   gọi AI. Unique key gồm target ID, fingerprint SHA-256, model, rule/ranking version và redaction version.
3. Sau commit, bounded executor claim job trong transaction riêng, kiểm tra source còn đúng phiên bản rồi
   gọi provider ngoài transaction. Scheduler nhận lại QUEUED hoặc lease hết hạn sau restart; không quét toàn
   bộ nội dung cũ, không tự retry liên tục các phản hồi lỗi.
4. Lưu phản hồi provider thật và policy trong `moderation_analyses`, gồm category flags/scores/input types,
   model/request ID, provider attempt count, action/priority/risk score nullable, reason/error và thời hạn.
   Khi timeout/disabled/missing key, lưu đúng trạng thái, không đổi thành ALLOW/LOW/0. HTTP đăng nội dung vẫn
   thành công. Không lưu text, profile, session hoặc key trong hai bảng AI.
5. Nội dung không đổi dùng lại kết quả còn hạn; sửa text tạo job phiên bản mới và supersede job cũ. Phản hồi
   thật đến trong lúc edit vẫn được giữ trong history, không gắn text mới với kết quả cũ. Text đã xóa/khác
   fingerprint không được phục dựng trong list/detail. ADMIN có quyền xem context HIDDEN hiện có.

Khi schema thiếu, legacy bounded RAM engine vẫn hoạt động theo khả năng cũ; `/status` báo SCHEMA_MISSING,
Admin history không giả vờ có dữ liệu từ RAM. Lỗi DB/read được trả bằng safe code, không giả một page rỗng.

## Hợp đồng API đã triển khai

Chỉ GET, được bảo vệ bởi SecurityConfig `/admin/**` và @PreAuthorize ADMIN ở controller/service:

| API dưới `/api/v1/admin/moderation` | Dữ liệu |
|---|---|
| `/status` | Cấu hình Spring đã bind: enabled, keyConfigured boolean, model, storageState, observeOnly, rankingEnabled, ruleVersion, pendingInProcess |
| `/analyses` | Page lịch sử MySQL và context nguồn được phép; không trả JPA entity |
| `/analyses/{id}` | Phản hồi/policy đã lưu, fingerprint, model, thời gian, raw category scores, error/reasons; text nullable |
| `/statistics` | Count toàn tập theo cùng bộ lọc: totalRecords, completed, needsReview, highPriority, failed, unavailable, asOf |

Contract chính xác: `project/contracts/openapi.yaml`. `view=current` là latest attempt mỗi job chưa superseded;
`view=history` là mọi attempt đã lưu. Filter: targetType, analysisStatus, priorityLevel, recommendedAction,
flagged, true category, `[from,to)`, order allowlist; page bắt đầu 0, size 1–50. `q` tìm exact source ID hoặc
substring literal provider request ID/reason code, không nhận là tìm toàn văn bài viết/tên tác giả.
Statistics không bị giới hạn bởi page/size. 400 sai filter/ID, 403 anonymous/USER, 404 detail không có,
503 SCHEMA_MISSING/DATABASE_UNAVAILABLE/MODERATION_READ_FAILED; không trả provider body hay exception message.

Default policy T25A vẫn cho priority LOW/MEDIUM/HIGH từ cờ category, observe-only. Numeric ranking yêu cầu
version, weights và thresholds cấu hình rõ ràng nên `riskPriorityScore` mặc định null. UI hiển thị “Chưa cấu
hình thang điểm” và điểm gốc 0–1 riêng; không dựng một Risk Score 0–100 hoặc precision/recall giả.
Không có manual AI review audit, hide/restore/warn/appeal API trong schema V13; liên kết dùng công cụ Posts,
Comments, Reports hiện có. Không nhận ReportState là trạng thái AI hay tự enforcement theo priority.

## Cấu hình và Web Admin

Spring import `backend/.env.local` từ cwd root hoặc `.env.local` từ cwd backend dạng properties NAME=value.
File bị Git ignore; môi trường process có ưu tiên cao hơn. `.env.example` là template. Key không vào Git,
VITE/Dart, API response hoặc log. `/status` không gọi OpenAI và không khẳng định keyConfigured là key hợp lệ.
Mọi thay đổi file/env cần restart JVM. Giữ default enabled=false cho môi trường chưa bật rõ ràng; file local
của lượt FIX-T25B bật observe-only bằng CIRVIA_MODERATION_ENABLED=true.

Import file local chỉ kích hoạt khi profile khác test. application-test.yml tắt AI và để key rỗng; các bài test
provider tự bật cấu hình giả lập trong test riêng. Một test kiểm tra private .env.local không được nạp khi chạy
profile test, kể cả khi máy dev đã có key thật. Không phát sinh OpenAI thật từ regression tests.

Web dùng typed repository → injected state → PrimeVue view trong W1. KPI/chart lấy statistics server, list
lọc/phân trang server, detail giữ đúng category nullable. State phân biệt thiếu API/schema, DB/network/API lỗi,
disabled/missing key, timeout/provider lỗi, empty thật và dữ liệu thật. Session đổi sẽ xóa dữ liệu, các response
cũ không được nạp lại. Link nội dung tái sử dụng PostDetailDialog và Comments theo postId; link quản lý nội
dung/Reports dùng các công cụ sẵn có.

Kết quả kiểm thử, trạng thái runtime và nghiệm thu OpenAI thật: [báo cáo FIX-T25B](../reports/fix-t25b-completion.md).

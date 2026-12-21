# FIX-T25B — AI Moderation Center

18/11/2026. Chỉ Backend/Web Admin trong FIX-T25B; không triển khai T27.

## Nguyên nhân gốc và thay đổi đã triển khai

Placeholder trước đây phản ánh ba mắt xích thiếu đã kiểm tra bằng source, OpenAPI runtime và database:

- T25A có automatic trigger sau commit nhưng kết quả chỉ nằm trong RAM (`IN_MEMORY_ONLY`).
- MariaDB dev `cirvia` 10.11.16 chỉ có Flyway V1–V12, chưa có moderation_jobs/moderation_analyses; không có
  controller/API truy vấn lịch sử hoặc thống kê AI.
- ModerationView chỉ là markup thông báo, chưa có repository/composable để gọi Backend.

Ngoài ra, môi trường Backend/IDE ban đầu chưa có OPENAI_API_KEY và moderation mặc định tắt. PowerShell gọi
OpenAI thành công không chứng minh JVM đang chạy nhận được biến môi trường đó. Không kết luận CORS: sau
triển khai, Chrome đã ghi nhận GET/OPTIONS Moderation 200, không có request failed hay lỗi JavaScript.

Khi key được bổ sung vào file local, Spring đã bind key nhưng file bọc giá trị trong dấu nháy. File đang được
đọc dạng Java properties nên cả dấu nháy đi vào Authorization và OpenAI trả AUTHENTICATION_ERROR. Đã chuẩn
hóa hai dấu nháy bao ngoài trong file Git-ignored, giữ nguyên key và các cấu hình còn lại, restart JVM. Sau đó
OpenAI trả phản hồi thành công cho bài viết và bình luận. Key không được in ra hoặc đưa vào Git/log.

Hiện đã nối luồng: post create/edit hoặc comment create → job cùng transaction nội dung → worker sau commit
→ OpenAI provider T25A → rule policy → hai bảng V13 → ADMIN APIs → Vue. Job được phục hồi sau restart/lease
hết hạn, dedup theo fingerprint/model/policy/redaction, lỗi provider không làm hỏng request đăng. Kết quả của
phiên bản cũ không được gắn văn bản mới. Không có API sửa bình luận trong Backend hiện tại nên không thêm.

Web hiện có KPI toàn tập theo bộ lọc, list/filter/search/page từ server, Risk Level, Risk Score nullable, categories,
dialog detail có raw scores, chart trạng thái từ aggregate thật và liên kết nguồn/Posts/Comments/Reports hiện có.
Empty/Error/thiếu API/schema/disabled/missing key/provider lỗi được phân biệt. Session đổi xóa dữ liệu và các
response cũ bị bỏ qua. Không có mock runtime hoặc bản ghi lịch sử được tạo bằng SQL để chứng minh thành công.

## Schema và hợp đồng API thật

Người dùng duyệt: **“Duyệt V13 và áp dụng sau backup”**. Full dump 53.434 bytes được kiểm SHA-256 trước khi
Flyway áp dụng duy nhất V13; validate V1–V13 thành công sau migration. DDL khớp SQL review ADR 0028.

Backup: `backend/target/fix-t25b/backups/cirvia-before-v13.sql`, SHA-256
`B93E93C500BEA170B2966B005BB6C043152720CA0B2C0E4E71A7E50E48782BC8`.
Không repair Flyway, không chỉnh migration cũ hoặc áp dụng V14. Không thay đổi dữ liệu bài viết/bình luận cũ.

| Bảng | Trách nhiệm |
|---|---|
| moderation_jobs | Target POST/COMMENT với FK posts/comments, fingerprint, model/policy/redaction version, trạng thái/lease/attempt và unique key dedup |
| moderation_analyses | Phản hồi OpenAI và gợi ý policy theo attempt; flags/scores/input types JSON, request/model, priority/risk score nullable, reasons/error và thời gian |
| posts, comments, users | Nguồn nội dung/tác giả hiện có; không thêm cột hay sửa nghiệp vụ |
| reports | Công cụ báo cáo hiện có, không dùng làm lịch sử AI |

Các endpoint đã xuất hiện trong OpenAPI của Backend cổng 8888:

| GET dưới `/api/v1/admin/moderation` | Kết quả |
|---|---|
| `/status` | enabled/keyConfigured boolean, storageState, model, observeOnly, rankingEnabled, ruleVersion, pendingInProcess |
| `/analyses` | Page MySQL, mặc định latest attempt mỗi job chưa superseded; view=history cho mọi attempt |
| `/analyses/{id}` | Stored result/policy và context nguồn; text null khi deleted/khác fingerprint |
| `/statistics` | Toàn tập theo cùng filter: totalRecords/completed/needsReview/highPriority/failed/unavailable/asOf |

Filters gồm targetType, analysisStatus, priorityLevel, recommendedAction, flagged, category, from/to, order,
view, q, page/size. `q` tìm exact source ID hoặc literal substring request ID/reason code, không phải tìm toàn
văn nội dung/tác giả. Statistics không lấy KPI từ một page. DTO/nullability và lỗi ghi trong
[OpenAPI](../../contracts/openapi.yaml) và [quyết định 0033](../decisions/0033-fix-t25b-durable-history.md).

ADMIN-only được bảo vệ cả SecurityConfig và controller/service. USER/anonymous bị từ chối, DTO công khai
không chứa dữ liệu AI nội bộ. Không trả/log API key, raw provider body hoặc exception message. HIDDEN context
chỉ qua API ADMIN; text DELETED không được phục dựng. Mode observe-only, không auto hide/delete/lock/warn.

## Kiểm thử thực tế

| Kiểm tra | Kết quả |
|---|---|
| Maven offline `-Dtest=... test package` cuối | 123 pass, 0 fail/0 skip: 62 moderation/config và 61 regression T22–T26 liên quan; BUILD SUCCESS |
| Maven package trước lượt cuối | BUILD SUCCESS; lượt cuối đã chạy test và package chung, Surefire tự bỏ qua execution trùng trong cùng cấu hình |
| Web `npm run test -- --run` | 89 pass / 9 files |
| Web `npm run build` | Thành công; còn cảnh báo bundle >500 kB hiện có, không tăng dependency |
| OpenAPI YAML/parser và 4 route/5 DTO schemas | Hợp lệ |
| Flyway MariaDB dev | V13 applied, V1–V13 validate thành công |
| Chrome với API thật, trước cấu hình key | GET/OPTIONS 200; KPI 0/0/0 và empty khớp database; cảnh báo thiếu key; filter gửi server; 1440/390px không overflow trang; 0 JS exceptions/0 failed requests |
| OpenAI thật qua Spring Boot, MySQL và Chrome | Post #11 → analysis #2 và comment #22 → analysis #3 COMPLETED, flagged=false; raw scores của 13 category mỗi record; giao diện KPI 2/0/0 khớp aggregate server |
| Chrome history/detail/source | Dialog hai record khớp JSON thật, link bài viết và quản lý bình luận đúng postId; history giữ lỗi xác thực #1, không hiện text phiên bản cũ; 0 JS exceptions/0 failed requests |
| Anonymous trên Backend thật | 403 cho cả 4 GET Moderation; USER/ADMIN boundary kiểm tra trong integration suite |
| Kiểm tra key trong source/artifact/Web bundle | Không phát hiện key; chỉ kiểm tra boolean, không in giá trị |
| Restart bản Backend cuối | Health UP, enabled/keyConfigured true, storage READY; current vẫn analysis #2/#3, history vẫn 3 records, không gọi lại provider |

Backend integration tests dùng database H2 cô lập và HTTP stub của provider thực, không tạo dữ liệu giả trong
MySQL dev. Chúng xác nhận post create/edit/comment create thực sự gọi transport, persist đúng JSON và policy,
dedup nội dung không đổi, rollback đồng thời nội dung/outbox, stale content khi edit trong lúc gọi AI, timeout
ở cả post/comment, recovery lease, paging/filter/count và ADMIN/USER. Unit tests xác nhận disabled/missing
key không gọi nhà cung cấp, provider exception thành safe code. Regression kiểm tra hidden content, ownership,
T22 users, T23 content, T24 reports và pure policies enforcement/appeal.

Source baseline 1.801 file được giữ để đối chiếu. Không đổi source Flutter; toàn bộ 175 file mobile/build giữ
nguyên kích thước/mtime, không tạo build mobile. Không chạy bất kỳ lệnh Flutter/Android nào. File PNG 72 byte
do regression PostEditDeleteSecurityTest tạo được nhận diện theo fixture/thời gian và chuyển vào target làm
artifact kiểm thử, không xóa upload của người dùng. Không chuyển cache sang ổ C; Chrome profile/cache và tmp
của lượt này ở backend/target/fix-t25b trên ổ E. Thay đổi chưa commit có trước task được giữ nguyên.

## Trạng thái nghiệm thu và phần còn giới hạn

**Trang Moderation đã hiển thị dữ liệu AI thật**, được kiểm tra trong Chrome tại localhost:5173/moderation.
`/status` xác nhận enabled=true, keyConfigured=true, storageState=READY, observeOnly=true. Current view hiện
hai bản COMPLETED: bài #11/analysis #2 và bình luận #22/analysis #3, đều flagged=false, ALLOW và LOW.
KPI thật: đã phân tích 2, cần xem xét 0, ưu tiên cao 0. Query SELECT trực tiếp MariaDB đối chiếu status, model,
request ID, số lần gọi, category JSON và schema V13 thành công; dữ liệu không chỉ nằm trong cache.

Một batch kiểm thử dùng đúng một bài và một bình luận: 3 request OpenAI tổng cộng, gồm 1 lỗi xác thực do dấu
nháy và 2 phản hồi thành công sau sửa cấu hình. Lỗi analysis #1 được giữ trong history; không xóa/ghi đè kết
quả để tạo cảm giác thành công. Không gọi lại provider để làm đẹp số liệu. Nội dung đều còn PUBLISHED.
Lượt thật dùng ADMIN hiện có; USER paths được kiểm thử tự động bằng HTTP stub trong database cô lập.

Script kiểm thử Windows PowerShell 5 gặp vấn đề giải mã JSON UTF-8 không có charset khi đọc lại text; bản
retry của bài kiểm thử vì thế là một phiên bản text khác. Đối chiếu cuối dùng Chrome native JSON UTF-8 và
SELECT MySQL, không dùng phần text bị giải mã sai của artifact PowerShell. Bài/bình luận kiểm thử được giữ
nguyên sau đối chiếu, không phát sinh thêm lượt AI để thay đổi mẫu minh họa. Không có chỉnh sửa nội dung cũ
của người dùng. Kiểm thử dedup cùng fingerprint đã pass riêng trong integration suite.

Numeric `riskPriorityScore` chưa có cấu hình version/weights/thresholds nên vẫn null theo policy T25A; UI ghi
rõ “Chưa cấu hình thang điểm”, raw category scores 0–1 và priority LOW/MEDIUM/HIGH vẫn lấy từ Backend.
Không tự đặt weights/thresholds hoặc gán 0 cho lỗi/unknown. Schema V13 không có manual AI review audit,
enforcement/appeal workflow; task chỉ liên kết các công cụ quản lý hiện có và không dựng nút/endpoint giả.
Không cần migration khác để chạy lịch sử AI. V14 không thuộc phê duyệt này.

Mật khẩu USER mẫu trong hướng dẫn trả 401 khi kiểm tra DB dev; không reset/create tài khoản để vượt qua.
Tài khoản ADMIN hiện có đăng nhập thành công và đã dùng tạo hai nội dung kiểm thử thật; quyền/luồng USER đã
được kiểm thử qua các integration tests cô lập ở trên.

## Kiểm thử một bài viết và một bình luận

1. Cấu hình backend/.env.local dạng properties `NAME=value`, không shell export/quotes: key OPENAI_API_KEY
   do chủ dự án cung cấp và CIRVIA_MODERATION_ENABLED=true. File bị Git ignore; không dán key vào chat/log
   hoặc VITE. Chạy đúng một Backend cổng 8888 và restart khi thay file/env. Nếu dùng IDE, dừng lượt Backend
   nền FIX-T25B đang giữ cổng trước khi Run; PID hiện tại nằm tại target/fix-t25b/runtime-8888.pid.
2. Đăng nhập ADMIN, mở /moderation hoặc GET /status; xác nhận enabled=true, keyConfigured=true,
   storageState=READY, observeOnly=true. KeyConfigured chỉ chứng minh JVM đã bind key, không thay thế phản
   hồi OpenAI thành công. Không có startup backfill hoặc automatic enforcement.
3. Với tài khoản nội dung hợp lệ, đăng một bài văn bản lành mạnh qua app/API POST /api/v1/posts. Sau khi
   Backend xử lý, làm mới Moderation, lọc POST và ID. Mở detail, kiểm tra COMPLETED, providerRequestId,
   category scores và fingerprint. Cờ flagged=false vẫn là một phân tích đã hoàn thành, không phải empty.
4. Đăng một bình luận qua POST /api/v1/posts/{id}/comments. Lọc COMMENT và ID, kiểm tra kết quả tương tự;
   link nguồn mở đúng bài và trang quản lý bình luận theo postId. Đối chiếu hai bảng bằng query read-only nếu cần.
5. Không gọi lại toàn lượt để tăng số liệu. Timeout/error phải hiện mã đúng và nội dung vẫn PUBLISHED; không
   tạo history bằng SQL hoặc sửa dữ liệu cũ. Kiểm thử sửa bài/dedup/timeout đã có trong suite tự động, tránh
   thêm các lượt tính phí chỉ để minh họa.

Evidence local (Git-ignored): backend/target/fix-t25b — migration.log, backup-metadata.json, backend-tests.log,
backend-regressions.log, backend-package.log, web-tests.log, web-build-final.log, browser-live.json/screenshots,
live-smoke-8888.json, status-after-key-restart.json, real-ai-smoke.json, real-ai-verified.json,
mysql-real-results.txt, browser-data.json, browser-navigation.json, secret-scan.json và scope-check.json.
Các artifact không chứa key/token; cấu hình local chứa key vẫn chỉ nằm ở backend/.env.local bị Git ignore.

Bản Backend cuối đang chạy nền cổng 8888, PID 17800 ở thời điểm bàn giao; luôn đối chiếu PID hiện tại trong
runtime-8888.pid và cổng trước khi dừng để chuyển sang Run trong IDE. `after-restart.json` xác nhận dữ liệu
bền vững và cấu hình sau restart. Chrome headless kiểm thử dùng profile/cache riêng trên E, được đóng sau khi
lưu evidence; Web Admin dev server hiện có được giữ nguyên.

## File thay đổi trong FIX-T25B

Đối chiếu baseline lúc bắt đầu task, gồm 31 file source/docs; không gộp các thay đổi chưa commit có trước:

```text
backend/.env.example
backend/src/main/resources/application.yml
backend/src/main/resources/db/migration/README.md
backend/src/main/resources/db/migration/V13__moderation_history.sql
backend/src/test/resources/application-test.yml
backend/src/main/java/vn/cirvia/moderation/README.md
backend/src/main/java/vn/cirvia/moderation/ModerationContent.java
backend/src/main/java/vn/cirvia/moderation/ModerationTrigger.java
backend/src/main/java/vn/cirvia/moderation/OpenAiModerationProvider.java
backend/src/main/java/vn/cirvia/moderation/controller/AdminModerationController.java
backend/src/main/java/vn/cirvia/moderation/repository/ModerationHistoryRepository.java
backend/src/main/java/vn/cirvia/moderation/service/AdminModerationService.java
backend/src/main/java/vn/cirvia/moderation/service/DurableModerationService.java
backend/src/main/java/vn/cirvia/posts/service/PostModerationSourceService.java
backend/src/main/java/vn/cirvia/comments/service/CommentModerationSourceService.java
backend/src/test/java/vn/cirvia/moderation/ModerationDisabledApiTest.java
backend/src/test/java/vn/cirvia/moderation/DurableModerationFailureTest.java
backend/src/test/java/vn/cirvia/moderation/DurableModerationIntegrationTest.java
web-admin/src/features/moderation/README.md
web-admin/src/features/moderation/domain/moderation.ts
web-admin/src/features/moderation/data/moderation-api-repository.ts
web-admin/src/features/moderation/application/moderation-state.ts
web-admin/src/features/moderation/application/use-moderation.ts
web-admin/src/features/moderation/presentation/moderation-format.ts
web-admin/src/features/moderation/presentation/views/ModerationView.vue
web-admin/tests/fix-t25b-pipeline.test.ts
project/contracts/openapi.yaml
project/docs/decisions/0028-t25a-moderation-proposal.md
project/docs/decisions/0029-t25b-moderation-read-contract-proposal.md
project/docs/decisions/0033-fix-t25b-durable-history.md
project/docs/reports/fix-t25b-completion.md
```

backend/.env.local được tạo/nạp và chuẩn hóa định dạng tại máy; đây là file private bị Git ignore, không liệt
kê key hoặc đưa vào source. Các helper, log, backup và screenshot chỉ ở backend/target/fix-t25b.

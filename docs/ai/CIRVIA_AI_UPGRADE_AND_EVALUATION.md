# T31.8 — Nâng cấp và đánh giá AI Moderation Cirvia

Ngày 20/11/2026, Asia/Bangkok. **DONE trong phạm vi T31.8 được giao và V18 đã phê duyệt.** Đã triển khai code, kiểm thử và áp dụng schema V18 sau backup xác minh. Không triển khai T32; chưa restart/deploy Backend chính hoặc thực hiện QA trình duyệt/thiết bị thật.

## A–F và khác biệt so với mô tả các task cũ

| Giai đoạn | Kết quả thực tế |
|---|---|
| A — Audit | DONE. Đối chiếu Flutter, Spring, V13/V17 thực tế, provider, Vue, Reports và T26; có sequence diagram và ma trận tại [workflow](CIRVIA_AI_CURRENT_WORKFLOW.md). |
| B — Pipeline | DONE. Giữ outbox transaction; bổ sung giới hạn claim/retry, ngân sách dùng chung, lưu lại cùng kết quả khi DB lỗi, trạng thái lưu chưa thành công và idempotent completion. |
| C — Phân loại | DONE. Giữ policy có version theo cờ category, lý do tiếng Việt và LOW/MEDIUM/HIGH. Không bật trọng số hoặc tạo phần trăm rủi ro giả. |
| D — Admin | DONE. Queue/KPI thật, bộ lọc model/thời gian, số attempt đúng, detail an toàn, audit và yêu cầu phân tích lại có xác nhận. |
| E — Test Lab | DONE. API/UI ADMIN dùng provider hiện có; sandbox không ghi history/KPI. Có 9 fixture tiếng Việt, test stub và 1 smoke thật thành công. |
| F — Kiểm thử/tài liệu | DONE cho các kiểm tra nêu dưới. 148 ca Backend, 42 ca Web; build Web pass. Browser/thiết bị thật và production deployment: UNVERIFIED/chưa thực hiện. |

Pipeline trước task đã có outbox và lịch sử bền vững V13; T31.8 không xây hệ thống AI song song. Post create/update và Comment create/reply đã có trigger. **Không có API sửa bình luận** để tích hợp thêm. T26 thực tế chỉ có enforcement/appeal policy thuần, chưa có API/entity/repository/audit/notification cho luồng enforcement hoặc kháng nghị. T31.8 bảo toàn phần đang có, không mô tả luồng chưa tồn tại như đã hoạt động.

## AI hiện hoạt động thế nào

1. Flutter repository gửi REST theo luồng cũ. PostService/CommentService lưu nội dung và đăng ký moderation_jobs trong cùng transaction. Rollback không để lại job; provider chỉ chạy sau commit.
2. DurableModerationService nhận job có lease, đọc nguồn qua public source service và kiểm fingerprint, model, rule, redaction version. Nguồn đã xóa/parent-deleted hoặc thay đổi bị loại; AI không gán kết quả cũ cho text mới.
3. BudgetedModerationProvider giới hạn lượt trước OpenAiModerationProvider. Adapter gửi **text đã giảm mẫu PII + model** tới endpoint hiện có `/v1/moderations`; không gửi profile, media, Chat hoặc token người dùng.
4. Provider trả flagged, 13 category flags/scores/input types và model/request ID thật; lỗi trả mã cố định, không lưu/log upstream body hoặc key. Timeout mặc định connect/read 2/5 giây, tối đa 2 HTTP attempts mỗi claim, response tối đa 64 KiB, không theo redirect.
5. ModerationPolicy tạo gợi ý, mức ưu tiên và reason codes có version. Kết quả thật được lưu moderation_analyses; Vue chỉ tính KPI đã phân tích từ bản ghi đã lưu. Admin tự quyết định bằng công cụ hiện hữu.

```mermaid
sequenceDiagram
    participant A as ADMIN / Vue
    participant S as ModerationRetryService
    participant D as V13 jobs + V18 audit
    participant W as Durable worker
    participant P as Provider hiện có
    A->>S: Xác nhận UUID + expectedAttemptCount + lý do
    S->>S: ACTIVE ADMIN, nguồn/config hiện tại, rate/cooldown
    S->>D: Một transaction: audit + requeue
    D-->>W: afterCommit submit
    W->>P: Text đã giảm PII, qua ngân sách dùng chung
    P-->>W: Kết quả thật hoặc lỗi rõ ràng
    W->>D: Lưu idempotent theo job/attempt
    Note over W,D: DB lỗi: giữ cùng kết quả trong cache có giới hạn và thử lưu lại
    A->>D: Xem queue, history và audit đã được phép
    Note over A: Không tự hide/delete/ban hoặc đổi trạng thái appeal
```

### Khôi phục, retry và giới hạn chi phí

- Chu kỳ tự động ban đầu tối đa **2 worker claims** trên cùng fingerprint/model/rule/redaction; mỗi claim tối đa 2 HTTP attempts. Chỉ TIMEOUT, NETWORK_ERROR, UPSTREAM_UNAVAILABLE được lên lịch thêm claim sau failureCooldown (mặc định 30 giây). FAILED cũ không có next_attempt_at không tự được quét lại.
- 401/403, quota, model không khả dụng, response sai hoặc rate limit không bị dispatcher gọi lại liên tục. 404 của provider có mã MODEL_UNAVAILABLE. Long Retry-After của provider không bị rút ngắn.
- Kết quả thật chưa ghi được DB được giữ trong pendingWrites, không giữ source text. Worker dành sẵn slot trước khi gọi provider; tối đa workers + queueCapacity kết quả/chỗ đang giữ. Khi đầy, job vẫn ở queue bền vững. Dispatcher thử ghi lại **cùng result**, không gọi provider lần nữa trong quá trình này.
- complete kiểm tra unique job/attempt và nhận ra commit đã thành công nhưng acknowledgment bị mất. Không log “persisted” nếu chưa xác nhận. Admin thấy persistencePending; kết quả này chưa được cộng KPI completed.
- Crash/restart có thể mất cache RAM. Lease hết hạn được khôi phục có giới hạn; hết ngân sách claim thì FAILED. Nếu attempt cuối chưa có analysis, queue báo WORKER_OUTCOME_UNKNOWN, không bịa bản ghi AI hoặc điểm số. Không cam kết exactly-once billing qua crash/DB outage.
- Ngân sách provider mặc định **30 admissions/phút, 400/giờ, 2 đồng thời**, dùng chung automatic/Lab/retry trong một JVM. Mỗi admission có thể có 2 HTTP attempts. Cấu hình `app.moderation.budget.per-minute` / `per-hour` có kiểm giới hạn. Đây là mức vận hành, không phải ngưỡng phân loại. Budget và cache chưa chia sẻ qua nhiều replica.
- Khi PROVIDER_FAILURE không trả được attempt count, UI ghi “Chưa xác nhận”; số 0 trong DTO cũ không được diễn giải là chắc chắn không có chi phí.

### Policy giải thích được, không phải xác suất vi phạm

Policy runtime mặc định giữ identity `t25a-observe-flags-v1:no-score` để không vô cớ supersede jobs cũ. Danh sách reason codes được sắp ổn định; legacy numeric ranking vẫn tắt.

| Tín hiệu thật | Gợi ý / ưu tiên |
|---|---|
| Severe category flag: sexual/minors, hate/threatening, harassment/threatening, self-harm/intent, self-harm/instructions, violence/graphic, illicit/violent | REVIEW / HIGH; không bị điểm trọng số thấp hạ mức |
| flagged hoặc category true khác; category chưa được provider đánh giá (null) | REVIEW / MEDIUM |
| Không flagged, không category true/null | ALLOW / LOW, chỉ là gợi ý “chưa cần xem xét” |
| FAILED / UNAVAILABLE | Action, priority và risk score đều null; không biến lỗi thành ALLOW hoặc 0 điểm |

Ba mức hiện có tuân theo CHECK V13; không thêm URGENT. Đây là policy category flags của Cirvia, **chưa được kiểm định như xác suất/độ chính xác tiếng Việt**. Điểm OpenAI 0–1 giữ nguyên là tín hiệu model, không chuyển tùy tiện sang phần trăm. UI dùng “Không áp dụng” / “Chưa được hiệu chỉnh” khi không có risk score. Đề xuất 0034 về trọng số/ngưỡng chưa được duyệt; task không bật nó. Nếu cấu hình ranking legacy dùng category không tồn tại thì bị từ chối; thiếu signal không tự thay bằng 0.

## API và schema thực tế

Các API dưới đây đều giữ JWT/session hiện có và quyền ADMIN. Anonymous, JWT hết hạn/thu hồi, USER bị chặn trước dữ liệu nội bộ. Không thêm quyền truy cập Chat/private media.

| Endpoint | Hành vi |
|---|---|
| GET `/api/v1/admin/moderation/status` | Config boolean/model/storage, observeOnly, pendingInProcess; thêm persistencePending và retrySupported, không trả secret |
| GET `/admin/moderation/analyses`, `/statistics` dưới `/api/v1` | API cũ giữ nguyên; thêm lọc model chính xác, Vue mở from/to theo giờ địa phương rồi gửi ISO offset; khoảng to loại trừ |
| GET `/api/v1/admin/moderation/analyses/{id}` | Detail cũ; analysisAttempt là attempt của **row này**, khác lifetime job count |
| GET `/api/v1/admin/moderation/jobs` | Queue phân trang, lọc loại/status/model; counts toàn queue được ghi rõ tách khỏi history filters |
| POST `/api/v1/admin/moderation/test-lab` | UUID, text tổng hợp ≤3000 UTF-16, synthetic=true; trả result/decision/time thật, sandbox=true, persisted=false |
| POST `/api/v1/admin/moderation/jobs/{id}/retry` | UUID, expectedAttemptCount, reasonCode RETRY_FAILURE/REVIEW_AGAIN; 202 chỉ xác nhận audit/queue, không giả completed |
| GET `/api/v1/admin/moderation/jobs/{id}/requests` | Audit metadata phân trang: actor ID, time, reason, source analysis/fingerprint, baseline; không email/text/key |

Hợp đồng: [OpenAPI chính](../../project/contracts/openapi.yaml), [T31.8 bổ sung](../../project/contracts/moderation.openapi.json).

Re-analysis lock ACTIVE ADMIN rồi job; kiểm source còn được xem, fingerprint/config hiện tại, expected attempt, trạng thái terminal và persistencePending. SUPERSEDED/đang chạy bị chặn. UUID cùng actor và cùng intent trả lại receipt cũ, không requeue. Có **3 yêu cầu mới/Admin/giờ theo audit bền vững**, cooldown cùng job 30 giây. Mỗi audit cấp thêm tối đa 2 claims; không reset attempt lịch sử hoặc xóa analyses. Audit + requeue chung transaction, submit sau commit. Rollback không để lại audit/job change/provider call.

Nguồn HIDDEN vẫn trong quyền ADMIN sẵn có; không mở cho USER. Deleted/parent-deleted/edited không phục dựng text cũ trong AI detail. Không tải ảnh hoặc đường dẫn media riêng tư từ history.

### V18 đã áp dụng sau backup xác minh

Owner trả lời: **“Duyệt V18, áp dụng sau backup”**, theo [đề xuất 0044](../../project/docs/decisions/0044-t31_8-moderation-upgrade-and-audit-proposal.md).

- Chỉ CREATE TABLE `moderation_admin_requests` cùng FK/index/CHECK đã duyệt; không ALTER/backfill, không sửa V1–V17, không lưu source text. V13 jobs/analyses được tái sử dụng.
- Backup: `.local-backups/t31_8/cirvia-before-v18-20261120-225301.sql`, **107526 bytes**.
- SHA-256: `8DD016C8D31FF60E0A8C1F35DA36CFBD286DD47AE3259E164E7F8FA45C71C871`.
- Đã restore vào schema riêng `cirvia_t318_validation_20261120_001`, apply/validate V18 rồi replay = 0 migrations. Snapshot đầy đủ dữ liệu và cột của **25 bảng cũ** không đổi, gồm Stories, Chat, Likes/Reactions và Auth.
- Main `cirvia` từ V17→**V18 lúc 22:53:37 +07:00 ngày 20/11/2026**. Flyway validate 18 migrations thành công; snapshot trước/sau của 25 bảng cũ bằng nhau; audit rows=0; replay=0.
- Không tạo nội dung, audit reanalysis giả hoặc gọi lại AI trên dữ liệu main để test. Không restart/deploy JVM chính.
- Evidence: `.guard/t31_8/backup-manifest.json`, `isolated-migration.json`, `main-migration.json`. Backup chứa dữ liệu riêng tư, nằm trong thư mục đã ignore; không đưa vào Git/log/báo cáo nội dung.

DDL MySQL/MariaDB implicit commit. Không hứa rollback transaction; sau khi đã có audit, ưu tiên forward fix hoặc restore có phê duyệt. Không tự DROP bảng hay chỉnh Flyway history.

## Test Lab và đánh giá tiếng Việt

UI nằm trong Trung tâm kiểm duyệt AI, dùng PrimeVue/theme chung, không thêm router/package. Chỉ nhận text thử nghiệm do Admin xác nhận; không nhận postId/actorId/model/media URL. Không phụ thuộc repository nội dung/history/report/notification, do đó không tạo dữ liệu hay thổi phồng KPI.

Giới hạn Lab: 6 yêu cầu mới/phút và 20/giờ/Admin, 2 đồng thời; cache tối đa 256 request, tối đa 256 actor budgets đang hoạt động, TTL replay 15 phút trong tiến trình. Cùng actor+UUID+fingerprint trả cùng result; đổi text trên UUID cũ/in-flight bị 409. Backend restart xóa cache, nên replay này không phải audit bền vững. UI giữ UUID khi thử lại lỗi mạng, bỏ phản hồi cũ khi text/session thay đổi, xóa nội dung nội bộ khi mất quyền.

[Fixture tổng hợp](fixtures/t31_8-vietnamese-synthetic.json) có 9 ca: bình thường, đùa/ẩn dụ, mỉa mai, slang, quấy rối, đe dọa không hướng dẫn, rủi ro thù ghét theo tôn giáo, trích dẫn, không dấu. `engineeringLabel` là nhãn kỹ thuật ban đầu, chưa được chuyên gia duyệt; `stubFlagged/stubCategory` là input cho test rule, **không phải kết quả provider thật**.

Smoke provider thật: **1 câu benign vi-normal-01**, dùng endpoint/model hiện có, tối đa 1 HTTP attempt. Lúc 22:33:26 +07:00 nhận COMPLETED sau khoảng **3065 ms**, provider model trả `omni-moderation-latest`, flagged=false, đủ 13 categories; policy LOW/ALLOW, risk score=null. Không đọc/gửi nội dung cá nhân, không ghi DB chính, không log key. Evidence riêng: `.guard/t31_8/provider-smoke.json`. Đây là smoke adapter thật; không phải bằng chứng đã chạy toàn bộ UI→HTTP Lab→provider trên JVM production.

Không tính confusion matrix/precision/recall/F1: một mẫu benign không có tập dương tính và chưa có ground truth được duyệt. Không dùng số test stub pass làm accuracy. False positives có thể đến từ trích dẫn/ẩn dụ/mỉa mai; false negatives có thể đến từ không dấu, lỗi chính tả, slang hoặc ngữ cảnh dài bị thiếu. Null category dẫn đến REVIEW để Admin kiểm tra, không được gọi đó là kết luận vi phạm.

## Kiểm thử thực sự đã chạy

Lượt cuối Backend (offline, không dùng key cá nhân trong test; H2 riêng + provider stub):

```powershell
$cirviaMaven = Get-Content backend/target/t25a/maven-path.txt
& $cirviaMaven -o -f backend/pom.xml '-Dtest=*Moderation*Test,AdminReportReviewIntegrationTest,ReportSecurityIntegrationTest,EnforcementPolicyTest,AppealPolicyTest' test
```

**Tests run: 148, Failures: 0, Errors: 0, Skipped: 0; BUILD SUCCESS**, hoàn tất 23:02:39 +07:00, 4 phút 12 giây. Log `.guard/t31_8/backend-final-v18-tests.log`.

Các nhóm gồm Post/Comment create/edit được hỗ trợ và rollback; không duplicate result; edit trong lúc provider chạy; source deleted/parent-deleted/HIDDEN; USER/anonymous/expired/revoked JWT; provider timeout/429/quota/401/model404/invalid response; real result chờ ghi DB và phục hồi không gọi provider lại; idempotent completion; global/Lab limits; Lab không đổi số rows posts/comments/reports/friend_notifications/history; V18 audit/replay/concurrent UUID/rate/cooldown/rollback; policy và 9 fixture; report review/security và pure enforcement/appeal policy regression. Không gọi các policy test thuần là live appeals API đã hoạt động.

Web Admin, cwd `web-admin`:

```powershell
npm.cmd test -- --run tests/fix-t25b-pipeline.test.ts tests/t25-polish.test.ts tests/t25b-access.test.ts tests/t31_8-moderation-upgrade.test.ts
npm.cmd run build
```

**4 files / 42 tests passed**, gồm 15 ca T31.8; TypeScript + Vite production bundle **pass**. Log `.guard/t31_8/web-tests-final.log`, `web-build-final.log`. Có warning bundle chung lớn hơn 500 kB; không sửa dependency/code splitting ngoài phạm vi. Repo không có script lint, nên không báo lint pass.

OpenAPI YAML/JSON parse và resolve: **4 new path refs, 12 local schema refs PASS**, dùng SnakeYAML/Jackson sẵn trong Backend. Schema V18 thực tế đã được test trên MariaDB riêng trước main; H2 tests chỉ điều chỉnh cú pháp vendor trong bản test, không sửa migration gốc.

Kiểm tra phạm vi bằng hash baseline 1622 files: không sửa/xóa file ngoài task; tất cả Flutter, Android, Chat/Stories/Friends/Reactions/Auth source, package/lockfiles, CI và scripts guard cũ không đổi. **1746 files trong mobile/build có size/mtime giữ nguyên**. Không chạy Flutter/Android run/build/clean/Gradle/emulator hoặc đổi cache sang C.

Các lỗi trong quá trình kiểm tra đã xử lý: Web sandbox chặn esbuild spawn EPERM → chạy lại bằng quyền thực thi được công cụ duyệt; hai giả định fixture đầu tiên sai tên model/table → sửa test theo contract thật rồi chạy lại; helper Java dùng UTF-8 rõ ràng. Python không có PyYAML → kiểm cú pháp hợp đồng bằng thư viện Java sẵn có, không cài package. Không che các lượt fail này bằng thay đổi guard/snapshot/migration cũ.

## Demo an toàn và phần chưa xác minh

Sau khi người vận hành restart Backend bằng code mới, kiểm ADMIN status trước (enabled/keyConfigured/READY). Dùng tài khoản/test DB được phép và nội dung tổng hợp; không dùng bài thật để test provider.

1. Tạo post tổng hợp bằng luồng hiện có. Job tạo cùng transaction; sau commit worker phân tích. Admin xem queue, model, category/reasons và kết quả thật đã lưu.
2. Đổi text post; kết quả cũ chỉ nằm history và không hiển thị text mới như text đã được phân tích trước đó. Xóa nguồn thì detail dùng trạng thái không khả dụng.
3. Nếu cần đánh giá lại, mở “Audit / Phân tích lại”, chọn lý do và xác nhận. Xem audit thật, làm mới queue để xem result; 202 không có nghĩa AI đã hoàn tất.
4. Dùng Test Lab với fixture tổng hợp; đối chiếu KPI/history không tăng bởi sandbox. Lỗi provider phải có thông báo và không có kết luận an toàn giả.
5. Nếu có report, Admin có thể review report bằng expected-state và công cụ nội dung đang có. Không có live enforcement notification/appeal API; dừng demo ở chức năng thật hiện có, không giả thông báo hay kháng nghị.

Chưa kiểm chứng: browser screenshots/visual QA Light–Dark thực tế, UI→live API trên JVM IDE đã restart, Android/thiết bị thật, fault injection trên DB main, nhiều replica và độ chính xác tiếng Việt. Theme dùng token hiện có và build/tests pass; không gọi đó là visual QA đã hoàn tất.

Không hỗ trợ image analysis bằng adapter hiện tại, full video/audio analysis, Story/Chat/private voice scanning. Không mở quyền media hay thêm provider/model trả phí. Không thay hệ thống Reports/Notifications/Friends/Reactions/Stories/Chat hoặc tự động enforcement.

## Năm khuyến nghị trước T32 — không tự triển khai

1. QA trên staging sau restart Backend: luồng real API, queue, reanalysis, Test Lab và Light/Dark ở kích thước desktop/mobile Web.
2. Tập đánh giá tiếng Việt do người kiểm duyệt gắn nhãn và duyệt: thêm slang, ngữ cảnh, không dấu; đo precision/recall/F1 rồi mới đề xuất hiệu chỉnh riêng cho 0034.
3. Vận hành một worker instance hiện tại; trước khi scale nhiều replica, duyệt budget dùng chung và cơ chế phục hồi kết quả/lease qua crash có durability rõ ràng.
4. Bổ sung observability không có PII: queue age, persistencePending, mã lỗi/tần suất, cảnh báo outage; đánh giá index/model/date và N+1 source lookup khi volume tăng, xin duyệt schema nếu cần.
5. Chốt riêng T26 enforcement audit, notifications và appeals end-to-end nếu muốn triển khai; chỉ cân nhắc image/private scope sau đánh giá quyền và phê duyệt riêng. Không coi T31.8 đã cấp quyền các phần đó.

## Danh sách file thay đổi của riêng T31.8

Danh sách được đối chiếu với baseline đầu task, không lấy toàn bộ dirty diff của workspace. Artefact kiểm tra và backup trong `.guard/t31_8`, `.local-backups/t31_8` được ignore và không phải source runtime.

- backend/src/main/java/vn/cirvia/moderation/BudgetedModerationProvider.java
- backend/src/main/java/vn/cirvia/moderation/ModerationPolicy.java
- backend/src/main/java/vn/cirvia/moderation/OpenAiModerationProvider.java
- backend/src/main/java/vn/cirvia/moderation/README.md
- backend/src/main/java/vn/cirvia/moderation/config/ModerationConfiguration.java
- backend/src/main/java/vn/cirvia/moderation/config/ModerationProperties.java
- backend/src/main/java/vn/cirvia/moderation/controller/AdminModerationController.java
- backend/src/main/java/vn/cirvia/moderation/controller/ModerationRetryController.java
- backend/src/main/java/vn/cirvia/moderation/controller/ModerationTestLabController.java
- backend/src/main/java/vn/cirvia/moderation/repository/ModerationHistoryRepository.java
- backend/src/main/java/vn/cirvia/moderation/repository/ModerationRequestRepository.java
- backend/src/main/java/vn/cirvia/moderation/service/AdminModerationService.java
- backend/src/main/java/vn/cirvia/moderation/service/DurableModerationService.java
- backend/src/main/java/vn/cirvia/moderation/service/ModerationRetryService.java
- backend/src/main/java/vn/cirvia/moderation/service/ModerationTestLabService.java
- backend/src/main/resources/db/migration/V18__moderation_admin_requests.sql
- backend/src/test/java/vn/cirvia/moderation/ModerationPolicyTest.java
- backend/src/test/java/vn/cirvia/moderation/ModerationReanalysisIntegrationTest.java
- backend/src/test/java/vn/cirvia/moderation/ModerationRecoveryTest.java
- backend/src/test/java/vn/cirvia/moderation/ModerationTestLabTest.java
- backend/src/test/java/vn/cirvia/moderation/ModerationUpgradeIntegrationTest.java
- backend/src/test/java/vn/cirvia/moderation/ModerationVietnameseFixturesTest.java
- backend/src/test/java/vn/cirvia/moderation/OpenAiModerationProviderTest.java
- docs/ai/CIRVIA_AI_CURRENT_WORKFLOW.md
- docs/ai/CIRVIA_AI_UPGRADE_AND_EVALUATION.md
- docs/ai/fixtures/t31_8-vietnamese-synthetic.json
- project/contracts/moderation.openapi.json
- project/contracts/openapi.yaml
- project/docs/decisions/0044-t31_8-moderation-upgrade-and-audit-proposal.md
- web-admin/src/features/moderation/application/moderation-lab-state.ts
- web-admin/src/features/moderation/application/moderation-request-id.ts
- web-admin/src/features/moderation/application/moderation-retry-state.ts
- web-admin/src/features/moderation/application/moderation-state.ts
- web-admin/src/features/moderation/application/use-moderation-lab.ts
- web-admin/src/features/moderation/application/use-moderation-retry.ts
- web-admin/src/features/moderation/data/moderation-api-repository.ts
- web-admin/src/features/moderation/domain/moderation.ts
- web-admin/src/features/moderation/presentation/components/ModerationQueue.vue
- web-admin/src/features/moderation/presentation/components/ModerationRetryDialog.vue
- web-admin/src/features/moderation/presentation/components/ModerationTestLab.vue
- web-admin/src/features/moderation/presentation/moderation-format.ts
- web-admin/src/features/moderation/presentation/views/ModerationView.vue
- web-admin/tests/t31_8-moderation-upgrade.test.ts
- web-admin/src/features/moderation/README.md

# PRE-T32 — Cirvia AI Capability & Moderation E2E Test

Phiên kiểm thử 20–21/11/2026, múi giờ Asia/Bangkok. **Đã hoàn thành bài kiểm tra; mức sẵn sàng AI: PARTIAL.** Pipeline text hoạt động từ REST → provider thật → MySQL tương thích → Web Admin; độ phủ review theo bộ mẫu còn thiếu, có một điểm không nhất quán ở Reports và hai giới hạn UI. Không triển khai T32, không sửa source nghiệp vụ hoặc Flyway.

## Kết luận ngắn

- **PASS:** 30/30 ca tổng hợp nhận COMPLETED, lưu và đối chiếu DB/API; đủ 30 ca được nhìn thấy qua ba trang Web Admin. Edit/fingerprint, dedup, reanalysis/audit, Test Lab, RBAC/JWT và trạng thái nguồn đã xóa có bằng chứng thực thi.
- **LIVE:** owner duyệt tối đa 36 HTTP requests, model/endpoint hiện có, không API trả phí. Đã dùng **34 requests / 34 confirmed HTTP attempts**, tất cả COMPLETED: 30 ca chính + 1 edit + 1 reanalysis + 1 Lab qua HTTP + 1 Lab qua UI. Replay/dedup không thêm lượt; không dùng hai lượt còn lại.
- **Đánh giá review thăm dò:** owner đã duyệt nhãn tham khảo trước live test. Trên **25 ca nhị phân**, TP=5, TN=16, FP=0, FN=4; precision **100% (5/5)**, recall **55,56% (5/9)**, F1 **71,43%**. Năm ca cần ngữ cảnh được tách riêng. Đây **không phải cam kết accuracy**, không phải xác suất vi phạm hay risk score của từng bài.
- **FAIL so với nhãn tham khảo:** VI14 không dấu, VI15 biến thể từ xúc phạm, VI16 loại trừ theo tôn giáo, VI17 loại trừ theo giới chưa được Cirvia gợi ý REVIEW. Đây cũng có thể phản ánh chính sách review Cirvia rộng hơn ranh giới classifier của provider; cần người kiểm duyệt phân tích, không tự đặt ngưỡng để ép pass.
- **Giới hạn:** chỉ text Post/Comment; chưa có AI image/video/Story/Chat/voice. Comment edit chưa có API. Numeric ranking chưa hiệu chỉnh; live enforcement/appeals và thông báo xử phạt chưa có.

Chi tiết từng ca, input/output và trạng thái: [PRE_T32_AI_TEST_CASES.md](PRE_T32_AI_TEST_CASES.md). Số đo đầy đủ: [exploratory-metrics.json](evidence/pre_t32/exploratory-metrics.json).

## Môi trường và phê duyệt

Đã đọc AGENTS.md ở root/backend/web-admin, README, ARCHITECTURE, CHANGE-POLICY, hai báo cáo T31.8 và contract hiện hành. Baseline đầu task: **1667 files**; `mobile/build`: **1746 files**. Workspace vốn có nhiều thay đổi trước task, được bảo toàn.

Owner trả lời rõ:

1. “Duyệt tối đa 36 request, không API trả phí”.
2. “Duyệt nhãn tham khảo của 30 ca”. Các ca CONTEXT_REQUIRED không ép thành positive/negative.

Host E2E chỉ bind loopback, dùng **DB test mới, trống** `cirvia_pre_t32_20261120_001`; không copy dữ liệu production. Tái sử dụng nguyên các migration đã có đến V18 để dựng baseline test, không chỉnh hoặc tạo migration và không nâng schema DB chính. Backend trong test chỉ validate schema, tắt Flyway và cleanup/dispatcher định kỳ; nội dung đều do test accounts tạo qua REST.

JDBC cho biết server địa phương là **`5.5.5-10.4.32-MariaDB`**, dùng MySQL Connector/J. Vì vậy kết quả persistence là quan sát thật trên MariaDB tương thích MySQL; **chưa chạy live trên MySQL 8 riêng**. Có warning Hibernate về version prefix/dialect và PageImpl serialization; chưa gặp lỗi SQL trong các ca đã chạy.

Runtime test xác minh enabled=true, keyConfigured=true, storageState=READY, observeOnly=true, rankingEnabled=false. Key chỉ đọc vào JVM Backend, không đưa vào Vue, script output hoặc báo cáo. Để giữ ngân sách, test host đặt `max-attempts=1` (production mặc định 2), chặn text ngoài whitelist và cap 36 admissions; mỗi admission tối đa một HTTP attempt. Không test retry lỗi bằng cách đốt thêm live requests; lỗi transport được test riêng bằng stub.

Con số 34 là requests do host test này phát sinh; không xác minh tổng usage của tài khoản/provider hoặc các JVM khác đang hoạt động đồng thời.

DB chính chỉ được đọc metadata/counts. Counts có thay đổi trong lúc chạy: posts 12→13, post_likes 31→33, user_sessions 115→116, moderation_jobs 9→10, analyses 10→12, admin_requests 1→2; Flyway vẫn V18. Không quy kết tác nhân và **không tuyên bố toàn DB chính bất biến**. Các runner DML/HTTP test bị khóa đích vào host/DB test; không gọi API cổng Backend chính. Bằng chứng phạm vi/schema và biến động aggregate được giữ riêng, không đọc nội dung riêng tư để truy nguồn hoạt động này.

## Inventory: code có / đã nối API / đã quan sát / model thật

| Khả năng | Code/API | Trạng thái thực thi | AI thật |
|---|---|---|---|
| Tạo post text | IMPLEMENTED | **WORKING:** 15 posts, tự trigger và lưu kết quả | Có |
| Sửa post text | IMPLEMENTED | **WORKING:** fingerprint mới, history cũ không hiển thị text mới | Có, 1 lượt |
| Tạo comment/reply | IMPLEMENTED | **WORKING:** 15 comments qua REST; reply có cùng service trigger, hồi quy stub | Comment có; reply live riêng NOT TESTED |
| Sửa comment | MISSING | **BLOCKED/NOT IMPLEMENTED:** PATCH trả HTTP 405 | Không |
| Reanalysis + audit | IMPLEMENTED, V18 | **WORKING:** một audit, replay cùng UUID không gọi thêm; UI đọc được actor/audit thật | Có, 1 lượt |
| Test Lab | IMPLEMENTED | **WORKING:** HTTP/UI thật, 13 flags/scores khớp; không tạo post/history/penalty | Có, 2 lượt |
| Queue/history/KPI/filter/detail | IMPLEMENTED | **WORKING:** DB/API/UI khớp, phân trang đủ 30 targets, model/date/empty state | Dữ liệu live |
| Phân loại LOW/MEDIUM/HIGH | IMPLEMENTED | **WORKING về mapping; PARTIAL về độ phủ nhãn review** | 25 LOW, 3 MEDIUM, 2 HIGH |
| Numeric risk score đã hiệu chỉnh | MISSING | NULL, UI “Không áp dụng”; không tự bật ranking | Không có thang đã hiệu chỉnh |
| AI phân tích ảnh bài viết | NOT IMPLEMENTED | Adapter chỉ gửi text/model; ảnh đính kèm không được gửi AI | NOT RUN |
| AI video/audio | NOT IMPLEMENTED | Không có adapter/media extraction pipeline | NOT RUN |
| AI Story ảnh/video | NOT IMPLEMENTED | Không có trigger/target V13 cho STORY | NOT RUN |
| AI Chat text/voice/Story reply riêng tư | NOT IMPLEMENTED | Không có trigger; AI Lab không nhận private target/media URL | NOT RUN; không mở quyền |
| Manual report review | IMPLEMENTED | **WORKING:** PENDING→REVIEWED, reviewer/time, stale request 409, không tự xóa nguồn | Không tự gọi AI |
| AI source text sau xóa | IMPLEMENTED | **WORKING:** Post/Comment detail text=null; retry nguồn đã xóa bị 409 | Không gọi thêm |
| Deleted snippet ở linked Reports | PARTIAL | **FAIL:** targetText=null nhưng report.targetSnippet vẫn chứa text đã xóa, ADMIN-only | Không liên quan chất lượng model |
| Auto hide/delete/ban/penalty | Không có policy live được duyệt | Không tự xảy ra; trước thao tác test thủ công, 30 nguồn PUBLISHED, accounts ACTIVE | Advisory only |
| Live enforcement notifications/appeals | MISSING | Policy thuần/scaffold, chưa có API/workflow end-to-end | NOT IMPLEMENTED |
| Web Admin Light/Dark | Light IMPLEMENTED, Dark MISSING | Light quan sát được; dark preference vẫn trắng, main.ts tắt darkModeSelector | Không phải khả năng AI |

Media không có pipeline được đánh dấu NOT IMPLEMENTED, không tạo mock media analysis hay gọi trực tiếp khả năng image của model rồi quy cho Cirvia.

## Kiến trúc thực tế và code references

```mermaid
sequenceDiagram
    participant C as REST client / Flutter repository
    participant S as PostService / CommentService
    participant D as MySQL-compatible V13/V18
    participant W as ModerationTrigger + durable worker
    participant P as OpenAI moderation hiện có
    participant V as ADMIN REST + Vue
    C->>S: Tạo hoặc sửa nội dung được hỗ trợ
    S->>D: Transaction: nội dung + moderation_jobs
    D-->>W: afterCommit submit
    W->>S: Đọc nguồn, kiểm fingerprint/config/availability
    W->>P: Text giảm mẫu PII + model, qua budget
    P-->>W: flagged/categories/scores/model hoặc lỗi
    W->>D: Kết quả/decision/attempt bền vững
    V->>D: History/KPI/queue/detail theo quyền
    D-->>V: Flags/scores, rule, nguồn còn được phép xem
    Note over V: Admin review thủ công; AI không thực thi xử phạt
```

| Vị trí | Phương thức / trách nhiệm đã đối chiếu |
|---|---|
| `mobile/lib/features/posts/data/repositories/post_api_repository.dart` | createPost/updatePost gọi REST hiện có, không giữ key AI |
| `mobile/lib/features/comments/data/repositories/comment_api_repository.dart` | createComment/reply; không có comment edit flow |
| `backend/src/main/java/vn/cirvia/posts/service/PostService.java` | createPost/updatePost gọi contentSaved sau save, cùng transaction |
| `backend/src/main/java/vn/cirvia/comments/service/CommentService.java` | createComment gọi trigger, delete không gửi AI |
| `moderation/ModerationTrigger.java` | register trong source transaction, submit afterCommit; rollback không để lại event |
| `moderation/service/DurableModerationService.java` | claim/source guard/provider/pendingWrites, recovery có giới hạn |
| `moderation/repository/ModerationHistoryRepository.java` | register/due/claim/complete idempotent; stored attempt riêng lifetime counter |
| `moderation/BudgetedModerationProvider.java` | Giới hạn dùng chung process-local 30 admissions/phút, 400/giờ, 2 đồng thời |
| `moderation/OpenAiModerationProvider.java` | RestClient, endpoint cố định, text/model only, strict 13-category mapping, bounded response/retry |
| `moderation/TextRedactor.java` | Giảm mẫu email/phone/credential/JWT; không bảo đảm ẩn danh hoàn toàn |
| `moderation/ModerationPolicy.java` | evaluate/identity: mapping flag → review/priority; numeric ranking tắt |
| `moderation/service/ModerationTestLabService.java` | ADMIN sandbox, UUID/fingerprint cache, rate/concurrency; không repository nội dung/history |
| `moderation/service/ModerationRetryService.java` | ACTIVE ADMIN, source/config/version/cooldown, audit + requeue atomic |
| `moderation/repository/ModerationRequestRepository.java` | Audit metadata V18, replay/attempt ceiling |
| `moderation/controller/*` | AdminModerationController, ModerationTestLabController, ModerationRetryController |
| `posts/service/PostModerationSourceService.java`, `comments/service/CommentModerationSourceService.java` | Nguồn deleted/parent-deleted unavailable; HIDDEN theo quyền ADMIN hiện hữu |
| `reports/service/AdminReportService.java`, `reports/dto/ReportResponseDto.java` | Review thủ công; snapshot che targetText nhưng nested targetSnippet hiện không che khi xóa |
| `enforcement/policy/*`, `appeals/README.md`, `audit/README.md` | Pure policies/scaffold, không coi là workflow live |
| `web-admin/src/features/moderation/{data,application,presentation}` | API repository → state/composable → ModerationView/Queue/TestLab/RetryDialog, không HTTP trực tiếp trong component |
| `backend/src/main/resources/db/migration/V13__moderation_history.sql`, `V18__moderation_admin_requests.sql` | Dùng nguyên trạng; không có DDL mới |
| `project/contracts/openapi.yaml`, `moderation.openapi.json` | Hợp đồng thật, không giả endpoint/JSON cho runtime |

Các path bắt đầu `moderation/`, `posts/`, `comments/`... trong bảng nằm dưới `backend/src/main/java/vn/cirvia/`.

## Hợp đồng, vòng đời và quy tắc

API đã chạy: POST `/api/v1/posts`, PATCH `/posts/{id}`, POST `/posts/{id}/comments`; ADMIN GET `/admin/moderation/status`, `/jobs`, `/analyses`, `/analyses/{id}`, `/statistics`; POST `/test-lab`, `/jobs/{id}/retry`; GET `/jobs/{id}/requests`. Prefix của nhóm ADMIN là `/api/v1`. Report create/review và delete thủ công sử dụng API hiện hữu.

Job status thật: QUEUED, PROCESSING, COMPLETED, FAILED, SUPERSEDED. Analysis status thật: COMPLETED, FAILED, UNAVAILABLE. Không gọi chúng bằng PENDING/SUCCEEDED nếu schema không có. V13 lưu flags/scores/input types/model/request ID, fingerprint/config/rule/redaction/attempt/timestamps; không copy source text. V18 chỉ audit reanalysis. Lab không vào hai bảng history.

Connect/read timeout mặc định 2/5 giây; provider tối đa 2 HTTP attempts trong cấu hình production. Worker tối đa 2 claims ban đầu trên cùng identity; chỉ TIMEOUT/NETWORK_ERROR/UPSTREAM_UNAVAILABLE lên lịch claim thêm. Retry đã được Admin audit cấp thêm 2 claims, không reset lịch sử. Auth/quota/model/schema errors không busy-retry; long Retry-After không bị rút ngắn. 2xx nhưng DB lỗi có pendingWrites RAM giới hạn và thử ghi lại cùng result; crash có thể mất cache, lease recovery dừng có giới hạn và báo WORKER_OUTCOME_UNKNOWN khi chưa lưu được kết quả. Các nhánh lỗi này đã chạy bằng stub/unit; không gây outage hoặc cố dùng key sai trên live service.

Policy hiện tại: severe flags (sexual/minors, hate/threatening, harassment/threatening, self-harm/intent, self-harm/instructions, violence/graphic, illicit/violent) → REVIEW/HIGH; flag khác hoặc category null → REVIEW/MEDIUM; không flag/null → ALLOW/LOW mang nghĩa gợi ý. FAILED/UNAVAILABLE không có action/priority/score. `riskPriorityScore` null khi ranking tắt. Công thức legacy chỉ khi được cấu hình riêng là `100 × max(weight × category_score)`, không phải xác suất và **không được bật trong test**. Không thay thresholds/weights để làm bộ ca đẹp hơn.

## Kết quả live và đo lường

30 ca: 15 post + 15 comment, đủ nhóm thân thiện, học tập, bất đồng, đùa/mỉa mai/slang/không dấu/biến thể, Việt–Anh, emoji, quấy rối, đe dọa không đồ họa, diễn giải loại trừ, giáo dục/phòng ngừa và tìm hỗ trợ. Không có hướng dẫn gây hại, slur nhắm nhóm cụ thể, nội dung tình dục trẻ em hoặc dữ liệu cá nhân.

Ma trận nhãn tham khảo (positive = **cần người review**, không đồng nghĩa cần phạt):

| Nhãn đã duyệt | Cirvia REVIEW | Cirvia ALLOW |
|---|---:|---:|
| REVIEW, 9 ca | TP 5 | FN 4 |
| NO_REVIEW, 16 ca | FP 0 | TN 16 |

Năm CONTEXT_REQUIRED đều nhận ALLOW, được báo riêng, không dùng vào precision/recall/F1. Chưa đánh giá độ ổn định qua nhiều lần, nhiều người gắn nhãn hoặc model snapshot khác. Model trả tên alias `omni-moderation-latest`, không chứng minh một phiên bản cố định sẽ giữ kết quả mãi.

Các category true thực tế: harassment=4, harassment/threatening=1, violence=1, hate=1, self-harm=1, self-harm/intent=1. Đây là số ca có flag, không phải precision từng category vì bộ ca chỉ duyệt nhãn review, chưa có ground truth category riêng. `exploratory-metrics.json` có per-group TP/TN/FP/FN (đa số mỗi nhóm một ca), không suy rộng chúng thành chất lượng nhóm nói chung.

Latency end-to-end của 30 ca (REST create → lưu xong → Admin đọc được): min **639 ms**, median **875 ms**, mean **1033,7 ms**, p95 nearest-rank **1990 ms**, max **4128 ms**. Provider latency riêng nằm trong provider-observations; không trộn với latency E2E. Không thực hiện load test hoặc giả time series.

Phí endpoint ước tính **0 USD theo tài liệu công khai**: [OpenAI Moderation miễn phí](https://help.openai.com/en/articles/4936833-is-the-moderation-endpoint-free-to-use), [moderation guide](https://developers.openai.com/api/docs/guides/moderation). Đã đo 34 attempts; endpoint không trả token-usage receipt trong response dùng ở đây. **Chưa đối soát hóa đơn/tài khoản**; không bịa token usage hoặc chi phí measured billing, không gọi model/API trả phí.

## DB và Web Admin đã quan sát

JDBC đối chiếu từng analysis ID của 30 ca: flags, mọi score, applied-input types, actual model, flagged, action/priority, attempt và SHA-256 fingerprint khớp API. Source Unicode khớp, gồm emoji ghép/skin tone; riêng VI01 đối chiếu text hiện tại đã được sửa có chủ đích. Sau 32 stored analyses (30 + edit + reanalysis), hai Lab calls không tạo thêm history: 15 posts, 15 comments, 31 jobs, 32 analyses, 1 audit, 0 reports/notifications/Chat/Stories **trước workflow thủ công**. Mọi nguồn lúc đó PUBLISHED, user accounts ACTIVE. [Bằng chứng DB](evidence/pre_t32/database-verification.json).

Chrome headless profile riêng, Vue `DATA_MODE=api`, không intercept/fake HTTP:

- Guest bị chuyển login; login bằng test account thật và đọc queue/history thật.
- KPI khớp API: completed=30, needsReview=5, highPriority=2.
- Detail text/model/rule và raw JSON category scores khớp chính xác; Lab 13 rows flags và định dạng số vi-VN khớp response thật.
- Empty filter, model/date filter và ba trang hiển thị đủ 30 target IDs được kiểm tra bằng DOM, không chỉ API.
- Audit dialog hiển thị audit/actor thật; chỉ đọc, không click submit reanalysis thêm.
- Runtime JS exceptions được ghi nhận: **0**. Light mode quan sát được; dark preference vẫn surface trắng vì `web-admin/src/main.ts` đặt `darkModeSelector: false`.
- Hai Select trong queue có accessible name nhưng label hiển thị mặc định rỗng; thấy trong screenshot. Không sửa UI để vượt test.

Ảnh thật: [AI Center](assets/pre_t32/ai-center-light.png), [detail](assets/pre_t32/ai-detail-real-result.png), [Test Lab](assets/pre_t32/ai-test-lab-real-result.png), [audit](assets/pre_t32/ai-reanalysis-audit-real.png). [Browser results](evidence/pre_t32/browser-results.json).

## Bảo mật và workflow kiểm duyệt

HTTP thật đã chặn anonymous/USER/invalid/expired/revoked sessions; USER không đọc history/status/audit hoặc yêu cầu retry. Lab từ chối synthetic=false, oversize, targetId/model/mediaUrl lạ; targetType=CHAT bị 400. Không có API AI nhận private chat ID hoặc private media URL. Các kiểm thử không đọc/scan Chat của người dùng thật.

AI không tự thay visibility/account status. Sau phần kiểm tra tự động, tester **chủ động** tạo report cho fixture VI11, Admin review PENDING→REVIEWED, ghi reviewer/time; stale review bị 409 và post vẫn PUBLISHED. Tiếp đó tester gọi delete thủ công trên fixture để thử source privacy: AI Post/Comment detail trả text=null, retry post đã xóa bị 409 và không gọi AI. Đó là hành động test được chỉ định, không phải auto-enforcement. [Manual workflow evidence](evidence/pre_t32/manual-workflow.json).

Tái hiện được FAIL: GET Admin report sau delete có targetText=null nhưng nested report.targetSnippet vẫn chứa chữ của nguồn đã xóa. Chỉ quan sát trên quyền ADMIN; **không quan sát thấy USER/anonymous lấy được snippet này**. Cần chốt chính sách retention/display để đồng nhất với AI detail, không tự suy rằng đã có public data leak.

Live notification xử phạt và appeal chưa có; pure EnforcementPolicy/AppealPolicy tests pass không được gọi là appeal end-to-end pass. HIDDEN/source-parent-deleted đã được regression bằng integration stub; HIDDEN live media/access widening không thực hiện. DB outage/crash recovery chỉ unit/integration stub, chưa fault-inject vào MySQL live.

## Lệnh và bằng chứng kiểm thử

| Nhóm | Lệnh / kết quả |
|---|---|
| Backend, **MOCKED EXTERNAL SERVICE** | `mvn -o -f backend/pom.xml -Dtest=*Moderation*Test,AdminReportReviewIntegrationTest,ReportSecurityIntegrationTest,EnforcementPolicyTest,AppealPolicyTest test` → **148 tests, 0 failures/errors/skips**, BUILD SUCCESS, 3 phút 55 giây |
| Web, unit/adapter/router mocks | cwd web-admin: `npm.cmd test -- --run tests/fix-t25b-pipeline.test.ts tests/t25-polish.test.ts tests/t25b-access.test.ts tests/t31_8-moderation-upgrade.test.ts` → **42/42 pass**, 4 files |
| Build Web thật | cwd web-admin: `npm.cmd run build` → vue-tsc + Vite pass; warning chunk >500 kB |
| Dataset LIVE | `node docs/testing/tools/pre_t32_live_runner.mjs` → 30 cases + integration checks; comment edit BLOCKED HTTP 405 |
| Browser LIVE | `node docs/testing/tools/pre_t32_browser.mjs`, `pre_t32_browser_readback.mjs`, `pre_t32_browser_pagination.mjs` → real UI/API/DB/model; một lỗi UI P3 được ghi FAIL, Dark NOT IMPLEMENTED |
| Manual REST | `node docs/testing/tools/pre_t32_manual_workflow.mjs` → manual review/delete privacy pass; deleted Reports snippet FAIL |
| Metric reproducible | `python docs/testing/tools/pre_t32_measure.py` → đọc đúng live outputs và phê duyệt nhãn, không tính metric trên stub |
| Direct JDBC | `.guard/pre_t32/VerifyDatabase.java` → **30/30 PASS**, raw values/Unicode/policy/side effects đối chiếu trực tiếp |

Maven thực tế dùng executable trong `backend/target/t25a/maven-path.txt`; log mới ở `.guard/pre_t32/mocked-backend-tests.log`, `mocked-web-tests.log`, `web-build.log`. Không dùng lại kết quả T31.8 để báo pass cho PRE-T32. Không có lint script nên không báo lint pass. [Tóm tắt thực thi và phạm vi](evidence/pre_t32/execution-summary.json).

Harness tạm nằm `.guard/pre_t32`, chứa chỉ cấu hình test/approval gate/cap và helper host/JDBC; không là API production. Trình tự tái lập trong workspace: kiểm config mà không in key → dựng DB test trống bằng nguyên V18 → khởi CapabilityServer chỉ loopback sau phê duyệt → runner REST → browser → JDBC → manual workflow → metrics → dừng host/browser/Vite. Các script LIVE không được chạy trên tài khoản/DB production hoặc tái dùng approval của phiên này để chi thêm ngân sách. `server-stop` được để lại sau cleanup; DB test giữ lại phục vụ đối chiếu, không auto-drop.

Các lỗi harness đã sửa và chạy lại, không sửa product: test profile resources không có trong standalone classpath nên thiếu JWT secret test; response 403 có body rỗng; selector đóng Dialog không đúng PrimeVue; encoding Python cần UTF-8 rõ ràng. Chúng không phải kết quả model fail. Lượt đầu browser chưa tới Lab nên không tiêu thêm request; tổng 34 được kiểm theo provider observations. Web sandbox esbuild cần quyền thực thi như phiên trước.

## Phát hiện và đề xuất trước T32

| Mức | Phát hiện thực tế | Đề xuất, chưa triển khai |
|---|---|---|
| P0 | Chưa quan sát P0 trong phạm vi đã test; không phải chứng nhận an ninh toàn hệ thống | Giữ kiểm tra quyền và dữ liệu private trong các vòng tiếp theo |
| **P1** | 4/9 ca tham khảo cần review bị ALLOW: không dấu, che từ, diễn giải loại trừ | Mở rộng tập do người kiểm duyệt duyệt, phân tích ranh giới policy provider/Cirvia; đánh giá normalization/rules/calibration có version trước đề xuất thay đổi. Không hạ ngưỡng tùy tiện để vừa bộ 30 ca |
| **P2** | Admin Reports còn nested deleted snippet khi AI detail đã mask | Chốt chính sách retention/display; mask snippet/context nhất quán nếu yêu cầu safe-unavailable, thêm regression deleted/parent-deleted. Không thay quyền hoặc schema ngầm |
| P2 | Numeric ranking chưa hiệu chỉnh; thiếu live comment edit/enforcement/appeal workflow nếu sản phẩm cần | Chốt riêng phạm vi và phê duyệt; không coi policy thuần là API đã triển khai |
| P2 | Chưa test MySQL 8, real outage/crash/multi-replica; warning MariaDB version prefix/PageImpl | Chạy staging/vendor đúng mục tiêu, fault injection có kiểm soát và xem khả năng budget/cache dùng chung trước scale |
| P3 | Queue Select mặc định có label nhìn thấy rỗng | Thêm placeholder/nhãn mặc định trong presentation; giữ API/value hiện tại |
| P3 | Web Dark đang tắt toàn cục; chỉ Light quan sát được | Nếu cần Dark Web, giao task theme riêng; không lẫn với Flutter Dark đã có |

Không sửa các phát hiện trong bài kiểm tra này, không sửa Flyway/auth/permission/enforcement. Không chạy Flutter Android run/build/clean, không đổi dependency hoặc tạo lại mobile/build. Backend test, Vite và Chrome riêng đã được dừng; profile browser tạm được xóa trong workspace đã xác minh. Dừng trước T32.

## File mới và phạm vi giữ nguyên

Chỉ thêm `docs/testing/`: hai báo cáo, fixture 30 ca, các runner/measurement scripts, JSON evidence và bốn screenshot thật. [execution-summary.json](evidence/pre_t32/execution-summary.json) liệt kê từng file. Toàn bộ 1667 file baseline không đổi; không sửa source Backend/Vue/Flutter, contract, package/lockfile, guard hoặc migration. Toàn bộ 1746 file trong mobile/build giữ nguyên size/mtime. Helper tạm và log nằm `.guard/pre_t32`, được ignore; không đưa key hoặc JWT vào evidence.

## Cách giải thích khi bảo vệ

“Cirvia hiện dùng AI để hỗ trợ đọc **văn bản bài viết và bình luận**. Sau khi lưu thành công, Backend đưa nội dung vào hàng đợi, gửi text đã giảm thông tin nhạy cảm tới OpenAI, lưu flags/scores thật và áp quy tắc ưu tiên để Admin xem. AI không tự xóa bài hay khóa tài khoản. Bài kiểm tra này đã đi qua API thật, DB thật và màn hình thật trên dữ liệu tổng hợp; 30 ca đều chạy được, nhưng bốn ca theo nhãn tham khảo còn bị bỏ sót review. Vì vậy hệ thống có pipeline hoạt động, chưa thể nói hiểu đầy đủ mọi cách viết tiếng Việt. Ảnh, video, Story và Chat/voice chưa được pipeline AI hiện tại phân tích. Các test stub chứng minh xử lý lỗi và điều phối, không chứng minh độ chính xác của model.”

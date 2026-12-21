# T25A — Automatic content moderation

Ngày 18/11/2026. **T25A PARTIAL: trigger tự động, provider, policy và kiểm thử đã hoàn thành; persistence/outbox bền vững chờ duyệt schema V13.** Chưa triển khai T25B/T26, chưa bật AI hoặc restart backend MySQL đang chạy.

## Chức năng đã tích hợp thật

| Luồng | Trạng thái | Bằng chứng |
|---|---|---|
| Tạo post | Đã nối service → afterCommit → worker → provider | API MockMvc trả 201, HTTP request của OpenAiModerationProvider được HTTP stub kiểm tra, observation đúng POST/ID thật. |
| Sửa post | Đã nối cùng pipeline | PATCH thay text tạo fingerprint/kết quả mới; PUT text không đổi sau trim dùng lại kết quả hợp lệ, không gửi request lặp. |
| Tạo comment/reply | Đã nối tại CommentService sau save | API trả 201, HTTP provider được gọi, kết quả đúng COMMENT/ID thật. Luồng tạo reply dùng cùng method hiện có. |
| Sửa comment | Không có capability hiện tại | CommentController không có PATCH/PUT; không tự tạo endpoint hoặc thay hợp đồng để giả hỗ trợ. |
| AI timeout | Ghi UNAVAILABLE/TIMEOUT | API tạo post/comment vẫn thành công, row/text/visibility giữ nguyên; scan lỗi không có ALLOW hoặc risk score. Post API trả kết quả trong khi HTTP stub AI đang chờ, chứng minh không đợi AI. |
| Rollback | Không scan | Test mở transaction ngoài API rồi rollback: không còn row, không HTTP provider và không observation. |
| AI off | Luồng hiện hữu giữ nguyên | API create/edit/comment thành công, không gọi provider/worker I/O; status UNAVAILABLE/DISABLED. |
| History/outbox MySQL | **Chưa triển khai/chưa apply** | Repo chưa có bảng AI tương thích; hiện rõ `IN_MEMORY_ONLY`, không giả vờ đã lưu DB. |

Các test API trên chạy Spring Boot, security, controller, service, JPA và H2 thật; chỉ đường HTTP tới OpenAI được stub. Đây không phải live smoke tới dịch vụ OpenAI. Backend dev 8888 vẫn là process của người dùng, chưa được deploy/rerun với T25A.

## Cấu trúc và trình tự

1. `PostService.createPost/updatePost` và `CommentService.createComment` nhận xác thực/ownership/validation theo luồng cũ, lưu nội dung và media như trước, đăng ký snapshot ID + text đã trim với `ModerationTrigger`.
2. Chỉ sau commit, trigger gọi `ModerationEngine`. Không mang entity/JPA session qua thread. Worker riêng có giới hạn; rejection hoặc lỗi AI không biến create/edit thành 500 hoặc rollback nội dung đã commit.
3. Engine dùng key target type/ID + SHA-256 nội dung + configured model + policy/ranking version + redaction version để gộp job trùng và tái sử dụng kết quả còn hiệu lực. Text mới có key riêng; đọc observation phải cung cấp text hiện tại để tránh trộn phiên bản.
4. `OpenAiModerationProvider` dùng Spring RestClient tới duy nhất [OpenAI Moderation API](https://developers.openai.com/api/reference/resources/moderations/methods/create). Payload chỉ `model` + `input` string; không ảnh hoặc DTO chứa email/profile/session. Mẫu PII/credential nhận diện được được che; key cấu hình nếu xuất hiện trong text cũng bị che. Redaction theo mẫu không nhận diện được mọi chuỗi bí mật tùy ý.
5. Map đúng flagged/categories/category_scores/category_applied_input_types, key có `/` và illicit flags nullable. Response thiếu/sai schema không thành kết quả safe. Connect/read timeout 2s/5s, tối đa 2 lần, backoff 200ms; không retry 401/403/quota/JSON sai hoặc rút ngắn Retry-After dài thành retry ngay.
6. `ModerationPolicy` tách raw provider output khỏi khuyến nghị/priority/score/reasons/version. Severe flag có HIGH độc lập. ALLOW chỉ là khuyến nghị AI; WARNING chưa được phát ra. Numeric priority mặc định tắt, không có ngưỡng 0.4/0.7 mặc định; cấu hình bật yêu cầu version/weight/threshold riêng. Không coi score là xác suất vi phạm.
7. Lưu observation trong cache hữu hạn; log chỉ ID/type/status/error code và storage status, không raw text/body/Authorization/key/provider exception message. `ReviewOrdering` là comparator ổn định theo priority, score, time, ID; chưa có review queue DB và không gọi đây là heap.

## Lưu được gì, phần nào bị chặn

Hiện lưu **bộ nhớ process**: observation ID, target type/ID, fingerprint, provider flags/scores/input types/model/request ID, analysisStatus, recommendedAction, priorityLevel, optional riskPriorityScore, ruleVersion/reasonCodes/evaluatedAt/errorCode. Metadata `storageStatus=IN_MEMORY_ONLY` luôn nêu đúng loại lưu trữ.

Giới hạn: 512 kết quả, TTL 1 giờ, lỗi cooldown 30 giây; pending jobs bị giới hạn bởi worker/queue. Restart, eviction hoặc TTL có thể mất observation và job đang chờ. Nội dung post/comment vẫn nằm trong DB hiện có, nhưng **chưa bảo đảm lịch sử AI, không mất job khi process dừng hoặc dedup xuyên restart**. Không có auto-scan lại toàn database hoặc lấy cache làm lịch sử bền vững.

Đã chuẩn bị [đề xuất và cấu hình](../decisions/0028-t25a-moderation-proposal.md), [SQL review V13](../decisions/0028-t25a-moderation-proposal.sql):

- `moderation_jobs`: durable outbox, FK thật post/comment, fingerprint + model/policy/redaction identity, unique key, lease/retry/status.
- `moderation_analyses`: lịch sử job/attempt, raw category JSON, model/request ID, khuyến nghị/priority riêng, status/error/version/timestamps.

SQL nằm ngoài thư mục Flyway; **chưa tạo active V13, chưa chạy DDL/migrate, chưa ALTER hoặc ghi MySQL dev**. Version V13 dựa trên repo V1–V12 và vendor V6; chưa truy vấn DB đích, cần đối chiếu actual vendor/Flyway history/backup trước apply. Chưa dùng Report thay bảng AI, không tự đánh dấu REVIEWED. Retention chỉ là đề xuất chờ duyệt, chưa có tác vụ xóa dữ liệu.

## Kiểm tra đã chạy

Maven bundled **3.9.16**, Eclipse Adoptium **Java 17.0.20.1**, Spring Boot **3.3.5**. Maven không ở PATH; dùng runner đã có tại `C:\Program Files\JetBrains\IntelliJ IDEA 2026.2.4\plugins\maven-plugin\lib\maven3\bin\mvn.cmd`, không sửa wrapper/POM hoặc cài dependency mới.

Tất cả lệnh chạy từ `backend`, offline (`-o`), TMP/TEMP và `java.io.tmpdir` trên `backend/target/t25a/tmp`, upload fixture trên `backend/target/t25a/uploads`. Tests dùng profile test/H2 với Flyway disabled; không có live OpenAI request.

| Lệnh (gọi qua Maven runner trên) | Kết quả |
|---|---|
| `mvn -o -DskipTests compile` | **PASS**, 156 main source files, release 17. |
| `mvn -o -Dtest=OpenAiModerationProviderTest,ModerationPolicyTest,ModerationEngineTest test` | **39 PASS**, 0 failure/error/skip: 24 provider, 8 policy/order, 7 engine/cache. |
| `mvn -o -Dtest=AutomaticModerationIntegrationTest,ModerationDisabledApiTest test` | **6 PASS**, 0 failure/error/skip: 5 automatic/rollback/auth/timeout, 1 disabled API flow. |
| `mvn -o -Dtest=AuthFlowTest,PostFlowTest,PostEditDeleteSecurityTest,CommentReplyDeleteSecurityTest,ReportSecurityIntegrationTest,AdminUserManagementIntegrationTest,AdminContentIntegrationTest,AdminReportReviewIntegrationTest -DCIRVIA_MODERATION_ENABLED=false test` | **33 PASS**, 0 failure/error/skip: auth 3, post flow 1, post edit/delete 1, comment security 1, report security 1, T22 8, T23 8, T24 10. |
| Whitespace, diff và SHA-256 task baseline | Đối chiếu 1.774 file đầu T25A; kiểm tra vùng bảo vệ và link tài liệu trong lượt chốt. Không sửa guard hoặc baseline của guard. |
| Live OpenAI / apply V13 / MySQL mutation | **NOT RUN**, không có phê duyệt riêng; không xin key qua chat. |

**Tổng: 78 test PASS**. Fixture tiếng Việt thường/xúc phạm/đe dọa/trích dẫn/mơ hồ/không dấu là response giả lập để test protocol và policy; không phải benchmark độ chính xác OpenAI hoặc dữ liệu sản phẩm. Unit tests kiểm tra thiếu key, flag off, 401/403/429/500/timeout, invalid/empty/missing/null response, severe override, failure != safe, bounded cache, phiên bản và không rò secret/cause. Test API xác nhận flagged/timeout không đổi visibility, user status, report count hoặc notification count.

Một lỗi compile test ban đầu do import wildcard `jsonPath` trùng giữa MockRestClient và MockMvc đã sửa bằng import rõ tên; toàn bộ test API sau đó pass. Không đổi expected, sửa guard, tạo snapshot mới hoặc bỏ test để vượt kiểm tra. Không còn lỗi test/compile đã biết trong phần đã triển khai. Không chạy toàn bộ backend suite, MySQL migration tests, Flutter hoặc Web Admin build.

Log cục bộ Git ignored: `backend/target/t25a/{compile.log,unit-tests.log,automatic-api-tests.log,regression-tests.log,maven-version.log,source-baseline.json,source-changes.json,git-status-before.txt,git-status-after.txt}`. Lệnh thực chạy thêm `-DargLine=-Djava.io.tmpdir=E:/HOCTAP/26-27/DACS4/Cirvia/backend/target/t25a/tmp` và `-Dapp.media.upload-dir=E:/HOCTAP/26-27/DACS4/Cirvia/backend/target/t25a/uploads` cho integration/regression; regression tắt SQL verbosity bằng system property, không sửa cấu hình test hiện có.

## Cấu hình và kích hoạt

`OPENAI_API_KEY` chỉ ở environment/secret manager của backend, `CIRVIA_MODERATION_MODEL=omni-moderation-latest`, `CIRVIA_MODERATION_ENABLED=false` mặc định. Bật bằng true rồi rerun backend khi chủ dự án muốn scan text thật; giữ port override 8888. Không đưa key vào VITE/Dart/Git/log, không dùng `AI_API_KEY` cũ cho provider này, không tự tạo key. Hướng dẫn secure prompt/Run Configuration và tắt lại nằm trong [ADR 0028](../decisions/0028-t25a-moderation-proposal.md). `.env.example` không được Spring Boot tự nạp.

Không thể tuyên bố live provider hoạt động ở máy người dùng: chưa xác minh key của process backend, chưa xin/phê duyệt live smoke và chưa restart backend 8888. Default off tránh gửi nội dung thật trong lúc lịch sử/outbox chưa được duyệt.

## Phạm vi file

5 file hiện có được sửa, so với đầu T25A:

1. `backend/.env.example`
2. `backend/src/main/resources/application.yml`
3. `backend/src/main/java/vn/cirvia/posts/service/PostService.java`
4. `backend/src/main/java/vn/cirvia/comments/service/CommentService.java`
5. `backend/src/main/java/vn/cirvia/moderation/README.md`

10 file production mới dưới `backend/src/main/java/vn/cirvia/moderation/`:

1. `ModerationProvider.java`
2. `OpenAiModerationProvider.java`
3. `ModerationAnalysis.java`
4. `ModerationPolicy.java`
5. `ModerationEngine.java`
6. `ModerationTrigger.java`
7. `TextRedactor.java`
8. `ReviewOrdering.java`
9. `config/ModerationProperties.java`
10. `config/ModerationConfiguration.java`

6 file test mới dưới `backend/src/test/java/vn/cirvia/moderation/`:

1. `ModerationTestSupport.java`
2. `OpenAiModerationProviderTest.java`
3. `ModerationPolicyTest.java`
4. `ModerationEngineTest.java`
5. `AutomaticModerationIntegrationTest.java`
6. `ModerationDisabledApiTest.java`

3 file tài liệu mới:

1. `project/docs/decisions/0028-t25a-moderation-proposal.md`
2. `project/docs/decisions/0028-t25a-moderation-proposal.sql` — proposal, không phải active migration.
3. `project/docs/reports/t25a-automatic-moderation.md`

Nhóm file chính đã đọc: root README/AGENTS/ARCHITECTURE/CHANGE-POLICY, backend AGENTS/pom/mvnw/application/test config/env example; Post/Comment entity/controller/service/repository contracts/DTO và các test tạo/sửa/xóa/auth; V3/V4 và danh sách migrations/vendor/proposed tới V12; Report entity/security test, FriendNotification entity/service; SecurityConfig, OpenAPI liên quan; tài liệu Moderation chính thức. Không refactor các module đã đọc ngoài phạm vi hook được giao.

Git status toàn worktree vốn đã có nhiều thay đổi chưa commit từ task trước. **Không coi toàn bộ `git diff` là T25A**. Status của 5 file hiện có vẫn là M, 19 file mới là untracked; danh sách task chính xác trong `source-changes.json`, full status trong `git-status-after.txt`. Không stage/reset/clean/commit/push hoặc ghi đè thay đổi trước.

Vùng bảo vệ không đổi: Flutter/mobile, Web Admin/W1, API contracts/DTO/controller/security/auth, Posts/Comments entities và repositories, Reports/Notifications/Users, POM/dependencies, Flyway đang hoạt động, CI/rules/guard. Module moderation không có dependency tới service xóa/ẩn/khóa/review/notification; chỉ giữ dữ liệu phân tích. Không build mobile hoặc tạo `mobile/build`, không mở/chuyển Chrome/profile/cache sang C.

## Cần chủ dự án duyệt để hoàn tất persistence

Theo mục 5 của prompt T25A: **“KHÔNG tự tạo/chạy Flyway migration, không ALTER TABLE, không tự sửa dữ liệu MySQL”** khi chưa được duyệt. Cần duyệt thiết kế/SQL V13 hai bảng ở trên để tiếp tục persistence/outbox, kiểm thử durability/race và preflight DB. Chưa có phê duyệt migration được suy ra từ yêu cầu chung “continue”.

Chưa có blocker khác cho provider/policy/automatic hooks đã kiểm thử. Numeric scoring và live smoke không được tự kích hoạt. Dừng tại T25A, không chuyển T25B/T26.

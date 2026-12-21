# T25A — Automatic moderation, observe-only; đề xuất schema chờ duyệt

> Cập nhật FIX-T25B: chủ dự án đã duyệt V13 sau backup ngày 18/11/2026. V13 đã áp dụng và pipeline durable,
> ADMIN read APIs, Web Admin đã được kiểm thử với OpenAI/MySQL thật. Phần dưới là audit/đề xuất lịch sử;
> trạng thái hiện tại xem [quyết định 0033](0033-fix-t25b-durable-history.md) và [báo cáo FIX-T25B](../reports/fix-t25b-completion.md).

Ngày 18/11/2026. Áp dụng [prompt T25A](../../prompts/webadmin/T25A-Cirvia-AI-Moderation-Backend-Codex-FAST-FINAL.md) và yêu cầu bổ sung tự động scan từ service. Không triển khai T25B/T26, không đổi hợp đồng API hiện có.

## Schema và luồng hiện tại đã kiểm tra

- Spring Boot 3.3.5, Java 17, Spring REST/Security/JPA, MySQL driver và Flyway; backend dev đang dùng 8888 qua override, default trong YAML vẫn 8080.
- V3: `posts` và `comments` có text, visibility PUBLISHED/HIDDEN/DELETED, deleted_at, created_at, updated_at; comment có post/parent/author. V4: `reports` thuộc người gửi, target POST/COMMENT, trạng thái PENDING/REVIEWED/RESOLVED/DISMISSED, reviewer và note. Đây là report của người dùng, không phải kết quả AI.
- Có `friend_notifications` cho quan hệ bạn bè; T25A không ghi notification hoặc đổi policy module này.
- Flyway repo hiện có V1–V12, V6 được chọn theo MySQL/MariaDB. Không có entity/migration moderation; module moderation ban đầu chỉ có README. **V13 là phiên bản đề xuất tiếp theo theo repo**, cần đối chiếu metadata/Flyway history của DB đích trước khi apply. T25A chưa truy vấn/sửa schema MySQL thật.
- Service hiện hỗ trợ tạo và sửa post, tạo comment. Controller comment không hỗ trợ sửa; không tạo endpoint edit mới để giả định capability.

## Tích hợp đã chọn

`PostService.createPost/updatePost` và `CommentService.createComment` gọi `ModerationTrigger.contentSaved` sau save với ID thật và snapshot text đã trim. Trigger đăng ký transaction synchronization; chỉ `afterCommit` gửi vào `ModerationEngine`. Transaction rollback không gọi AI. Controller, entity, repository, DTO, route và security matcher hiện có giữ nguyên.

Worker Spring riêng có 2 thread, queue 64, AbortPolicy, timeout/backoff hữu hạn và lifecycle shutdown. Không dùng CallerRuns hoặc gọi HTTP trên thread của request tạo nội dung. Lỗi AI được ghi nhận, không rollback nội dung đã commit. Snapshot bất biến, không mang JPA entity/session qua thread.

Provider abstraction dùng Spring RestClient hiện có để POST duy nhất tới `https://api.openai.com/v1/moderations`, gửi `model` và `input` dạng chuỗi text, không gửi ảnh hay user/profile/session DTO. Key chỉ đọc `OPENAI_API_KEY` ở backend. Các mẫu email/điện thoại/credential nhận diện được được che trước khi gửi; API key cấu hình nếu xuất hiện trong text cũng bị che. Redaction theo mẫu không thể nhận diện mọi chuỗi bí mật tùy ý trong văn bản tự do.

Response map giữ nguyên category key có `/`, raw scores và applied input types. `illicit`/`illicit/violent` có thể null theo API reference, không ép thành false. Thiếu trường bắt buộc, số results sai, score ngoài miền hoặc JSON lỗi trở thành FAILED/INVALID_RESPONSE. Timeout, missing key, disable, quota/rate limit/network trở thành UNAVAILABLE; không gán ALLOW cho scan thiếu/lỗi.

Default feature flag **off**. Khi bật, tất cả kết quả vẫn **observe-only**: không gọi service ẩn/xóa/khóa/cảnh báo/notification và không chuyển Report sang REVIEWED. Chưa thêm endpoint moderation public/admin. Backend chính không được restart hoặc bật key/live scan trong lượt này.

## Policy và version

- `t25a-observe-flags-v1`: providerFlagged hoặc category flag bất kỳ dẫn tới REVIEW. Severe flag (threatening, sexual/minors, self-harm intent/instructions, violence/graphic, illicit/violent) có HIGH độc lập, không bị điểm tổng che khuất. Nullable category được giữ là chưa biết và đề nghị xem xét.
- Nếu flags không có tín hiệu và dữ liệu hoàn chỉnh, ALLOW chỉ là khuyến nghị từ AI, không phải chứng nhận an toàn. WARNING được dành chỗ, chưa phát ra vì chưa có policy cảnh báo nhẹ được duyệt.
- `riskPriorityScore` là điểm xếp hạng 0–100, **không phải xác suất vi phạm**. Optional ranking mặc định tắt; không có ngưỡng 0.4/0.7 mặc định. Muốn bật phải cung cấp version riêng, trọng số 0–1 và ngưỡng medium/high 0–100 có thứ tự, sau khi hiệu chỉnh. Điểm = max(weight × category score × 100); severe flag vẫn ưu tiên HIGH. Khi ranking tắt, score là null.
- Review ordering: HIGH→MEDIUM→LOW, score giảm dần (null cuối), evaluatedAt tăng dần, ID tăng dần. `ReviewOrdering` triển khai comparator, không gọi là heap. Queue HTTP hiện là queue tác vụ hữu hạn, không phải review queue lưu DB.

## Những gì đang được lưu và giới hạn

Hiện **chỉ lưu bộ nhớ có giới hạn**, `storageStatus=IN_MEMORY_ONLY`: ID observation trong process, target type/ID, SHA-256 text đã lưu, provider result, model/request ID, policy/khuyến nghị/priority/score/reasons/status/error/evaluatedAt. Không lưu raw text, key, header, raw response hoặc thêm cột vào Post/Comment/Report.

Dedup key gồm target type/ID + fingerprint nội dung chính xác + configured model + rule/ranking version + redaction version. Các request cùng key đang chạy được gộp; kết quả hoàn thành còn hiệu lực được dùng lại. Cache tối đa 512, TTL 1 giờ, lỗi cooldown 30 giây. Edit đổi text tạo key khác; API nội bộ đọc observation phải cung cấp text hiện tại, không có thao tác lấy kết quả cũ theo ID rồi coi là hiện tại.

**Đây không phải lịch sử hoặc outbox bền vững.** Restart/eviction/TTL có thể làm mất observation và các job đang chờ; không tự scan lại toàn DB. Nội dung người dùng vẫn nằm trong database hiện có. Vì chưa có schema được duyệt, chưa thể bảo đảm lịch sử đầy đủ, dedup xuyên restart hoặc không mất job khi process dừng đột ngột. Không mô tả cache này là persistence hoàn thành.

## Đề xuất V13 để duyệt — chưa apply

[SQL review](0028-t25a-moderation-proposal.sql) nằm ngoài resources/Flyway. Không tạo file V13 trong thư mục migration và không chạy SQL.

Hai bảng được đề xuất:

1. `moderation_jobs`: outbox bền vững, FK thực tới post/comment, CHECK đúng một target, fingerprint, model/policy/redaction version, dispatch status, attempt/lease/backoff timestamps. Hai unique key theo post/comment tránh lỗi NULL của polymorphic key. Không lưu bản sao raw text.
2. `moderation_analyses`: lịch sử theo job/attempt, raw classification flags/scores/applied-input-types JSON, actual model/request ID, khuyến nghị/priority/score riêng, policy/reasons/status/error/timestamps và valid_until. Kết quả lỗi không được có ALLOW hoặc risk score giả.

Sau khi duyệt: ghi outbox trong transaction nội dung để đóng khoảng hở commit→enqueue; worker đọc snapshot qua service công khai, đối chiếu fingerprint, bỏ job đã lỗi thời, ghi kết quả trong transaction riêng. Scan lỗi không thay đổi nội dung. Cần kiểm thử riêng lỗi ghi outbox/DB, retry/lease crash recovery và race edit; không âm thầm thay fail-open policy khi chuyển từ cache sang DB. Job/kết quả cũ không được áp dụng cho nội dung đã sửa; report/admin decision vẫn độc lập.

Retention đề xuất để chủ dự án chốt: 30 ngày cho lịch sử; chỉ dọn job đã hoàn tất khi không còn analysis tham chiếu. Không có cleanup job, không xóa dữ liệu trong T25A hiện tại. Cần kiểm tra DB vendor/version, CHECK/JSON support, Flyway history và backup trước khi cấp phép apply. SQL chưa được thực thi trên MySQL/MariaDB/H2.

## Cấu hình local an toàn

Spring Boot không tự đọc `.env.example`. Thiết lập key trong environment của process/Run Configuration hoặc secret manager, không commit giá trị thật và không dán key vào chat. Giữ key khỏi logs và terminal history. Ví dụ PowerShell nhận key qua secure prompt:

```powershell
$moderationKey = Read-Host 'OpenAI API key' -AsSecureString
$moderationKeyPtr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($moderationKey)
try { $env:OPENAI_API_KEY = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($moderationKeyPtr) }
finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($moderationKeyPtr); $moderationKey.Dispose() }
$env:CIRVIA_MODERATION_MODEL = 'omni-moderation-latest'
$env:CIRVIA_MODERATION_ENABLED = 'true'
```

Không echo biến hoặc in toàn bộ environment. Giữ override port 8888 và cấu hình DB hiện có; chỉ rerun backend khi chủ dự án muốn kích hoạt xử lý text thật. Tắt bằng `CIRVIA_MODERATION_ENABLED=false` rồi restart process; scan tắt được ghi là DISABLED/UNAVAILABLE, không phải safe. `AI_API_KEY` cũ không được dùng cho provider mới. Chưa yêu cầu/đọc key thật và chưa gửi live smoke request.

Các timeout/cache/ranking dùng `app.moderation.*` trong YAML. Nếu hiệu chỉnh trọng số có category `/`, dùng map key bracket nguyên vẹn, ví dụ `"[harassment/threatening]"`; đây chỉ là cách cấu hình key, không phải trọng số/threshold đã được duyệt. Không bật ranking hoặc hệ quả thực tế chỉ vì các fixture giả lập đã pass.

## Tài liệu API đã đối chiếu

- [Moderation guide chính thức](https://developers.openai.com/api/docs/guides/moderation).
- [Create moderation API](https://developers.openai.com/api/reference/resources/moderations/methods/create), gồm nullable illicit flags.
- [omni-moderation-latest](https://developers.openai.com/api/docs/models/omni-moderation-latest).

Kết quả kiểm tra và phạm vi file: [báo cáo T25A](../reports/t25a-automatic-moderation.md).

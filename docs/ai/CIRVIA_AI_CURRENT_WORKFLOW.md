# Cirvia AI — pipeline thực tế trước nâng cấp T31.8

Ngày 20/11/2026, Asia/Bangkok. Phase A đã đối chiếu code, contract và schema thật bằng truy vấn read-only. Đây là baseline audit trước khi sửa; kết quả A–F và pipeline sau nâng cấp nằm trong [báo cáo triển khai và đánh giá](CIRVIA_AI_UPGRADE_AND_EVALUATION.md). Không lấy nội dung cá nhân để gửi AI trong quá trình audit.

## Luồng đã xác minh

```mermaid
sequenceDiagram
    participant M as Flutter repository
    participant S as PostService / CommentService
    participant D as MySQL (cùng transaction)
    participant W as ModerationTrigger / Durable worker
    participant O as OpenAI moderations
    participant A as Admin API / Vue
    M->>S: REST tạo / sửa nội dung được hỗ trợ
    S->>D: Lưu Post/Comment + moderation_jobs
    S->>W: contentSaved(type,id,persistedText)
    D-->>W: afterCommit submit(jobId)
    W->>D: Claim lease + attempt_count
    W->>S: Source adapter / kiểm fingerprint hiện tại
    W->>O: Text đã giảm PII, model cấu hình
    O-->>W: Flag/categories/scores/model hoặc lỗi
    W->>D: moderation_analyses + trạng thái job
    A->>D: Đọc lịch sử / thống kê
    D-->>A: Kết quả thật + nguồn hiện được phép xem
    Note over A: Admin tự quyết định; AI không enforcement
```

- Flutter `mobile/lib/features/posts/data/repositories/post_api_repository.dart`: createPost/updatePost gọi REST Posts; CommentApiRepository.createComment gọi REST comments, gồm reply. Screen không gọi AI hoặc giữ key.
- `backend/src/main/java/vn/cirvia/posts/service/PostService.java`: createPost/updatePost lưu text đã trim, media bằng luồng hiện có, gọi ModerationTrigger.contentSaved. `comments/service/CommentService.java#createComment` làm tương tự sau kiểm parent/Friends/Block/ACTIVE.
- ModerationTrigger đăng ký job bằng DurableModerationService.register/ModerationHistoryRepository.register **trong transaction nội dung**, provider không chạy trong transaction đó. Rollback xóa cả nội dung/job; afterCommit chỉ kích worker. Job vẫn recover được khi executor từ chối.
- DurableModerationService claim lease120s, đọc PostModerationSourceService/CommentModerationSourceService công khai, so fingerprint/config model/rule/redaction; mismatch/deleted supersede. Dispatcher5s nhận lại QUEUED/lease hết hạn. Không mass backfill lúc startup.
- OpenAiModerationProvider dùng RestClient, endpoint cố định `https://api.openai.com/v1/moderations`, text/model; TextRedactor giảm mẫu email/phone/credential/JWT. Key chỉ ở Backend. Connect/read timeout mặc định2s/5s, tối đa2 HTTP attempts/backoff200ms, response≤64KiB, không theo redirect. Không log body/key/provider exception message.
- ModerationPolicy giữ raw13category flags/scores/input types riêng với Decision. Severe flags→HIGH, các cờ/cảnh báo thiếu category→MEDIUM/REVIEW; không flag→LOW/ALLOW **chỉ là gợi ý**. FAILED/UNAVAILABLE không có ALLOW/LOW/score0. Numeric ranking tắt mặc định; đề xuất trọng số0034 chưa được duyệt.
- ModerationHistoryRepository lưu model thực/configured model, request ID, fingerprint, rule/redaction version, timestamps, category JSON và attempts trong V13. Hai bảng chỉ phục vụ POST/COMMENT. Fallback RAM chỉ khi schema thiếu, trạng thái SCHEMA_MISSING được hiển thị rõ.
- AdminModerationService/Controller bảo vệ ADMIN; GET `/api/v1/admin/moderation/status`, `/analyses`, `/analyses/{id}`, `/statistics`. List/stats lọc SQL và phân trang; detail chỉ trả text đúng fingerprint hiện tại. Deleted/parent-deleted/edited không phục dựng text cũ. HIDDEN vẫn trong quyền ADMIN hiện hữu; không mở quyền cho USER.
- Vue `web-admin/src/features/moderation`: repository→state/composable→ModerationView, dùng API thật, sourceState và Vietnamese labels. Raw0–1 khác riskPriorityScore; không phải độ chính xác đo trên tiếng Việt.

## Ma trận trước nâng cấp

| Phần | Hiện trạng kiểm chứng |
|---|---|
| Tạo/sửa bài viết | IMPLEMENTED: trigger + outbox transaction + worker + history |
| Tạo bình luận/reply | IMPLEMENTED: cùng pipeline |
| Sửa bình luận | KHÔNG CÓ endpoint/UI flow; không giả rằng đã trigger edit |
| Ảnh | Chỉ phân tích text bài kèm ảnh; provider adapter chưa gửi ảnh |
| Video/audio | Không được phân tích media |
| Stories | Không có trigger/target V13; private scope chưa được duyệt cho AI |
| Chat/voice/Story reply riêng tư | Không quét, không gửi tới AI |
| Durable queued/processing | Có schema/status nhưng Vue chỉ liệt kê analyses đã có record |
| Lỗi lưu sau provider2xx | Lease có thể bị nhận lại, thiếu hiển thị/lưu lại kết quả có sẵn; cần giới hạn việc gọi provider lại |
| Bộ lọc model/date | Backend có from/to, Vue chưa mở; model chưa lọc riêng |
| Test Lab | Chưa có API/UI; có thể làm không ghi history/penalty |
| Admin re-analysis | Chưa có API/audit bền vững; cần phê duyệt riêng V18 |
| Enforcement/appeals | T26 chỉ có policy thuần, chưa có controller/entity/repository hoặc luồng live |

Schema main đã kiểm read-only: FlywayV17; moderation_jobs có9 rows (8 COMPLETED,1 SUPERSEDED), moderation_analyses có9 rows (8 COMPLETED,1 UNAVAILABLE) tại thời điểm audit. Không đọc raw Post/Comment/Chat. Evidence `.guard/t31_8/schema-audit.json`; đây là snapshot audit, không phải KPI hardcode trong sản phẩm.

## Admin và demo: giới hạn thực tế

AdminReportService.review cập nhật reports.state/reviewed_by/reviewed_at/resolution_note với expected-state và transaction. Nó không ẩn/xóa bài hoặc thông báo tác giả. AdminPostService.delete và AdminCommentService.delete soft-delete theo thao tác người quản trị; không có actor audit/history tổng quát tương ứng.

`enforcement/policy/EnforcementPolicy` và AppealPolicy không là Spring beans, chưa được request live gọi. `audit/` và `appeals/` hiện là README scaffold. Không được mô tả demo “AI→tự ẩn→thông báo→kháng nghị” như một luồng đã hoạt động. Demo an toàn hiện có: tạo post tổng hợp→AI observe/history→Admin xem→Admin review report hoặc thao tác nội dung hiện hữu; phần notification/appeal enforcement phải ghi chưa triển khai.

Default CIRVIA_MODERATION_ENABLED=false; OPENAI_API_KEY chỉ ở môi trường/`.env.local` Backend. File config có key không chứng minh JVM IDE đã reload; dùng status ADMIN để xác minh cấu hình runtime. T31.8 không restart/deploy JVM chính hoặc gửi nội dung thật để thử AI.

Tài liệu đối chiếu provider: [OpenAI moderation guide](https://developers.openai.com/api/docs/guides/moderation), [API reference](https://developers.openai.com/api/reference/resources/moderations/methods/create). Model hiện có nhận text/ảnh nhưng adapter Cirvia chỉ gửi text; category scores là tín hiệu model, cần kiểm định lại khi model thay đổi. Không coi chúng là xác suất vi phạm đã được hiệu chỉnh hay accuracy của Cirvia.

## Trạng thái sau T31.8

V18 đã được owner duyệt và áp dụng sau backup/restore xác minh ngày 20/11/2026. Pipeline tạo nội dung ở trên được giữ nguyên, bổ sung giới hạn claim/ngân sách provider và cache kết quả thật khi lưu lỗi. Queue lấy trực tiếp từ V13; phân tích lại do ADMIN yêu cầu được audit trong V18, không tự quét nội dung cũ. Test Lab dùng cùng provider/policy nhưng không ghi history/KPI hoặc tạo nội dung người dùng. Phạm vi AI vẫn chỉ là text Post/Comment; Chat, voice và Stories không được quét. Chi tiết endpoint, kiểm thử, backup và hạn chế nằm trong báo cáo liên kết ở đầu tài liệu.

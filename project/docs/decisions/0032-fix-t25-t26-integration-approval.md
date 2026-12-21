# FIX-T25-T26 — audit thực tế và gói tích hợp cần phê duyệt

Ngày 18/11/2026. **PROPOSAL ONLY đối với schema/API mới.** Phần sửa đường đọc visibility hiện hữu không cần
migration đã được thực hiện và kiểm thử; toàn bộ API/DDL liệt kê bên dưới chưa được tạo hoặc áp dụng.

## Căn cứ thay vì giả định task trước đã hoàn tất

- Controller, service, repository, source OpenAPI và `/v3/api-docs` runtime được đối chiếu: không có moderation
  read/status/stats, enforcement, appeals hoặc content-notification API. Notification thật chỉ có friendship.
- JDBC chỉ đọc DB local từ cấu hình IDE sẵn có: server version **5.5.5-10.11.16-MariaDB**, Flyway V1–V12 đều success.
  Các bảng posts/comments/reports/friend_notifications có; cả 7 bảng AI/enforcement/appeal đề xuất đều không có.
  Không đọc nội dung user thật, không DDL/DML, rollback read transaction rồi đóng connection.
- `OPENAI_API_KEY` trống trong `.env.example`, không có trong process kiểm tra hoặc cấu hình User/Machine.
  Run Configuration đã kiểm tra không khai báo key/moderation enabled. `.env.example` không tự được Spring nạp.
  Default CIRVIA_MODERATION_ENABLED=false; không đọc được effective environment của JVM qua API hiện tại nên
  không biến kết quả kiểm tra shell thành khẳng định tuyệt đối về mọi cấu hình riêng của process Backend.
- Hook afterCommit tạo/sửa post và tạo comment có thật; comment edit API không tồn tại. Engine chỉ IN_MEMORY_ONLY.
  Policy flags/priority có thật, numeric ranking mặc định tắt. Không gọi live OpenAI khi chưa tìm thấy key hợp lệ.
- Web `/moderation` là trang trạng thái chưa nối repository; Flutter đã hỗ trợ own HIDDEN và stale-cache defense,
  chưa có source cho reason/appeal/moderation notification. Đây là phần chưa triển khai, không phải API trả page rỗng.

## Phần sửa ngay và giới hạn

Public comments/reply/count query nay kiểm tra post, comment, root visibility và deletedAt, cùng post/root
invariants. Reject reply vào HIDDEN/deleted root kể cả khi gửi parentCommentId là published child. Public profile
post query/count loại deletedAt không nhất quán. ADMIN dùng helper có ADMIN authorization để giữ own-status
counts và raw review access. Không tạo endpoint mới hoặc đổi DTO/publication state.

Đây chưa phải enforcement integration. Chưa giải quyết toàn bộ write race cho HIDE/RESTORE vì API/transaction đó
chưa tồn tại. `/uploads/**` vẫn được phục vụ public theo WebConfig/SecurityConfig; cần chốt media compatibility
policy trong ADR 0030 khi tích hợp. Không sửa CORS/security hoặc hứa Flutter có thể bảo vệ URL ảnh ở server.

## Phê duyệt schema cụ thể, không tạo bảng trùng

Sử dụng đúng hai SQL review đã có, không tạo một proposal chứa bộ bảng trùng khác:

| Migration cần duyệt | File review chính xác | Bảng mới |
|---|---|---|
| V13, AI persistence/outbox | [SQL 0028](0028-t25a-moderation-proposal.sql) | moderation_jobs, moderation_analyses |
| V14, manual enforcement/appeals/inbox | [SQL 0030](0030-t26a-enforcement-proposal.sql) | enforcement_cases, enforcement_decisions, content_appeals, content_appeal_events, content_notifications |

Số V13/V14 dựa trên repo **và DB history vừa đọc**, không dựa tên task. Phải kiểm tra lại trước apply nếu có người
khác migrate trong lúc chờ. Chỉ sửa header proposal để ghi bằng chứng/thứ tự; không đặt SQL mới vào Flyway/classpath.
Không ALTER existing posts/comments/users/reports/friend_notifications; FK vòng chỉ ALTER bảng case mới.
Giữ report review và AI classification tách khỏi enforcement/admin decisions, không dùng transient AI ID làm FK.

Jobs dedup theo target/fingerprint/model/rule/redaction. Latest result còn valid → reuse. Khi expired/failure cooldown
đã qua, requeue cùng job dưới lock, tăng attempt và append analysis; không để unique key khiến job vĩnh viễn không
được scan lại. Content đổi → job version khác, job cũ SUPERSEDED. Worker đọc lại qua public module services và
đối chiếu fingerprint, không đem JPA entity/session sang thread. Nội dung user không bị scan toàn DB mặc định.

Visibility/audit/inbox cùng transaction cho manual actions; appeal review có append-only event, accepted không
tự RESTORE. Mỗi HIDE decision có tối đa một appeal; command UUID/fingerprint/version chống replay/race. Durable
in-app inbox không đồng nghĩa push delivery. Không thêm email/SMS/FCM/provider hoặc policy AI auto-enforcement.

Trước triển khai phải có backup/preflight/vendor/FK/CHECK test trên DB test được duyệt. Apply V13 rồi V14, sau đó
deploy API/client; không đổi ddl-auto, không tắt schema validation để che bảng thiếu. Có kế hoạch forward-fix,
ngừng new writes trước rollback app, giữ audit và visibility; không down migration DROP hoặc mass RESTORE.

## API AI cần duyệt — bản bổ sung ADR 0029

Đây là contract đề xuất để implement sau duyệt; chưa thêm vào OpenAPI production hoặc gọi từ frontend.
Tất cả `/api/v1/admin/**` giữ server-side ADMIN và DTO kiểm soát, không expose entity/key/raw upstream errors.

| Method/path đề xuất | Mục đích/response |
|---|---|
| GET `/api/v1/admin/moderation/status` | enabled, keyConfigured boolean, model, storage readiness, observeOnly=true, rankingEnabled, ruleVersion; last safe provider outcome nếu đã có, không tự gọi OpenAI mỗi lượt mở trang |
| GET `/api/v1/admin/moderation/analyses` | Page<AnalysisSummary>, metadata toàn tập đã lọc; list current/history và errors thật |
| GET `/api/v1/admin/moderation/analyses/{id}` | AnalysisDetail: target context, provider flags/maps/model/requestId, recommendation/priority/optional score/version/reasons/error/times |
| GET `/api/v1/admin/moderation/statistics` | asOf, scope, totalRecords/completed/needsReview/highPriority/failed/unavailable; cùng view/date/filter semantics với list |

List query: page >=0, size 1–50; targetType POST/COMMENT, analysisStatus COMPLETED/FAILED/UNAVAILABLE,
providerFlagged boolean (null không thành false), priorityLevel LOW/MEDIUM/HIGH, recommendedAction ALLOW/WARNING/REVIEW,
from/to UTC offset theo `[from,to)`, order PRIORITY_DESC/EVALUATED_AT_DESC và view=current/history.
`q` tối đa 120 ký tự, literal search **target ID hoặc provider request ID/category key/reason code**, áp dụng tại DB
trước count/page, không lọc page ở browser. Không quảng cáo full-text/author search khi không có hợp đồng đó.

`current`: latest attempt của job hiện hành, fingerprint khớp source và identity model/policy/redaction hiện tại.
`history`: các persisted analysis attempts; chỉ rõ record stale/expired, không dùng kết quả cũ xác nhận text hiện tại.
Queued job chưa có analysis không được dựng thành ALLOW. Empty response không thành AI thành công.

AnalysisSummary/Detail giữ các field đã mô tả ở [ADR 0029](0029-t25b-moderation-read-contract-proposal.md), thêm
view/q semantics và statistics bắt buộc của FIX này. DTO có sourceCurrent/contentAvailable/validUntil khi phù hợp;
author/text qua authorized module services, không email/profile không cần thiết. Với source missing/deleted trả
text null thay vì bypass bằng public endpoint. Link ADMIN Posts/detail hoặc Comments postId theo capability thật.

Statistics chỉ đếm DB thật theo cùng scope; totalRecords gồm records lỗi/not-attempted, completed là số thực sự có
kết quả đầy đủ. UI ghi rõ “Bản ghi phân tích” và “Đã phân tích”, không biến record UNAVAILABLE/attempts=0 thành lượt
OpenAI đã chạy. needsReview/highPriority chỉ dựa completed decision thật, không suy từ length một page.
Numeric riskPriorityScore vẫn nullable khi ranking chưa cấu hình; hiển thị chưa cấu hình, không gán 0. Category
score 0–1 của model là dữ liệu riêng, không phải xác suất vi phạm hoặc quyết định Admin. WARNING vẫn reserved.
Không có human-review status AI mới ngoài enforcement history đã duyệt; không giả một PENDING/APPROVED.

Status/API error mapping: không schema/API → dependency unavailable; enabled=false → DISABLED;
keyConfigured=false → MISSING_API_KEY; provider lỗi/timeout → safe status/error code và timestamp thật;
API tồn tại, DB không record → READY/empty; có records → success. HTTP 401/403 không thành page rỗng;
400 invalid query/ID, 404 record thiếu, 5xx safe error + retry UI. Trạng thái lỗi không được sinh ALLOW.

## API T26 cần duyệt — reuse duy nhất thiết kế ADR 0030

| Quyền | Method/path đề xuất |
|---|---|
| ADMIN | GET/POST `/api/v1/admin/posts/{id}/enforcement` |
| ADMIN | GET/POST `/api/v1/admin/posts/{postId}/comments/{commentId}/enforcement` |
| ADMIN | GET `.../enforcement/history` cho hai target trên |
| ADMIN | GET `/api/v1/admin/appeals`, GET `/{id}`, POST `/{id}/review` |
| Owner | GET `/api/v1/me/enforcement-decisions`, GET `/{id}` |
| Owner | POST `/api/v1/enforcement-decisions/{id}/appeals` |
| Owner | GET `/api/v1/me/appeals`, GET `/{id}` |
| Recipient | GET `/api/v1/notifications/content`, GET `/unread-count`, POST `/{id}/read` |

Request/response cụ thể đã có tại [ADR 0030](0030-t26a-enforcement-proposal.md): CaseDto, EnforcementCommand/
Result, OwnerDecisionDto, AppealDto, ReviewAppealCommand, AdminAppealDto, ContentNotificationDto. Actor/owner/
recipient từ auth/server; privateNote/reporter không vào owner response. Body commandKey UUID, reason strip
nonblank <=1000, expectedRevision; no-op mới 409, accepted-command replay trả result đã lưu, không inbox duplicate.

Owner decision DTO cần own text, safe reason/time, current own/effective visibility, stable decision ID,
eligibleForAppeal/existing appeal. Mobile mở owner-moderated detail theo decision ID, không gọi public detail bị
404 rồi giả quyền đọc hidden. Appeal accepted chỉ cập nhật decision/result theo contract; client refresh server,
không set visibility PUBLISHED. Thông báo không có URL redirect tùy ý hoặc private notes.

Friend inbox/DTO/types/read-count hiện hữu giữ nguyên. Flutter bổ sung content inbox riêng trong notification
experience hiện có, server paging/unread scopes rõ ràng; nếu một nguồn lỗi không dựng tổng 0 hoặc tuyên bố merged
page là toàn bộ inbox. Dùng polling active 30 giây hiện hữu nếu cần, không scheduler nền/push mới. Không đổi W1/D1–D8.

## Thứ tự thực hiện sau duyệt

1. Schema preflight/backup và V13/V14 đã duyệt; kiểm thử SQL/vendor trên DB test trước dev apply theo phê duyệt.
2. Persistence/outbox + ADMIN read/status/stats + manual enforcement/appeal/inbox, giữ observe-only. Kiểm thử
   auth/ownership/idempotency/transaction failure và media/parent privacy, không dùng fake history runtime.
3. Web typed repository/composable/list/detail/KPI/filter/paging dùng API thật, không đổi W1; Flutter owner reason/
   inbox/appeals dùng API thật, giữ D1–D8 và friend/session behavior.
4. Khi Backend có key hợp lệ và feature bật: tối đa một live OpenAI transport smoke với text an toàn, không token
   trong log. Sau đó kiểm thử tích hợp bằng một post + một comment đã được chủ dự án cho phép; không backfill toàn DB.

Đây là một gói duyệt thống nhất cho các phụ thuộc còn thiếu, không khởi động T27. Evidence và phần đã kiểm thử:
[báo cáo FIX-T25-T26](../reports/fix-t25-t26-integration.md).

# T26A — Checkpoint A, impact matrix và đề xuất cần duyệt

Ngày 18/11/2026. **PROPOSAL ONLY: SQL/API dưới đây chưa được duyệt hoặc triển khai.**
Phạm vi: [prompt T26A](../../prompts/webadmin/T26A-Cirvia-Enforcement-Backend-Codex-FAST-FINAL.md).

## Hiện trạng và quyết định

Backend Spring Boot 3.3.5, Java 17, MySQL/Flyway. YAML mặc định `${PORT:8080}`; health backend thực tế ở
localhost:8888 trả Cirvia UP. Không đổi port hoặc restart process. T25A có automatic after-commit analysis,
observe-only, bounded cache IN_MEMORY_ONLY; chưa có persistent moderation API. T25B mới là scaffold chờ dữ liệu.

Post và Comment cùng dùng PostVisibility PUBLISHED/HIDDEN/DELETED, có deletedAt, không @Version. Không có API
HIDE/RESTORE, case/audit enforcement, appeals entity/table/API. DELETE ADMIN T23 là soft-delete, không RESTORE.
T24 lưu reviewer/time/resolutionNote mới nhất trên Report, không phải history enforcement.
FriendNotification chỉ có FRIEND_REQUEST/FRIEND_ACCEPTED với FK friendship bắt buộc; không thể dùng cho nội dung.

Vì audit, appeals và durable notification cần schema, dừng trước tích hợp theo Checkpoint A. Phần được làm ngay
chỉ là hai policy thuần và tests; không service Spring/controller/entity/repository hoặc live visibility change.
Không sửa OpenAPI đang có bằng endpoint đề xuất.

## Ma trận tác động

| Feature | Hỗ trợ hiện tại | Thay đổi cần duyệt | Schema? | Rủi ro tương thích |
|---|---|---|---|---|
| HIDE/RESTORE post/comment | Có enum HIDDEN; chưa API hoặc audit | Public module services khóa target, plan transition, ghi decision/case/inbox nguyên tử | Có, case + decision | Không dùng DELETE cũ để giả HIDE; DELETED không phục hồi |
| Audit identity/reason/before-after | T24 chỉ ghi review báo cáo | Append-only enforcement_decisions, actor lấy server auth, public/private reason tách riêng | Có | Không biến ReportState thành visibility |
| Race/idempotency | Post/admin comment có vài PESSIMISTIC_WRITE, chưa case version | Lock order, expectedRevision, command UUID/fingerprint và unique key | Có | Phải đồng bộ với delete/edit/reply/like/bookmark cũ |
| Feed/profile/direct/saved | Phần lớn query dùng PUBLISHED; feed/saved có deletedAt guard | Áp dụng effective visibility ở query/count; giữ block/owner/admin rules | Không thêm cột nội dung | Một số request từng trả dữ liệu có thể thành 404 để chặn leak |
| Comment parent/reply/count | Chỉ lọc own visibility; create reply chỉ chặn DELETED | Join/guard parent post + root comment, khóa/recheck sau flatten | Không | Published reply dưới HIDDEN root hiện chưa bị lọc; cần regression |
| Media và cache | /uploads/** permitAll + static resource handler; URL có thể tái sử dụng | Handler có policy reference/owner/admin, cache invalidation, kiểm tra legacy/shared refs | Không DDL bổ sung trong proposal này | Anonymous URL cũ sẽ bị chặn khi liên quan nội dung ẩn; đây là contract gate |
| Owner status/reason | /posts/me trả non-DELETED của chính mình; chưa reason/owner comments | Owner decision projection và hidden-content đọc có scope | API mới | Không đưa reporter/admin private note ra owner DTO |
| Appeal owner/review/history | Chỉ có README module appeals | content_appeals + append-only events, ownership, một appeal/decision, ADMIN review | Có, 2 bảng | Enum/status mới chỉ là đề xuất, không persist trước duyệt |
| Thông báo nội dung | Infrastructure hiện tại dành riêng kết bạn | Durable content inbox cùng transaction + API đọc/mark-read scope recipient | Có, 1 bảng | Giữ nguyên /friends/notifications và DTO cũ |
| Context Reports/AI | Report ID thật có sẵn; AI ID chỉ local process | sourceReportId kiểm tra cùng target; bỏ source AI cho tới có persisted record | FK Reports trong bảng mới | Không nhận transient observation ID như FK thật |

## Những đường đọc/ghi cần kiểm chứng sau duyệt

- PostService.getFeed → visibleFeed và SavedPostRepository.visible đã có PUBLISHED/deletedAt filter.
  getUserPosts/profile count dùng PUBLISHED nhưng không đồng nhất deletedAt; direct detail kiểm tra PUBLISHED và
  deletedAt. getOwnPosts chỉ cho chủ, non-DELETED; ADMIN dùng /admin/posts và detail riêng.
- CommentService.getCommentsByPostId yêu cầu post PUBLISHED rồi lấy comment PUBLISHED. Query/count không kiểm tra
  root visibility/deletedAt. DTO comment chỉ có parentCommentId, không copy parent text, nhưng published reply và
  tổng đếm dưới root HIDDEN vẫn là khoảng trống. createComment chặn target DELETED, chưa chặn HIDDEN hoặc root
  sau flatten; cần recheck/lock cùng post/root khi tích hợp enforcement.
- HIDE parent không đổi visibility riêng của mọi child. Public query/count phải lọc parent; child có own HIDE
  vẫn bị giữ ẩn sau khi parent RESTORE. DELETED reply không được hồi sinh. Comment RESTORE yêu cầu post/root
  còn PUBLISHED và không deletedAt. Giữ quy tắc reply một cấp hiện tại.
- Like/save/comment/create/edit và DELETE cũ phải dùng khóa/recheck phù hợp để không ghi theo snapshot trước HIDE.
  Đặc biệt owner delete hiện chưa đồng bộ toàn bộ các lock enforcement; không tuyên bố race đã giải quyết bằng
  unit policy. Các thay đổi service/query nằm trong task integration sau duyệt, không thực hiện trong checkpoint này.
- ADMIN giữ review access qua namespace admin; không mở hidden content trong endpoint public chỉ vì caller ADMIN.
  Owner chỉ xem nội dung của mình qua owner endpoint; parent post của tác giả khác không được lộ theo comment.
  Owner nhận publicReason, không privateNote, reporter hoặc identity reviewer.
- Không có cache nội dung tổng quát được xác minh; cache AI không phục vụ text qua HTTP. Khi triển khai, phải
  kiểm tra response/cache headers và mọi preview/notification mới, không chỉ feed. Friend notifications hiện không
  có post/comment preview. Không có full-text post search public hiện tại; các query được tạo sau phải tái dùng predicate.

## Media compatibility gate — không thể hoàn tất bằng một UPDATE visibility

SecurityConfig cho anonymous GET `/uploads/**`; WebConfig phục vụ file trực tiếp, không kiểm tra reference hay
visibility. MediaStorageService trả URL `/uploads/{ownerId-uuid.ext}`. Chưa thay hoặc xóa upload trong T26A.

Đề xuất được duyệt cùng integration:

1. Thay static handler cho post attachment bằng đọc có kiểm soát tại cùng URL, tra metadata/reference qua public
   media/post services; path chuẩn hóa, GET/HEAD/range/cache validators đều đi qua cùng quyền. Không serve trước
   rồi mới kiểm tra; không dùng user ID trong filename làm bằng chứng quyền.
2. Anonymous vẫn đọc được attachment chỉ gắn nội dung public còn khả dụng. Nếu một attachment có reference tới
   post HIDDEN/DELETED, từ chối public URL đó (404), kể cả URL đã được lưu trước. Owner upload/ADMIN ACTIVE có thể
   đọc qua request xác thực. Đây là lựa chọn fail-closed cần duyệt vì URL được dùng lại giữa post/avatar có thể
   khiến ảnh đang xuất hiện ở nơi khác cũng bị chặn. Không tự copy/rekey asset hoặc thay database để xử lý share.
3. Staged media chưa public chỉ owner/ADMIN được đọc; avatar không gắn post ẩn giữ chính sách public hiện tại.
   Legacy URL/file chưa có metadata hoặc URL ngoài server cần kiểm kê và policy riêng; không khẳng định server có
   thể thu hồi tài nguyên ở bên ngoài. Không xóa hàng loạt file legacy hoặc đổi URL trong dữ liệu khi chưa duyệt.
4. Response attachment cần revalidation phù hợp, không giữ public cache TTL cho dữ liệu có thể ẩn; không dùng
   signed URL dài hạn như bảo đảm thu hồi ngay. Không thể thu hồi bản đã tải xuống client; giới hạn này không thay
   thế yêu cầu chặn các request mới tại server. Không mở Chrome hoặc đụng browser cache để kiểm tra.
5. Client hiện có thể tải ảnh anonymous. Nội dung public vẫn tương thích; owner muốn xem ảnh hidden cần request
   xác thực, sẽ bàn giao T26B/T26C. Không sửa client trong T26A. Gate này phải được duyệt cùng schema trước khi
   triển khai endpoint HIDE có cam kết chặn media.

## Schema cụ thể và thứ tự migration

[SQL review](0030-t26a-enforcement-proposal.sql) nằm ngoài Flyway và classpath, chưa execute, gồm 5 bảng mới:

1. enforcement_cases: target post/comment FK thật, một case/target, revision và active HIDE pointer.
2. enforcement_decisions: append-only action + case revision + actor/time, publicReason/privateNote, before/after,
   report context optional và HIDE được RESTORE tham chiếu; unique command actor/key + fingerprint.
3. content_appeals: concrete HIDE decision + owner + reason + SUBMITTED/ACCEPTED/REJECTED + revision. Một appeal
   tổng cộng/decision, kể cả sau khi kết thúc; chặt hơn chỉ chặn unresolved và tránh reopen policy chưa được duyệt.
4. content_appeal_events: submission/review history append-only, actor/time/reason/version, command key/fingerprint.
5. content_notifications: inbox durable, recipient scope, FK decision hoặc appeal event, unique event/recipient/type,
   template version/readAt. Không mở rộng friend_notifications hoặc thêm provider push/email/SMS.

Không ALTER posts/comments/users/reports/friend_notifications. ALTER duy nhất trong SQL là FK giữa hai bảng
mới có reference vòng; khi tạo case active pointer bắt đầu NULL. FK không tự kiểm tra ADMIN, target Report,
nguồn HIDE hoặc recipient; transaction/service bắt buộc kiểm tra các invariant này.

Repo có active V1–V12, V6 theo vendor; **next active number còn trống là V13**. T25A đã có proposal V13 chưa apply.
Khuyến nghị nếu duyệt cả hai theo thứ tự: T25A V13, T26A V14. T26A manual enforcement không bắt buộc T25A persistence:
nếu duyệt T26A trước, phải chốt lại số V13 và đánh số proposal AI trong task riêng sau. Không tạo cả hai V13,
không coi số proposal là Flyway history thật. Chưa truy vấn DB target nên preflight vendor/history/backup còn bắt buộc.

Durable inbox được ghi cùng transaction nên không cần outbox vận chuyển riêng khi chỉ có in-app GET; API chỉ có
thể khẳng định đã ghi inbox sau commit, không khẳng định thiết bị đã nhận/đọc. Nếu sau này có async/push, phải có
outbox/delivery acknowledgement riêng. Không phát notification từ AI flags.

Recovery: ngừng writes enforcement/appeals trước; giữ audit/case/appeal/inbox và visibility đã có. Không viết down
migration DROP hoặc mass RESTORE. Không rollback app về phiên bản làm mất parent/media check khi đã có hidden
content. Với DDL lỗi giữa chừng, kiểm tra bảng/FK và backup để repair/forward-fix được duyệt; không giả định DDL
có thể rollback như transaction nghiệp vụ. Chưa duyệt tác vụ retention/xóa audit hoặc inbox.

## Transaction và idempotency đề xuất

1. Xác thực JWT rồi lấy ACTIVE ADMIN/owner từ server DB state; không nhận adminId/role/ownerId trong JSON.
   Dùng UserLockService/public module services theo lock order thống nhất với luồng hiện có. Khóa post trước,
   root comment rồi target comment và case; khóa appeal khi review. Chốt toàn bộ thứ tự user/target cùng các
   writer liên quan trước khi triển khai, không dùng retry vô hạn để che deadlock.
2. Đọc command actor/key trước tác động; cùng canonical fingerprint thì replay result đã commit. Key trùng nhưng
   action/target/reason/note/version khác trả 409. DB unique constraint xử lý đua; lỗi duplicate phải rollback trước
   khi đọc lại bằng transaction mới. Kiểm thử trên MySQL test, không chỉ H2.
3. So expectedRevision với case/appeal đã khóa rồi gọi policy. Target DELETED/deletedAt không được sửa hay phục hồi.
   Legacy HIDDEN không có HIDE record: 409 UNTRACKED_HIDE, không backfill giả reviewer hoặc tự mở ẩn.
4. Plan changed=false với key mới trả 409 ALREADY_IN_STATE, không decision/inbox mới. Retry của command đã accepted
   được replay từ record trước bước policy; không trộn same-state mới với retry đã được lưu.
5. Ghi own visibility, case revision/pointer, immutable decision/event và inbox cùng transaction. Bất cứ lỗi audit
   hoặc notification insert đều rollback thay đổi enforcement; không dùng afterCommit best-effort cho lịch sử bắt buộc.
   T25A provider failure vẫn độc lập, observe-only, không được gọi AI trong transaction enforcement.
6. Appeal accept chỉ đổi trạng thái/audit/inbox. **Không auto-RESTORE**. Admin muốn restore dùng command riêng,
   kiểm tra current hold, expectedRevision và parent hiện tại. Delete sau HIDE làm decision không còn eligible cho
   appeal mới/RESTORE theo source state; không xóa hoặc sửa decision lịch sử.

## API/DTO đề xuất — chưa tạo endpoint thật

JSON commandKey là UUID, không header mới; giữ CORS hiện hữu. Tất cả ID phải dương, expectedRevision >= 0,
reason strip/nonblank <=1000 UTF-16 code units; privateNote optional <=1000. Thời gian server ISO 8601 UTC.
Body không được chọn actor, recipient hoặc status tùy ý ngoài action/outcome allowlist.

| Quyền | Method và path đề xuất | Request/response |
|---|---|---|
| ADMIN | GET/POST `/api/v1/admin/posts/{id}/enforcement` | GET CaseDto không tạo row; POST EnforcementCommand → EnforcementResult |
| ADMIN | GET/POST `/api/v1/admin/posts/{postId}/comments/{commentId}/enforcement` | Cùng DTO, kiểm tra comment thuộc post trước thay đổi |
| ADMIN | GET `.../enforcement/history` cho hai target trên | Page<AdminDecisionDto>, page=0,size=20,max50; createdAt DESC,id DESC |
| Owner | GET `/api/v1/me/enforcement-decisions` và `/{id}` | Page/OwnerDecisionDto, principal-scoped, không reviewer/privateNote/report context |
| Owner | POST `/api/v1/enforcement-decisions/{id}/appeals` | commandKey + reason → AppealDto, owner của target/active HIDE |
| Owner | GET `/api/v1/me/appeals` và `/{id}` | Page/AppealDto; không trả appeal của người khác |
| ADMIN | GET `/api/v1/admin/appeals` và `/{id}` | Page/detail AdminAppealDto, optional status + page/size |
| ADMIN | POST `/api/v1/admin/appeals/{id}/review` | ReviewAppealCommand → AppealDto/admin context |
| Recipient | GET `/api/v1/notifications/content` và `/unread-count`; POST `/{id}/read` | Page<ContentNotificationDto>, unreadCount, mark-read 204 scoped/idempotent |

CaseDto: caseId nullable (chưa có case), targetType/targetId/postId, ownVisibility, effectiveVisibility,
revision (0 nếu chưa có case), activeHideDecisionId nullable. GET không sinh case chỉ để có revision.
Owner detail có thể trả own text và publicReason qua owner endpoint đã xác thực, không text/media của parent
khác chủ. /posts/me và CRUD cũ giữ DTO; không thêm private reason vào PostResponseDto dùng chung.

Request HIDE minh họa cấu trúc đề xuất, không phải endpoint đã được triển khai:

```http
POST /api/v1/admin/posts/42/enforcement
Content-Type: application/json
```

```json
{
  "commandKey": "a053e79a-242a-4aa6-9df7-1cd4df6fd48b",
  "action": "HIDE",
  "expectedRevision": 0,
  "reason": "Nội dung cần được xem xét theo quy định cộng đồng.",
  "privateNote": null,
  "sourceReportId": null
}
```

RESTORE dùng cùng DTO/action RESTORE và revision mới, không accept DELETED. Không sourceModerationId trước
khi có persistent AI records và FK/target validation được duyệt. Report context chỉ tham chiếu, không tự review Report.

Response shape đề xuất, không phải response thu từ backend (ID mẫu trên không được seed vào DB):

```ts
type EnforcementResult = {
  replayed: boolean
  decision: {
    id: number; caseId: number; caseRevision: number
    targetType: 'POST' | 'COMMENT'; targetId: number
    action: 'HIDE' | 'RESTORE'; actorId: number
    before: 'PUBLISHED' | 'HIDDEN'; after: 'PUBLISHED' | 'HIDDEN'
    reason: string; privateNote: string | null; createdAt: string
  }
}
type CaseDto = {
  caseId: number | null; targetType: 'POST' | 'COMMENT'; targetId: number; postId: number
  ownVisibility: 'PUBLISHED' | 'HIDDEN' | 'DELETED'
  effectiveVisibility: 'PUBLISHED' | 'HIDDEN' | 'DELETED'
  revision: number; activeHideDecisionId: number | null
}
type AdminDecisionDto = EnforcementResult['decision'] & {
  sourceReportId: number | null; resolvesDecisionId: number | null
}
type OwnerDecisionDto = {
  id: number; targetType: 'POST' | 'COMMENT'; targetId: number; postId: number
  action: 'HIDE' | 'RESTORE'; reason: string; createdAt: string
  currentOwnVisibility: 'PUBLISHED' | 'HIDDEN' | 'DELETED'
  currentEffectiveVisibility: 'PUBLISHED' | 'HIDDEN' | 'DELETED'
  ownText: string | null; contentAvailable: boolean
  eligibleForAppeal: boolean; appealId: number | null
  appealStatus: 'SUBMITTED' | 'ACCEPTED' | 'REJECTED' | null
}
type SubmitAppealCommand = { commandKey: string; reason: string }
type ReviewAppealCommand = {
  commandKey: string; expectedRevision: number
  outcome: 'ACCEPTED' | 'REJECTED'; reason: string; privateNote?: string | null
}
type AppealDto = {
  id: number; decisionId: number; reason: string
  status: 'SUBMITTED' | 'ACCEPTED' | 'REJECTED'; revision: number
  reviewReason: string | null; createdAt: string; reviewedAt: string | null
}
type AdminAppealDto = AppealDto & {
  ownerId: number; targetType: 'POST' | 'COMMENT'; targetId: number
  reviewerId: number | null
  events: {
    id: number; revision: number; actorId: number
    before: 'SUBMITTED' | null; after: 'SUBMITTED' | 'ACCEPTED' | 'REJECTED'
    reason: string; privateNote: string | null; createdAt: string
  }[]
}
type ContentNotificationDto = {
  id: number
  type: 'CONTENT_HIDDEN' | 'CONTENT_RESTORED' | 'APPEAL_RECEIVED' | 'APPEAL_ACCEPTED' | 'APPEAL_REJECTED'
  targetType: 'POST' | 'COMMENT'; targetId: number
  decisionId: number; appealId: number | null
  message: string; createdAt: string; readAt: string | null
}
```

EnforcementResult/admin audit chứa privateNote chỉ ở ADMIN endpoint. OwnerDecisionDto là projection riêng,
loại actor/reporter/private context, thêm appeal eligibility và current effective status tính ở server.
Decision before/after là lịch sử tại thời điểm command, không khẳng định current visibility của replay; client reload
CaseDto trước action sau. Page response theo metadata content/number/size/totalElements/totalPages hiện hữu.

Thông báo dùng template kiểm soát tiếng Việt, chẳng hạn “Bài viết của bạn đã được ẩn.”, “Bình luận của bạn đã được
khôi phục.”, “Đã nhận khiếu nại của bạn.”, “Khiếu nại của bạn đã được chấp nhận/từ chối.” Không chép raw reason,
privateNote hoặc reporter vào message. Không route/deep-link field vì contract hiện tại chưa có hỗ trợ này.

Lỗi: giữ auth 401/403 theo handler hiện tại; USER bị từ chối ADMIN API tại server, không chỉ UI. 400 invalid body,
UUID/ID/reason/page; 404 missing/không thuộc owner; 409 stale/already state/legacy hold/parent unavailable/
duplicate appeal/idempotency mismatch/terminal transition/target đã DELETED; 5xx rollback với safe code, không trả exception thô.
Các code pure policy chỉ là nội bộ, chưa được đăng ký thành HTTP ErrorResponse hoặc contract production.

## Handoff và điều kiện nghiệm thu sau duyệt

T26B chỉ dùng các path mới khi đã có OpenAPI/DTO triển khai thật và ADMIN integration tests. T26C giữ friend inbox,
thêm content inbox/owner decision/appeals đúng recipient, không suy ra API từ ví dụ này. Chưa có API enforcement
thật để UI gọi; build backend/pure tests pass không mở dependency gate cho client.

Sau duyệt phải có test HTTP ADMIN/USER, reason/authenticated actor/audit atomicity, feed/profile/direct/count/
saved/parent/reply/media/cache leakage, owner access, race/idempotency/rollback trên MySQL test, appeal ownership/
terminal states, một inbox cho confirmed event và không có event từ AI flag. Không test thao tác destructive
trên user data thật. Kết quả checkpoint hiện tại: [báo cáo T26A](../reports/t26a-enforcement-backend.md).

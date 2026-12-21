# 0045 — T31.9: enforcement, appeals, restoration và quy trình chờ xóa

Ngày 21/11/2026. **Owner đã duyệt “V19, áp dụng sau backup” và “quy trình 30 ngày; chưa purge”.** Chỉ apply main sau test DB riêng và backup/restore xác minh. AUTO T31.9→T31.10 bổ sung standing authorization cho thay đổi không phá hủy trong hai task; không cấp quyền purge, deployment hoặc Firebase credentials. Trạng thái apply thực tế được ghi ở handoff/report, không suy từ phê duyệt.

## Audit và phạm vi tận dụng

- T25/T31.8: AI observe-only, durable V13 history và V18 audit reanalysis; giữ nguyên, không tự enforcement hoặc gọi AI mới trong task này.
- T26A: chỉ có EnforcementPolicy/AppealPolicy thuần và test; không Spring service/controller/entity/repository/live API. Tái sử dụng policy và thiết kế 0030, không tạo module thay thế song song. Các enum/route đề xuất cũ không phải hợp đồng đã chạy.
- Posts/Comments có PUBLISHED/HIDDEN/DELETED và deletedAt; soft-delete Admin/owner đã có. Public feed/profile/detail/saved/shared-post dùng PUBLISHED; comment queries hiện đã kiểm root và post visibility (khác baseline T26A cũ), cần kiểm race với write/hide/restore.
- FriendNotification có FK friendship bắt buộc; không thể nhét quyết định xử lý vào đó. Flutter NotificationsScreen hiện có Bạn bè/Chat; Appeals Flutter/Vue và Audit Vue là README scaffold.
- `/uploads/**` đang là static handler anonymous. HIDE chỉ UPDATE visibility không đủ chặn URL ảnh đã biết. Cần tích hợp đọc local media theo reference/quyền; không mở Chat/private Story media.
- Reports có latest reviewer/time nhưng không phải append-only decision audit. PRE-T32 tái hiện deleted targetSnippet; sửa độc lập không cần schema.

## Phần có thể triển khai ngay

Che text/snippet nguồn đã xóa ở Reports, regression quyền/hidden-source; audit hợp đồng hiện tại; chuẩn bị thiết kế và test. Không tạo API/UI giả hoặc báo đã gửi notice/appeal khi chưa có persistence. Phần workflow bền vững và UI tích hợp mới chờ V19.

## V19 đề xuất chính xác

[SQL để review, nằm ngoài Flyway](0045-t31_9-enforcement-appeals-proposal.sql) kế thừa 5 bảng 0030, cập nhật theo schema main V18 và phạm vi T31.9:

| Bảng mới | Dữ liệu/invariant |
|---|---|
| enforcement_cases | FK concrete post hoặc comment, unique target; owner_id FK lấy từ source đã khóa, index owner/id cho pagination scoped; revision; active_hide_decision_id; deletion_state NONE/REQUESTED/SOFT_DELETED; deletion_requested_at/eligible_at; timestamps |
| enforcement_decisions | Append-only actor/reason/time, before/after, case revision; command UUID/fingerprint unique theo actor; related HIDE cùng case; report context optional; actions HIDE/RESTORE/REQUEST_DELETE/CANCEL_DELETE/SOFT_DELETE |
| content_appeals | Một appeal tổng cộng/HIDE decision; owner FK; reason; SUBMITTED/ACCEPTED/REJECTED; revision/time |
| content_appeal_events | Append-only submit/review actor/time/public reason/private note; UUID/fingerprint; revision unique; restoration_decision_id khi ACCEPTED |
| content_notifications | Inbox trong transaction, recipient FK; decision/event FK; loại/template/readAt; unique event+recipient+type; indexes inbox/unread |

Không ALTER/backfill posts/comments/users/reports/friend_notifications/Chat/Stories/reactions. ALTER duy nhất thêm circular FK giữa **hai bảng mới** cases/decisions, active pointer bắt đầu NULL. Không lưu bản sao raw content, media bytes, key hoặc JWT trong bảng mới. Nội dung gốc tiếp tục ở Post/Comment MySQL; private note không đi vào owner/notification DTO.

Chi tiết triển khai theo standing authorization AUTO: case lưu thêm owner_id lấy từ source bất biến và index owner/id, để query owner-scoped trước pagination thay vì tải toàn bộ audit rồi lọc trong RAM. Chỉ bảng mới chưa áp dụng bị bổ sung metadata này; không thay quyền và không nhận owner từ client.

SQL có tất cả cột/type/FK/index/unique/CHECK để review; không chạy cho đến khi owner duyệt. Sau duyệt phải preflight vendor/history V18, không tạo V19 trùng, test trên DB riêng, backup/checksum/restore xác minh trước apply main nếu được duyệt. Dữ liệu cũ và migration V1–V18 phải giữ nguyên.

Rollback: DDL MySQL/MariaDB implicit commit. Không auto-DROP audit/inbox hay mass RESTORE. Khi đã có quyết định thật, giữ dữ liệu và forward-fix hoặc restore backup theo phê duyệt cụ thể; restore có thể mất writes sau backup. Không rollback về code bỏ qua hidden/media predicates.

## API dự kiến sau duyệt, không phải endpoint hiện đã chạy

| Quyền | Endpoint / hành vi |
|---|---|
| ADMIN | GET/POST `/api/v1/admin/posts/{id}/enforcement` |
| ADMIN | GET/POST `/api/v1/admin/posts/{postId}/comments/{commentId}/enforcement` |
| ADMIN | GET `.../enforcement/history`, phân trang 0-based/max50 |
| Owner | GET `/api/v1/me/enforcement-decisions` và `/{id}`; chỉ own text còn khả dụng, public reason/status, không actor/private note/reporter |
| Owner | POST `/api/v1/enforcement-decisions/{id}/appeals`; commandKey UUID + reason |
| Owner | GET `/api/v1/me/appeals` và `/{id}`; principal-scoped |
| ADMIN | GET `/api/v1/admin/appeals`, `/{id}`; source context và paginated decision/event history |
| ADMIN | POST `/api/v1/admin/appeals/{id}/review`; outcome ACCEPTED/REJECTED + reason bắt buộc + expectedRevision + commandKey |
| Recipient | GET `/api/v1/notifications/content`, `/unread-count`; POST `/{id}/read`, scoped/idempotent |

Command enforcement: `commandKey` UUID, `action`, `expectedRevision` ≥0, `reason` strip/nonblank≤1000 UTF-16, optional privateNote≤1000/sourceReportId đúng target; SOFT_DELETE cần confirmation riêng. Không nhận actor/recipient/owner/status tùy ý. DTO mới được ghi contract chính thức sau duyệt, không trộn endpoint chưa có vào contract đang chạy.

Case projection gồm own/effective visibility, revision, activeHideDecisionId và deletion status/eligibleAt; GET không tạo row. Owner notification chứa decision/event IDs và kiểu nội dung để mở trang chi tiết xử lý đã xác thực; message template tiếng Việt không copy private note/reporter. Chỉ inbox in-app, không thêm email/push/SMS service.

## Tính nguyên tử, retry và restoration

- Actor lấy từ JWT/session và kiểm ACTIVE/ADMIN/owner tại Backend. Khóa user liên quan theo ID, post → root comment → target comment → case → appeal theo thứ tự thống nhất; cập nhật các writer liên quan để tránh stale snapshot trước hide/delete.
- HIDE ghi visibility + case revision + append-only decision + inbox cùng transaction. Cùng actor/UUID/intent replay trả receipt cũ, không thêm decision/notice; UUID khác intent hoặc stale revision→409. Same-state command mới không tạo audit giả.
- Restore chỉ đúng ID gốc, không copy Post/Comment/reactions/timestamps. Chỉ giải phóng current HIDE đã được ghi; không khôi phục legacy hide không rõ quyết định hoặc DELETED/nguồn không còn. Comment restore yêu cầu post/root public; child có own hide vẫn bị giữ ẩn khi parent được restore.
- Appeal owner-only, một appeal/HIDE, không duplicate khi retry; không mở lại terminal appeal. ACCEPT phải kiểm source và active hold rồi restore + decision + event + notice cùng transaction; source deleted/stale/parent unavailable→409, không ghi ACCEPT giả. REJECT không restore.
- Khi đang có appeal SUBMITTED, manual RESTORE phải qua flow ACCEPT hoặc bị chặn để tránh appeal treo. ACCEPT phát một thông báo kết quả có nội dung đã khôi phục, không phát thêm notice trùng cùng thao tác.
- AI flags cũ không tự hide lại: restore không gọi contentSaved; ModerationPolicy tiếp tục advisory. Không đặt auto-enforcement flag hoặc thay threshold trong task.

## Bảo vệ nguồn và media khi tích hợp

- Public endpoint không trả HIDDEN qua Feed/Profile/Search/detail/saved/shared-post/reactor API; không mở public chỉ vì caller ADMIN. Owner xem nội dung/reason qua projection own, không đọc parent khác chủ. HIDDEN/deleted source vẫn bị chặn ở counts/page predicates.
- Thay static post attachment handler tại URL local hiện có bằng GET/HEAD có policy trước khi serve/range/cache validation. Một media reference gắn nội dung HIDDEN/DELETED phải bị chặn public; staged media chỉ owner/ADMIN ACTIVE. Nếu URL dùng lại ở avatar/nhiều post, fail-closed khi có reference bị ẩn; không silently copy/rekey dữ liệu.
- Owner/Admin đọc hidden media bằng request có xác thực; Flutter image widgets cần gắn auth đúng controller/repository/session, không viết HTTP trong widget hoặc lộ JWT qua URL. Public avatar không gắn nguồn ẩn giữ quyền public cũ. Không đổi private Chat/Story media.
- Legacy file/URL ngoài server: kiểm kê metadata; không khẳng định có thể thu hồi bản đã tải xuống hoặc tài nguyên bên ngoài. Không xóa file hàng loạt. Nếu phát hiện không thể bảo đảm gate cho legacy, báo phần bị hạn chế thay vì fake secure.

## Chính sách severe cần owner chốt riêng

Đề xuất để triển khai an toàn trong V19:

1. **HIDE**: giữ nguyên source; được appeal/restore theo flow trên.
2. **REQUEST_DELETE**: chỉ từ current HIDE, giữ source HIDDEN; ghi reason/Admin/time, thông báo owner; eligibleAt=requestedAt+30 ngày. Có CANCEL_DELETE có audit, không tự publish.
3. **SOFT_DELETE**: chỉ Admin xác nhận rõ, sau mốc tối thiểu 30 ngày và không còn appeal SUBMITTED. Ghi DELETED/deletedAt, audit/inbox cùng transaction; không xóa vật lý/media/reactions/children, không restore bằng flow HIDE thông thường. Owner vẫn có thể appeal khi còn HIDDEN; eligibleAt là mốc tối thiểu xét xóa, không tự đóng appeal.
4. **PERMANENT DELETE/PURGE**: **chưa triển khai/chưa chạy** cho đến khi owner duyệt riêng thời hạn lưu bằng chứng, thời hạn khiếu nại, phạm vi FK/cascade, việc xóa media dùng chung và phương thức xác nhận. Giữ audit/related rows, không thêm job xóa tự động. Không nhầm soft-delete hiện có với dữ liệu đã bị xóa vật lý.

Nếu owner không duyệt chính sách 30 ngày thì chỉ làm HIDE/appeal/restore; giữ phase severe chờ quyết định. V19 có cột/constraint chuẩn bị trạng thái nhưng không tự enable destructive action. Nếu owner yêu cầu permanent erasure ngay trong T31.9, cần chốt đề xuất purge riêng trước khi code phần đó; phê duyệt V19 không tự phê duyệt hành động xóa dữ liệu main.

## Kiểm thử và bàn giao dự kiến

Reuse pure policy tests + integration transactional/RBAC/idempotency/rollback trên DB riêng; kiểm query/media trước và sau hide/restore, root/reply/SharedPost, notice scope, appeal ACCEPT/REJECT, deleted/stale source, concurrent commands, duplicate inbox, severe time/appeal gates. Vue dùng PrimeVue/component hiện có; Flutter tái dùng NotificationsScreen/theme và thêm owner appeal/detail theo repository/controller được inject. Không mock runtime data, không dependency upgrade, không Android build/run/clean hoặc tạo lại mobile/build. Report từng phase và dừng T31.9, không tự chuyển T31.10/T32.

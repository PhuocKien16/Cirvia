# T27 — Chat 1–1 REST, Unicode và media riêng tư (approval proposal)

18/11/2026, Asia/Bangkok. Áp dụng prompt T27 và addendum TEXT/IMAGE/VIDEO; giữ SHARED_POST cho task sau.
**Owner đã duyệt ngày 18/11/2026:** triển khai Backend và áp dụng migration sau backup; cấp **V14 cho Chat**.
T26 sẽ chốt lại version khi được triển khai. Nội dung audit/thiết kế dưới đây ghi nhận bước review ban đầu;
trạng thái nghiệm thu và bằng chứng cuối cùng nằm tại [báo cáo T27](../reports/t27-chat-backend.md).

## Quyết định triển khai sau phê duyệt

- Active migration: `backend/src/main/resources/db/migration/V14__private_chat.sql`; bốn bảng đúng SQL review,
  không sửa V1–V13 hoặc SQL đề xuất T26. Backup local Git-ignored có manifest SHA-256 trước apply.
- Runtime contract: [chat.openapi.json](../../contracts/chat.openapi.json), được root openapi.yaml tham chiếu;
  request/response typed, StrictRequest từ chối field lạ như senderId, không lấy quyền từ JSON.
- Chat mutation transactions dùng READ_COMMITTED với ordered User locks + current block/Friends reads +
  conversation/upload locks. Không đổi isolation toàn datasource hay transaction của module khác. Unique pair,
  sequence, client message/upload keys và attachment ownership FKs là bảo vệ tại DB.
- Audit JDBC thực tế: Connector/J nhìn compatibility prefix MariaDB thành MySQL 5.5; `setTimestamp` mất
  microsecond cả client/server prepared statements. Chat dùng `UtcMicrosecondTimestampType` bind UTC string
  có 6 chữ số, giữ SQL type TIMESTAMP(6) và UTC extraction của Hibernate. Không đổi driver hoặc timestamp module cũ.
- Media binary PUT kiểm MIME chuẩn hóa (bỏ parameter charset), Content-Length, SHA-256, actual ImageIO decode,
  MP4/H.264/AAC probe và full decode có giới hạn. Native probe tối đa 2 tiến trình, timeout 10s; decode timeout 30s.
  FFmpeg portable trên ổ E, SHA-256 được kiểm, không thêm package/dependency hoặc PATH toàn hệ thống.
- IO/probe ngoài transaction; lease 5 phút và generation UUID ngăn PUT tranh chấp/cleanup xóa nhầm.
  Chỉ xóa generation khi biết rollback/thất bại; lỗi sau commit hoặc outcome UNKNOWN phải reconcile DB trước,
  giữ nguyên bytes nếu row đã READY/ATTACHED hoặc chưa xác minh được trạng thái DB.
  READY chỉ uploader xem; ATTACHED chỉ hai participant xem kể cả sau block. Cleanup batch 100 chỉ xử lý upload
  chưa attach hết hạn 24h, giữ row EXPIRED và retry lỗi xóa; không chạm file upload public hoặc media đã gửi.
- GET/HEAD dùng Resource của Spring sau auth và hỗ trợ Range. Không có ETag/Last-Modified ở T27, nên If-Range
  fallback về response đầy đủ 200. ChatRangeFilter chỉ áp dụng private content path, giữ JWT và membership checks.
- Không có migration/API cần duyệt thêm cho thiết kế đã chốt. Không triển khai T28/T29/T30 hoặc SHARED_POST/reactions.

## Audit có bằng chứng

- Stack Spring Boot 3.3.5, Java 17, Spring Security/JWT, Spring Data JPA, Flyway, MySQL Connector/J 8.3.
- Code, active OpenAPI và OpenAPI của Backend 8888 không có Chat/conversations/messages endpoints.
- Audit JDBC chỉ đọc xác nhận MariaDB 10.11.16; Flyway V1–V13 success. Không có conversations/messages/
  participants hoặc chat_* tables. Không thể tận dụng friend_notifications/post_media làm tin nhắn riêng.
- UserPrincipal.id do JWT + user_sessions + CustomUserDetailsService cấp; actor SUSPENDED/revoked/expired
  không được authenticate. UserLockService có khóa User tăng dần; Friends dùng canonical pair và ACCEPTED.
- BlockPolicyService.requireInteraction dùng current locking read sau User locks để tránh snapshot cũ của
  MySQL REPEATABLE READ. Block đổi quan hệ thành REMOVED, unblock không khôi phục bạn bè.
- FriendVisibilityService không phải quyền Chat. Với mutation Chat cần public service trong Friends lấy
  ACCEPTED bằng locking/current read sau User locks; không truy cập FriendshipRepository từ Chat.
- Global error handler hiện có thể log exception SQL; Chat cần handler cục bộ safe, không log body/tokens.
- Media hiện có: ImageIO + TwelveMonkeys, ảnh JPEG/PNG/WebP 5 MiB/20MP, Filesystem và ledger media_uploads.
  MediaStorageService.upload trả /uploads/...; WebConfig/SecurityConfig cho GET public. Cleanup chỉ xét post/
  avatar references. Tái dùng upload/ledger đó sẽ lộ file hoặc có thể xóa nhầm ảnh chat, nên không dùng.
- Multipart toàn app hiện 5MB/6MB; chưa có video validator/codec/probe trong code/dependency. ffprobe/ffmpeg
  không có trên PATH tại audit. Không tự cài tool hoặc đổi multipart limits chung.

Evidence chỉ đọc: backend/target/t27/schema-audit.txt và runtime-api-audit.json; WRITE_STATEMENTS_EXECUTED=0.
Một số README lịch sử còn nói schema chưa triển khai; ưu tiên Flyway/schema thực tế trong audit trên.

## Chính sách người dùng đã chốt

1. Chỉ hai user đã ACCEPTED, đều ACTIVE và không có block ở cả hai chiều được tạo conversation/gửi tin mới.
2. Khi block, vẫn đọc lịch sử của chính participant, chặn tạo/gửi mới, ẩn thông tin hồ sơ bị hạn chế. Hủy bạn
   cũng dừng gửi vì không còn ACCEPTED. Peer SUSPENDED không gửi mới; actor ACTIVE vẫn giữ lịch sử của mình.
3. Không quyền đọc chat mặc định cho ADMIN. Admin chỉ được đọc nếu chính họ là một trong hai participant.
4. Không WebSocket, Flutter/Web Admin UI, notification mới, AI moderation chat, reactions hoặc sharing thật.

## Model/schema đề xuất

[SQL review đầy đủ](0035-t27-chat-media-proposal.sql) chỉ CREATE bốn bảng mới, utf8mb4/InnoDB:

| Bảng | Nội dung, keys và guard |
|---|---|
| chat_conversations | Canonical low/high user IDs, UNIQUE pair, no-self CHECK, UTC times, last committed sequence/activity |
| chat_participants | Đúng hai slot được insert atomically; CHECK + FK canonical pair + UNIQUE slot chặn thành viên thứ ba; read sequence riêng/user và inbox index |
| chat_attachments | Conversation/uploader FK membership, client upload UUID, private storage key, declared và verified MIME/bytes, checksum/dimensions/duration/rotation/codecs, state/lease/version/expiry; không URL public hoặc BLOB |
| chat_messages | Sender FK membership, sequence UNIQUE/conversation, idempotency UUID UNIQUE/conversation/sender, TEXT/IMAGE/VIDEO/future SHARED_POST, body UTF-8, attachment hoặc nullable shared_post reference |

Composite FK của message → attachment buộc cùng conversation, uploader=sender và type IMAGE/VIDEO tương
ứng. UNIQUE attachment_id cho phép một upload chỉ được attach một lần. CHECK message shape ngăn TEXT chứa
attachment hoặc media không có attachment. Service vẫn phải xác minh READY/expiry/quyền và actual content.
FK RESTRICT giữ audit; không backfill, ALTER/DROP bảng cũ hoặc xóa file/dữ liệu hiện hữu.

Member CHECK/FK ngăn user ngoài canonical pair và tối đa hai slot; transaction tạo phải insert đủ hai row
trước commit. Read pointer được validate bằng message thật trong cùng conversation; không CHECK cross-table
giả. Trạng thái không nhận `senderId` hoặc `uploaderId` từ client.

## Migration version cần chốt riêng

Version active và DB mới nhất là **V13**, nên version kế tiếp theo prompt là V14. Tuy nhiên
[đề xuất T26 ADR 0030](0030-t26a-enforcement-proposal.sql) đã ghi candidate V14, chưa được apply và không
có trong active Flyway. Không tạo trùng V14 hay tự sửa đề xuất T26.

Phương án để owner chọn: dành V14 cho Chat sau khi duyệt, T26 đề xuất sẽ cần đánh số lại khi triển khai; hoặc
giữ V14 cho T26 và chốt version Chat theo thứ tự triển khai sau đó. Không tự nhảy V15 rồi bật outOfOrder để
áp dụng V14 muộn. Việc cần số version không cho phép triển khai T26 hoặc bỏ qua approval gate.

Trước apply sau phê duyệt: recheck history/vendor, backup + checksum, test migration trên DB cô lập nếu được
phép, validate Flyway trước/sau, apply duy nhất migration đã chốt. Task này hiện không thực hiện các DDL đó.

## Atomicity và concurrency

Start/send theo cùng trật tự User low → User high → block/current friendship → conversation → upload/message
→ participant state. Pair lock serialize A↔B với block/unfriend; DB UNIQUE là bảo vệ cuối cùng. Duplicate pair
chỉ retry đúng known constraint trong transaction mới, tối đa một lượt; không dùng transaction JPA rollback-only.

Sequence cấp dưới khóa conversation, commit cùng message; history theo sequence DESC với cursor exclusive.
Không dùng global auto-increment ID hoặc client timestamp làm read watermark. Unread chỉ đếm tin của người
còn lại với sequence > last_read_sequence. Gửi tin mình không tự advance pointer. Read ACK dùng messageId
đã persist trong đúng conversation, chỉ tăng max(old,ack) và không đọc hộ tin mới tới sau snapshot.

clientMessageId bảo vệ reconnect: replay đúng payload trả message cũ, không bump activity/unread/event; khác
payload trả conflict. Metadata/last preview và unread được lấy theo page/batch, không N+1 hoặc list toàn DB.
T28 có thể subscribe event sau commit chỉ mang IDs/sequence; chưa thêm WS/outbox/realtime delivery trong T27.

## Unicode và message types

TEXT/caption đề xuất 1–2.000 Unicode code points; media caption tùy chọn. Không dùng UTF-16 String.length
hoặc cắt substring giữa surrogate/emoji. Giữ nguyên input hợp lệ, ZWJ/family, skin tone, flags, variation selectors,
dấu tiếng Việt NFC/NFD; không tự normalize hoặc strip emoji. Chặn malformed surrogate, blank/control-only.
JSON typed và DB table utf8mb4. Không render text như HTML; không đưa body vào toString/log/SQL exception.

Enum/model giữ cả SHARED_POST nhưng T27 send chỉ cho TEXT/IMAGE/VIDEO. shared_post_id nullable/FK chỉ
dành extension. Task sharing sau phải kiểm quyền bài gốc theo người xem và visibility hiện tại; không dùng chat
để làm lộ bài đã ẩn/xóa/block hoặc tự lưu snapshot text/ảnh riêng tư.

## Private media và giới hạn đề xuất để duyệt

Không tái sử dụng MediaStorageService.upload hoặc /uploads. Có thể tái sử dụng ImageIO/TwelveMonkeys,
nguyên tắc decode/kiểm pixel, transaction rollback compensation và các service quyền hiện có, giữ API cũ.
Private files dưới root riêng trên E, ngoài resource handler/classpath static, Git-ignored khi triển khai; không
dùng target/cache làm durable storage. UUID key do server sinh, không nhận path/URL ngoài từ client.

Giới hạn đề xuất: ảnh JPEG/PNG/WebP 5 MiB/20MP; video MP4 H.264 + AAC/no audio 50 MiB/120s/1080p;
1 attachment/message; upload chưa dùng TTL24h và tối đa 10 pending/user. Chưa cấu hình mặc định runtime.
PUT binary tránh nới multipart limits public. Stream bounded và SHA-256, có lease/version, temp/final generation
key riêng; recheck quyền trước READY và trước atomic attach/message commit. Không ghi toàn video vào RAM/DB.

Video cần probe thực sự, không coi MIME/extension/magic header là bằng chứng file an toàn/hợp lệ. ffprobe có
thể đọc container và streams; input chỉ là server-generated local path, hạn chế protocol/process timeout/output,
chỉ persist whitelist metadata, không log raw output/path. Hiện chưa có executable trên PATH; cần cung cấp
đường dẫn hoặc duyệt phương án cài/cấu hình. [ffprobe documentation](https://ffmpeg.org/ffprobe.html).

GET/HEAD media luôn qua JWT/membership. READY preview chỉ uploader, ATTACHED mới mở cho hai bên sau
message commit. Block không xóa quyền đọc media đã chia sẻ theo chính sách đã chốt; không cấp quyền đọc
staged file cho peer. Không URL public vĩnh viễn hoặc token trong query. Video Range dùng Resource support
của Spring sau auth, không tự map private filesystem thành static resource.

## Contract, gates và phạm vi tiếp theo

[REST contract draft](../../contracts/proposed/t27-chat-rest.md) ghi rõ 6 Chat operations, media init/upload/
metadata/download/HEAD, DTO, errors, paging, read state, file privacy và Range. Đây chưa là endpoint thật.
Chưa merge vào active openapi.yaml hoặc tạo entity/controller/repository giả để báo đã có chức năng.

Chỉ các policy/validation thuần Java không cần schema được phép chuẩn bị/test trước approval: canonical pair,
membership, Friends/Block đã chốt, Unicode/UUID, read-watermark và kiểm metadata do probe đáng tin cậy cấp.
Policy metadata không chứng minh đã decode ảnh/probe video, persist SQL hoặc upload/download end-to-end.

BLOCKED trước approval: persistence/API, MySQL uniqueness/races, read/unread integration, restart durability,
private bytes IO/stream/HTTP Range, actual video probe và media cleanup. Không dựng dữ liệu Chat in-memory làm
runtime thay thế. Không chạy Flutter/Android, sửa Web Admin, cache C hoặc code T22–T26.

T28: WebSocket/reconnect after commit. T29: Flutter text/emoji/images/video player và emoji picker Chat.
T30 dự kiến: shared posts với access checks. Reactions post/comment và comment emoji picker là task sau
Chat, chưa được đánh số/chấp thuận triển khai ở T27. Không tự bắt đầu các phần đó.

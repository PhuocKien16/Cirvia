# T27 — Chat 1–1 REST Backend, emoji và media riêng tư

Nghiệm thu ngày 19/11/2026, Asia/Bangkok. **DONE trong phạm vi Backend T27 đã duyệt.**
Không triển khai T28, Flutter/Web Admin UI hoặc chia sẻ bài viết/reactions.

## Audit và phê duyệt

- Trước T27: source, active OpenAPI và OpenAPI Backend tại 8888 không có Chat API. DB không có bảng Chat;
  không có code Chat đang hoạt động bị thay thế. Media cũ là ảnh public `/uploads/**`; cleanup chỉ biết post/avatar,
  nên không dùng ledger/public URL đó cho tin nhắn riêng.
- DB thực tế là MariaDB 10.11.16 qua Connector/J; trước triển khai Flyway V1–V13 đều success. Không suy đoán schema
  từ README cũ. Audit ban đầu chỉ đọc, `WRITE_STATEMENTS_EXECUTED=0`.
- Owner chốt: chỉ ACCEPTED friends, cả hai ACTIVE, không block hai chiều được tạo/gửi/upload mới. Block/hủy bạn giữ
  lịch sử của participant ACTIVE, chặn gửi mới và ẩn profile bị hạn chế. ADMIN không có quyền đọc chat người khác.
- Owner đã duyệt SQL/REST/media limits, triển khai Backend và apply sau backup; cấp **V14 cho Chat**. T26 chốt lại
  version khi triển khai. Không sửa ADR/SQL T26 cũ, không tạo V14 thứ hai hay bật outOfOrder.
- Sáng 19/11 server DB đang dừng, cổng 3306 không lắng nghe. Đã khởi động đúng XAMPP/MariaDB 10.11.16 với data
  directory hiện có, cửa sổ ẩn, chỉ bind `127.0.0.1:3306`; không khởi tạo lại data hoặc đổi cấu hình/cache.

## Schema thực tế và migration

Active SQL: [V14__private_chat.sql](../../../backend/src/main/resources/db/migration/V14__private_chat.sql).
Thiết kế được duyệt: [ADR 0035](../decisions/0035-t27-chat-media-proposal.md).

| Bảng mới | Nội dung và ràng buộc chính |
|---|---|
| chat_conversations | Canonical user_low_id/high_id; CHECK low < high; UNIQUE pair; sequence/activity UTC |
| chat_participants | Hai slot canonical; PK conversation/user; UNIQUE slot; FK+CHECK ngăn người thứ ba; read cursor riêng |
| chat_messages | TEXT/IMAGE/VIDEO/future SHARED_POST; UTF-8 body; sender FK membership; UNIQUE sequence/client UUID/attachment |
| chat_attachments | Uploader/conversation; declared và verified MIME/bytes; storage key nội bộ; SHA-256, kích thước, duration/rotation/codecs; state/lease/version/expiry |

Composite message→attachment FK buộc cùng conversation/uploader/type. TEXT bắt buộc body, media cần một attachment;
SHARED_POST chỉ reserve model/FK, API T27 từ chối. Không BLOB/video bytes trong MySQL. Không ALTER/DROP/backfill hoặc
UPDATE/DELETE dữ liệu nghiệp vụ cũ. V1–V13 và các vendor migration giữ nguyên hash.

Backup cuối trước apply:

- `.local-backups/t27/cirvia-before-v14-20261119-081246.sql`, 72.913 bytes; dump hoàn tất, có routines/triggers/events.
- SHA-256: `B1810584440FE2737952C9511FB76D2DD7EA9AE65394BCC79B9F64A60F367230`.
- Đã kiểm lại checksum trước apply. Flyway chỉ thấy pending V14 đã duyệt; validate checksum các migration cũ,
  migrate đúng **1** migration, rồi validate thành công cả 14. Không repair/ignore checksum hoặc chỉnh history.
- Apply lúc 08:19:01 +07; V14 checksum `-1275344649`, success. Số row tất cả bảng nghiệp vụ cũ trước/sau không đổi.
- Kiểm tra sau apply: bốn bảng Chat đều **0 row** trong `cirvia`. Không tạo tài khoản/tin nhắn/media mẫu tại DB thật.
  Fixture test chỉ ở H2 và `cirvia_t27_validation_20261119_001`; DB test đó được giữ lại, không tự DROP.

## REST API đã triển khai

Base `/api/v1`, Bearer JWT + session hợp lệ. Contract typed đầy đủ tại
[chat.openapi.json](../../contracts/chat.openapi.json), được [openapi.yaml](../../contracts/openapi.yaml) tham chiếu;
Swagger runtime cũng có các route dưới đây.

| Method | Endpoint | Kết quả |
|---|---|---|
| POST | /conversations | `{recipientId}` → 201 mới / 200 conversation đã có |
| GET | /conversations | Inbox riêng, unread/last message/profile, page 0–10000, size 1–50, activity DESC/id DESC |
| GET | /conversations/{id} | Metadata đã phân quyền, canSend/read cursors |
| GET | /conversations/{id}/messages | History sequence DESC, limit 1–50, beforeSequence exclusive |
| POST | /conversations/{id}/messages | `{clientMessageId,type,body?,attachmentId?}` → 201 / 200 exact replay |
| PATCH | /conversations/{id}/read | `{lastReadMessageId}` → watermark monotonic, unread thật |
| POST | /conversations/{id}/attachments | Reserve upload `{clientUploadId,type,mimeType,sizeBytes}` |
| PUT | /conversations/{id}/attachments/{attachmentId}/content | Binary bytes + Content-Length/Content-Type/X-Content-SHA256 → READY |
| GET | /conversations/{id}/attachments/{attachmentId} | Metadata staged của uploader hoặc attachment đã gửi |
| GET, HEAD | /conversations/{id}/attachments/{attachmentId}/content | Bytes/headers qua JWT; GET Range 200/206/416 |

Có 7 paths, 11 operations. Nonparticipant/ADMIN ngoài cặp trả 404; JWT thiếu/sai/revoked/SUSPENDED actor trả 401.
Không đủ quyền gửi mới trả 403; validation 400, idempotency/state conflict 409, thiếu length 411, quá bytes 413,
định dạng không hỗ trợ 415, storage/probe/timeout 503. Scoped handler không trả/log SQL, nội dung tin, JWT hoặc path.
Field lạ như senderId/uploaderId bị reject; sender luôn từ principal. Existing conversation và replay tin đã commit
vẫn đọc được sau block, không ghi thêm, đổi activity hoặc tăng unread. Gửi tin mình không tự đọc hộ tin đến.

## Unicode, concurrency và read state

- TEXT/caption tối đa 2.000 Unicode code points; từ chối rỗng/blank/control-only/malformed surrogate. Không trim,
  normalize NFC/NFD hoặc cắt giữa emoji. Đã round-trip tiếng Việt, dấu tổ hợp, family/ZWJ, skin tone, flag và heart
  variation selector qua HTTP JSON → JPA → DB → HTTP JSON chính xác. Bảng utf8mb4 giữ nguyên chuỗi gốc.
- Ordered User locks tái sử dụng Users; Friends/Block qua public services/current locking reads. Chat mutations
  dùng READ_COMMITTED riêng, không đổi isolation module khác. Canonical UNIQUE và fresh-transaction pair retry
  bảo vệ create đồng thời; client UUID + conversation lock bảo vệ send replay/concurrency.
- Sequence cấp dưới conversation lock, commit cùng message. Read ACK phải trỏ message thật trong đúng conversation,
  chỉ tăng cursor; own message không tính unread. Không dùng global auto-increment ID hoặc client clock làm watermark.
- Audit phát hiện Connector/J nhận MariaDB thành MySQL 5.5, `setTimestamp` mất microsecond dù dùng server prepared
  statements. Chat-only timestamp type xử lý đúng compatibility case và giữ binder timezone chuẩn cho H2. Đã kiểm
  actual bind/extract ở session +07:00 và API đọc lại timestamp/ordering trên MariaDB. Không đổi driver/timezone chung.
- Inbox query theo page, batch peers/blocks/friends/members/last messages/media/unread; không N+1 hoặc tải toàn DB.

## Media riêng tư đã hoạt động

- Ảnh JPEG/PNG/WebP ≤5 MiB, ≤20MP, kiểm actual format/dimensions trước full ImageIO decode. Video MP4 H.264,
  audio AAC hoặc không audio, ≤50 MiB, ≤120s, max 1920×1080 hoặc 1080×1920; một attachment/message.
- Private root ở `backend/private-chat-media` trên E, ngoài public uploads/static và build/target. Server-generated
  UUID key; không nhận filename/path/URL ngoài. DTO không trả storage key/checksum/đường dẫn vật lý hoặc token query.
- Binary streaming kiểm số bytes và SHA-256; không đọc cả video vào RAM. Probe/decode ngoài transaction dài,
  lease 5 phút + generation/version; kiểm lại ACTIVE/Friends/Block trước READY và khi attach message atomically.
- Timeout/probe lỗi ghi FAILED, dọn đúng generation; retry tạo generation mới. Concurrent PUT bị chặn; block trong
  lúc inspect ngăn READY. Cleanup upload chưa attach hết hạn 24h, batch 100; không xóa media đã gửi hoặc upload cũ.
- Lỗi commit acknowledgement được reconcile bằng transaction mới; giữ bytes đã READY/ATTACHED và không đoán outcome
  khi DB chưa sẵn sàng. Test mô phỏng exception sau commit xác nhận vẫn GET được file và gửi attachment thành công.
- READY preview chỉ uploader; peer chỉ GET sau message commit/ATTACHED. History media vẫn đọc sau block. Cả download
  và HEAD kiểm JWT/membership, private/no-store/nosniff. Range hoạt động; If-Range fallback full 200 do chưa cấp validators.
- FFmpeg portable 9.0.2 nằm tại `.tools/ffmpeg/ffmpeg-9.0.2-essentials_build/bin`. Đã kiểm checksum archive 7z
  `4705843CCAAF54257C16AD90F3E952ECE33C17DF964ECF7BFDBB0F49C7171077` và chạy actual MP4 probe/decode.
  Nguồn binary: [Gyan builds](https://www.gyan.dev/ffmpeg/builds/), được [FFmpeg download page](https://ffmpeg.org/download.html) dẫn đến.
- Native input chỉ local generated path, file-only protocol, external data references tắt; output giới hạn,
  probe timeout 10s/decode 30s và semaphore 2. Thiếu executable trả 503, không tin MIME/extension client thay probe.
- Đã thêm ba setting non-secret vào Git-ignored `backend/.env.local`: CHAT_PRIVATE_MEDIA_ROOT, CHAT_FFPROBE_PATH,
  CHAT_FFMPEG_PATH; giữ nguyên mọi giá trị có sẵn. Không sửa/hiển thị API key. Không thay PATH/multipart limits cũ.

## Kết quả kiểm thử thực tế

| Kiểm tra | Kết quả |
|---|---|
| `mvn -o -DskipTests compile` | PASS |
| H2 + regression chọn lọc | 90 tests: **86 pass, 4 skip**, 0 failure/error |
| MariaDB actual Chat/contract/native media/restart/timezone | **28/28 pass**, 0 skip/failure/error |
| Schema V1–V14 trên MariaDB cô lập | PASS, Flyway validate; 8 invalid writes bị constraint chặn + UTF8MB4 round-trip |
| `mvn -o -DskipTests package` | PASS; bước package không chạy lại test |
| JAR | Có ChatController và V14; không có .env/private bytes/backup/native exe |
| Snapshot phạm vi | Web Admin/Flutter/mobile build và migration cũ không đổi |

H2 skip: hai test restart chỉ dành cho persistent DB, một Friends và một Block test cần MySQL isolation. Hai test
restart đã chạy/pass ở lượt MariaDB; không tuyên bố hai legacy isolation tests đã chạy trên MySQL trong lượt này.
Regression đã chạy: AccountSessionSafetyIntegrationTest (3), UserBlockingIntegrationTest (10, 1 skip),
FriendRequestIntegrationTest (7, 1 skip), MediaStorageFailureTest (2), ModerationPolicyTest (8),
EnforcementPolicyTest (20), AppealPolicyTest (12).

Chat tests gồm: A↔B create concurrent một cặp/hai member; 6 concurrent send cùng UUID một message; exact replay/
conflict; sender spoof/USER C/ADMIN isolation; block, suspension, logout; Unicode/input bounds; pagination/cursor;
unread/read receipts/stale ACK; staged privacy/cross-owner/cross-conversation media; SHA/MIME/length/size errors;
native timeout kill + API failure/retry; lost commit acknowledgement không xóa committed file; block during inspect;
concurrent PUT/quota; cleanup; CORS; actual PNG và
MP4 H.264/AAC, GET/HEAD/Range/If-Range; Swagger và external contract refs; context restart giữ tin và session.

Các lỗi phát hiện trong quá trình chạy đã sửa rồi chạy lại: MIME header có charset, microseconds của MariaDB,
timezone của H2. Một lỗi **legacy chưa sửa ngoài phạm vi**: public `/uploads/<file-không-tồn-tại>` trả 500 từ global
handler. Test xác nhận public resource handler không tìm thấy private file; private Chat endpoint hoạt động đúng.
Không có test Flutter/Android/Web UI; không chạy flutter run/build/clean hoặc tạo lại mobile/build.

Bằng chứng local Git-ignored trong `backend/target/t27/`: h2-summary.json, h2-regression-reports/, mariadb-summary.json,
mariadb-reports/, isolated-migration.log, timestamp-probe.txt, live-migration.log, live-row-counts.json,
live-verification.json, backup-manifest.json, package.log, package-manifest.json và scope-check.json.

JAR: `backend/target/cirvia-backend-0.0.1-SNAPSHOT.jar`, SHA-256
`018A77218CDC63D9110E15DC2C442618D0FAEF815EA8EBE9ABFA027A142CB674`.

## File thay đổi

- Mới/hoàn thiện `backend/src/main/java/vn/cirvia/chat/`: README; controller ChatController/ChatExceptionHandler/
  ChatRangeFilter; dto ChatDtos; entity ChatConversation/ChatParticipant/ChatMessage/ChatAttachment; policy ChatInput;
  repository ChatConversationRepository/ChatParticipantRepository/ChatMessageRepository/ChatAttachmentRepository/
  UtcMicrosecondTimestampType; service ChatAuthorization/ChatService/ChatMediaService/ChatFailure;
  media PrivateChatStorage/ChatMediaInspector.
- Tests: ChatRestIntegrationTest, ChatRestartPersistenceTest, ChatContractTest, UtcMicrosecondTimestampTypeTest,
  chat/media/ChatMediaInspectorTest dưới `backend/src/test/java/vn/cirvia/chat/`.
- Tích hợp nhỏ: friends/repository/FriendshipRepository, friends/service/FriendRequestService (public current/batch
  ACCEPTED lookup), users/service/UserService (batch lookup), common/config/SecurityConfig (401 riêng Chat) và
  WebConfig (CORS header riêng Chat); giữ method/API cũ.
- `backend/src/main/resources/db/migration/V14__private_chat.sql`, application.yml, backend/.env.example và .gitignore.
- `project/contracts/openapi.yaml`, chat.openapi.json, README.md, proposed/t27-chat-rest.md; ADR 0035 md/sql và báo cáo này.
- Local-only: ba non-secret paths ở backend/.env.local; portable tools, backup và verification artifacts đều Git-ignored.
  `project/prompts/webadmin/b.md` là thay đổi của user trong lúc làm, được giữ nguyên, không tính là file sửa của T27.

## Thử bằng hai tài khoản thật

1. Khởi động lại cấu hình Backend **cirvia** trong IDE để nạp code/config mới (port 8888 theo cấu hình hiện có).
   Task không chạy application server hoặc giữ thêm process Backend chiếm cổng. DB đã ở V14, không chạy SQL review lần nữa.
2. Đăng nhập hai tài khoản A/B ACTIVE đã ACCEPTED, không block; giữ Bearer token trong bộ nhớ công cụ REST, không log/token query.
3. A POST `/api/v1/conversations` với `{ "recipientId": <B.id> }`; B POST ngược lại phải trả cùng conversationId.
4. A POST `.../{id}/messages` với UUID mới, type TEXT và body `Xin chào 👩🏽‍💻 🇻🇳 ❤️`. B GET history phải thấy đúng chuỗi;
   GET conversation của B có unread=1. PATCH read bằng messageId vừa nhận phải về 0; replay cùng UUID không thêm tin.
5. Ảnh/video: reserve bằng MIME/size thật → PUT binary với SHA-256 và Content-Length thật → READY → POST message type
   IMAGE/VIDEO với attachmentId. Trước attach B GET content phải 404; sau attach B GET/HEAD thành công, Range `bytes=0-7`
   trả 206 đúng 8 bytes. Tài khoản C hoặc ADMIN ngoài cặp phải 404. File hỏng/codec sai không được gửi thành message.
6. Đăng xuất một token phải 401 ở request sau. Sau block, lịch sử đã gửi vẫn đọc, profile hạn chế bị ẩn và gửi mới 403.

Có thể chạy lại tests với Maven/Java 17 và test profile. ChatRestartPersistenceTest chỉ bật khi T27_MYSQL_URL trỏ
schema local có prefix `cirvia_t27_validation_`; test tự từ chối URL DB thật. Cần schema V14 đã migrate, khai báo
T27_MYSQL_USER/PASSWORD trong process, T27_FFPROBE_PATH/T27_FFMPEG_PATH và T27_VIDEO_FIXTURE cho MP4 test thực.
Không truyền credential qua command line. Không đặt ddl-auto create/update trên DB thật.

## Phần tiếp theo và giới hạn nghiệm thu

**Không còn migration/API chờ duyệt cho T27.** Bốn bảng DB thật đang rỗng là trạng thái mới triển khai, không phải dữ liệu mẫu.
API/source đã được kiểm bằng MockMvc full Spring/JWT/JPA trên MariaDB; chưa mở network server mới ở 8888 hoặc thao tác UI.
Không có khẳng định Flutter đã hiển thị/phát video. Binary/native paths phải được cấu hình tương ứng khi chuyển máy.

- **T28**: WebSocket/reconnect và after-commit delivery; T27 chỉ chuẩn bị sequence/idempotency/read state, chưa phát sự kiện.
- **T29**: Flutter Chat UI, emoji picker, authenticated images/video player; không sửa Flutter ở T27.
- **T30 dự kiến/task sau**: SHARED_POST với quyền bài gốc theo người xem; model đã reserve nhưng send bị reject ở T27.
  Reactions post/comment và comment emoji picker là scope sau Chat, chưa tự gán/triển khai.

Dừng tại T27. Không đổi W1/D1–D8 hoặc workflow T22–T26, không commit/reset/xóa thay đổi chưa commit.

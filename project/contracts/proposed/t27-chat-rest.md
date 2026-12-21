# T27 Chat + private media — bản review đã được owner duyệt

**Cập nhật:** owner đã duyệt triển khai/apply sau backup và cấp V14 cho Chat ngày 18/11/2026.
Hợp đồng runtime tại [chat.openapi.json](../chat.openapi.json), được root openapi.yaml tham chiếu.
[Báo cáo triển khai](../../docs/reports/t27-chat-backend.md) ghi bằng chứng thực tế và giới hạn nghiệm thu.
Nội dung dưới đây giữ lại bản thiết kế tại thời điểm audit; các câu “chưa triển khai” là trạng thái trước approval.
Trong implementation hiện tại: cả ffprobe và ffmpeg bắt buộc cho video; If-Range fallback đầy đủ 200 vì chưa cấp entity validators.

18/11/2026, Asia/Bangkok. API dưới đây chỉ là hợp đồng đề xuất để review cùng
[SQL 0035](../../docs/decisions/0035-t27-chat-media-proposal.sql). Không thêm vào openapi.yaml đang chạy,
không tạo controller/entity/repository trước phê duyệt schema. T27 không có endpoint Chat thực tế tại audit.

## Quyền và chính sách đã được người dùng chốt

- Actor/sender/uploader lấy duy nhất từ UserPrincipal.id sau JWT/session và trạng thái ACTIVE; không lấy từ JSON.
- Chỉ hai participant canonical có quyền đọc metadata, text/media, unread hoặc PATCH read. ADMIN không có
  đường tắt xem chat của người khác. Trả 404 cho nonparticipant và ID không tồn tại, tránh lộ chat riêng.
- Tạo chat/gửi mới/upload mới/attach cần cả hai ACTIVE, friendship ACCEPTED và không block hai chiều.
- Block hoặc hủy bạn không xóa lịch sử. Participant ACTIVE vẫn đọc/ack lịch sử cũ và tải media đã gửi; không
  gửi mới. Profile bị block hoặc peer bị hạn chế trả {id,available:false,displayName:null,avatarId:null}.
- Replay đúng clientMessageId đã commit là trả lại lịch sử của chính sender (200), không tạo tin/đổi activity/
  tăng unread. Vẫn cần membership và session ACTIVE; payload khác dưới cùng key trả 409.
- Start-or-get trả conversation đã có như một read (200); chỉ branch tạo mới (201) áp dụng quyền tạo/gửi.
- Không notification, WebSocket, AI Moderation chat, group/media công khai hoặc Flutter UI trong T27.

## REST đề xuất (base /api/v1)

| Method | Path | Request/query | Thành công |
|---|---|---|---|
| POST | /conversations | {recipientId:int64} | 201 mới / 200 cặp đã có, ConversationDto |
| GET | /conversations | page=0..10000, size=1..50 mặc định 20 | ConversationPage, activity DESC rồi id DESC |
| GET | /conversations/{id} | positive conversation ID | 200 ConversationDto |
| GET | /conversations/{id}/messages | limit=1..50 mặc định 20, beforeSequence?:positive int64 | 200 MessageSlice, sequence DESC, cursor exclusive |
| POST | /conversations/{id}/messages | SendMessageRequest | 201 mới / 200 replay cùng payload, MessageDto |
| PATCH | /conversations/{id}/read | {lastReadMessageId:positive int64} | 200 ReadStateDto; pointer chỉ tăng |
| POST | /conversations/{id}/attachments | InitAttachmentRequest | 201 reservation / 200 replay, UploadDto |
| PUT | /conversations/{id}/attachments/{attachmentId}/content | binary body, Content-Type, Content-Length, X-Content-SHA256 | 200 READY UploadDto |
| GET | /conversations/{id}/attachments/{attachmentId} | metadata, membership/owner checks | 200 UploadDto/AttachmentDto theo quyền |
| GET, HEAD | /conversations/{id}/attachments/{attachmentId}/content | Bearer JWT; Range/If-Range cho video | 200 toàn bộ / 206 partial; không public URL |

Không GET/POST/PATCH nào nhận viewerId/senderId/uploaderId để cấp quyền. Content-Type JSON cho text/metadata;
text luôn được render như plain text ở client tương lai, không HTML thực thi. Unknown sender/owner fields
không có tác dụng đổi principal và được đề xuất reject 400 trong Chat DTO.

## Typed request/response đề xuất

Các tên/kiểu dưới đây là specification, không phải code DTO đã triển khai. IDs theo int64/JSON number như API
hiện tại; timestamps là ISO-8601 UTC từ Instant, precision microsecond khớp MySQL TIMESTAMP(6).

```ts
type MessageType = 'TEXT' | 'IMAGE' | 'VIDEO' | 'SHARED_POST'
type SendMessageRequest = {
  clientMessageId: string // UUID canonical; server chuẩn hóa lowercase
  type: 'TEXT' | 'IMAGE' | 'VIDEO' // SHARED_POST bị từ chối trong T27
  body?: string | null
  attachmentId?: number | null
}
// TEXT: body bắt buộc, attachmentId null.
// IMAGE/VIDEO: đúng 1 attachment READY, cùng conversation/uploader/type; body là caption tùy chọn.
// Đề xuất body/caption tối đa 2.000 Unicode code points, không phải String.length UTF-16.
// Giữ chính xác emoji/ZWJ/skin tone/flags/variation selectors và dấu tiếng Việt; không truncate/normalize NFC.

type InitAttachmentRequest = {
  clientUploadId: string // UUID, idempotent trong conversation + uploader
  type: 'IMAGE' | 'VIDEO'
  mimeType: string // declared; chưa được coi là kết quả kiểm tra file
  sizeBytes: number // declared, phải khớp bytes thực nhận
}
type PeerDto = {
  id: number
  available: boolean
  displayName: string | null
  avatarId: string | null
}
type AttachmentDto = {
  id: number; type: 'IMAGE' | 'VIDEO'; mimeType: string; sizeBytes: number
  width: number; height: number; durationMs: number | null; rotationDegrees: number | null
  contentPath: string // protected /api/v1/conversations/{id}/attachments/{id}/content
}
type UploadDto = {
  id: number; conversationId: number; type: 'IMAGE' | 'VIDEO'
  status: 'PENDING' | 'UPLOADING' | 'READY' | 'ATTACHED' | 'FAILED' | 'EXPIRED'
  expiresAt: string | null
  attachment: AttachmentDto | null // chỉ khi bytes đã xác minh
}
type MessageDto = {
  id: number; conversationId: number; sequence: number; senderId: number
  clientMessageId: string; type: MessageType; body: string | null
  attachment: AttachmentDto | null
  sharedPostId: number | null // null trong mọi tin T27; capability dành task sau
  createdAt: string; readByRecipient: boolean
}
type ConversationDto = {
  id: number; peer: PeerDto; createdAt: string; lastActivityAt: string
  lastMessage: MessageDto | null; unreadCount: number; canSend: boolean
  myLastReadSequence: number; peerLastReadSequence: number
}
type ConversationPage = {
  content: ConversationDto[]; number: number; size: number
  totalElements: number; totalPages: number
}
type MessageSlice = {
  content: MessageDto[] // newest to oldest, sequence DESC; client đảo thứ tự để trình bày nếu cần
  limit: number; hasMore: boolean; nextBeforeSequence: number | null
}
type ReadStateDto = {
  conversationId: number; lastReadMessageId: number | null
  lastReadSequence: number; lastReadAt: string | null; unreadCount: number
}
```

Không trả storage_key, đường dẫn filesystem, file gốc/originalFilename, header/token, block direction, email,
vai trò hoặc full ffprobe/EXIF output. Không copy text/ảnh bài viết ẩn vào tin nhắn SHARED_POST tương lai.

## Ordering, read/unread và idempotency

Mỗi conversation có sequence tăng dưới khóa row, chỉ commit cùng message. ID global có thể có gaps; read
pointer không dùng MAX(id) toàn DB hoặc thời gian clock của client. Sequence chống trường hợp transaction
cấp ID trước nhưng commit sau làm bỏ sót unread. createdAt là thời gian UTC để hiển thị, không làm cursor.

Unread = COUNT(message.sender_id != principal AND sequence > my.last_read_sequence). Gửi một tin của mình
không tự tăng last_read_sequence, vì có thể vô tình đọc hộ các tin đến trước đó chưa xem. PATCH read resolve
lastReadMessageId trong đúng conversation, chặn foreign/nonexistent/future reference, rồi tăng monotonic
max(old,ack.sequence). ACK cũ hoặc lặp không giảm pointer/đổi timestamp; tin đến sau snapshot vẫn unread.
readByRecipient suy ra từ pointer của đúng người nhận, không gán một thời điểm đọc chính xác cho mỗi tin.

Start hai chiều khóa User low/high qua UserLockService, đọc block/friendship hiện tại, tìm khóa conversation
rồi create hai participant trong một transaction. UNIQUE canonical pair là bảo vệ cuối. Không catch unique
violation rồi query trên transaction JPA đã rollback-only; chỉ retry lỗi pair constraint xác định trong một
transaction mới, tối đa một lượt. Lỗi integrity khác trả safe conflict/error.

Message retry dùng UNIQUE(conversation,sender,clientMessageId), so toàn payload đã kiểm tra (type/body/
attachment). Không bump last activity, unread hoặc phát event khi replay. Danh sách conversation dùng query
theo user + activity, join last message qua sequence và batch unread/block/profile cho page, tránh N+1.

## Media riêng tư và upload protocol

Giới hạn để review, CHƯA bật runtime: 1 tệp/message; ảnh JPEG/PNG/WebP <=5 MiB và <=20 megapixel; video
MP4 H.264, audio AAC hoặc không audio, <=50 MiB, <=120 giây, tối đa 1920×1080 hoặc 1080×1920. TTL upload
chưa dùng đề xuất 24 giờ, tối đa 10 upload chưa attach/user. Mọi giới hạn cần duyệt trước khi cấu hình thật.

Upload hai bước cho phép stream PUT binary, giữ nguyên multipart 5MB/6MB của API upload public hiện có:

1. Init kiểm tra JWT/membership/friendship/block, quota và declared size/MIME; tạo PENDING và expiry, chưa
   có file công khai. Không nhận storage path hoặc URL từ client.
2. PUT chỉ uploader đã reserve trong conversation mới được gọi. Bắt buộc Content-Length và header SHA-256;
   stream ra tệp .part dưới private root, đọc có giới hạn và đối chiếu đủ bytes/hash. Không file.getBytes()
   cho video, không BLOB MySQL và không fetch media từ URL bên ngoài.
3. Thực sự decode/inspect ảnh bằng ImageIO có kiểm kích thước trước decode. Video dùng tool probe được chốt,
   kiểm container/video stream/codec/duration/dimensions/rotation; thiếu probe thì từ chối/fail closed, không
   chỉ tin extension, MIME client hoặc vài byte ftyp. Không chuyển mã video trong T27.
4. IO/probe chạy ngoài transaction dài. Lease + upload_version bảo vệ concurrent PUT; mỗi generation có
   storage key/temp file riêng. Sau probe khóa lại Users → conversation → upload, recheck quyền và lease trước
   READY. Rename atomic + rollback compensation chỉ xử lý file generation vừa tạo, không đụng file đang dùng.
5. READY replay cùng hash/size/MIME trả metadata đã có; hash khác trả 409. Send message khóa READY upload,
   kiểm scope/owner/type/expiry, tạo message và ATTACHED trong cùng transaction. Peer chỉ đọc media sau commit.
6. Cleanup chỉ xóa upload riêng chưa attach đã hết hạn, dưới row lock và NOT EXISTS message reference; không
   xóa file public/legacy hay media đã gửi. Lỗi file/DB không được tạo message giả hoặc để peer đọc staged bytes.

Private root dự kiến dưới thư mục riêng trên E, ngoài /uploads và mọi resource handler/classpath static;
được cấu hình bằng CHAT_PRIVATE_MEDIA_ROOT và Git ignore khi triển khai được duyệt. Không dùng target/cache
làm nơi lưu media thật vì clean/build có thể làm mất dữ liệu. Không trả URL công khai vĩnh viễn.

GET/HEAD kiểm quyền trên mỗi request, chỉ uploader preview READY hoặc hai participant đọc ATTACHED có
message hợp lệ. Admin ngoài cặp trả 404. Response dùng MIME đã xác minh, tên download do server đặt,
Cache-Control private/no-store và nosniff. Video dùng FileSystemResource/ResponseEntity<Resource> và Range
support có sẵn của Spring MVC (không InputStreamResource); xác minh 200/206/416 sau approval.
[Spring MVC Range Requests](https://docs.spring.io/spring-framework/reference/6.1/web/webmvc/mvc-range.html).

CORS cho riêng Chat cần cho Range, If-Range, Content-Length và X-Content-SHA256; expose Content-Range,
Accept-Ranges, Content-Length/Disposition phù hợp. Không mở origin wildcard hoặc đổi ACL /uploads.
Flutter T29 sẽ truyền Bearer qua header khi đọc ảnh/video; không đưa token vào URL. T27 chưa có UI/player.

## Lỗi và phần chưa triển khai

Reuse ErrorResponse {code,message,fieldErrors?,requestId?}. Dự kiến 400 sai input/UUID/type/read target;
401 missing/expired/revoked/suspended actor (entrypoint chỉ thêm cho path Chat, không đổi API cũ); 403 không
đủ quyền tạo/gửi; 404 conversation/media/ID không có hoặc ngoài scope; 409 idempotency khác payload hoặc
upload đang bị claim; 411 thiếu Content-Length; 413 quá giới hạn; 415 định dạng không hỗ trợ; 416 Range không
hợp lệ; 503 storage/probe unavailable. Không trả/log message body, JWT, đường dẫn nội bộ hoặc exception/raw
SQL có chứa nội dung chat; cần handler riêng cho Chat để tránh global integrity/generic log hiện có.

T28: after-commit event bằng IDs/sequence, reconnect/idempotency; chưa WebSocket. T29: Flutter Chat UI,
emoji picker, private image rendering/video player. T30 dự kiến SHARED_POST với kiểm quyền nội dung gốc ở
mỗi người đọc; T27 chỉ reserve model/nullable FK và reject send SHARED_POST. Reactions bài/bình luận và
comment emoji picker là scope riêng sau Chat, chưa chốt số task và không triển khai tự động.

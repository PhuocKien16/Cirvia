# T28 — Cirvia realtime contract v1

## T31.7 STORY_REPLY addendum — approved ADR 0043

MessageDto/lastMessage may have STORY_REPLY, body and nullable storyId, no attachment/sharedPostId.
New writes use POST /api/v1/stories/{id}/replies and current Story/Friends/Block/ACTIVE checks;
generic Chat send/upload requests do not accept this type. Message/WS never snapshot Story media,
caption, author or thumbnail; the authenticated batch preview endpoint resolves current access/time.
Expired/deleted/inaccessible/purged references return story=null. Reply text remains private Chat history.
Existing after-commit events, dedupe, sequences/read/unread/resync are reused; notification preview
is “Đã trả lời tin của bạn”. No view/publish notification or new WebSocket command/envelope.

## T31.6 AUDIO addendum — approved ADR 0042

MessageDto/lastMessage may have type AUDIO: body/sharedPostId null, private AttachmentDto audio/mp4,
durationMs from actual server inspection/decode, width/height/rotationDegrees null. Existing event envelopes,
membership checks, after-commit delivery, sequences/read cursors/idempotency and REST resync remain unchanged.
No file bytes, storage keys, public media URLs or token query parameters are sent. Flutter notification preview
is “Đã gửi một tin nhắn thoại”; no notification table/provider is added. Old T28-only descriptions below
are historical; the active REST schema includes approved T30 SHARED_POST and T31.6 AUDIO.

WebSocket JSON trên Spring Framework 6.1.14/Spring Boot 3.3.5, bổ sung T27 REST. Không STOMP/SockJS, không WebSocket
send/read commands, không gửi file bytes qua socket. REST/schema/DTO T27 được giữ nguyên; không migration mới.

## Kết nối và xác thực

- Local endpoint: `ws://localhost:8888/ws/chat`, cùng HTTP server/port Backend hiện có. Production dùng `wss://`.
- Bắt buộc WebSocket subprotocol `cirvia.chat.v1`. Browser: `new WebSocket(url, 'cirvia.chat.v1')`; Flutter native dùng
  WebSocket client hỗ trợ danh sách protocols, truyền cùng giá trị. T29 phải inject transport/repository theo kiến trúc app.
- Không query string. Không JWT trong URL, cookie tự tạo, logs hoặc storage mới. Upgrade chưa cấp quyền đọc dữ liệu.
- Frame đầu tiên trong 5s phải là AUTH bên dưới. Chỉ sau AUTHENTICATED client mới subscribe. Cả browser và Flutter
  gửi JWT trong frame JSON, không cần khả năng đặt Authorization header trong browser handshake.
- Xác thực dùng cùng SessionAuthenticator với REST: chữ ký/expiry JWT, hash phiên trong user_sessions, chưa revoke,
  user_id khớp subject và user ACTIVE. Socket chỉ giữ userId/hash phiên/expiry, không giữ JWT thô.
- Mọi command và delivery kiểm lại phiên. Expiry kiểm mỗi giây; khi im lặng, revoke/khóa tài khoản được kiểm tối đa
  mỗi 5s. Đóng với 4401 khi auth không còn hợp lệ; reconnect phải AUTH lại bằng token hợp lệ.

Các JSON dưới đây là **ví dụ minh họa định dạng**, IDs/timestamps/nội dung không phải dữ liệu hệ thống thật:

```json
{"type":"AUTH","authorization":"Bearer <JWT trong bộ nhớ>","requestId":"auth-1"}
```

```json
{"type":"AUTHENTICATED","requestId":"auth-1","protocol":"cirvia.chat.v1","userId":7,"expiresAt":"2026-11-20T01:00:00Z"}
```

`requestId` tùy chọn, chỉ `[A-Za-z0-9_-]`, 1–64 ký tự; chỉ echo về chính socket đó. Không dùng JWT làm correlation ID.
JSON phải là object với đúng fields `type`, `authorization?`, `conversationId?`, `requestId?`; field khác bị từ chối.
authorization chỉ dùng trong AUTH. AUTH lại không đổi danh tính của socket đã xác thực.

## Subscribe và hành động

Không có topic/user destination có thể chọn tùy ý. Sau AUTH, server tự gửi CONVERSATION_UPDATED **chỉ cho chính user**
khi hội thoại của họ thay đổi. Để nhận MESSAGE_CREATED/MESSAGE_READ chi tiết, subscribe một conversation:

```json
{"type":"SUBSCRIBE","conversationId":42,"requestId":"sub-42"}
{"type":"SUBSCRIBED","requestId":"sub-42","conversationId":42}
```

```json
{"type":"UNSUBSCRIBE","conversationId":42,"requestId":"unsub-42"}
{"type":"UNSUBSCRIBED","requestId":"unsub-42","conversationId":42}
```

Mỗi subscribe/unsubscribe kiểm T27 membership và ACTIVE actor. Nonparticipant và conversation không tồn tại cùng
trả CONVERSATION_UNAVAILABLE; ADMIN không bypass. Không nhận senderId/viewerId/userId để cấp quyền.
Block/hủy bạn **vẫn cho participant ACTIVE đọc/subscribe lịch sử**, đúng quyết định T27. Gửi mới qua REST vẫn cần
ACCEPTED + cả hai ACTIVE + không block hai chiều; trả 403 khi không đủ. Không tự đổi chính sách block thành cấm đọc.
Profile hạn chế được T27 DTO mask; các read receipts/media đã gửi giữ đúng quyền lịch sử cũ.

Tạo/gửi message và ACK đọc bằng API thật [T27](chat.openapi.json):

- POST `/api/v1/conversations`, POST `/{id}/messages`, PATCH `/{id}/read` dưới base conversations như contract cũ.
- Media reserve/upload/download qua REST bảo vệ bởi JWT; socket chỉ nhận metadata sau message commit.
- SEND, READ và server event types gửi từ client đều không tạo dữ liệu; bị từ chối. Không có persistence path thứ hai.
- Client gửi `{"type":"PING","requestId":"ping-1"}` khoảng mỗi 25s; nhận PONG kèm serverTime. Idle 60s có thể đóng socket.

## Server events

Envelope chung:

```ts
type ChatEvent = {
  eventId: string
  type: 'MESSAGE_CREATED' | 'CONVERSATION_UPDATED' | 'MESSAGE_READ'
  conversationId: number
  sequence: number
  occurredAt: string // UTC Instant
  data: MessageDto | ConversationDto | ReadReceipt
}
type ReadReceipt = {
  readerId: number; lastReadMessageId: number
  lastReadSequence: number; lastReadAt: string
}
```

- MESSAGE_CREATED data là **MessageDto T27**: id, conversationId, sequence, senderId, clientMessageId, type,
  body, attachment, sharedPostId=null, createdAt và readByRecipient. TEXT giữ Unicode/emoji chính xác.
- IMAGE/VIDEO dùng AttachmentDto T27 thật: id/type/MIME/bytes/dimensions/duration/rotation/contentPath có JWT;
  không storage key, filesystem path, original filename, SHA, JWT, base64 hoặc file bytes.
- CONVERSATION_UPDATED data là **ConversationDto T27 riêng cho người nhận**: lastMessage, activity, unreadCount,
  canSend, peer đã mask theo quyền và hai read cursors. Counter là số thực từ database, không increment theo frame.
- MESSAGE_READ chỉ phát khi cursor đã tăng và commit, data receipt của actor thực. ACK cũ/lặp không phát event mới.
- New conversation cũng gửi CONVERSATION_UPDATED cho hai user, lastMessage=null/sequence=0.
- Event IDs ổn định từ `KIND:conversationId:actorId:sequence`; summary thêm `:SUMMARY:recipientId`.
  `sequence` của MESSAGE_CREATED là message sequence; của MESSAGE_READ là reader watermark; summary là latest message sequence.

Ví dụ minh họa TEXT event:

```json
{
  "eventId":"MESSAGE_CREATED:42:7:3","type":"MESSAGE_CREATED",
  "conversationId":42,"sequence":3,"occurredAt":"2026-11-19T03:00:00.123456Z",
  "data":{
    "id":201,"conversationId":42,"sequence":3,"senderId":7,
    "clientMessageId":"11111111-1111-4111-8111-111111111111","type":"TEXT",
    "body":"Xin chào 👩🏽‍💻 🇻🇳","attachment":null,"sharedPostId":null,
    "createdAt":"2026-11-19T03:00:00.123456Z","readByRecipient":false
  }
}
```

Event chỉ được enqueue AFTER_COMMIT. Worker lấy DTO ở transaction/persistence context mới, kiểm quyền trước delivery.
Rollback/failed write không có success event; exact clientMessageId replay không publish lại. Không log body/JWT.
WS lỗi không đổi kết quả transaction REST đã commit.

## Ordering, duplicates và reconnect

Transport là live **best effort**, một Backend instance; không durable outbox, offline queue, event ACK/retry hay
cam kết at-least-once/exactly-once. Process restart, disconnect hoặc overload có thể mất event. Client vẫn phải chịu
được duplicate/reordered events từ retry/reconciliation. Không tạo thêm bảng chỉ để giả cam kết delivery.

Thuật toán T29:

1. Reconnect với exponential backoff có jitter (ví dụ 1–30s), AUTH lại; không lặp token hết hạn vô hạn.
2. Subscribe các conversation cần mở và chờ SUBSCRIBED; buffer event trong lúc REST resync.
3. GET conversation/inbox để lấy trạng thái thật. GET history newest page (limit tối đa 50), đi `beforeSequence`
   tiếp cho tới sequence đã biết/đầu lịch sử nếu có khoảng trống. T27 chưa có afterSequence, không tự giả endpoint đó.
4. Merge REST + frames theo messageId/conversation sequence, đối chiếu optimistic send bằng clientMessageId + sender.
   Sắp thứ tự bằng sequence, không dùng thời điểm frame đến. Không render hai lần một message.
5. Không cộng unread theo từng frame. Áp dụng snapshot phù hợp: latest message sequence và các read cursor chỉ tiến;
   cursor/read receipt lấy max theo đúng user. Snapshot mới hơn có thể đến trước trigger event do concurrent commits.
   Nếu không xác định được snapshot nào mới, GET REST detail thay vì overwrite counters/profile bằng frame cũ.
6. Resync khi ERROR RESYNC_REQUIRED, reconnect, app foreground hoặc phát hiện gap; refresh REST khi write trả 403/401.
   Không coi socket vẫn mở là bằng chứng user vẫn có quyền gửi. Block/account state không có workflow push mới ở T28.

## Error, limits và vận hành

Ví dụ minh họa lỗi:

```json
{"type":"ERROR","code":"CONVERSATION_UNAVAILABLE","message":"Không thể thực hiện yêu cầu realtime; kiểm tra xác thực hoặc đồng bộ lại qua REST."}
```

Codes: AUTH_REQUIRED/AUTH_TIMEOUT/AUTH_INVALID/AUTH_EXPIRED/AUTH_REVOKED/AUTH_UNAVAILABLE, BAD_COMMAND,
CONVERSATION_UNAVAILABLE, ACTION_UNSUPPORTED, FRAME_TOO_LARGE, RATE_LIMITED, SESSION_LIMIT, SUBSCRIPTION_LIMIT,
SERVER_UNAVAILABLE, RESYNC_REQUIRED, IDLE_TIMEOUT. Auth lỗi đóng 4401; protocol 1002; binary 1003; policy/rate 1008;
oversize 1009; transport/server 1011; capacity/backpressure 1013. Lỗi auth chưa bao giờ trả parser/SQL/token details.

Giới hạn v1: 128 connections/process, 8 pending AUTH/IP, 4 authenticated sockets/user, 100 subscriptions/socket,
20 commands/giây/socket, frame text 8KiB, JWT ≤4096 chars. Outbound serialized bằng ConcurrentWebSocketSessionDecorator,
buffer 64KiB/send-time limit 2s. Fanout 2 workers/queue 256, không retry vô hạn; quá tải đóng và yêu cầu REST resync.
Registry chỉ lưu session/subscriptions tạm thời, không lưu message/history giả.

Origin dùng đúng app.cors.allowed-origins, không wildcard; native không có Origin được phép handshake nhưng vẫn phải AUTH.
Proxy cần hỗ trợ HTTP Upgrade/Connection và timeout lớn hơn chu kỳ PING. T28 không thêm proxy config vào app khác.
Nhiều Backend instances cần shared broker/distributed delivery riêng; sticky WS đơn thuần không bảo đảm REST gửi ở
instance khác sẽ tới socket. Không triển khai Redis/broker/schema mới trong task này.

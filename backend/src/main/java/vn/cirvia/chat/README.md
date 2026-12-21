# T27 — Chat 1–1 REST và media riêng tư

T31.6 / ADR 0042 adds approved AUDIO using existing private upload/messages/WS/unread paths. AAC-LC/M4A
audio-only <=120s/10 MiB is probed and decoded; decoded duration is checked too. Width/height/rotation
are null for AUDIO, existing image/video fields unchanged. AUDIO body/sharedPostId are null; attachment
ownership/claim/idempotency and historical read policy remain T27. V16 replaces only three CHECKs,
using existing vendor migration locations; owner approved apply after verified backup. See final voice report.

T30 mở slot `SHARED_POST` của V14, không migration: send nhận thêm optional `sharedPostId`, body/attachment null,
kiểm cả hai participant được xem bài; replay so cả postId. History/inbox/WS chỉ mang reference.
`GET /conversations/{id}/shared-posts?messageIds=...` resolve tối đa 50 cards qua public `PostSharingService`,
kiểm quyền hiện tại theo viewer và batch posts/media. Unavailable không có author/excerpt/URL; private no-store.
Không snapshot bài vào chat_messages, không thay storage media hoặc rules T27/T28. Xem ADR 0038 và báo cáo T30.
Các mô tả “SHARED_POST bị từ chối” bên dưới ghi nhận phạm vi lịch sử T27, được T30 mở theo contract hiện hành.

T28 bổ sung package `realtime` và after-commit `event` trên module này; REST/schema T27 giữ nguyên.
Contract: [chat-realtime.md](../../../../../../../project/contracts/chat-realtime.md). Các dòng phạm vi T27 bên dưới
ghi nhận baseline của task trước; T28 chỉ thêm transport, không triển khai T29 Flutter hoặc post sharing.

Module thực, dùng MySQL qua Spring Data JPA. Hợp đồng: [chat.openapi.json](../../../../../../../project/contracts/chat.openapi.json).
Quyết định: ADR 0035; báo cáo nghiệm thu: `project/docs/reports/t27-chat-backend.md`.

- `controller`: typed JSON/binary REST, lỗi an toàn, HTTP Range/If-Range. Không quyết định nghiệp vụ trong controller.
- `service`: principal ownership, Friends/Block/ACTIVE, transaction, sequence/read cursor, idempotency, upload lease/cleanup.
- `repository/entity`: bốn bảng V14, unique pair/client key/sequence và FK membership/attachment tại database.
- `policy`: validate TEXT/caption 2.000 Unicode code points, UUID chặt chẽ; giữ nguyên emoji/ZWJ/NFC/NFD.
- `media`: ImageIO decode, private filesystem, bounded SHA-256 streaming, MP4 probe + full decode ngoài transaction dài.

Chỉ participant ACTIVE được đọc; ADMIN không có bypass. Tạo/gửi/upload mới cần cả hai ACTIVE, ACCEPTED và không
block hai chiều. Block/hủy bạn giữ lịch sử và media đã gửi; profile bị hạn chế trả null. Replay đúng tin đã commit
trả 200, không thêm message/đổi activity. Gửi tin mình không tự đọc hộ tin đến. SHARED_POST bị từ chối trong T27.

`ChatAuthorization` dùng public services của Users/Friends/Block, không truy cập repository module khác.
Mutation HTTP dùng READ_COMMITTED và User locks theo ID tăng, conversation/upload row locks; không đổi isolation
của module cũ. Sequence cấp dưới conversation lock, read ACK resolve đúng message/conversation và chỉ tăng.
Canonical pair UNIQUE bảo vệ cuối; start retry đúng pair constraint trong transaction mới sau rollback.

Upload mới: reserve → binary PUT với Content-Length/SHA-256 → actual decode/probe → READY → gửi message + ATTACHED
trong cùng transaction. Staged bytes chỉ uploader; peer chỉ đọc sau commit message. Upload lease 5 phút, generation
key riêng; thất bại ghi FAILED và dọn đúng generation. Cleanup batch 100 upload chưa attach hết hạn, retry lỗi xóa,
giữ row EXPIRED; không đụng media đã gửi, ảnh post/avatar hoặc bảng upload cũ.
Nếu lỗi xảy ra sau commit hoặc outcome chưa xác định, reconcile DB trước khi xóa; không xóa READY/ATTACHED bytes.

Ảnh JPEG/PNG/WebP ≤5 MiB/20MP; video MP4 H.264/AAC hoặc không audio ≤50 MiB/120s/1080p; 1 media/message.
Private root phải nằm ngoài public uploads, resource/static và target/build; cấu hình đường dẫn tuyệt đối trên ổ E
qua `CHAT_PRIVATE_MEDIA_ROOT`. Không BLOB, URL công khai, filename/path từ client hoặc token trong URL.
`CHAT_FFPROBE_PATH` và `CHAT_FFMPEG_PATH` phải trỏ tới executable tin cậy; thiếu công cụ thì video trả 503.
Probe 10s, decode 30s, tối đa 2 luồng kiểm video; process args có local path do server tạo, protocol file-only,
external data references bị tắt, stdout có giới hạn và stderr không đưa vào logs/response.

GET/HEAD content kiểm JWT/membership mỗi request, no-store/nosniff, Range 200/206/416. If-Range fallback đầy đủ 200
vì T27 chưa cấp ETag/Last-Modified. Không resource handler nào map private root. CORS chỉ mở header cần thiết cho
Chat ở origin hiện có, không nới quyền `/uploads/**`. Một lỗi legacy: file không tồn tại ở public uploads bị global
handler trả 500; T27 không sửa API cũ đó, test xác nhận handler public không tìm thấy file riêng tư.

`UtcMicrosecondTimestampType` chỉ dùng cho TIMESTAMP(6) trong Chat: local Connector/J/MariaDB compatibility prefix
làm setTimestamp mất microsecond. Bind UTC string đủ 6 chữ số, giữ UTC extraction/type và precision qua restart;
không đổi JDBC driver, timezone toàn datasource hoặc timestamp module khác.

Không WebSocket, Flutter/Web Admin UI, notification mới, AI moderation chat, reactions hoặc post sharing runtime.
T28 có thể bổ sung after-commit events bằng IDs/sequence; không publish trước commit hoặc phát lại sự kiện khi replay.
T29 xử lý UI/emoji picker/private image/video player. SHARED_POST và reactions thuộc task sau có duyệt riêng.

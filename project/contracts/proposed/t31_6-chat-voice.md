# PROPOSED — T31.6 AUDIO trên Chat REST/WS hiện có

Trạng thái: **ĐÃ DUYỆT 0042-A VÀ 0042-B NGÀY 20/11/2026**. Tài liệu này giữ lịch sử review; active contract được triển khai là [chat.openapi.json](../chat.openapi.json). Owner duyệt Backend và V16 riêng, V16 chỉ áp dụng sau backup. Quyết định: [0042](../../docs/decisions/0042-t31_6-chat-composer-voice-proposal.md).

Chỉ mở rộng type/metadata trên route thật, không dựng endpoint mới. Ví dụ dưới đây là **minh họa định dạng để review**, ID/UUID/kích thước/thời gian không phải dữ liệu runtime hoặc media có sẵn.

## 1. Reserve upload — route hiện có

`POST /api/v1/conversations/{id}/attachments`, Bearer JWT. Sender và peer ACTIVE, ACCEPTED friendship, không block hai chiều. Principal quyết định sender.

```json
{
  "clientUploadId": "6d7e2b1e-2318-4bfe-907d-067510922e75",
  "type": "AUDIO",
  "mimeType": "audio/mp4",
  "sizeBytes": 24576
}
```

Response `201` mới / `200` exact replay: UploadDto hiện có, type=AUDIO, status=PENDING, expiresAt do server tạo, attachment=null cho tới READY. TTL staging 24h; lease upload 5 phút; quota 10 staged uploads hiện có. Cùng key khác type/MIME/size trả 409; không khởi tạo upload vô hạn.

## 2. Upload bytes — route hiện có

`PUT /api/v1/conversations/{id}/attachments/{attachmentId}/content`, Bearer JWT + `Content-Type: audio/mp4`, Content-Length chính xác và X-Content-SHA256. Raw binary stream, không multipart/base64/BLOB. Chỉ chính uploader trong đúng conversation; authorize lại khi chuẩn bị và hoàn thành upload.

Server xác nhận actual bytes, checksum, MP4/M4A container, đúng một AAC-LC audio stream, không stream khác hoặc external reference. Thời lượng 1–120.000 ms, bytes 1–10.485.760, đề xuất mono/stereo và sample rate tối đa 48 kHz. Native capture đặt AAC-LC/mono/44.1 kHz/96 kbit/s nếu thiết bị hỗ trợ; server không tin các giá trị client khai. Probe + full decode bằng công cụ/cơ chế timeout/slot hiện có.

Metadata trả `200 READY` theo UploadDto; AttachmentDto khi READY minh họa:

```json
{
  "id": 81,
  "type": "AUDIO",
  "mimeType": "audio/mp4",
  "sizeBytes": 24576,
  "width": null,
  "height": null,
  "durationMs": 2300,
  "rotationDegrees": null,
  "contentPath": "/api/v1/conversations/42/attachments/81/content"
}
```

duration/size thực lấy từ file đã kiểm; không trả codec/profile/path riêng tư, storage key, filename gốc hoặc JWT. width/height/rotation nullable cho AUDIO; IMAGE/VIDEO giữ số dương và giá trị JSON hiện có. GET metadata chỉ uploader trước attach, participant sau attach, theo policy lịch sử Chat T27.

Lỗi dùng ChatFailure hiện có: 400 input/checksum declaration sai, 403 không đủ quyền gửi, 404 attachment/membership không khả dụng, 409 key/lease/outcome xung đột, 411 thiếu length, 413 quá bytes, 415 MIME/container/codec/stream/duration không hỗ trợ, 503 storage/probe/decode unavailable. Không response/log private bytes/path/JWT.

## 3. Persist voice message — route hiện có

`POST /api/v1/conversations/{id}/messages`, Bearer JWT:

```json
{
  "clientMessageId": "74636a16-444f-49c4-af66-40d25fb30fa8",
  "type": "AUDIO",
  "body": null,
  "attachmentId": 81,
  "sharedPostId": null
}
```

`201` mới / `200` exact replay theo MessageDto hiện có, type=AUDIO và attachment ở trên. Server kiểm quyền gửi hiện tại, ownership/conversation/type/READY/expiry; chuyển ATTACHED + message + sequence/unread cùng transaction. Không tạo lại conversation khác hoặc bỏ qua unique attachment/clientMessageId. Cùng clientMessageId khác nội dung trả 409. Không caption/text trong AUDIO v1; draft text trên composer giữ riêng.

GET history/detail/inbox routes hiện có trả AUDIO MessageDto tương tự, body/sharedPostId null. Read ACK và counters không đổi. Unread tính DB và read cursors, không cộng theo frame client.

## 4. Đọc audio riêng tư / lifecycle

Reuse GET/HEAD content path với Bearer JWT; Range 200/206/416 và If-Range fallback như T27. Authorization/membership/ACTIVE mỗi request; staged không cho peer; third party/admin không bypass. Không public `/uploads`/Cloudinary URL và không query token. Header `Cache-Control: private, no-store`, `X-Content-Type-Options: nosniff`; Content-Type audio/mp4 và filename an toàn do server tạo, extension m4a.

Policy lịch sử T27 được giữ: block/hủy bạn chặn gửi mới, participant ACTIVE vẫn được đọc lịch sử/media đã gửi. Voice không tự đổi policy này. Staged hết hạn được cleanup đúng generation; ATTACHED có cùng retention lịch sử Chat hiện tại, không áp dụng expiry 24h của Story lên voice messages. Flutter chỉ giữ file tạm để preview/retry cần thiết, dọn khi hủy/đổi phiên và không để file cũ phát trong phiên mới.

## 5. WebSocket / thông báo / compatibility

Không command socket mới. REST commit mới phát AFTER_COMMIT MESSAGE_CREATED + CONVERSATION_UPDATED; read cursor tăng phát MESSAGE_READ. Payload MessageDto AUDIO chỉ chứa private contentPath có JWT, không bytes/private file URL có credential. Replay không phát lại event hoặc tăng unread. Inbox/tab Tin nhắn/preview dùng cùng state, preview “Đã gửi một tin nhắn thoại”; không cần bảng notification mới hoặc push provider mới.

Giữ endpoint và nghĩa type cũ; active JSON chỉ được mở enum/nullable metadata sau duyệt. Client cũ hiện reject type lạ, vì vậy cần cập nhật codec/UI Flutter đồng bộ trước khi cho phép gửi AUDIO. Không giả AUDIO thành VIDEO để tương thích.

## 6. Migration dependency — cần duyệt RIÊNG

V16 đã được duyệt riêng và chỉ thay ba CHECK nêu trong ADR 0042-B. Hai bản SQL theo MySQL/MariaDB nằm ở `backend/src/main/resources/db/vendor/{vendor}/V16__chat_audio_messages.sql`. Không bảng/cột/index mới, không BLOB, không sửa V14/V15. Kết quả backup/khôi phục database thử nghiệm/validate/apply database chính theo phê duyệt được ghi trong báo cáo task; không suy ra quyền migration từ chỉ phê duyệt API.

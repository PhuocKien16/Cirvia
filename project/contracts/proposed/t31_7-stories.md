# PROPOSED — Cirvia Stories 24h + private Chat replies

**APPROVED / HISTORICAL REVIEW DRAFT.** Owner đã duyệt riêng 0043-A Backend và 0043-B V17. Active contract là [stories.openapi.json](../stories.openapi.json) và [chat.openapi.json](../chat.openapi.json); app đã nối API thật. [ADR 0043](../../docs/decisions/0043-t31_7-stories-private-chat-replies-proposal.md) ghi quyết định/privacy/retention/test. Wire preview active có shape `{messageId,storyId,available,story}`, `story=null` khi unavailable; phần dưới giữ phương án review trước triển khai.

Base REST `/api/v1`. Bearer session/JWT hiện có; principal quyết định actor. Default own hoặc ACCEPTED friends, cả hai ACTIVE, không block hai chiều. Không public Stories v1. Dates UTC, expiry = publish time +24h tính bởi server, immutable.

## Upload/publish

| API đề xuất | Request / Response |
|---|---|
| POST /stories/uploads | clientUploadId UUID, type IMAGE/VIDEO, MIME, sizeBytes → 201 mới/200 exact replay: uploadId/status/expiresAt, validated metadata khi READY |
| PUT /stories/uploads/{uploadId}/content | Binary + Content-Length/SHA-256, owner-only, bounded private stream/probe/decode → READY; không URL/body base64 |
| GET /stories/uploads/{uploadId} | Owner-only upload outcome để retry cùng key; không cấp staged bytes cho friend |
| POST /stories | clientStoryId UUID, uploadId, caption tùy chọn ≤500 code points → 201/200 StoryDto; atomic unique claim, createdAt/expiresAt do server |

Không nhận authorId/expiresAt/public visibility/storage key từ client. Request unknown fields bị từ chối. Cùng UUID khác intent/checksum/caption trả 409. Image JPEG/PNG/WebP ≤5 MiB/20MP; Video MP4 H.264 + AAC hoặc silent ≤15s/10 MiB/1080p. Tối đa 5 active Stories, 10 upload init/24h/owner; failed/deleted vẫn tính quota. Staging 1h, upload lease 5 phút, cleanup theo generation như private media hiện có.

## Rail/view/seen/delete/media

| API đề xuất | Hành vi |
|---|---|
| GET /stories/feed?cursor=&limit=20 | serverNow, own group, items nhóm friend author + ordered active Story refs/seen flags, nextCursor; limit 1–50, groups theo lastCreatedAt/id DESC; không trả media URL hàng loạt |
| GET /stories/{storyId} | StoryDto: id, public author {userId,displayName,avatarUrl}, caption, createdAt, expiresAt, serverNow, seen flag, media {type,MIME,bytes,width,height,durationMs,protected contentPath}; owner thêm seenCount thật |
| POST /stories/{storyId}/views | Idempotent seen ACK sau authorize; distinct viewer PK; owner không tăng seen count; không notification |
| DELETE /stories/{storyId} | Owner-only idempotent delete, access bị chặn ngay, cleanup media độc lập; outsider không phân biệt exists/owner |
| GET/HEAD /stories/{storyId}/content | JWT + current privacy/expiry trên mỗi request/range; private/no-store/nosniff, MIME thật, Content-Disposition an toàn; 200/206/416; resource dừng đọc ở expiry |

serverNow và expiresAt cho phép client dùng monotonic deadline, không tin đồng hồ thiết bị. Pause/keyboard không gia hạn TTL. Viewer/preview phải revalidate sau reconnect/resume và che media nếu không xác minh được; clear image/player khi expired/session changed.

No email/role/status riêng tư, raw storage key/path/original filename/JWT trong DTO. ContentPath không phải public URL và không chứa token. Expired/deleted/unauthorized/nonexistent cùng `404 STORY_UNAVAILABLE`, không lộ caption/owner/media cho outsider. Owner count không giả viewer list; v1 không có API danh sách người xem.

## Private Story reply — endpoint mới, dùng Chat thật

`POST /stories/{storyId}/replies` với `{clientMessageId: UUID, body: text}`; body 1–2000 code points, giữ Unicode/emoji, không recipient/sender/attachment URL.

Server atomic get/create canonical conversation với Story author + persist `STORY_REPLY`; authorId lấy từ Story, không self-reply. Lock/retry và access recheck trong cùng transaction theo ADR. 201 mới/200 exact replay trả **MessageDto Chat thật** với conversationId, type=STORY_REPLY, body, storyId, attachment/sharedPostId null. Unique key Chat hiện có ngăn duplicate/unread/event trùng; mismatch trả 409. Không public comments hoặc bảng message mới.

New reply cần Story còn active + current accepted friendship/block/ACTIVE. Exact replay đã commit được xử lý như lookup lịch sử của sender, không gửi/resolve media mới; reference có thể unavailable sau expiry. Sau purge 30 ngày, Story ID không còn để replay thì unavailable, không tạo bản sao.

REST Chat history/inbox/WS mở rộng thêm nullable storyId + type STORY_REPLY sau phê duyệt; type cũ có storyId=null. Body reply tiếp tục là lịch sử riêng tư của pair. Không snapshot Story caption/thumbnail/media bytes/URL vào message hoặc event.

`GET /conversations/{id}/story-replies?messageIds=...` (tối đa 50, distinct) resolve preview sau membership + current Story access:

- Available: messageId, storyId, available=true, createdAt/expiresAt, media type và protected Story contentPath, public author/caption ngắn khi viewer được phép.
- Unavailable: chỉ messageId/storyId/available=false; các field mô tả/media null hoặc vắng, không fallback cached thumbnail.
- Bấm card phải GET Story lại, không coi preview cũ là quyền mở.

Existing authenticated WebSocket v1 dùng MESSAGE_CREATED/CONVERSATION_UPDATED/MESSAGE_READ, AFTER_COMMIT và REST resync; không file bytes/socket send command mới. Author nhận unread/badge/tab Tin nhắn thật. Preview thông báo “Đã trả lời tin của bạn”, không expose Story media/caption; không thông báo mỗi view/publish.

## Error / retention / approval

401 invalid session; 400 input/cursor/limits sai; 404 Story unavailable/private; 409 idempotency/claim/lease race; 413 bytes vượt giới hạn; 415 actual codec/container/duration sai; 429 quota; 503 private storage/tools unavailable. Không log request body/JWT/private paths hoặc trả raw SQL.

Media expired/deleted bị chặn ngay dù job chậm; cleanup target trong 24h tiếp theo, giữ key để retry nếu chưa xóa được. Tombstone/reference tối đa 30 ngày; cleanup set storyId=null trong STORY_REPLY trước purge qua public Chat service, giữ body/type. Không FK cascade xóa lịch sử Chat. Xem schema/quota/failure semantics chi tiết ở ADR 0043.

**0043-A và 0043-B đã được duyệt riêng; V17 đã áp dụng sau backup/restore/validate.** Xem [báo cáo triển khai](../../docs/reports/t31_7-stories-implementation.md) cho kết quả hiện tại. Phê duyệt không bao gồm Android build/run/clean hoặc T32.

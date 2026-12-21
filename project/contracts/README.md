# Hợp đồng

T31.6 Chat/Voice: ADR 0042-A và 0042-B đã được owner duyệt riêng. chat.openapi.json mở AUDIO
qua upload/message/read hiện có: AAC-LC/M4A riêng tư <=120s/10 MiB, dimensions null, duration thật.
V16 chỉ thay ba CHECK và đã áp dụng sau backup/restore/validate. WebSocket envelope/read/unread giữ nguyên.
T31.7: owner đã duyệt riêng 0043-A Backend và 0043-B V17. stories.openapi.json v1.0.0 mô tả chín
paths Stories; chat.openapi.json v1.3.0 thêm storyId/STORY_REPLY và batch story-replies. Root tham chiếu
cả hai. Generic Chat send/upload giữ các type cũ; Story reply gửi qua endpoint Stories được authorize.
V17 đã apply sau backup/restore/validate. Draft proposed/t31_7-stories.md giữ lịch sử duyệt; preview
active có shape {messageId,storyId,available,story}, story=null khi unavailable. Không media snapshot trong Chat/WS.
openapi.yaml là hợp đồng các API đã triển khai, gồm auth, nội dung, Friends/Block và Admin Moderation. T27 thêm
Chat REST và private media qua tham chiếu chat.openapi.json; thiết kế và V14 đã được owner duyệt ngày 18/11/2026.
Tài liệu trong proposed giữ lịch sử review, không tự kích hoạt endpoint. Trước feature mới phải mô tả request/response,
quyền, mã lỗi, phân trang và quy tắc nghiệp vụ; review theo CHANGE-POLICY rồi triển khai cùng hợp đồng.
Không sinh API nghiệp vụ từ UI hoặc dựa vào entity JPA. Schema domain/UI có thể khác DTO; mapper xử lý ở data layer.

T28 realtime bổ sung tại [chat-realtime.md](chat-realtime.md): WebSocket JSON v1, AUTH/subscribe, after-commit events
và REST resync. Không mô tả WebSocket như một REST endpoint giả trong OpenAPI.

T30 mở SHARED_POST trên schema V14 hiện có. Send request thêm optional sharedPostId chỉ dùng với SHARED_POST,
body/attachment null; message DTO và realtime chỉ mang ID. Endpoint shared-posts resolve theo batch messageIds,
participant/current post visibility/block checks và no-store; unavailable không trả metadata. Contract nằm trong
chat.openapi.json, quyết định/giới hạn revalidation Flutter tại ADR 0038. Không migration mới.

T31 reactions.openapi.json được root tham chiếu cho tám operation Post/Comment: PUT/DELETE reaction, GET reactions
và GET reactions/users (hai API đọc mới theo phê duyệt ADR 0041 ngày 20/11/2026).
Post/Comment DTO thêm nullable reactionSummary; likeCount/isLiked cũ vẫn chỉ tính LIKE. V15 đã được chủ duyệt và
áp dụng sau backup ngày 19/11/2026. Draft trong proposed giữ lịch sử review; contract active là JSON/root ở đây.
Comment edit và reaction notifications/realtime không được bổ sung. Xem ADR 0039 và báo cáo T31.

Reactor list phân trang page/size, lọc type, trả projection phẳng userId/displayName/avatarUrl/reactionType.
Target/post/root được authorize trước khi đọc. ACTIVE và block hai chiều lọc trước counts/pagination;
visibleSummary phục vụ tabs riêng, không thay đổi aggregate/Like cũ. Không migration mới. Draft comment-only
trong proposed đã được thay thế bởi active contract (cả Post/Comment và DTO phẳng theo yêu cầu owner).

# 0038 — T30 Share Post to Chat

Ngày: 19/11/2026, Asia/Bangkok. Chỉ triển khai T30 trên T27–T29; không T31.

## Audit trước triển khai

| Thành phần | Có sẵn | Phần T30 bổ sung |
|---|---|---|
| Share Flutter | `PostInteractionBar` dùng chung Feed, Detail, Profile, Saved; action cũ chỉ báo đang phát triển | Một sheet chung, action “Gửi qua tin nhắn”, chọn một bạn/lượt |
| Friends | `GET /api/v1/friends?q=&page=&size=`, ACCEPTED, ACTIVE, lọc block hai chiều | Repository hiện có cấp danh sách/search/phân trang thật, server kiểm lại lúc gửi |
| Conversation | `POST /api/v1/conversations {recipientId}`, canonical pair; GET inbox/detail | Dùng nguyên service và uniqueness hiện có |
| Send | `POST /api/v1/conversations/{id}/messages`, TEXT/IMAGE/VIDEO; `clientMessageId` UUID | Mở slot SHARED_POST, thêm optional `sharedPostId`, body/attachment phải null |
| Message | Response đã có nullable `sharedPostId`; entity có field tương ứng | Trả đúng reference; không nhúng snapshot tác giả/text/ảnh vào history/inbox/WS |
| Schema | V14 đã có `shared_post_id`, FK, index và CHECK shape cho SHARED_POST | **Không cần migration** |
| Retry/realtime | UNIQUE conversation/sender/client UUID, sequence, after-commit `ChatChange`, unread/read cursors | So khớp thêm postId khi replay; dùng nguyên pipeline save → commit → publish |
| Post access | PUBLISHED + deletedAt, block hai chiều, detail API; media post hiện là URL cũ | Public service Posts kiểm hai participant trước send; current-authorized batch preview, chỉ author ACTIVE |
| Card | Flutter đã nhận enum và generic last-message label, chưa giải reference | Card + batch controller, điều hướng `/post-detail` hiện có sau fresh access check |

Audit DB thực tế bằng JDBC read-only, `SHOW CREATE TABLE chat_messages` và Flyway history xác nhận V14 success, checksum -1275344649, MariaDB 10.11.16 qua Connector/J compatibility prefix. Evidence local: `.guard/t30/schema-audit.txt`, `WRITE_STATEMENTS_EXECUTED=0`. Không chạy DDL, Flyway migrate/repair hoặc sửa migration cũ.

## Hợp đồng bổ sung tương thích

Send mới: `{clientMessageId, type:"SHARED_POST", sharedPostId}`; 201 khi tạo, 200 khi replay đúng payload. ID người gửi lấy từ principal. Không caption vì CHECK V14 yêu cầu body null. Request TEXT/IMAGE/VIDEO giữ nguyên; không chấp nhận `sharedPostId` cho các loại đó.

`GET /api/v1/conversations/{id}/shared-posts?messageIds=1,2` mới, tối đa 50 IDs/lượt, participant ACTIVE. Mọi ID phải là shared message trong đúng conversation. Response array `{messageId, postId, available, authorDisplayName, textExcerpt, thumbnailUrl}`; unavailable trả toàn bộ metadata null. 400 batch không hợp lệ; 404 không có quyền conversation/message. `Cache-Control: private, no-store`. Active contract: `project/contracts/chat.openapi.json`, root OpenAPI tham chiếu endpoint này.

Chat không truy cập Posts repository: gọi `PostSharingService`. Preview query batch join author + PUBLISHED/not deleted/ACTIVE + block hai chiều trong DB, chỉ IDs được phép mới được đọc media. Tối đa một query messages, một query posts và một query ordered media mỗi batch, không gọi detail từng message. Text excerpt giới hạn 180 Unicode code points; không lưu excerpt vào chat_messages. Thumbnail dùng cover hiện có; không đổi public uploads/Cloudinary hoặc private Chat attachments.

## Flutter và vòng đời

- `PostShareScope` được inject tại composition root; mọi PostInteractionBar có cùng flow. Không thay layout/token D1–D8/T29. Không có chức năng share đang hoạt động khác cần giữ lại ở baseline.
- `PostShareController` dùng FriendsRepository thật, chọn một bạn, debounce search 350ms, pagination, empty/error/retry. Giữ UUID và conversation theo từng recipient khi retry; chặn double tap. Chỉ xác nhận thành công khi response persisted khớp type/post/conversation/sender/key. Không thêm fake contacts hoặc mock runtime.
- `ChatShareRepository` là extension của API repository hiện có; không đổi chữ ký TEXT/IMAGE/VIDEO hoặc transport. `sharedPostId` được decode từ HTTP/WS. T29 inbox và D4 Chat dùng generic preview, cùng unread/read receipts, không thêm friend_notifications/FCM.
- `ChatSharedPostsController` giữ preview tạm ngoài ChatMessage. Resolve batch khi message set thay đổi, khi hiện lại route/resume, khi nhấn mở và foreground mỗi 15 giây. Xóa preview trước revalidation, khi rời route, background, lỗi và logout; bỏ response cũ bằng session/revision. Không dùng embedded/cached post DTO làm preview. Không lưu preview xuống thiết bị. Metadata không khả dụng không được render, kể cả khi server gửi nhầm metadata kèm available=false.
- Nhấn card: revalidate batch → GET post detail qua PostRepository → route PostDetail hiện có; giữ back stack Chat. Chỉ render card có quyền. Lỗi mạng fail closed với retry; hidden/deleted/block trả unavailable.

Không có event invalidation bài viết toàn hệ thống trong T28; thay đổi moderation từ phiên khác được phản ánh ở lần đọc/revalidation tiếp theo (foreground polling tối đa khoảng 15 giây), không tuyên bố push tức thời đối với thay đổi quyền bài viết. Mọi preview API và post open đều kiểm quyền hiện tại; không thể thu hồi bytes đã được xem trước khi quyền thay đổi. Không mở rộng task sang sửa AI moderation hoặc privacy model media để xử lý vấn đề toàn hệ thống này.

## Kiểm thử

Kết quả, commands, giới hạn và hướng dẫn hai tài khoản: [báo cáo T30](../reports/t30-share-post-to-chat.md). Không tự chạy Android build/run/clean, không tạo lại mobile/build. Source/unit/widget checks ở `.guard/t30/test-project` trên E. Không thay dependency, pubspec/lockfile, Android config, Web Admin hoặc các module ngoài Chat/Posts integration.

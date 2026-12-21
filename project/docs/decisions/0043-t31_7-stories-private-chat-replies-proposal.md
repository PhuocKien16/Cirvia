# 0043 — T31.7 Stories 24h và reply riêng tư qua Chat

Ngày: 20/11/2026. **OWNER ĐÃ DUYỆT RIÊNG 0043-A Backend VÀ 0043-B V17.** Xác nhận: “duyệt 0043-A Backend và 0043-B V17”. Triển khai đúng hợp đồng dưới đây; migration kiểm trên DB riêng, backup/verify/restore trước áp dụng DB chính. Không cấp phép Android build/run/clean hoặc T32.

Thực hiện S1 sau khi T31.6 Chat/Voice hoàn tất mã nguồn/autotest và V16 được áp dụng sau backup. Android build/native QA vẫn chưa chạy theo yêu cầu người dùng; chi tiết ở báo cáo T31.6. Phê duyệt 0042 không bao gồm Stories.

Nguồn: `project/prompts/webadmin/Cirvia_T31_7_Stories_24h_Instagram_Style_Codex.md` và ảnh Story Viewer người dùng cung cấp: header tác giả/đóng ở trên, media bo góc, **ô “Trả lời tin...” ở cuối Viewer và nút Gửi bên phải**. Dùng Cirvia #2563EB/Light/Dark và component hiện có, không clone giao diện Instagram.

Kết quả triển khai hiện tại: [báo cáo T31.7](../reports/t31_7-stories-implementation.md). Backend/Flutter đã nối API thật, V17 đã áp dụng sau backup/restore. Android build/run/clean và QA thiết bị chưa chạy.

## Audit trước triển khai S1 (lịch sử)

- Không có Story Entity/Repository/Service/Controller, bảng Story hoặc endpoint Stories trong code/active contract hiện tại. Không thể dựng rail/seen/reply thật từ bài viết hoặc aggregate khác.
- Home Feed dùng FeedScreen/PostController và PostCard hiện có; Story rail sẽ được chèn gần đầu feed, không thay shell/bottom navigation. Profile/Feed/router hiện chưa có Story routes.
- Đã có image_picker cho gallery và camera ảnh ở Post composer/Edit Profile; Chat có gallery video MP4. V1 dùng gallery ảnh/video và camera ảnh hiện có; không thêm camera video/editor/music/stickers.
- FriendVisibilityService.canView hỗ trợ own/ACCEPTED + block hai chiều; BlockPolicyService và UserService/UserLockService là public boundaries. Story sẽ yêu cầu cả viewer/author ACTIVE và own hoặc ACCEPTED hiện tại, không mặc định public.
- PrivateChatStorage là filesystem riêng, key UUID do server sinh, không resource/static handler; ChatMediaInspector đã kiểm JPEG/PNG/WebP/MP4 H.264/AAC, stream/file/hash/time/size. Có thể dùng lại primitives qua public media facade; không public Cloudinary/upload URL, không sao chép media thành Chat attachment để vượt expiry Story.
- ChatService có canonical pair, participant membership, User locks theo ID, conversation sequence, clientMessageId idempotency, REST write và AFTER_COMMIT WebSocket. Tạo conversation hiện dùng TransactionTemplate và retry pair race sau rollback; không bọc start hiện tại trong transaction khác rồi retry mù.
- Message hiện có TEXT/IMAGE/VIDEO/SHARED_POST/AUDIO, chưa có Story reference. SHARED_POST chỉ tham chiếu Post, không được dùng thay Story.
- V16 là phiên bản đã áp dụng mới nhất. Story persistence cần schema mới; chưa tạo V17 hoặc DDL trong S1 này.

## 0043-A — Backend/Flutter integration đã duyệt và triển khai

Hợp đồng review: [t31_7-stories.md](../../contracts/proposed/t31_7-stories.md). Đề xuất phạm vi v1:

1. Story một ảnh hoặc video ngắn, caption tùy chọn ≤500 Unicode code points, server đặt createdAt/expiresAt = thời điểm publish +24 giờ UTC. Không nhận expiresAt/authorId/visibility public từ client.
2. Mặc định **own + bạn bè ACCEPTED**, viewer/author ACTIVE và không block hai chiều. Kiểm trên feed/detail/view ACK/media/reply/preview; ADMIN không bypass private Story. Hủy bạn/block/khóa author làm Story unavailable ngay tại lần kiểm quyền tiếp theo.
3. Ảnh như Chat: JPEG/PNG/WebP ≤5 MiB/20MP. Đề xuất Story video MP4 H.264, AAC hoặc silent, **≤15 giây / 10 MiB / 1080p**. Reuse inspector rồi áp giới hạn Story hẹp hơn. Không transcode/trim phức tạp v1.
4. Đề xuất tối đa 5 Story active và 10 upload init/24h/owner, kể cả upload thất bại hoặc Story đã xóa để tránh lặp vô hạn. Upload staging TTL 1h, lease 5 phút, batch cleanup 100; bytes/private keys/UUID/checksum theo cơ chế hiện có.
5. Rail phân trang theo nhóm tác giả, quota giới hạn stories trong mỗi nhóm; seen/unseen lấy từ DB. Owner chỉ có seen count thực, chưa có viewer list trong v1. View ACK idempotent theo story/viewer; owner mở Story của mình không tăng seen count.
6. Owner xóa Story; soft delete chặn đọc ngay, physical cleanup độc lập. Hết hạn luôn bị loại dù cleanup chưa chạy.
7. Reply Story thành **STORY_REPLY** trong conversation 1–1 hiện có; không public comments, không bảng tin nhắn mới. Body text ≤2.000 code points và storyId; attachmentId/sharedPostId null. Reply text tồn tại theo retention Chat; media reference luôn revalidate Story.
8. Sau commit dùng MESSAGE_CREATED/CONVERSATION_UPDATED và counters/read receipts hiện có; tab Tin nhắn/badge thật. Notification preview chung “Đã trả lời tin của bạn”, không media URL/caption Story. Không thông báo mỗi view/publish hoặc push provider mới.

### Atomic reply và ranh giới service

Đề xuất `POST /stories/{id}/replies` để get/create conversation + send trong cùng write transaction. Endpoint nhận clientMessageId và body, không recipient/sender do client chọn. Server lấy author từ Story, từ chối self-reply.

ChatService thêm public method chuyên biệt làm transaction/retry ở top level, tái sử dụng canonical pair/locks/sequence/unique keys và send internals. Lock order Users tăng dần → conversation → Story/upload; recheck Story chưa hết hạn/chưa xóa, owner khớp, friend/block/ACTIVE ngay trước ghi. Story author bất biến. Nếu race pair constraint, rollback toàn transaction rồi thử lại theo mẫu T27; không retry trong transaction đã rollback-only. Rollback không tạo empty conversation, message hoặc event thành công.

StoryAccessService độc lập chỉ phụ thuộc Story repository + public User/Friend/Block services. Chat dùng service này để authorize; Story reply coordinator không import repository Chat. Cleanup gọi public ChatStoryReferenceService để giải phóng reference trước purge, tránh dependency cycle và cross-module repository.

Exact replay của message đã commit chỉ trả lịch sử mà sender vẫn được phép đọc, không tạo/gửi mới hoặc resolve media. Có thể trả reference unavailable sau expiry/block; body/key mismatch trả 409. New reply phải thỏa quyền hiện tại. Retention lookup/replay theo Story ID tối đa 30 ngày; Story đã purge trả unavailable, không tạo tin mới.

### Không lộ media hết hạn hoặc mất quyền

- Mỗi GET/HEAD/Range phải xác thực phiên và kiểm Story access/time; unauthorized/missing/expired/deleted dùng lỗi chung STORY_UNAVAILABLE, không trả owner/caption/URL hoặc existence riêng cho người ngoài.
- Metadata chỉ có contentPath được bảo vệ; không storage key/original filename/JWT/signed public URL. Dùng private storage hiện có qua public facade, author/generation ownership trong Story upload rows. Staged bytes chỉ uploader; friend chỉ đọc Story sau publish hợp lệ.
- Stream resource Story dừng ở expiresAt; mọi read/range mới revalidate. Không cho private filesystem static/public route.
- Chat history/WS chỉ mang storyId + reply text, **không snapshot caption/thumbnail/media URL**. Endpoint preview batch riêng kiểm membership và Story quyền/expiry hiện tại. Unavailable chỉ trả messageId/storyId/available=false; UI hiển thị “Tin đã hết hạn hoặc không còn khả dụng”.
- Viewer nhận serverNow/expiresAt và dùng monotonic deadline; pause/keyboard không kéo dài expiry. Đến hạn, rời route, đổi phiên hoặc failed revalidation phải che media/dispose player/clear cached image. Reconnect/resume tải lại trước hiển thị; không coi cached permission là quyền vĩnh viễn. Bytes đã được cấp hợp lệ không được coi là URL công khai có thể tái sử dụng.

## 0043-B — Flyway V17 đã duyệt RIÊNG và áp dụng

**V17 ĐÃ ÁP DỤNG sau backup/verify/restore trên DB riêng.** Ba bảng mới và mở rộng Chat đúng phạm vi được duyệt:

| Bảng | Cột/chỉ mục/quan hệ dự kiến |
|---|---|
| story_uploads | id, uploader_id, client_upload_id, media_type, declared MIME/size, MIME/size/hash/dimensions/duration/codecs/rotation đã kiểm, storage_key, status/version/lease, created/updated/expires/attached timestamps; FK users, unique uploader/clientUploadId và storage_key; expiry/owner indexes; CHECK IMAGE/VIDEO và metadata/limits/lifetime |
| stories | id, author_id, upload_id, client_story_id, caption, created_at, expires_at, deleted_at; FK users/upload RESTRICT, unique upload claim và author/clientStoryId; index author/created/id, expires/id; CHECK caption/expiry, 24h do service tính |
| story_views | story_id, viewer_id, first_viewed_at; PK(story_id,viewer_id), FK stories/users; owner count query theo Story; không notification/viewer identity API v1 |

Thêm nullable `chat_messages.story_id`, FK tới stories ON DELETE RESTRICT, index `(story_id,sender_id,client_message_id)`. Sửa duy nhất CHECK message shape tương ứng: giữ mọi type cũ với story_id null; STORY_REPLY yêu cầu body khác null và attachment/shared_post null. Story_id của STORY_REPLY được phép null **chỉ để giữ lịch sử sau purge**; send API bắt buộc storyId và Story access hợp lệ.

Giữ toàn bộ FK/unique/clientMessageId/read cursors của Chat. Không sửa V14/V15/V16, không BLOB/raw media trong MySQL, không đổi bảng Friend/Notification/Post/Reaction. V17 cần bản MySQL/MariaDB phù hợp như cơ chế vendor hiện có; verify version và backup/restore/isolated test trước apply theo phạm vi owner duyệt. Phê duyệt Backend không cấp phép V17.

### Retention đề xuất

Access hết hạn đúng createdAt+24h, không phụ thuộc job. Target cleanup media expired/deleted trong vòng 24h tiếp theo; failed deletes giữ key để retry, không cấp quyền đọc lại. Upload chưa publish hết hạn sau 1h. Owner delete chặn access ngay.

Giữ tombstone tối đa 30 ngày để hỗ trợ reply replay/trạng thái unavailable, che caption/media sau expiry. Trước purge, ChatStoryReferenceService set story_id=null **chỉ với STORY_REPLY** liên quan, vẫn giữ body/type; sau đó xóa view rows/Story và upload row khi private bytes đã được xóa. FK RESTRICT không cascade xóa Chat. Nếu filesystem chưa xóa được, giữ cleanup record để retry/hiển thị lỗi vận hành, không bỏ key hoặc hứa rằng file đã biến mất. Không lưu raw media vô hạn hoặc dùng orphan cleanup quét nhầm Chat attachments.

## Flutter/UI architecture đã triển khai

`stories/domain` có Story/rail/seen/upload/reply interfaces; `data` DTO/repository qua ApiClient; controllers inject repositories; screens/widgets không HTTP. Story reply trả MessageDto/conversationId thật, cập nhật ChatInboxController/realtime hiện có, không dựng conversation/message event giả.

- Rail nằm đầu Home Feed, avatar own có dấu +; friends rings dùng seen thật; component ProfileAvatar/theme hiện có.
- Create: gallery ảnh/video, camera ảnh hiện có, preview/crop ảnh bằng viewport Flutter, caption; video v1 preview và báo giới hạn, không music/editor phức tạp.
- Viewer: full-screen media canvas/safe area, avatar/tên/age, close, segmented progress, next/previous/hold pause/swipe/back. Không duplicate bottom nav.
- Footer đúng ảnh người dùng: **“Trả lời tin...”** + emoji suffix và Send ở phải, keyboard-safe. Chỉ hiện cho eligible viewer của Story người khác, không self-reply. Mở nhập/picker pause progress/video; draft giữ khi gửi lỗi, khóa double-send; server expiry vẫn chạy.
- Chat StoryReplyCard riêng, reference + reply text; bấm gọi revalidation rồi mở Viewer, expiry/unavailable chỉ hiện thông báo chung, không media snapshot. Light/Dark dùng CommunityTheme/Electric Blue hiện có.

S1 giữ Viewer presentation độc lập; sau duyệt S2/S3 đã nối rail/publish/reply với API thật. Không dùng ảnh minh họa của prompt làm Story runtime. Chat card dùng text reference/media type được authorize, không cache thumbnail.

### Phần presentation độc lập đã hoàn thành trong S1

`mobile/lib/features/stories/presentation/widgets/story_viewer_frame.dart` đã triển khai khung Viewer theo ảnh tham chiếu: avatar/tên/age/đóng, progress segments, media bo góc, tap trái/phải, giữ để pause, vuốt xuống đóng và footer “Trả lời tin...” với emoji trong input/Send ngoài bên phải. Dùng CommunityTheme/ProfileAvatar/UnicodeEmojiPicker hiện có. Không route, Feed rail, HTTP, model/repository hoặc API Stories giả.

Parent/controller sẽ cung cấp media đã được authorize, availability và callback thật sau phê duyệt. Khi available=false, frame không mount media và bỏ author/avatar/progress/reply. Đây là hành vi presentation, không thay thế kiểm quyền/expiry/server clock. Submit giữ draft nếu lỗi, chống nhấn trùng và loại Future cũ khi đổi Story/unavailable; callback không được nối thì input/Gửi disabled. Chưa có hành vi publish/reply/seen thật để người dùng thao tác.

**11/11 widget tests pass**, gồm 320/360/393 dp × Light/Dark, text scale 200%, keyboard inset, emoji/selection, explicit send/retry/dedupe, gestures và unavailable/stale response. Analyze toàn source mirror exit 0, 0 error/warning, 5 info có trước. [Báo cáo S1](../reports/t31_7-stories-s1.md) ghi evidence và phần còn chờ duyệt; không Android build/run/clean.

## Test bắt buộc sau duyệt

Backend với Clock inject: create/24h boundary/delete/cleanup, quotas/concurrent claim/idempotent publish, seen dedupe/count, actor/owner ACTIVE/friend/block/guest/admin, unauthorized direct media/Range, streaming qua expiry, validate actual image/video bytes/type/limits; reply atomic pair creation/rollback/race/retry, self/expired/nonfriend/blocked denial, author B nhận message + unread + WS, outsider C không đọc, text còn sau expiry/purge nhưng media unavailable.

Flutter: theme/rail/seen/preview/gallery errors, image/video load/progress/pause/next/back, expiry trong Viewer/reply/ChatCard, footer IME/emoji/caret/draft, duplicate retry, session changes/reconnect, native picker/player sau khi có phép chạy thiết bị. Chỉ targeted tests/analyze; không Android build/run/clean tự động.

**S1/S2/S3 DONE mã nguồn và kiểm thử; S4 automated HTTP/WebSocket/DB QA PASS.** Chi tiết backup/migration/test và phần Android QA còn chờ phép tại báo cáo triển khai. Không chuyển T32.

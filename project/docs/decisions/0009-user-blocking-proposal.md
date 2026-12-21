# 0009 — Đề xuất Task 11: chặn và bỏ chặn người dùng

Ngày 12/11/2026. **Đã được người dùng duyệt** migration V8 vào source và chạy trên database kiểm thử riêng, cùng chính sách tối thiểu bên dưới. Database chính chưa được duyệt triển khai. Phần kiểm tra dưới đây ghi lại giai đoạn đề xuất; kết quả triển khai/kiểm thử cuối nằm trong báo cáo Task 11.

## 1. Kiểm tra code và Task 10A

- Branch `main`; workspace có sẵn thay đổi/untracked Task 07–10A và Flyway. Giữ nguyên các thay đổi đó.
- Đã đọc AGENTS root/backend/mobile, README, ARCHITECTURE, CHANGE-POLICY, yêu cầu liên quan và prompt Task 11.
- Đã kiểm tra User/Friendship, UserService/UserRepository/UserController, FriendRequestService/FriendshipRepository, notification service/repository/controller và hợp đồng OpenAPI. Không có FriendsService riêng; danh sách/count/unfriend đang nằm trong FriendRequestService. Không có entity/table/API blocking đã triển khai.
- Đã xem PostService, LikeService, CommentService, ReportService, REST và quyền JWT. UserService hiện phụ thuộc PostService, PostService phụ thuộc LikeService/CommentService; cần tránh tạo vòng phụ thuộc khi thêm kiểm tra block.
- Flutter có controller/repository thật cho friend_requests/friends/notices, DI clear theo session, Profile menu, route public profile, Search và Friends screen. Sẽ tái sử dụng theme/avatar/dialog/navigation, không gọi HTTP trong UI.
- Đã đọc toàn bộ migrations V1–V7 và hai biến thể V6 MySQL/MariaDB. V7 là file mới nhất trong source; không có V8 hiện tại.
- MySQL riêng 8.4.13 trên loopback:3308: `cirvia_task10a_ui_20261112.flyway_schema_history` có V1–V7 success=1; database kiểm thử cuối Task 10A cũng có latest success=7. Không có bảng user_blocks trong database được kiểm tra. Đây là bằng chứng cho database kiểm thử, không suy diễn schema của database chính chưa kiểm tra.
- Dữ liệu Task 10A vẫn tồn tại: request ID 3 ACCEPTED/version 1, ID 4 REJECTED/version 1; hai FRIEND_REQUEST đã đọc, một FRIEND_ACCEPTED chưa đọc.

Kiểm tra chạy lại ở giai đoạn này:

| Lệnh/kiểm tra | Kết quả |
| --- | --- |
| `flutter test --no-pub test/friend_notification_test.dart test/friend_request_test.dart test/friends_management_test.dart` | 40 tests PASS. |
| Maven `test -Dtest=FriendNotificationIntegrationTest,FriendRequestIntegrationTest,FriendsManagementIntegrationTest -Dspring.test.mockmvc.print=NONE` | 17 tests: 15 PASS, 2 skipped chỉ dành MySQL; không failure/error. |
| SQL read-only VERSION/Flyway/schema/Task 10A persisted state | PASS theo dữ liệu ở trên; không thay schema hoặc dữ liệu. |

Log Maven: `backend/target/task11-preflight-h2.log`. Không chạy lại APK hoặc full suite ở giai đoạn đề xuất này. Kết quả MySQL/APK Task 10A trước đó nằm trong báo cáo Task 10A; không coi đó là lượt chạy Task 11.

## 2. Chính sách đề xuất cần duyệt

### Quan hệ, tìm kiếm và hồ sơ

Block có hướng A → B; hai chiều có thể tồn tại độc lập. Khi có block ở bất kỳ chiều nào, không gửi/accept lời mời giữa cặp, không xuất hiện trong ordinary search/friends list của nhau; count và pagination do backend quyết định. C vẫn hoạt động bình thường với từng người theo quan hệ riêng của C.

Block mới: chỉ hai tài khoản hợp lệ/ACTIVE; self/ID sai 400, target không tồn tại hoặc không truy cập được 404. POST lặp idempotent 200, giữ created_at của block đang tồn tại. Unblock chỉ xóa chiều do JWT actor tạo, không nhận blockerId từ body. DELETE lặp idempotent 204, không thể xóa chiều ngược hoặc block của C; cho gỡ block của chính mình kể cả target sau đó bị SUSPENDED. Không tự suspend, không lưu/lộ lý do chặn.

Profile và danh sách bài theo user: cả hai chiều đều không được đọc hồ sơ đầy đủ/bài theo profile khi block tồn tại; trả 404 chung, không lộ ai chặn ai. Người đã chặn vẫn thấy ID/tên/avatar an toàn của người mình chặn trong danh sách riêng để bỏ chặn. Direct profile có màn hạn chế, người tự chặn được thấy Bỏ chặn qua trạng thái server, không hiển thị cache hồ sơ/bài cũ.

### Bảng tin chung và tương tác trực tiếp — đề xuất tối thiểu

**Giữ bài/bình luận công khai hiện có trên bảng tin chung, trang bài viết và luồng bình luận; không thêm bộ lọc feed.** Quyền xem nội dung vẫn theo PUBLISHED/HIDDEN/DELETED hiện hành. Không xóa hoặc ẩn toàn cục nội dung chỉ vì block cá nhân.

Chặn tạo **like mới**, **bình luận mới trên bài của người kia**, **trả lời nhắm bình luận của người kia**, kể cả trên bài của C. Với mô hình reply được flatten về một cấp hiện tại, kiểm tra cả tác giả bình luận được chọn và tác giả parent thực tế để không vượt chặn bằng reply lồng nhau. Backend trả lỗi chung, tiếng Việt, không tiết lộ chiều block/lý do riêng tư. C vẫn tương tác theo cặp tương ứng; không cấm toàn bộ bài của C vì A/B cùng có mặt.

Cho phép bỏ like của chính mình, xóa/sửa nội dung của chính mình theo quyền cũ và gửi báo cáo nội dung vẫn xem được. Like/bình luận/báo cáo/audit trước đó được giữ nguyên khi block. Không chuyển block thành moderation action. Đây là chính sách đề xuất, chưa được triển khai; nếu muốn ẩn feed hai chiều cần duyệt lại phạm vi và hợp đồng trước.

### Friendship và notification

Trong cùng transaction block: khóa User theo ID tăng dần như Task 09/10 → khóa canonical Friendship → tạo/confirm directional block → PENDING thành CANCELED, ACCEPTED thành REMOVED → resolve notification pending qua Task 10A. Giữ row/created_at; version tăng; REMOVED giữ thời điểm accepted, CANCELED có responded_at theo constraint hiện có. Không thêm status hoặc bảng friendship thứ hai.

Block/accept/send chạy đồng thời phải được tuần tự hóa bằng cùng thứ tự khóa. Nếu accept hoàn tất trước block thì block tiếp tục REMOVED; nếu block hoàn tất trước thì accept không được thành công. Thất bại ở bước friendship/notification phải rollback cả block. Không phát thông báo chặn hoặc loại notification mới; giữ lịch sử thông báo cũ, pending không còn actionable và được resolve read. Thông báo accepted lịch sử không cấp quyền mở lại profile bị hạn chế.

Unblock không phục hồi friendship hoặc pending. Nếu chiều ngược còn block thì tương tác vẫn bị hạn chế; chỉ khi hết cả hai chiều mới được gửi lượt mời mới theo policy hiện có.

## 3. Migration đề xuất và rủi ro

[SQL đầy đủ để review](0009-user-blocking-proposal.sql). Dự kiến `V8__create_user_blocks.sql` vì source và hai Flyway histories kiểm thử mới nhất đều dừng ở V7; phải kiểm tra lại history database đích trước khi kích hoạt, không mặc định database khác cũng ở V7.

- Chỉ thêm bảng user_blocks gồm id/blocker_id/blocked_id/created_at; không backfill, không UPDATE/DELETE hoặc ALTER bảng hiện có.
- FK đến users(id) dùng RESTRICT để không tự xóa block khi xóa account; UNIQUE có hướng và CHECK không tự chặn. Unique forward index, reverse index và list index phục vụ kiểm tra cặp/phân trang tại DB.
- Migration bản thân không thay User/Friendship/Post/Comment/Like/Report/notification. Chuyển trạng thái friendship và read notification chỉ xảy ra khi người dùng gọi block sau triển khai.
- Rủi ro DDL: FK cần metadata lock trên users, cần quyền CREATE/INDEX/REFERENCES, storage cho bảng/index. MySQL DDL không rollback như transaction nghiệp vụ; kiểm thử trên database riêng trước, không dùng reset hoặc sửa checksum/migration cũ khi lỗi.
- Không chạy trên database chính nếu chưa được duyệt riêng. Nếu database đích chưa có V7, cần kế hoạch nâng cấp V7 riêng theo phạm vi phê duyệt trước đó; không dùng task này để tự áp dụng V7 vào database chính.
- Không tự DROP bảng khi rollback, vì có thể mất danh sách block. Không rollback backend về bản bỏ qua block khi đang có block active mà chưa đánh giá tác động riêng tư.

Phạm vi đã duyệt trong hội thoại: **thêm migration vào source và áp dụng trên database kiểm thử riêng; chưa triển khai database chính**. Trước khi chạy đã kiểm tra lại history bản sao V7 và chọn V8, không sửa V1–V7.

## 4. Kế hoạch triển khai tối thiểu sau duyệt

1. Thêm module blocking nhỏ: entity/repository, service đọc policy và service command; kiểm tra cặp dùng service công khai. Tách/delegate service khóa User nếu cần để tránh vòng UserService → PostService → Like/Comment → blocking → UserService. Không chỉnh kiến trúc rộng ngoài điểm tích hợp này.
2. API JWT: POST/DELETE `/api/v1/users/{userId}/block`, GET `/api/v1/users/me/blocked?page=0&size=20`. Actor từ principal; list trả ID/tên/avatar/blockedAt và metadata thật, page 0–10000/size 1–50. Tái dùng GET `/api/v1/friends/relationship/{userId}` với trạng thái hạn chế an toàn và thông tin chỉ việc chính actor đã block để phục vụ Bỏ chặn; không tạo API quan hệ song song. Chốt DTO/OpenAPI cùng implementation, không coi đây là endpoint đã tồn tại.
3. Tích hợp transaction block/friendship/notifications và kiểm tra send/respond. DB filtering search/friends/count/pending; bảo vệ profile và endpoint user posts bằng principal. Các thao tác ghi tương tác dùng cùng quy tắc khóa/tái kiểm tra policy để không có race block với like/comment. Không sửa ReportService nếu policy hiện tại đã đáp ứng giữ reporting.
4. Flutter thêm feature blocking theo repository/controller và DI clear theo session. Profile options Chặn/Bỏ chặn có confirmation, màn Tài khoản đã chặn có pagination/loading/empty/error/retry/unblock; giữ theme chung. Sau server success mới refresh/invalidate friendship, search, profile cache và notifications; response cũ/logout không được phục hồi cache bị hạn chế. Xử lý lỗi tương tác từ backend, không dựa ẩn nút để quyết định quyền.
5. Test A/B/C đầy đủ 15 tình huống prompt, block hai chiều độc lập, reverse block sau unblock, JWT/ownership/private data, concurrency block/send/accept/unblock/like/comment, unique/FK/CHECK và rollback khi friendship hoặc notification thất bại. Đối chiếu SQL bảo toàn Post/Comment/Like/Report/audit và dữ liệu migration.
6. Chạy compile/full Maven suite H2 và MySQL riêng, Flutter analyze/test/APK, HTTP thật và restart; ghi report Task 11 với file/API/migration/security/test/diff và phân loại P0/P1/P2. Chỉ kết luận theo kiểm tra thực chạy. Dừng ở Task 11.

## 5. Phạm vi file dự kiến

Backend blocking mới; friends service/repository/DTO; users service/repository/controller và có thể service khóa dùng chung trong users; notification kiểm tra action/resolve; LikeService/CommentService; migration mới, OpenAPI và tests liên quan. Flutter blocking mới, Profile, friend relationship mapping/actions, controller đồng bộ search/friends/notices, DI/router, widget/controller tests. Không đổi Web Admin, package/lockfile, auth/session design, CI/guard hoặc migrations V1–V7.

Ưu tiên kiểm tra: P0 gồm vượt JWT/ownership hoặc mất dữ liệu; P1 gồm vượt chặn/race/partial commit/stale actionable request; P2 gồm lỗi hiển thị/khả năng truy cập hoặc lint cũ. Giai đoạn preflight không có test failure; chỉ hai file đề xuất thay đổi trước phê duyệt.

## 6. Các chi tiết triển khai đã chốt sau duyệt

- RelationshipDto thêm UNAVAILABLE và blockedByMe; không có blockedByThem hoặc private reason. Các trạng thái cũ và requestId/version không đổi.
- UserLockService được tách trong users để dùng chung sorted locking mà không tạo vòng UserService/PostService/LikeService/CommentService. BlockPolicyService chỉ phụ thuộc repository của blocking.
- Like/comment đọc bài trước khi khóa User, nên kiểm tra block dùng current locking read sau khóa để tránh MySQL REPEATABLE READ snapshot cũ. Test giữ thao tác ở giữa post SELECT và User lock, commit block ở thread khác rồi xác nhận ghi bị từ chối.
- Flutter ProfileController nhận controller quan hệ của phiên, xóa identity/posts khi UNAVAILABLE, 404 hoặc session clear và bỏ response cũ. Search nghe revision để bỏ trang cũ và refresh backend; friends/count/notices dùng observers sẵn có.
- Đường reply gửi ID bình luận thực sự được chọn, để backend kiểm tra tác giả trước khi flatten. Like trên chi tiết bài truyền trạng thái gốc vào controller; lỗi like/comment hiển thị tiếng Việt và không xóa bản nháp. Đây là các điểm tích hợp cần thiết cho chính sách tương tác đã duyệt, không thay thiết kế bảng tin.
- V8 đã áp dụng/validate ở MySQL riêng với bản sao V7 có dữ liệu; hash dump users/friendships/notifications/posts/comments/likes/reports giữ nguyên qua migration. Không áp dụng vào database chính.

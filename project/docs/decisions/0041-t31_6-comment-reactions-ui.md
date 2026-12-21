# 0041 — T31.6 Comment reactions/composer và đề xuất danh sách người reaction

Ngày: 20/11/2026. **ĐÃ ĐƯỢC OWNER PHÊ DUYỆT VÀ TRIỂN KHAI.** Đặc tả tại `project/prompts/webadmin/T31_6_Cirvia_Comment_Reactions_Composer_UI_FINAL.md` (heading trong file vẫn ghi T31.5).

Owner đã xác nhận: **“Tôi PHÊ DUYỆT đề xuất 0041: Bổ sung API đọc danh sách người đã thả reaction.”** Chỉ dẫn mới mở rộng API đọc cho **cả Post và Comment**, yêu cầu các trường phẳng `userId/displayName/avatarUrl/reactionType` và tích hợp Flutter. Những chỉ dẫn này thay thế giới hạn comment-only và DTO lồng `user` của bản đề xuất ban đầu. Hợp đồng đã triển khai nằm ở [reactions.openapi.json](../../contracts/reactions.openapi.json), được root OpenAPI tham chiếu. Draft trong `proposed` chỉ giữ lịch sử review.

## Phạm vi đã được phép

- Dùng lại InlinePostDiscussion cho bình luận gốc và replies; chỉ thay hàng action và vị trí emoji trong InputDecoration.
- ReactionButton thêm chế độ compact tùy chọn; mặc định cho bài viết giữ nguyên. Sau duyệt Backend, bổ sung DTO/repository/controller danh sách và nối summary Post/Comment vào cùng sheet. Không thay schema.
- CommentActionRow dùng action text nền trong suốt, Trả lời, summary và menu trên một hàng. Khi hẹp/chữ lớn, reaction dài dùng emoji với tooltip/semantic đầy đủ; đếm rút gọn có semantic tổng chính xác. Chữ bình luận không bị thu nhỏ.
- CommentReactionSummary chỉ lấy `totalCount/counts/myReaction` đã xác nhận từ T31. Xếp count giảm dần, hòa theo enum LIKE/LOVE/CARE/HAHA/WOW/SAD/ANGRY, lấy tối đa hai icon và tổng mọi loại; zero/unknown/denied không hiện summary.
- Emoji suffix bên phải ô nhập dùng picker/selection/draft/validation hiện có; Send vẫn ở ngoài. Không đổi Chat composer, navigation hoặc quyền delete/report.

## Audit trước khi bổ sung API

`ReactionController.java`, ReactionRepository/Service, OpenAPI T31 và Flutter ReactionApiRepository chỉ có summary GET cùng mutation PUT/DELETE. Không có endpoint trả user IDs/danh sách reactor. Summary hiện tại đếm reaction rows; không chứa avatar/tên và không phải danh sách user đã lọc theo viewer.

API thật tái sử dụng:

- `GET /api/v1/posts/{postId}/comments/{commentId}/reactions`.
- `PUT /api/v1/posts/{postId}/comments/{commentId}/reaction` với `{type}`.
- `DELETE /api/v1/posts/{postId}/comments/{commentId}/reaction`.

User Search/Public Profile không thể suy ra ai đã reaction từ tổng số. Không truy vấn tất cả user để đoán; không gắn tên/avatar tự tạo hoặc gọi endpoint giả.

Theo Phase C, phần danh sách từng bị chặn vì thiếu API. Phê duyệt trên đã gỡ điều kiện này: sheet hiện gọi API danh sách thật, có avatar/tên, profile tap và phân trang; không còn thông báo danh sách chưa khả dụng thay cho danh sách.

## Hợp đồng đã chốt sau phê duyệt

Hai API chỉ đọc:

```text
GET /api/v1/posts/{postId}/reactions/users
    ?type=LIKE&page=0&size=20
GET /api/v1/posts/{postId}/comments/{commentId}/reactions/users
    ?type=LIKE&page=0&size=20
```

Không truyền `type` = Tất cả. Type chỉ nhận bảy giá trị T31. Page >= 0; size 1–50, mặc định 20. Sắp xếp `userId ASC` ổn định; chỉ đọc.

Response theo cấu trúc pagination hiện có: `items`, `totalElements`, `totalPages`, `currentPage`, thêm `visibleSummary`. Mỗi item chỉ có **`userId`, `displayName`, `avatarUrl` (nullable), `reactionType`**. `avatarUrl` lấy từ tham chiếu avatar công khai `users.avatar_id` đã được User service kiểm tra. Không email, role, trạng thái riêng tư, token hoặc metadata tài khoản khác. Repository join lấy projection công khai; service giữ transaction và gọi public access services của Post/Comment. HTTP controller không chứa SQL/nghiệp vụ, không import repository của User vào likes service.

Quyền:

- Xác thực và read access bài/comment/root theo T31 ở mọi page/filter; target hidden/deleted/block/inaccessible trả lỗi hiện có, không lộ count hoặc user.
- Lọc user không còn active/đã xóa và block hai chiều **trước** phân trang, tổng và counts của danh sách. Không đưa hàng placeholder mang danh tính bị che.
- `visibleSummary` là counts mọi loại trên tập user viewer được phép xem, trước filter `type`. `totalElements` là số user hợp lệ của filter đang chọn. Tab và pagination dùng tập này.
- Summary chip T31 vẫn giữ hợp đồng/count cũ; nó có thể lớn hơn số người được phép hiển thị. Không sửa âm thầm legacy Like/summary để khớp danh sách; không trả danh sách/tổng riêng về những user đã bị lọc.
- `Cache-Control: private, no-store`. Viewer lấy từ principal, không từ request. Chỉ dùng query bound parameters; không N+1 đọc từng profile.
- Count và items của mỗi response nằm trong một transaction read-only `REPEATABLE_READ`. Offset dùng `long` để không tràn khi page lớn. Page vượt cuối trả items rỗng và totals thật.
- Page requests không phải snapshot xuyên nhiều request: concurrent đổi/gỡ có thể dịch trang. Flutter dedupe theo userId, hủy/loại response cũ khi đổi tab/target/session và refresh sau mutation; không tuyên bố snapshot ổn định hoặc tải đủ từ summary.

Đã kiểm tra Entity PostLike/CommentReaction/User, repositories, services, controllers, migration V15 và active contract T31. V15 đã có `post_likes` và `comment_reactions(user_id, comment_id, reaction_type, created_at)`, khóa cặp user/target và index target/type. User có ACTIVE/SUSPENDED; tài khoản xóa vật lý không còn trong join. **Không cần schema/Flyway mới**, không sửa entity/migration hoặc dữ liệu Like cũ.

Flutter sử dụng ReactionApiRepository qua ApiClient; widget không gọi HTTP. ReactorListController giữ page/filter/visibleSummary riêng, loại response cũ theo generation/session, refresh khi reaction target thay đổi, dedupe userId và quay page 0 khi counts giữa các page thay đổi. Tab chỉ có loại count dương. Lỗi 401/403/404 xóa danh tính/count đã lưu và revoke target; đổi phiên kết thúc sheet cũ, không tự thử lại bằng phiên mới.

Danh sách dùng ProfileAvatar và route `/public-profile` (`/profile` với chính viewer), truyền userId theo router hiện có, không đổi bottom navigation T31.5. Quay lại từ Profile phải đọc lại quyền/dữ liệu; đóng sheet refresh aggregate T31 riêng, không ghi visibleSummary đè tổng cũ. Giao diện dùng theme Cirvia Light/Dark, không dependency mới.

Kiểm thử và giới hạn nghiệm thu: [báo cáo T31.6](../reports/t31_6-comment-reactions-composer.md). Không chạy Android hoặc migration từ phê duyệt API này. Không thêm notifications/realtime reaction hay bắt đầu T32.

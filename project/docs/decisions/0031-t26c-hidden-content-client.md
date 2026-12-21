# T26C — trạng thái bài ẩn và dữ liệu client khi bị từ chối truy cập

Ngày 18/11/2026. Phạm vi theo [prompt T26C](../../prompts/webadmin/T26C-Cirvia-Flutter-Notifications-Appeals-Codex-FAST-FINAL.md).

## Hợp đồng thực tế quyết định phạm vi

`GET /api/v1/posts/me` trả own non-DELETED, gồm HIDDEN và trường visibility đã được PostDto/PostMapper/PostModel
đọc từ trước. ProfileController dùng endpoint này cho hồ sơ chính chủ. `GET /posts/{id}` chỉ đọc PUBLISHED,
ngay cả khi caller là tác giả; edit/delete owner hiện cũng chỉ nhận post PUBLISHED. Không tự thêm owner-detail
fallback từ danh sách toàn tài khoản hoặc dùng endpoint ADMIN cho mobile.

Notifications thật chỉ có `/friends/notifications`, FRIEND_REQUEST/FRIEND_ACCEPTED, request/actor refs và read/unread.
Không có moderation notices, user-safe enforcement reason/time/decision ID, appeal create/list/detail/status API.
T26A mới có policy thuần/SQL đề xuất; T26B cũng dừng phần phụ thuộc. Không tạo notification, reason hoặc appeal
status giả. Backend/Flyway/Web Admin giữ nguyên.

## Quyết định hiển thị

PostCardWidget đã là surface chung của Feed/Profile/Saved/Detail. Tái sử dụng surface đó, chỉ đổi nhánh HIDDEN:

- Chủ bài đọc HIDDEN từ owner API thấy “Đã ẩn”, mô tả không public và không hỗ trợ chỉnh sửa ở trạng thái này.
  Dùng CommunityTheme và nhãn/icon, không coi HIDDEN là đang chờ review. Không khẳng định “chỉ bạn nhìn thấy”
  vì ADMIN vẫn có review access. Không tự dựng reason, thời điểm kiểm duyệt, nút Khiếu nại hoặc restore promise.
- Không render thanh thích/comment/save/share hoặc mở route public detail từ HIDDEN card. Menu copy của chủ
  giữ nguyên; edit/delete đang unsupported được giữ ẩn. Không tự gửi write từ widget.
- HIDDEN snapshot của tác giả khác hoặc viewer chưa có danh tính chỉ hiện unavailable state, không text, tác giả,
  ảnh hay counters. Đây là phòng vệ khi UI gặp dữ liệu đã được server đánh dấu HIDDEN, không thay quyền server.
- PUBLISHED giữ layout và hành vi D1–D8. Khi nhận snapshot mới được API cho phép, UI đọc lại trạng thái từ snapshot;
  không mutate visibility để tự khôi phục.

## Quyết định cache và race

PostController tiếp tục gọi repository được inject, không HTTP trực tiếp:

1. Feed read nhận 401/403/404: bỏ rows cũ, reset paging cho retry; lỗi mạng/5xx giữ last successful rows kèm lỗi.
2. Detail hoặc like/unlike bị từ chối 401/403/404: loại đúng post khỏi feed và Saved cache qua invalidatePost,
   đánh dấu unavailable trong session hiện tại, tăng feed generation để response feed cũ không chèn lại row.
3. Detail có token đọc riêng theo post ID: request mới hơn thắng; old success không xóa denial mới, old denial
   không phá kết quả authorized mới. Token bị bỏ khi xong, khi target bị từ chối, clear hoặc dispose. Các post
   khác nhau vẫn đọc độc lập. Session change vô hiệu hóa response của tài khoản cũ như trước.
4. Unavailable marker chỉ là trạng thái client, không moderation verdict. Fresh authorized detail hoặc fresh
   PUBLISHED feed snapshot có thể gỡ marker; không endpoint hoặc client command tự unhide.
5. PostDetailScreen nghe PostController bên cạnh access/block listener hiện có; khi target unavailable thì ẩn
   cached card và discussion ngay cả khi denial đến từ like. Tự tháo listener khi dispose. Auth/session flow giữ nguyên.

Không thay model/DTO/repository/core HTTP/router hoặc thiết kế phiên. Controller import ApiException chỉ để phân
loại status có kiểu dữ liệu; không phân loại quyền theo text exception mới. Server vẫn phải chặn feed/profile/
comments/media đúng quyền; cache defense không chứng minh parent query hoặc public upload protection đã hoàn tất.

## Dependency gate và đề xuất Backend tối thiểu

Tái dùng [đề xuất T26A](0030-t26a-enforcement-proposal.md), chưa được thực hiện trong T26C:

- Durable content inbox có type, safe message, target/decision/appeal ref, createdAt/readAt, paging/unread/mark-read
  theo recipient; path `/api/v1/notifications/content` mới chỉ PROPOSED. Không đổi friend inbox bằng fake friendship.
- Owner decision list/detail cung cấp public reason/time, current own/effective visibility, own content khi có quyền,
  eligibility và existing appeal ref. Không actor/reporter/privateNote/AI scores. Owner hidden comment/detail còn
  thiếu API; không thử lấy text từ endpoint public đã 403/404.
- Owner appeal create/list/detail, concrete persisted decision ID, reason validation, dedup/version/status và safe
  review result. `/enforcement-decisions/{id}/appeals` và `/me/appeals` mới là đề xuất, không được khai báo như API
  production trong Flutter trước khi server implement/contract được duyệt.
- Backend hoàn tất audit/notification transaction, parent visibility/media/query/race tests trước khi tuyên bố
  enforcement đầy đủ. Client không sửa database hoặc tự cấp eligibility khi API chưa trả.

## Kiểm thử không tái tạo Android build

Dùng Flutter SDK đã có (3.47.9/Dart 3.13.7), targeted analyze/test qua Flutter tools snapshot. Test project Git
ignored ở `backend/target/t26c/flutter-test-project` có pubspec/assets copy nhỏ, package config đã có và junction
lib trỏ source mobile thật. Flutter tool có thể rewrite root package về test project; junction bảo đảm compiler
đọc đúng source mà không phải copy hoặc sửa app. Không tải dependency mới (`--no-pub`).

TMP/TEMP/APPDATA của các lệnh kiểm tra nằm ở `backend/target/t26c`; analytics bị suppress. Dependencies cache C
đã có chỉ được tham chiếu đọc; không chuyển cache task mới sang C. SDK D cần mở lockfile hiện hữu bằng cơ chế
cấp quyền môi trường. Kernel/assets build của test nằm trong test project trên E, không phải Android/Gradle build.
Đối chiếu inventory size/mtime của 175 file `mobile/build` trước/sau để xác nhận thư mục cũ giữ nguyên.

Test mới bao gồm protocol mapping owner HIDDEN/public detail 404, cache eviction, session/race, display/controls,
non-owner no text/media, detail refusal và text scale 2 tại 360px. Notifications và D1–D8 liên quan dùng suite
hồi quy có sẵn. Chi tiết kết quả/lệnh/blockers: [báo cáo T26C](../reports/t26c-flutter-notifications-appeals.md).

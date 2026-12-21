# 0013 — Task 14: Saved Posts / Bookmark

Ngày 14/11/2026. Branch main có nhiều thay đổi chưa commit từ Task 07–12A; giữ nguyên. Đã đọc AGENTS root/backend/mobile, README, architecture, change policy, prompt Task 14, hợp đồng và Posts/Like/Comment/Blocking, DTO, auth, tất cả migrations V1–V8, Flutter Feed/Card/Detail/Profile/DI.

## Đề xuất schema và cổng phê duyệt

Chưa có bookmark relation/API/runtime state. Version cao nhất trong source và `cirvia_task12a_mysql_20261113` trên MySQL riêng 8.4.13: V8, mọi version success. MariaDB chính cổng 3306 không kết nối được trong preflight; chưa kiểm tra history chính ở lượt này. Đề xuất **V9__create_saved_posts.sql**, phải kiểm tra lại history chính trước triển khai để không đè version mới của người dùng.

SQL reviewable: [0013-saved-posts.sql](0013-saved-posts.sql). Tạo id/user/post/created_at, unique(user_id,post_id), index(user_id,created_at,id) và index(post_id). FK ON DELETE RESTRICT phù hợp soft-delete: không xóa/cascade nội dung hiện có; physical delete của user/post có saved reference sẽ bị chặn. Hidden/deleted/blocked references được giữ nhưng không được trả về hay dùng để mở nội dung.

Source/migration và xác minh database riêng nằm trong Task 14 được giao. Ngày 14/11/2026, sau khi xem kết quả triển khai, người dùng chọn: **“Giữ database chính chưa thay đổi; dùng bản kiểm thử đã xác minh (khuyến nghị)”**. Phạm vi chốt là source và hai database kiểm thử riêng đã xác minh; không áp dụng V9 hoặc khởi chạy backend mới trỏ database chính. Không còn chờ quyết định phạm vi cho Task 14. Nếu sau này triển khai chính, cần một chỉ thị mới cho phép áp dụng schema, kiểm tra lại Flyway history và backup theo prompt mục 2.

## Kế hoạch file và kiến trúc

1. Backend module posts/saved: SavedPost entity/repository/service/controller/state DTO; PostRepository/PostService mapping/visibility, PostResponseDto và PublicPostResponseDto; BlockPolicyService/repository batch filter; SecurityConfig chỉ entry point 401 cho saved routes mới. Migration V9 mới, không sửa V1–V8.
2. Flutter posts DTO/model/mapper mở rộng isSaved/canSave; repository SavedPosts và controller riêng inject vào PostController/DI để dùng chung action widget ở Feed, Detail, Profile. Controller giữ per-post action lock/session/read epochs, chỉ đổi saved state sau server acknowledgement; clear khi logout và relationship revision. Không HTTP trong widget.
3. My Profile giữ cover/avatar/identity, đúng hai statistics và hai buttons Task 12A. Chỉ thêm Bài viết / Đã lưu dưới heading/content; reuse PostCard/pagination. Public Profile không có saved tab/data. Không Saved statistic.
4. OpenAPI, focused integration/controller/widget/layout tests, README/report/screenshots. Không Task 13 search, Account Management, auth provider, chat, notification mới, AI, Web Admin hoặc dependency upgrades.

## Chính sách do người dùng chốt

Người dùng trả lời về xung đột Task 11/14: **khi chặn nhau thì không thể lưu, kết bạn và xem bài viết của nhau**. Áp dụng hai chiều vào Feed, detail, public profile và saved list ở backend/SQL; feed/count pagination lọc trước khi phân trang. Điều này thay quy tắc Task 11 cũ vẫn cho thấy bài bị block trên shared feed/detail; cập nhật test tương ứng theo yêu cầu mới, giữ dữ liệu/comment/report cũ và không tự xóa nội dung.

Save/unsave chỉ PUBLISHED, deleted_at NULL, author ACTIVE, không block. JWT là owner duy nhất; parameters userId không được tin cậy. Saved list newest created_at/id, bounded DB pagination, không private author fields hoặc public save count. Save status/eligibility được batch theo page, tránh thêm query saved/block cho mỗi card. Giữ query like/comment cũ ngoài phạm vi tối ưu Task 14.

## Transaction và kiểm thử dự kiến

Ghi save/unsave khóa User theo thứ tự ID như blocking, rồi current-read Post và SavedPost; kiểm tra status/block sau khóa để tránh stale REPEATABLE READ. Unique relation và serialization xử lý duplicate/concurrent POST idempotent, không catch constraint rồi trả thành công trong transaction rollback-only. Main data không được reset/seed để chạy tính năng.

Xác minh V9 trên database riêng mới: Flyway V1–V9, SHOW CREATE/INDEX, uniqueness/FK và existing rows không đổi. Test real JWT A/B, isolation, duplicate/concurrent saves, sorting/ties/pagination, status/block visibility, direct detail denial, account switching/race/error, 360dp/430dp, regression toàn phần. Manual dùng các account và published posts đã có trên bản sao database kiểm thử, không thêm fake feed/bookmark runtime. Kết quả chỉ ghi PASS sau chạy; database chính được giữ nguyên theo lựa chọn cuối của người dùng.

Kết quả thực thi: [báo cáo Task 14](../reports/task14-saved-posts.md), gồm SQL/contract, 140 Flutter tests, MySQL full suite 66 pass, H2 63 pass/3 skip và ảnh Android API thật ở 360/430dp. V9 chỉ được áp dụng trên hai database kiểm thử riêng; chưa áp dụng database chính.

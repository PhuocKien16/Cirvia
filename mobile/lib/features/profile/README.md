# profile
Feature người dùng. presentation/screens và widgets chỉ hiển thị; presentation/controllers quản lý trạng thái; domain/models và repositories giữ mô hình/interface; data/dto, mappers, repositories thực hiện API/mock.
Profile dùng REST/controller hiện có cho danh tính, bài viết và chỉnh sửa; UI không tự quyết định quyền hoặc gọi network.

Task 12A: thống kê Bạn bè của mình lấy count thật từ FriendsController. PublicProfileDto/Model ánh xạ optional friendsCount từ backend; missing hiển thị khóa + “Chỉ bạn bè”, 0 có quyền vẫn hiển thị 0. Count có quyền mở route Friends hiện có theo owner ID. Controller vô hiệu count cũ sau local accept/unfriend/block, tải lại server; return/resume/pull refresh tiếp tục theo luồng Profile. Chi tiết quyền, block filtering và giới hạn REST tại project/docs/decisions/0012-friend-list-privacy.md.

Task 14 adds Bài viết / Đã lưu below the two existing statistics and paired
actions, only on My Profile. SavedPostsPanel reuses PostCard and shared injected
bookmark state with API-backed pagination and retry. Saved data never loads on
public profiles. No third statistic or legacy labels. Resume/pull refresh and
return from detail revalidate current visibility and saved state. See decision
0013 and report task14-saved-posts.md for migration approval and actual tests.

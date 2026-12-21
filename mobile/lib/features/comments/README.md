# comments
Feature người dùng. presentation/screens và widgets chỉ hiển thị; presentation/controllers quản lý trạng thái; domain/models và repositories giữ mô hình/interface; data/dto, mappers, repositories thực hiện API/mock.
InlinePostDiscussion dùng composer/root/reply tile chung; T31 thêm reaction qua ReactionScope và UnicodeEmojiPicker
thực sự chèn tại con trỏ. EmojiEditing giữ grapheme/selection/composing/draft, dùng chung với Chat T29. Giữ giới hạn
1.000 UTF-16 theo API hiện có, submit/reply/delete/moderation và trạng thái lỗi/retry. Không có edit-comment API/UI.
UI không tự quyết định quyền hoặc gọi network; DTO summaries được repository publish qua domain observer.

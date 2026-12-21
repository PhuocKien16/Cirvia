# friend_requests — Task 09

Task 11 tái sử dụng relationship endpoint với UNAVAILABLE/blockedByMe, không lộ chiều block của người khác. Mutation lock dùng chung với BlockingController; confirmed restriction bỏ pending detail và làm mới lists/count/search/profile theo revision. Backend giữ policy và vô hiệu hóa pending trong cùng transaction block, không cho UI cũ accept lại. Xem quyết định 0009 và feature blocking.

Domain chứa model/interface; data ánh xạ OpenAPI/ApiClient, tái sử dụng public user DTO/model Task 08; controller giữ state đã xác nhận, chặn thao tác trùng, bỏ response cũ khi refresh/logout, tải lại khi 409. Screen hai tab incoming/outgoing có phân trang; widgets dùng AppTheme, ProfileAvatar và DateFormatter chung.

DI inject FriendRequestRepository vào controller chung, clear cùng session. Profile công khai chỉ hiện action với người khác; route /friend-requests mở từ Khám phá hoặc Profile cá nhân. GET relationship, POST send, accept/reject và DELETE cancel đều dùng backend thật. Actions dùng requestId + version; không suy trạng thái thành công trước response. Không có mock runtime, friends list, unfriend, block hoặc thông báo đẩy.

Hợp đồng tại project/contracts/openapi.yaml; chính sách gửi lại/khóa và tác động schema tại project/docs/decisions/0005-friend-requests.md.

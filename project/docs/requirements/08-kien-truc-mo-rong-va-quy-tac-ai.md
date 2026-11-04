# 08 Kiến trúc để nâng cấp ít ảnh hưởng
## Mục tiêu
Một app Flutter, một backend Spring Boot dạng modular monolith, một MySQL và Web Admin. Tách trách nhiệm trong code; không cần microservices. Giảm phạm vi ảnh hưởng và phát hiện lỗi bằng kiểm thử; không hứa không phát sinh lỗi.
Web Admin Vue/Vite/PrimeVue là phương án dự kiến trong bộ kế hoạch; nếu repo đã chốt Thymeleaf, giữ công nghệ hiện hữu và ghi quyết định, không tự chuyển stack chỉ vì tài liệu này.
## Ranh giới bắt buộc
- Flutter: app chịu trách nhiệm composition/router; core chứa session, HTTP và interface hạ tầng; features gồm auth/profile/feed/posts/moderation/notifications, sau này chat/calls. Mỗi feature có presentation/domain/data. Shared chỉ chứa thành phần thực sự dùng chung.
- Backend: auth/users/posts/comments/moderation/notifications; communication/calls bổ sung ở B. Mỗi module quản lý repository, entity, transaction của mình. Gọi qua application service/interface; không truy cập repository của module khác hoặc trả JPA entity qua API.
- Dependency đi về hợp đồng nhỏ và ổn định. Feed không import chat. Auth không cần chat để đăng nhập. Router/composition là điểm nối tính năng. Không biến core/shared thành nơi chứa nghiệp vụ của mọi module.
- AccountPolicy cung cấp trạng thái tài khoản; SessionService cung cấp định danh/thu hồi phiên. Mọi API/socket kiểm tra quyền server; không tin senderId/role từ payload.
- MediaStorage có adapter; quyền ảnh bài công khai và ảnh chat riêng được định nghĩa riêng. Không dùng URL công khai để thay kiểm tra quyền chat.
## Những gì chuẩn bị ngay ở A
ID tài khoản ổn định, migration có phiên bản, DTO riêng, error schema thống nhất, contract API và pagination; service xác thực/kiểm tra quyền; tác vụ AI chạy nền với timeout/retry và giới hạn tài nguyên. Khi giao diện thay đổi chỉ sửa đúng lớp liên quan. Chỉ tạo abstraction có nhu cầu cụ thể, không dựng event bus hoặc framework plugin cho nhu cầu giả định.
Ghi tài liệu ranh giới chat/calls nhưng chưa tạo bảng, SDK hoặc UI giả. Không thiết kế User entity có collection messages kéo tải theo feed/profile.
## Những gì bổ sung khi bắt đầu B
Chat tự sở hữu conversation/member/message/read marker/block. Hợp đồng riêng cho REST và event; transport nằm sau adapter, không chứa nghiệp vụ trong callback widget. Quản lý một kết nối theo phiên, có lifecycle app/logout, timeout và backoff. Chuyển màn hình không tự tạo listener mới. Calls quản lý phiên tại application scope, không gắn vòng đời cuộc gọi với màn hình.
Đánh số thứ tự trong hội thoại ở server; unique(senderId, clientMessageId), kiểm tra payload retry nhất quán; transaction lưu trước ACK. Lưu DB thành công nhưng push lỗi vẫn đồng bộ lại được; dùng outbox hoặc cơ chế bù có kiểm thử. Read marker tăng đơn điệu theo sequence hợp lệ; reconnect tải từ cursor rồi hợp nhất theo messageId. Không gọi là exactly-once delivery.
Type DIRECT và bảng member giúp mở rộng dữ liệu nhưng nhóm vẫn cần thiết kế riêng: quyền mời/xóa, lịch sử trước khi tham gia và thay đổi membership. Video/voice message không triển khai sẵn dưới dạng stub giả.
## Quy trình nâng cấp an toàn
1. Ghi baseline commit, API/schema và kết quả test lõi trước khi sửa.
2. Liệt kê file/module bị ảnh hưởng, hợp đồng đổi, migration và kiểm thử; sửa từng task nhỏ.
3. Migration mới theo hướng thêm; không sửa migration đã áp dụng, không reset DB. Thử trên bản sao dữ liệu A. Thay đổi breaking có kế hoạch chuyển đổi và tương thích client.
4. Bật chat qua feature flag tại điểm tích hợp; tắt không làm lõi cần endpoint chat. Backend vẫn kiểm tra quyền, flag không thay thế security.
5. Chạy test module mới và hồi quy auth/feed/profile/moderation/admin; kiểm thử chat lỗi, AI timeout và nhiều client đồng thời. Ghi giới hạn tải đo được.
6. Rollback code/flag phải tương thích schema mới. Không drop bảng để rollback. Backup và thử restore trước migration rủi ro; giữ dữ liệu phát sinh mới.
## Điều kiện bàn giao mỗi task Antigravity
Nêu file thay đổi và lý do; lệnh build/test cùng kết quả thực tế; luồng đã kiểm tra và chưa kiểm tra; migration/config mới; rủi ro tồn đọng và bước tiếp theo. Không báo hoàn thành bằng mock, ảnh giao diện hay test chưa chạy. Không tự mở rộng phạm vi hoặc refactor toàn repo.

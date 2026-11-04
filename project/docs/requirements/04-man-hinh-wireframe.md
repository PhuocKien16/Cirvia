# 04 Màn hình và đặc tả wireframe
Đây là đặc tả bố cục bằng văn bản; chưa có file Figma hoặc hình wireframe đã vẽ. Các màn hình có thể chứa dialog/detail panel để giảm số route.
M01–M14 và A01–A11 phục vụ A; M15/M16 phục vụ B1, M17–M19 phục vụ B2. Mã màn hình là mục tiêu, chưa có wireframe hình ảnh.

## Điều hướng
A: tab Bảng tin / Thông báo / Cá nhân. B1 bật thêm Tin nhắn dẫn M15/M16; B2 mới thêm đường tới cuộc gọi/lịch sử gọi. A không hiển thị nút chat hoặc gọi giả/chưa hoạt động. Tạo bài từ bảng tin. Báo cáo và khiếu nại của tôi truy cập từ Cá nhân. Admin: sidebar Tổng quan / Người dùng / Nội dung / Báo cáo / Kiểm duyệt / Khiếu nại / Nhật ký.
## Danh sách
| Mã | Tên | Thành phần và thao tác | Điều hướng |
|---|---|---|---|
| M01 | Đăng ký | Tên, email, mật khẩu/xác nhận; gửi form | M02 |
| M02 | Đăng nhập | Email, mật khẩu, hiện/ẩn; lỗi phiên | M01, M03 |
| M03 | Bảng tin | Card bài, avatar, thích/bình luận, tải thêm, kéo làm mới | M04, M05, M08, M09, M12 |
| M04 | Chi tiết bài | Bài, ảnh, bình luận; menu sửa/xóa/report theo quyền | M06, M07, M08 |
| M05 | Tạo bài | Văn bản, chọn/xóa ảnh, preview, nút đăng | M03 |
| M06 | Sửa bài | Bản hiện tại, trạng thái ẩn, revision; lưu thay đổi | M04 |
| M07 | Gửi báo cáo | Dialog chọn lý do/mô tả; target context | M04, M11 |
| M08 | Hồ sơ công khai | Avatar, tên, bio, bài công khai | M04 |
| M09 | Hồ sơ tôi | Thông tin, bài của tôi, trạng thái hạn chế, menu logout | M10, M11, M12, M14 |
| M10 | Sửa hồ sơ | Tên, bio, avatar; không sửa email/role | M09 |
| M11 | Báo cáo của tôi | List và panel chi tiết trạng thái/kết luận | M09 |
| M12 | Thông báo và quyết định | List, chi tiết lý do/ảnh snapshot có quyền, thời hạn | M13, M14 |
| M13 | Gửi khiếu nại | Quyết định gốc, lý do và gửi | M14 |
| M14 | Khiếu nại của tôi | Danh sách/chi tiết, phản hồi admin | M12 |
| A01 | Đăng nhập admin | Form; USER bị từ chối; logout về đây | A02 |
| A02 | Tổng quan | Thẻ số liệu có định nghĩa, link danh sách | A03, A05, A07, A08 |
| A03 | Người dùng | DataTable, search, trạng thái, pagination | A04 |
| A04 | Chi tiết người dùng | Profile, lịch sử, cảnh báo/hạn chế/gỡ có lý do | A09 |
| A05 | Nội dung | Tab bài/bình luận, bộ lọc trạng thái/tác giả | A06 |
| A06 | Chi tiết nội dung | Nội dung hiện tại, revision, lịch sử, ẩn/khôi phục | A09 |
| A07 | Báo cáo | Danh sách, lý do, trạng thái, kết luận | A09 |
| A08 | Hàng đợi | Nguồn, mức ưu tiên, trạng thái AI/case, filter | A09 |
| A09 | Hồ sơ kiểm duyệt | Snapshot so với hiện tại, AI/rule/report, action có lý do | A04, A06, A10 |
| A10 | Khiếu nại | List/detail, quyết định gốc, phản hồi, chấp nhận/từ chối | A09 |
| A11 | Nhật ký | Actor, action, target, timestamp, filter, phân trang | A09 |

| M15 | Hội thoại | Danh sách liên hệ đã chat, tin cuối, chưa đọc; mở từ profile | M16, M19 |
| M16 | Chat 1–1 | Lịch sử phân trang, compose, trạng thái gửi/read, gọi, chặn và report tin | M17, M07, M08 |
| M17 | Mời/nhận cuộc gọi | Caller/callee, đổ chuông, chấp nhận/từ chối/hủy, lý do không khả dụng | M18, M16 |
| M18 | Đang gọi | Thời gian kết nối, mute, loa, kết thúc, lỗi/reconnecting | M16, M19 |
| M19 | Lịch sử gọi | Người liên hệ, chiều gọi, trạng thái cuối, thời gian, gọi lại | M17, M16 |

## Wireframe ưu tiên để vẽ
### M03 Bảng tin
Trên: tên Cirvia và làm mới. Giữa: danh sách card, mỗi card có tác giả/thời gian, văn bản/ảnh, thích/bình luận, menu report hoặc sửa/xóa theo quyền. Dưới: bottom navigation. Nút tạo bài không che nội dung. Trạng thái loading ban đầu khác loading tải thêm. Lỗi tải thêm giữ danh sách hiện có.
### M05 Tạo bài
Header hủy/đăng; ô văn bản có bộ đếm; một vùng ảnh preview với nút bỏ ảnh; trạng thái upload/gửi. Nút đăng khóa khi đang gửi. Quay lại khi có bản soạn hiển thị xác nhận bỏ. Lỗi giữ bản soạn; không tuyên bố đã đăng nếu chưa nhận xác nhận server.
### A08 Hàng đợi
Sidebar cố định; header tên trang; filter nguồn/trạng thái/ưu tiên; bảng target, tác giả, nguồn, thời điểm, trạng thái, nút xem. Không đặt nút xử lý hàng loạt trong v1. Filter thay đổi đặt lại trang đầu.
### A09 Hồ sơ kiểm duyệt
Trên: caseId, trạng thái, revision, người đang xem xét. Khối chính: snapshot lúc phát hiện và nội dung hiện tại, cảnh báo nếu khác revision. Khối bằng chứng: báo cáo, AI score, rule hit, lỗi phân tích. Khối quyết định: hành động, lý do bắt buộc, xác nhận. Cuối: lịch sử chỉ đọc. Nếu conflict giữ lý do đang nhập và yêu cầu tải lại dữ liệu trước xử lý.
### M12 và M13 Quyết định và khiếu nại
Hiển thị hành động, lý do, thời gian, hiệu lực và nội dung liên quan được phép xem. Nút khiếu nại chỉ khi đủ điều kiện. Form không cho sửa target/owner; backend xác định từ decisionId.

## Trạng thái chung
Loading, empty, error có retry, phiên hết hạn, forbidden, đối tượng không khả dụng, thành công; không dùng dữ liệu mẫu che API lỗi. Form có lỗi từng trường và lỗi toàn cục. Xác nhận cho xóa/ẩn/hạn chế; không hiện nút trái quyền nhưng vẫn kiểm tra backend.
## Quy ước giao diện đề xuất
Tiếng Việt, định dạng thời gian nhất quán; text dài xuống dòng; thao tác bàn phím và focus rõ; không chỉ dùng màu để báo trạng thái. Bố cục admin ưu tiên desktop, bảng có cách đọc khi màn hình hẹp. Theme/màu/font là quyết định thiết kế còn mở, không để thay đổi cấu trúc API.
Web dùng PrimeVue cho bảng/dialog/input khi phù hợp. Flutter dùng theme/widget dùng chung. Bản export Figma/Stitch là tham chiếu, không ghi đè router/package/App toàn bộ.
## Bàn giao từng màn hình cho Antigravity
Ghi: mã màn hình; chức năng liên quan từ 01; ảnh/link thiết kế; fields/actions; viewmodel/interface có sẵn; trạng thái; file được sửa; tiêu chí kiểm thử. Nếu interface chưa có, tạo task integration trước. UI task không tự chọn cơ chế xác thực hoặc tạo endpoint.

## Bố cục bổ sung M16–M18
Chat: header avatar/tên/nút gọi/menu chặn; list tin có trạng thái rõ; composer ở dưới; lỗi gửi có retry cùng clientMessageId. Khóa composer và giải thích khi block/hạn chế. B1 có nút chọn ảnh, preview và retry upload; chưa có gửi tệp tùy ý/voice message. Chỉ bật nút gọi khi B2 sẵn sàng.
Call: màn hình riêng cho incoming/outgoing và connected; nút accept chỉ ở incoming, cancel ở outgoing, hangup ở connected. Micro denied có hướng dẫn cấp quyền; offline/busy/missed khác failed. Không vẽ badge online như bảo đảm cuộc gọi sẽ nhận được khi app đóng.
Ở B1, A09 bổ sung target MESSAGE và chỉ snapshot báo cáo; không thêm màn hình đọc mọi chat, nghe cuộc gọi hoặc xem audio recording.

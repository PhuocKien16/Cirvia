# 0019 — D2: giao diện hồ sơ đồng bộ D1

Ngày: 16/11/2026. Phạm vi: Flutter presentation của My Profile/Public Profile.

Giữ một `ProfileScreen` dùng chung, các repository/controller/route và policy server hiện có. Áp dụng `CommunityTheme` trong subtree Profile để đồng bộ Electric Blue với D1 mà không đổi theme xác thực. Tái sử dụng `CirviaWordmark`, `ProfileAvatar`, `BottomNavBar` và `PostCardWidget`.

Cover cao 112dp; vòng avatar 88dp gồm ảnh/fallback 80dp và viền trắng 4dp. Avatar đặt top 68dp nên tâm ở 112dp, đúng ranh giới cover/body; Stack không clip và vùng bố cục cao 156dp dành chỗ cho nửa dưới. Tên/bio/ngày nằm sau vùng này và tự xuống dòng.

Hai nút cá nhân có chiều cao cơ sở 48dp, tăng theo text scale. `RelationshipActions.profileStyle` chỉ bật tại Profile: hiển thị Chấp nhận/Từ chối ngang hàng, gọi lại `_respond` cùng request/version và busy lock có sẵn. Các nơi khác giữ kiểu trình bày mặc định. Không thêm endpoint, trạng thái quan hệ hoặc logic cấp quyền.

Số bài dùng total của pagination hiện có; số bạn bè dùng tổng accepted do server trả. Public `friendsCount == null` tiếp tục hiện khóa/“Chỉ bạn bè” và không mở danh sách. Restricted/block và xóa cache khi đổi tài khoản được giữ nguyên. Saved và owner actions chỉ xuất hiện ở My Profile.

Không thay API/database/migration/auth/router/domain/data/controller/pubspec/Android. Kiểm chứng và ảnh thật: [báo cáo D2](../reports/d2-profile-redesign.md).

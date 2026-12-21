# D4 — Notification Center

Ngày kiểm tra: 16/11/2026. Phạm vi: D4, Flutter presentation. Không triển khai D5.

## Thay đổi và thành phần tái sử dụng

| File | Thay đổi |
|---|---|
| `mobile/lib/features/notices/presentation/screens/notifications_screen.dart` | Header/count thật, hai tab, skeleton, empty/error/retry, phân trang; lời mời pending mở D3 incoming. |
| `mobile/lib/features/notices/presentation/widgets/friend_notification_card.dart` | Thẻ đọc/chưa đọc, avatar 46dp, tên/tin/thời gian, CTA có điều kiện, phản hồi khi đang mở; bỏ ID kỹ thuật. |
| `mobile/lib/shared/theme/community_theme.dart` | Thêm token supporting text `#334155`. |
| `mobile/test/notification_center_test.dart` | Cập nhật kỳ vọng UI và đích D3; giữ kiểm tra controller/session/stale response. |
| `mobile/test/friend_notification_test.dart` | Cập nhật luồng bell → notification → D3; giữ kiểm tra quyền/lỗi/pagination. |
| `mobile/test/d4_notification_ui_test.dart` | 14 kiểm thử responsive, lọc/phân trang, empty/error/loading, duplicate tap và điều hướng. |

Dùng lại `CommunityPage`, `CommunityCountChip`, `CommunitySegments`, `CommunityListState`, `ProfileAvatar`, `DateFormatter`, `FriendNotificationController`, repository và các route có sẵn. `NotificationBell` D1 giữ nguyên. Không sửa controller, model, repository, router, auth, backend, DB, Flyway, dependency hoặc lockfile.

API hiện có: GET `/friends/notifications?page=&size=`, GET `/friends/notifications/unread-count`, POST `/friends/notifications/{id}/read`. Không có mark-all hoặc server unread filter: bỏ “Đọc tất cả”; tab Chưa đọc lọc các trang đã tải và ghi rõ giới hạn khi còn trang. Nút Xem thêm tiếp tục tải dữ liệu thật. Chỉ báo “Bạn đã xem hết thông báo” khi hết trang và server xác nhận count 0, không có lỗi count.

## Kiểm thử

Từ `mobile`:

```powershell
flutter analyze --no-pub
flutter test --no-pub test/d4_notification_ui_test.dart test/notification_center_test.dart test/friend_notification_test.dart --reporter expanded
flutter test --no-pub test/d4_notification_ui_test.dart test/notification_center_test.dart test/friend_notification_test.dart test/d3_people_layout_test.dart test/d1_home_branding_test.dart test/auth_session_test.dart test/auth_registration_test.dart test/password_recovery_test.dart test/change_password_test.dart test/saved_posts_test.dart --reporter expanded
```

- Notification: **39 PASS**. Lượt hồi quy có chọn lọc: **187 PASS** (bao gồm 39 kiểm thử trên, không cộng thành 226).
- Analyze: **0 errors, 0 warnings, 16 infos có sẵn ngoài phạm vi D4**; exit code 1 do infos. D4 không có diagnostic mới.
- Build debug Android x64: bản QA và bản chính đều thành công với `--no-pub`. Không clean, nâng dependency hoặc khởi động lại emulator.
- Logs cục bộ: `mobile/build/d4-tools/{notification-tests,regression-tests,analyze,qa-build,normal-build}.log`.
- QA dùng hai tài khoản có sẵn trên API 18080/MySQL test 3308. Thông báo mới phát sinh từ thao tác gửi/chấp nhận lời mời thật; không chèn notification mẫu. Backend IntelliJ 8888 không bị dừng. Thử lỗi bằng API test riêng, phục hồi JAR/schema cũ với Flyway tắt, Hibernate validate; không tạo schema/migrate/seed.

## Ảnh Flutter thực tế

Ảnh không chỉnh sửa, emulator Android API 37; density 480, DPR 3, chiều cao vật lý 2856px. Mỗi lần đổi viewport đều dừng QA trước; logical width được kiểm tra bằng Flutter Driver. Timestamps/count thay đổi theo thao tác thật nên không cố giữ dữ liệu giống ảnh trước.

| Trạng thái | 360dp | 430dp |
|---|---|---|
| Trước sửa | [Ảnh](assets/d4/before360-all.png) | [Ảnh](assets/d4/before430-all.png) |
| Sau — Tất cả | [Ảnh](assets/d4/after360-all.png) | [Ảnh](assets/d4/after430-all.png) |
| Sau — Chưa đọc | [Ảnh](assets/d4/after360-unread.png) | [Ảnh](assets/d4/after430-unread.png) |

Thêm: [lời mời pending](assets/d4/after360-B-pending.png), [mở D3 incoming](assets/d4/after360-D3-incoming.png), [đã xử lý](assets/d4/after360-B-read-processed.png), [hết chưa đọc](assets/d4/after360-B-empty-unread.png), [lỗi mạng thật](assets/d4/after360-network-error.png), [A đã đọc thông báo chấp nhận](assets/d4/after360-A-read.png), [393dp](assets/d4/after393-all.png), [trang tiếp theo](assets/d4/after393-unread-page2.png). Bằng chứng QA tổng hợp: [native-evidence.json](assets/d4/native-evidence.json). Script chụp ban đầu tìm chuỗi lỗi khác copy của controller; ảnh lỗi được đối chiếu trực tiếp và lượt cuối xác minh phục hồi bằng count thật.

Đối chiếu theo sơ đồ/thông số D4 và design system D1–D3; chưa có ảnh reference Notification Center riêng trong tài liệu/ảnh được cung cấp. Ảnh PNG hai điện thoại trong branding là Create Post/Post Detail, không dùng làm reference D4. Màu xanh, header, phân cấp tên/tin/thời gian, gutters 16dp, card radius 16dp và hai tab đã áp dụng. Segment giữ kiểu D3 hiện có, không thêm shadow mới.

## Checklist nghiệm thu

| Tiêu chí D4 | Kết quả và bằng chứng |
|---|---|
| Header back/title/count thật; subtitle; đúng hai segment | PASS — ảnh và tests. |
| Đọc tất cả chỉ khi có API | PASS — bỏ action vì chưa có API; đây là giới hạn backend hiện hữu. |
| Phân trang Chưa đọc trung thực, không coi một trang là toàn bộ | PASS — chú thích phạm vi, Xem thêm; test unread nằm ở trang kế tiếp. |
| Thẻ đọc/chưa đọc, dot, avatar/fallback, thời gian; không lộ IDs/email | PASS — ảnh, code và tests. Ảnh sender thật dùng nhánh `ProfileAvatar` khi có avatarId; tài khoản QA hiện không có avatar. |
| CTA chỉ dành pending; disabled khi busy; không đổi kích thước | PASS — native pending/processed và test duplicate tap/geometry. |
| A gửi B; B mở từ bell/count đúng; đọc → D3 incoming | PASS — kiểm tra UI + GET/POST backend thật. |
| B chấp nhận; thẻ cũ hết CTA; A nhận acceptance → public profile | PASS — native UI; backend/controller guards giữ nguyên. |
| A không được đánh dấu thông báo B | PASS — API thật trả 404. |
| Logout A/login B không rò dữ liệu hoặc count | PASS — inbox clear, actor B, count B khớp backend; tests session isolation. |
| Read tồn tại sau refresh/app restart, phân trang thật | PASS — `after393-checks.json` và `after360-checks.json` đều passed; mở acceptance vào public profile, readAt xác nhận từ MySQL, tải trang tiếp theo tăng số item. |
| Loading/empty/error/retry/pull-to-refresh | PASS — tests; native empty-unread/error/recovery. Empty-all/skeleton có tests, chưa chụp native riêng. |
| 360/393/430dp và text scale 1/1.5/2, tên dài/Vietnamese | PASS — 9 tổ hợp widget; native viewport xác minh qua metadata/checks. |
| D1/D3/auth/OTP/password/Saved hồi quy | PASS — trong 187 tests; không gửi lại OTP Gmail trong D4. |
| Pixel match với ảnh reference D4 riêng | CHƯA XÁC MINH — không có ảnh riêng, đã đối chiếu thông số và sơ đồ D4. |
| Không sửa ngoài phạm vi, analyze/tests/build | PASS — [scope check](assets/d4/scope-check.json), 406 file bảo vệ không đổi. |

## Diff và giới hạn

Working tree đã chứa nhiều thay đổi từ task trước và sáu file Dart này đang untracked so với Git HEAD. Vì vậy thống kê D4 được tính với bản chụp file ngay trước D4, không nhận toàn bộ diff lịch sử làm thay đổi mới: **6 file Dart, +577 / −197 dòng**, gồm file test mới 193 dòng. Thêm báo cáo này và ảnh/checks; không stage/commit hoặc sửa guard.

`git diff --check` toàn working tree báo dòng trống cuối file đã có ở `project/prompts/MOBILE-UI.md:58`; không sửa file ngoài D4. Các file Dart D4 đã chạy formatter và tests. Tất cả link ảnh trong báo cáo tồn tại.

Giới hạn: server chưa hỗ trợ mark-all/unread filter; ảnh reference riêng và native empty-all/skeleton chưa có. Khi cả inbox và count cùng lỗi, hai khối retry hiện có thể hiển thị cùng thông báo lỗi; chức năng retry vẫn được kiểm thử. Các thông tin analyzer cũ nằm ngoài D4. Không tuyên bố đã kiểm thử Gmail thật lại trong lượt UI này.

Bản chính: `mobile/build/d4-cirvia-debug.apk`, API `http://10.0.2.2:8888/api/v1`, SHA-256 `B9226643972B42BF81998470D7CCC38C9019288106C6EE9B06613B8876EF5F56`. Đã cài bằng `adb install -r` thành công lên emulator-5554, đúng package `vn.cirvia.cirvia_mobile`; giữ dữ liệu ứng dụng. Không khởi động D5.

[Bàn giao](assets/d4/handoff.json): hash APK đã cài khớp artifact, MainActivity mở thành công; health backend chính/test đều UP. Đã khôi phục viewport gốc 1280×2856, density 480; QA app dừng, ứng dụng chính đang mở.

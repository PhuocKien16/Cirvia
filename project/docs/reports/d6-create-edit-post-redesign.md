# D6 — Create / Edit Post

> Đính chính bằng chứng trong lúc triển khai D6A: helper D6A kế thừa nhầm output directory đã ghi đè `assets/d6/checks-360.json` bằng kết quả D6A thất bại ở picker (TimeoutException). File hiện được giữ nguyên, bản sao nằm tại `assets/d6a/attempt-1-failure-360.json`; không dùng JSON này để đánh giá D6. Kết quả D6 đã ghi trong báo cáo và 33 ảnh D6 vẫn còn; file JSON PASS gốc chưa được khôi phục. Đường dẫn helper D6A đã sửa sang thư mục riêng.

Ngày 16/11/2026. Phạm vi: D6 UI Flutter; dừng trước D6A/D6B.

## Thay đổi

| File | Mục đích |
| --- | --- |
| `mobile/lib/features/posts/presentation/screens/create_post_screen.dart` | Wrapper Create, giữ constructor và kết quả điều hướng `true`. |
| `mobile/lib/features/posts/presentation/screens/edit_post_screen.dart` | Wrapper Edit, giữ PostModel đầu vào và kết quả PostModel sau lưu. |
| `mobile/lib/features/posts/presentation/widgets/post_composer.dart` | PostComposer / PostMediaPreview dùng chung; giao diện, preview, loading, validation, retry, discard và location. |
| `mobile/test/d6_post_composer_test.dart` | 28 widget tests cho hai chế độ và các trạng thái liên quan. |
| `project/docs/decisions/0022-d6-shared-single-image-composer.md` | Ghi nhận tái sử dụng component và giới hạn hợp đồng hiện có. |
| Báo cáo này và `assets/d6/` | Kết quả và ảnh Android thực tế. |

Tái sử dụng CommunityPage/CommunityTheme, ProfileAvatar, CommunityListState, AuthController, PostController và ImagePicker hiện có. Không thêm HTTP vào widget; không đổi controller, repository, model, router, auth, backend, MySQL, Flyway, dependency hoặc lockfile.

Contract đã đối chiếu: text bắt buộc, tối đa 3000 UTF-16 code units sau trim; một imageUrl, JPEG/PNG/WebP tối đa 5 MiB, 20 MP; update có removeImage. Giữ bộ tham số chọn ảnh trước đây (1920 × 1080, quality 85). Chỉ gỡ ảnh từ server sau khi người dùng lưu thành công. Vị trí tùy chọn vẫn được giữ.

## Đối chiếu thiết kế

Tham chiếu: `mobile/assets/branding/a_clean_modern_mobile_app_ui_mockup_with_two_side.png`, điện thoại Create bên trái. Giữ Electric Blue #2563EB, nền #F8FAFC, text navy/slate, gutter 16dp, input trắng, góc 12–16dp, author row 48dp và thông tin bảng tin.

Khác hình mẫu theo đúng spec: counter `/3000` thay `/500`; một preview ảnh thật thay ba thumbnail; không Video/5 ảnh/AI; không dropdown quyền riêng tư giả. Tên/avatar lấy từ phiên đăng nhập. Nút vị trí là chức năng cũ được giữ. Thông tin xuất bản không khẳng định kết quả kiểm duyệt. Tiêu đề/nút có thể xuống dòng ở font scale lớn để tránh chồng chữ.

## Nghiệm thu

| Tiêu chí D6 | Kết quả / bằng chứng |
| --- | --- |
| Header Create/Edit cân giữa, author thật, nút xanh | PASS — widget tests 360/393/430dp × scale 1/1.5/2; Android đo tâm tiêu đề. |
| Dùng chung composer/media, màu và spacing | PASS — hai wrapper dùng cùng PostComposer; ảnh Android dưới đây. |
| Một ảnh thật, preview, thay/gỡ đúng API | PASS — Android Gallery → upload → create/update, GET xác nhận URL mới và removeImage. |
| Validation, busy, chặn gửi trùng, retry giữ nội dung/ảnh | PASS — widget tests kiểm số lần submit, giữ local/remote preview và nội dung khi lỗi. |
| Back/system Back bảo vệ thay đổi; untouched/success không hỏi | PASS — PopScope tests, ảnh discard Android. |
| Feed/Profile/Post Detail cập nhật sau lưu | PASS — lưu từ cả ba màn trên Android; nội dung mới xuất hiện khi quay về và GET API khớp. |
| Bàn phím, SafeArea, 360/393/430dp | PASS — ảnh Android ở cả ba kích thước, bàn phím thật; widget tests scale 1/1.5/2 không overflow. |
| Format/analyze/tests | PASS việc chạy kiểm tra; 377 tests + 28 D6 sau sửa overlay đạt. Analyzer còn 6 infos cũ, không errors/warnings. |
| Không mở rộng D6A/D6B hoặc sửa integration | PASS — đối chiếu hash 410 file lib/backend có sẵn ngoài hai screen: 0 thay đổi. |

Dialog dùng đúng nội dung “Bỏ thay đổi?” / “Nội dung bạn vừa nhập chưa được lưu. Bạn có chắc muốn thoát?” / “Tiếp tục chỉnh sửa” / “Bỏ thay đổi”. Account switch không hiển thị draft của phiên trước; edit của tác giả khác bị chặn. Backend vẫn quyết định quyền.

## Kiểm thử

Lệnh từ `mobile/`:

```text
dart format lib/features/posts/presentation/screens/create_post_screen.dart lib/features/posts/presentation/screens/edit_post_screen.dart lib/features/posts/presentation/widgets/post_composer.dart test/d6_post_composer_test.dart
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub test/d6_post_composer_test.dart --reporter expanded
```

Format đã chạy trên cả 4 file Dart. Analyzer: 0 errors, 0 warnings, 6 infos có sẵn ngoài D6 (`report_modal_bottom_sheet.dart`, `post_controller_test.dart`); lệnh trả nonzero vì infos, không ghi nhận analyzer sạch. Toàn bộ suite PASS 377/377. Sau sửa theme overlay, chạy lại bộ D6 PASS 28/28 với AppTheme.lightTheme thật, kiểm thêm màu dialog/bottom sheet để tránh kế thừa mint từ màn cha.

QA dùng emulator Medium_Phone_API_37.0, DPR 3/density 480; mỗi viewport cố định trước khi mở Flutter, khôi phục kích thước/density/IME khi kết thúc. APK QA dùng package `.benchmark`, API 18080 và database test riêng hiện có của Task 20. Nội dung bài D6 được nhập/chọn ảnh qua app, không seed bài để chụp. Chỉ bài mới của lượt D6 được sửa/xóa khi kiểm thử; không sửa dữ liệu backend chính 8888.

API thật đã xác nhận: create với ảnh và location; sửa text giữ imageUrl/location; chọn lại ảnh tạo URL khác; gỡ ảnh trả null; thêm ảnh lại. Kiểm tra lưu thất bại dùng phản hồi 404 thật sau khi xóa đúng bài QA mới trong lúc form đang mở, không giả endpoint/trạng thái thành công.

Các lượt Android đều PASS: [API + Feed/Profile/Detail 360](assets/d6/checks-360.json), [giao diện 360 sau sửa theme](assets/d6/checks-visual-360.json), [393](assets/d6/checks-393.json), [430 + lỗi lưu thật](assets/d6/checks-430.json). Bài QA mới đã được xóa đúng trong ca lỗi 404 cuối. Backend chính và QA đều health UP/HTTP 200: [kết quả](assets/d6/backend-health.json).

APK thường đã build thành công và cài trên emulator bằng `adb install -r`, giữ dữ liệu app. Lệnh build:

```text
flutter build apk --debug --no-pub --target-platform=android-x64 --target=lib/main.dart --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1
```

Artifact: `mobile/build/app/outputs/flutter-apk/app-debug.apk` (74,725,147 bytes), dành cho emulator x86_64. Đã xác nhận package thường `vn.cirvia.cirvia_mobile` và SHA-256 trên máy/emulator khớp: [bằng chứng](assets/d6/apk-verification.json). Bản QA riêng dùng 18080; bản thường dùng 8888, không chứa driver QA. Không tạo thêm bản sao APK để tránh hết dung lượng đĩa.

## Ảnh Android thực tế

Ảnh chụp chưa qua dựng UI; tên Performance A là tài khoản QA thật có sẵn trong môi trường test riêng.

| Trạng thái | 360dp | 393dp | 430dp |
| --- | --- | --- | --- |
| Create | [Ảnh](assets/d6/create-360.png) | [Ảnh](assets/d6/create-393.png) | [Ảnh](assets/d6/create-430.png) |
| Create preview | [Ảnh](assets/d6/create-preview-360.png) | [Ảnh](assets/d6/create-preview-393.png) | [Ảnh](assets/d6/create-preview-430.png) |
| Create keyboard | [Ảnh](assets/d6/create-keyboard-360.png) | [Ảnh](assets/d6/create-keyboard-393.png) | [Ảnh](assets/d6/create-keyboard-430.png) |
| Create validation | [Ảnh](assets/d6/create-validation-360.png) | [Ảnh](assets/d6/create-validation-393.png) | [Ảnh](assets/d6/create-validation-430.png) |
| Create discard | [Ảnh](assets/d6/create-unsaved-360.png) | [Ảnh](assets/d6/create-unsaved-393.png) | [Ảnh](assets/d6/create-unsaved-430.png) |
| Edit / ảnh API | [Ảnh](assets/d6/edit-360.png) | [Ảnh](assets/d6/edit-393.png) | [Ảnh](assets/d6/edit-430.png) |
| Edit keyboard | [Ảnh](assets/d6/edit-keyboard-360.png) | [Ảnh](assets/d6/edit-keyboard-393.png) | [Ảnh](assets/d6/edit-keyboard-430.png) |
| Edit validation | [Ảnh](assets/d6/edit-validation-360.png) | [Ảnh](assets/d6/edit-validation-393.png) | [Ảnh](assets/d6/edit-validation-430.png) |
| Edit discard | [Ảnh](assets/d6/edit-unsaved-360.png) | [Ảnh](assets/d6/edit-unsaved-393.png) | [Ảnh](assets/d6/edit-unsaved-430.png) |

Ảnh bổ sung: [thay ảnh](assets/d6/edit-replacement-preview-360.png), [gỡ ảnh](assets/d6/edit-remove-image-360.png), [lỗi server giữ draft](assets/d6/edit-server-error-430.png), [bỏ thay đổi sau lỗi](assets/d6/edit-error-unsaved-430.png), [quay về Profile](assets/d6/profile-return-360.png), [quay về Detail](assets/d6/detail-return-360.png).

## Diff và giới hạn

Delta D6 so với bản working tree trước task: Create +6/−525 dòng; Edit +11/−513 dòng; thêm composer 603 dòng và test 366 dòng; thêm ADR/báo cáo/ảnh. Repo có nhiều thay đổi các task trước chưa commit, nên không gộp chúng vào số liệu D6 và không reset/stage chúng. `git diff --check` hai screen không có lỗi whitespace.

Không thấy overflow trong các trường hợp đã kiểm tra. Không thêm lưu draft xuống đĩa hoặc khôi phục sau process death vì kiến trúc cũ chưa hỗ trợ; state vẫn ở trong Flutter Activity khi bàn phím/resize. Chưa kiểm thử riêng xoay thiết bị thật, Camera và từng định dạng JPEG/WebP; Android Gallery PNG đã thử qua upload thật. 6 analyzer infos cũ còn giữ nguyên. D6A nhiều ảnh và D6B video chưa triển khai.

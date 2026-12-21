# D6A — Multiple Images / Swipe Carousel

Phạm vi D6A đã được người dùng duyệt cùng V12; không D6B/video hoặc D7. Triển khai giữ nguyên backend Spring REST, MySQL/Flyway và Flutter/controller/repository.

## Kết quả hiện tại

| Tiêu chí | Trạng thái / bằng chứng |
| --- | --- |
| Bài text-only và một ảnh cũ vẫn đọc được | PASS — DTO fallback, backend compatibility tests, API thật 0/1 ảnh. |
| Composer chọn 1–5 ảnh, từ chối ảnh thứ sáu, không cắt ngầm danh sách | PASS — 22 tests D6A; Android chọn 5 ảnh thật; server trả 400 cho 6 ảnh. |
| Thumbnail, gỡ từng ảnh, `+` chỉ khi còn chỗ, giữ thứ tự | PASS widget tests và Android thực. |
| Sửa giữ ID ảnh cũ, thêm/gỡ/sắp xếp và lưu thật | PASS backend tests, native thêm/gỡ và native reorder 430dp: `[8,9,10,11,12]` → `[9,8,10,11,12]` đọc lại qua API. |
| Feed/Detail có 1/N, N dots, swipe, chiều cao ổn định | PASS native 360/393/430dp. Không có nút mũi tên điều hướng. |
| My Profile / Public Profile / Saved dùng cùng widget và đúng media | PASS native 360dp, gồm Public Profile nhìn từ tài khoản B; backend DTO không lộ email. |
| Fullscreen swipe, close/back giữ index/scroll | PASS native; pinch PASS widget test và người dùng xác nhận thao tác thành công. Chưa có ảnh zoom native độc lập hợp lệ. |
| D5 title động căn giữa và comments inline | PASS native + hồi quy D5; không thêm Comments route. |
| Loading, chống double submit, draft/error/retry | PASS tests; lỗi upload thực giữ 5 ảnh và text; cleanup metadata về 0. Native 404 ở 430dp giữ đủ 5 ảnh và nội dung. |
| Ownership, sai nội dung/MIME, giới hạn file, rollback/partial failure | PASS backend/API tests; kiểm tra session trước IO bất đồng bộ, không upload ảnh A bằng phiên B. |
| V12/MySQL và tương thích dữ liệu | PASS migration test trên DB QA riêng; không backfill hoặc sửa cột cũ. |
| Backend dev chính | Đã ở V12 lúc preflight; backup trạng thái V12 đã tạo. Người dùng đã Rerun IntelliJ sau bản cleanup cuối; health UP đã kiểm tra lại. |
| Không video / không đổi Like/Comment/Save/Share / không fake production data | PASS source scope + hồi quy. |

Hai gesture trong `checks-360.json` và reorder trong `checks-430.json` của các lượt automation đầu chưa đạt; không đổi các file đó thành PASS. Người dùng xác nhận “Đã sắp xếp, lưu và zoom được”. Đối chiếu bài QA 124 sau xác nhận vẫn có thứ tự ID `[1,2,3,4,7]`; ảnh chụp lúc đó là màn đăng nhập, không phải viewer zoom. Sau đó kiểm tra độc lập reorder trên bài QA 127 đã đạt: gesture giữ bước di chuyển đầu dưới ngưỡng cuộn Android, đọc API trước/sau ra đúng thứ tự và giữ ID. [Kết quả thực](assets/d6a/gesture-checks-430.json). Không sửa code production để phục vụ automation. Pinch vẫn ghi rõ nguồn xác minh là widget test và phản hồi của người dùng.

## File thay đổi / diff

Danh sách chi tiết: [46 tệp code, test, migration và README](assets/d6a/changed-source-files.json), so với snapshot trước khi chỉnh code D6A (không gộp các task cũ chưa commit).

| Vùng | Thay đổi chính |
| --- | --- |
| Backend posts | Thêm PostMedia/PostMediaDto/repository/service/reference service; sửa Create/Update/PostResponse DTO, PostService và lock/query theo bài. PublicPostResponseDto thêm media. |
| Backend media/users | Metadata MediaUpload, repository, cleanup có ownership/reference lock, lease cleanup theo chủ sở hữu; MediaStorageService giữ decoder/limit và rollback file mới. AvatarReferenceService/UserRepository kiểm tra tham chiếu. |
| Backend config | WebConfig dùng chung `app.media.upload-dir` với storage; mặc định vẫn `uploads`. Không đổi Security/JWT. |
| Database | V12 active và bản đề xuất byte-identical: chỉ thêm media_uploads + post_media. |
| Flutter data/domain | PostDto/mapper/PostModel thêm ordered image URLs và fallback legacy; PostImageInput giữ local/remote theo thứ tự; repository gửi imageUrls và cleanup. |
| Flutter controller/UI | PostController upload tuần tự/progress/cleanup; PostComposer thumbnail reorder; PostMediaCarousel + fullscreen qua PostCardWidget dùng chung cả năm màn. |
| Flutter core | ApiClient nhận filename multipart tùy chọn, có thể giải quyết bất đồng bộ sau khi chốt session. Không đổi auth rule, timeout hoặc endpoint cũ. |
| Tests/docs | Thêm tests D6A/multipart/backend/migration; cập nhật 4 backend fixtures sang upload PNG thật thay URL không tồn tại; D6/FakePostRepository tests nhận hợp đồng mới; ADR, OpenAPI, Architecture và README liên quan. |

Incremental PostCard: +10/−69 dòng; PostComposer: +220/−42 dòng. Reuse CommunityPage/CommunityTheme, ProfileAvatar, PostCard, PostInteractionBar, BookmarkButton, D5 inline discussion, existing ImagePicker/PageView/InteractiveViewer. Không thêm dependency, không sửa pubspec/lockfile/CI/guard/router hoặc triển khai task kế tiếp.

## API / schema

Chi tiết đã duyệt: [ADR 0023](../decisions/0023-d6a-multiple-images-proposal.md), [V12 active](../../../backend/src/main/resources/db/migration/V12__post_multiple_images.sql), [OpenAPI](../../contracts/openapi.yaml).

- Giữ POST `/api/v1/media/upload` multipart `file` → `{url}` và mọi route posts hiện có; thêm DELETE `/api/v1/media/uploads/{storageKey}` cho upload mới chưa được dùng, thuộc chủ sở hữu.
- POST/PATCH posts thêm optional `imageUrls`, tối đa 5 URL không trùng, thứ tự mảng là thứ tự hiển thị. PATCH thiếu trường giữ ảnh; `[]` xóa mọi ảnh; không kết hợp với non-null imageUrl/removeImage=true.
- Response thêm `media: [{id,type,url,sortOrder}]`; giữ imageUrl ảnh bìa cho client cũ. Bài legacy chưa có row có id=null trong fallback, không tạo ID giả.
- Client legacy sửa text giữ mọi ảnh; thay imageUrl chỉ thay cover, removeImage chỉ bỏ cover, giữ ảnh sau mà client cũ không thấy.
- Giữ ảnh JPEG/PNG/WebP, tối đa 5 MiB/ảnh, 20 MP, kiểm decode phía server. Không lưu BLOB hoặc đổi provider local đang dùng.
- V12 thêm hai bảng, FK/index/order; không ALTER/DROP cột cũ, không reseed/truncate/backfill. Reorder có lock, dùng slot tạm trong transaction và giữ ID các ảnh được giữ.
- Cleanup ngay các upload mới đã biết khi upload/save lỗi; kiểm tra tham chiếu posts/post_media/avatar trước xóa. Upload mất phản hồi/hết phiên có metadata; lần upload tiếp theo của cùng chủ sở hữu thử dọn tối đa 5 ảnh chưa dùng quá 24 giờ. Không quét thư mục, không có job xóa toàn hệ thống; cleanup này có thể chờ đến lần upload tiếp theo.

Rollback không drop dữ liệu: giữ V12/Flyway history và metadata, binary cũ đọc cover image_url. Nên khóa ghi trong cửa sổ rollback; nếu binary cũ đã ghi ảnh, phải đánh giá/reconcile metadata trước nâng lại. Không tự phục hồi backup làm mất các ghi mới. Backup dev trong lượt này là **sau V12** vì database đã được migrate trước preflight.

## Kiểm thử đã chạy

| Lệnh / nhóm | Kết quả thực |
| --- | --- |
| `dart format` các file Dart đổi | Đã chạy; lượt cuối không có thay đổi format. |
| `flutter analyze --no-pub` | 0 errors, 0 warnings, 6 infos cũ ngoài D6A (report modal + const trong test cũ); exit nonzero do infos. |
| `flutter test --no-pub --concurrency=2 --reporter expanded` | 399 PASS trước bổ sung kiểm tra filename/session cuối. |
| D6A widget/controller suite sau viewer/reorder cuối | 22 PASS. |
| Multipart filename + auth_session suite sau fix cuối | 29 PASS, gồm 6 cases filename và 23 cases auth/session. |
| Maven offline `package`, suite đầy đủ | 128 PASS / 6 skipped theo môi trường, không failures/errors. |
| Maven targeted sau lease cleanup cuối | 13 PASS (multiple images 7, storage failure 2, avatar 3, community E2E 1). |
| MySQL V12 migration test | PASS riêng trước E2E: V11 → V12, hash dữ liệu legacy không đổi, hai bảng media không seed/backfill. |
| Android E2E với Spring/MySQL thật | Đã lưu bài 5 ảnh, thêm/gỡ/reorder giữ ID, API 0/1/6, Feed/Profile/Public/Saved/Detail, swipe/back và 404 giữ draft. Pinch: widget test + xác nhận người dùng, không có ảnh zoom native độc lập. |
| Native 393dp | PASS — Feed 1/5, 2/5, 5/5; viewer 2/5 → 3/5 → back giữ scroll/index; Detail đúng author/title và chiều cao. Hai lượt trước lỗi picker/điều hướng được giữ riêng trong `attempt-1-picker-393.json`, `attempt-2-393.json`. |
| Native 430dp | PASS bố cục/swipe/viewer/back/Detail/404 giữ draft. Reorder lượt đầu FAIL được bảo toàn trong `checks-430.json`; lượt gesture riêng PASS, API lưu `[9,8,10,11,12]`. Không gộp hoặc viết lại kết quả thất bại trước. |
| APK thường | PASS — `flutter build apk --debug --no-pub --target-platform=android-x64 --target=lib/main.dart --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1`, exit 0; cài package `vn.cirvia.cirvia_mobile`, SHA256 trên emulator trùng APK build. [Bằng chứng](assets/d6a/normal-apk-verification.json). |
| `git diff --check` theo danh sách source D6A | PASS. Kiểm tra toàn working tree còn blank line cuối `project/prompts/MOBILE-UI.md` có sẵn ngoài phạm vi; không chỉnh tệp đó. |

Maven: dùng Maven 3.9.9 có sẵn và JDK 17, `-o`, heap hạn chế; không clean/pub get, không nâng dependency. Các tests dùng mock fixture chỉ nằm trong test; ảnh native được chọn qua Gallery và bài được lưu qua app/API thật trên DB QA đã tách riêng, không seed bài SQL để chụp.

## Visual QA

| Trạng thái | Bằng chứng |
| --- | --- |
| Trước D6A: composer một ảnh | [D6 thực tế](assets/d6/create-preview-360.png) |
| Create 5 ảnh / keyboard 360dp | [Preview](assets/d6a/create-five-previews-360.png), [keyboard](assets/d6a/composer-keyboard-360.png) |
| Edit 5 ảnh 360dp | [Edit](assets/d6a/edit-five-previews-360.png) |
| Feed index 1/5, 2/5, 5/5 | [1/5](assets/d6a/feed-1of5-360.png), [2/5](assets/d6a/feed-2of5-360.png), [5/5](assets/d6a/feed-5of5-360.png) |
| Profile / Saved / Public Profile | [Profile](assets/d6a/profile-2of5-360.png), [Saved](assets/d6a/saved-2of5-360.png), [Public](assets/d6a/public-profile-2of5-360.png) |
| D5 Detail / viewer | [Detail](assets/d6a/detail-2of5-360.png), [viewer](assets/d6a/viewer-2of5-360.png), [back](assets/d6a/viewer-return-3of5-360.png) |
| Lỗi upload giữ draft | [Lỗi thực trước fix filename](assets/d6a/partial-upload-error-retains-five-360.png) |
| 393dp: Edit / Feed / viewer / Detail | [Edit 5 ảnh](assets/d6a/edit-five-previews-393.png), [Feed 1/5](assets/d6a/feed-1of5-393.png), [2/5](assets/d6a/feed-2of5-393.png), [viewer 3/5](assets/d6a/viewer-3of5-393.png), [Detail](assets/d6a/detail-2of5-393.png). |
| 430dp: Edit / Feed / viewer / Detail | [Edit](assets/d6a/edit-five-previews-430.png), [Feed 1/5](assets/d6a/feed-1of5-430.png), [2/5](assets/d6a/feed-2of5-430.png), [viewer](assets/d6a/viewer-3of5-430.png), [Detail](assets/d6a/detail-2of5-430.png). |
| Reorder thật / lỗi 404 giữ draft 430dp | [Đã đổi thứ tự](assets/d6a/gesture-reorder-430.png), [ID lưu thật](assets/d6a/gesture-checks-430.json), [404 giữ 5 ảnh và text](assets/d6a/edit-real-error-retains-five-430.png). |

Ảnh đính kèm dùng các tệp branding/reference/D6 screenshot có sẵn, được sao chép nguyên byte vào Gallery: [nguồn và hash](assets/d6a/selected-image-sources.json). Một ảnh thử là mockup đã cung cấp, có mũi tên/chữ Video nằm sẵn trong pixel của ảnh; đó không phải control do carousel sinh ra. Widget thực không có nút previous/next, kể cả fullscreen. Tham chiếu hình học/màu giữ D6; 5 thumbnail cuộn ngang, `+` ẩn ở 5, không quảng bá video.

## Bàn giao và giới hạn bằng chứng

- Reorder đã đối chiếu độc lập native/API thành công; pinch đã được người dùng báo thành công và widget test đạt. Không sửa kết quả automation 360/430 cũ thành PASS. File mang tên `manual-viewer-zoom-430.png` thực tế là màn đăng nhập, không phải bằng chứng zoom. Tương tự `composer-keyboard-393.png` bị lệch sang Feed nên không dùng làm bằng chứng bàn phím; keyboard 360 và tests các width vẫn có riêng.
- Đã có ảnh thật 360/393/430dp, ca 404 giữ draft, APK thường trỏ 8888 được cài và xác minh hash. Emulator được trả về 1280×2856, density 480, mở lại package thường. Không có lỗi UI overflow đã xác nhận trong các lượt đạt; kiểm thử trên điện thoại vật lý chưa thực hiện.
- Backend QA do agent khởi chạy trên 18081 đã dừng sau kiểm thử để trả RAM. Giữ nguyên schema QA và ảnh/evidence để đối chiếu; backend IntelliJ chính 8888 vẫn UP. Không tự chạy thêm backend trên cổng chính.
- Backend chính trả health UP. Hash posts khác snapshot đầu lượt: hiện có 6 rows, snapshot đầu lượt có 5; bài mới ID 6 có một media. Không kết luận DB chính giữ nguyên toàn bộ khi có thao tác của người dùng trong thời gian kiểm thử. Lượt đối chiếu chỉ đọc và QA automation dùng schema/cổng riêng. [Quan sát](assets/d6a/main-posts-verification.json).
- Không bổ sung draft disk/process-death restoration hoặc cam kết exactly-once khi mất phản hồi; giữ bảo vệ session và cảnh báo kết quả không chắc chắn.
- Helper D6A ban đầu ghi nhầm file checks của báo cáo D6. Lỗi được bảo toàn ở `attempt-1-failure-360.json`, D6 có đính chính. Bộ duyệt tự động từ chối ghi lại JSON D6 thành PASS; file PASS gốc chưa khôi phục, không dùng file bị ghi nhầm để đánh giá D6.

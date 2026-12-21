# D5 — Saved Posts và Post Detail hợp nhất

Ngày kiểm tra: 16/11/2026. Chỉ D5; không bắt đầu D6.

## Kết quả thiết kế và tích hợp

- Tiêu đề `Bài viết của <tác giả thật>` lấy từ PostModel/detail API, 16sp semibold; leading/actions cùng 56dp, `centerTitle: true`, một dòng ellipsis. Không dùng tên người xem thay tên tác giả. Tên trống hoặc bài không truy cập được dùng `Bài viết`.
- Một Post Detail dùng lại PostCard D1, bình luận ngay dưới action bar và một composer cố định trên keyboard/SafeArea. Giữ thứ tự Thích → Bình luận → Lưu → Chia sẻ, ảnh và dữ liệu thật.
- Feed, My/Public Profile và Đã lưu chuyển comment tap sang Post Detail với anchor bình luận. Nút Bình luận trong Detail chỉ cuộn tại chỗ. `/comments` cũ là alias tương thích, không còn mở CommentsScreen; widget/composer cũ đã xóa.
- API hiện có thực sự hỗ trợ reply một cấp. GET `/posts/{id}/comments` trả danh sách đầy đủ gồm `parentCommentId`; UI nhóm một lượt, tính N từ các bản ghi thật và giữ thread mở khi refresh. Không gọi N+1, không thêm API/count giả. Reply-to-reply vẫn gửi ID reply được chọn để server kiểm tra block trước khi flatten; không tự thay bằng root ID ở client.
- Đã lưu tiếp tục ở tab riêng tư trong My Profile, dùng SavedPostsController/BookmarkButton hiện có; thêm empty state và skeleton theo D1–D4. Không tạo màn trùng.
- Đã sửa lỗi phát hiện bằng QA native: thêm reply context không dựng lại TextField; giữ focus/draft và kết nối bàn phím. Viền focus explicit Electric Blue. Không hiển thị comment-like/emoji chưa được backend hỗ trợ. Share giữ thông báo chưa hỗ trợ vốn có của D1.
- Bài đã bị server từ chối hoặc tác giả đã chặn không được hiện lại từ cache khi resume/refresh lỗi; chỉ bỏ trạng thái từ chối sau khi đọc lại thành công. Guard chỉ dùng trạng thái controller hiện có, không thay quyền backend.

Tái sử dụng `PostCardWidget`, `PostInteractionBar`, `BookmarkButton`, `CommunityPage`, `CommunityTheme`, `CommunityListState`, `AuthorIdentity`, `ProfileAvatar`, `DateFormatter` và controller/repository được inject. Không đổi backend, schema, Flyway, DTO/model, repository, controller, JWT/auth, dependency hoặc lockfile. Thay router tối thiểu được D5 §4 yêu cầu; không đổi guard. Xem [ADR 0021](../decisions/0021-d5-unified-post-discussion.md).

## File thay đổi

| File | Lý do |
|---|---|
| `mobile/lib/features/posts/presentation/screens/post_detail_screen.dart` | Tiêu đề động/căn giữa, tái sử dụng PostCard, chứa discussion, đồng bộ count từ server, refresh khi quay lại. |
| `mobile/lib/features/comments/presentation/widgets/inline_post_discussion.dart` | Inline comments/threads, một composer, draft/focus/busy/error/retry, delete/report có sẵn. |
| `mobile/lib/features/comments/presentation/screens/comments_screen.dart` | Xóa UI standalone/composer trùng sau khi cập nhật callsites. |
| `mobile/lib/features/posts/presentation/widgets/post_card_widget.dart` | Cho phép `onPostTap: null` trong Detail; không gắn nút giả hoặc mở lại chính trang. |
| `mobile/lib/features/posts/presentation/widgets/saved_posts_panel.dart` | Empty/skeleton/error theo palette xanh, giữ dữ liệu/phân trang hiện có. |
| `mobile/lib/features/feed/presentation/screens/feed_screen.dart` | Bình luận → Detail tại anchor. |
| `mobile/lib/features/profile/presentation/screens/profile_screen.dart` | Cùng entry point cho My/Public/Saved, refresh sau khi quay lại. |
| `mobile/lib/app/router/app_router.dart` | Nhận PostModel cũ hoặc named record presentation; alias `/comments` vào Detail. |
| `mobile/test/d5_post_detail_test.dart` | Tiêu đề/ellipsis ở 9 tổ hợp width/scale, anchor, thread/count, composer/keyboard/error, giữ input state khi reply. |
| `mobile/test/user_blocking_test.dart` | Chạy kiểm tra reply target/block trên Detail hợp nhất, giữ khẳng định ID reply thật. |
| `mobile/test/saved_posts_test.dart` | Cập nhật đúng copy empty state; giữ kiểm tra Saved riêng tư và statistics D2. |

Thêm ADR, báo cáo, ảnh/checks bên dưới. Helpers/logs/APK nằm trong `mobile/build/d5-tools` hoặc `mobile/build` bị gitignore; không đưa credential vào source/log/report.

## Kiểm thử thực chạy

Từ `mobile`:

```powershell
dart format <các file Dart D5 đã sửa>
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub test/d5_post_detail_test.dart test/user_blocking_test.dart --reporter expanded
```

- Full suite cuối: **349 PASS**. Kiểm tra tập trung D5/privacy: **31 PASS**, gồm giữ cùng TextField state/draft qua thêm/xóa reply context và không hiện lại cache sau 404 rồi mất mạng. Sau sửa ngoặc thuần linter, privacy regression chạy lại **1 PASS**; không rebuild chỉ vì định dạng. Không cộng các lượt trùng nhau thành một tổng.
- Analyzer cuối: **0 errors, 0 warnings, 11 infos cũ ngoài D5**; exit 1 do infos. Xóa CommentsScreen/Detail trùng cũng loại các infos cũ trong hai file này.
- Build QA và bản chính Android x64 debug `--no-pub` thành công. Build lại QA có lý do cụ thể là lỗi focus phát hiện trên emulator; bản chính bao gồm guard cache bị từ chối đã kiểm bằng unit test. Không clean/pub get/reboot AVD. Lượt ảnh QA kiểm luồng thành công; guard bổ sung không đổi giao diện của các ảnh đó.
- Logs: `mobile/build/d5-tools/{all-tests-final,privacy-final,final-style-check,analyze-final,qa-build-final,normal-build}.log`.

QA Android dùng hai tài khoản có sẵn trên backend test 18080/MySQL test 3308. Chọn bài có sẵn từ API; bình luận/replies được gửi từ app và xác nhận bằng GET thật. Tên dài được lưu tạm qua API hồ sơ của chính tài khoản QA, rồi khôi phục; không hardcode tên/count/state trong app và không chỉnh tài khoản sản xuất. Sau các ảnh cuối, thread D5 được xóa bằng API tác giả và bookmark trả về trạng thái ban đầu. Các bản ghi có sẵn được giữ.

## Ảnh Android thực tế

Emulator API 37, DPR 3/density 480; widths được kiểm tra qua vị trí tiêu đề Flutter. Ảnh giữ nguyên, không thay count/nội dung để minh họa. Đối chiếu prompt D5 revised, ghi chú `mobile/assets/branding/comment.html` và D1–D4; yêu cầu tiêu đề mới có ưu tiên cao hơn cấu trúc cũ. Nội dung stress dài từ dữ liệu QA có sẵn khiến card cao hơn ví dụ thiết kế; không cắt nội dung để làm đẹp ảnh.

| Trạng thái | 360dp | 393dp | 430dp |
|---|---|---|---|
| Post Detail | [Ảnh](assets/d5/detail-360.png) | [Ảnh](assets/d5/detail-393.png) | [Ảnh](assets/d5/detail-430.png) |
| Inline comments | [Ảnh](assets/d5/inline-comments-360.png) | [Ảnh](assets/d5/inline-comments-393.png) | [Ảnh](assets/d5/inline-comments-430.png) |
| Thread mở | [Ảnh](assets/d5/thread-expanded-360.png) | [Ảnh](assets/d5/thread-expanded-393.png) | [Ảnh](assets/d5/thread-expanded-430.png) |
| Đã lưu | [Ảnh](assets/d5/saved-posts-360.png) | [Ảnh](assets/d5/saved-posts-393.png) | [Ảnh](assets/d5/saved-posts-430.png) |

Thêm: [tác giả tên dài](assets/d5/detail-long-author-360.png), [thread thu gọn](assets/d5/thread-collapsed-360.png), [composer + bàn phím Android](assets/d5/composer-keyboard-360.png), [Saved trống của B](assets/d5/saved-empty-B-360.png), [cùng bài khi B đăng nhập](assets/d5/detail-other-account-360.png). Metadata viewport và `checks-360/393/430.json` nằm cùng thư mục.

Entry points bổ sung: [Public Profile](assets/d5/detail-from-public-profile-430.png), [My Profile](assets/d5/detail-from-own-profile-430.png), [anchor từ My Profile](assets/d5/profile-inline-comments-430.png). `checks-profile-430.json` xác nhận title thật, cuộn tại chỗ và Back về Profile đều pass. PostCard giữ radius 18dp của D1 để không đổi thiết kế Feed; comment card radius 14dp.

## Checklist D5

| Tiêu chí | Kết quả |
|---|---|
| Title thật, đúng tác giả, căn giữa toàn màn; tên dài ellipsis không đè Back | PASS — 9 tổ hợp 360/393/430 × scale 1/1.5/2; native thường/tên dài, kiểm tọa độ tâm. |
| Chỉ một màn post/comments, không mở standalone Comments | PASS — callsites production chuyển hết; route cũ chỉ alias; native Feed/Saved. |
| Electric Blue, white/slate, không mint trong phần D5 | PASS — ảnh native; focused border đã sửa explicit blue. |
| PostCard chung và action order thật | PASS — tests + native like/unlike, save/unsave, Share đúng hành vi chưa hỗ trợ. |
| Saved chỉ thuộc tài khoản hiện tại, state cập nhật đúng | PASS — native logout A/login B, B nhận Saved trống của chính B; tests session/bookmark. |
| Mọi comment được hiển thị inline, anchor hoạt động, một composer | PASS — tests vượt 5 comments, Feed/Saved native, không mở trang bình luận riêng. |
| Keyboard/SafeArea/multiline, draft, không submit trùng, error/retry | PASS — native keyboard/reply; widget tests multiline, busy/double-send, lỗi giữ draft và retry. |
| Xem N/Ẩn, replies thật, reply-to-reply một cấp, quyền/block | PASS — API và UI thật; root ID/count xác nhận, privacy test giữ target reply ID. Không cần D5A. |
| Không overflow tại 360/393/430, chữ lớn/tên dài | PASS — tests và ảnh; title có vùng an toàn đối xứng. |
| Không API/DB/auth/backend/dependency mới hoặc dữ liệu mock trong app | PASS — scope audit và mã nguồn. |
| My/Public Profile entry và Back trực tiếp | PASS — native `checks-profile-430.json`, ảnh bổ sung; cùng widget Detail và title model thật. |

Giới hạn: API comments hiện trả toàn bộ danh sách nên D5 thu gọn trong bộ nhớ; chưa có lazy/pagination endpoint riêng. Không thêm comment-like. Network error/skeleton có widget tests, chưa chụp native riêng. Không thử lại SMTP/Gmail vì D5 không đổi auth. Không báo pixel-identical với ảnh có nội dung/count khác.

Diff D5 so với các bản file chụp trước sửa (working tree đã chứa nhiều task cũ, phần lớn file untracked): **11 file Dart, khoảng +966/−1441 dòng**, gồm hai file mới và xóa CommentsScreen 666 dòng. Không nhận toàn bộ diff Git HEAD làm thay đổi của D5, không stage/commit/reset hoặc sửa guard. [Scope audit](assets/d5/scope-check.json): 406 file đối chiếu, chỉ có thay đổi PostCard chung được ghi nhận/cho phép; không có thay đổi ngoài phạm vi, backend source/lockfile/logo giữ nguyên.

## APK và bàn giao

`mobile/build/d5-cirvia-debug.apk` (Android x64/emulator), API `http://10.0.2.2:8888/api/v1`, SHA-256 `206C43CB5D2CEB8703853841632D23AE78BD5552E2D81DD440CBBF05E3E81147`.

Đã cài `adb install -r`, mở MainActivity thành công, xác minh hash APK đang cài khớp artifact và đúng package `vn.cirvia.cirvia_mobile`. Không xóa dữ liệu app. [Handoff](assets/d5/handoff.json) xác nhận backend chính/test đều UP, profile name/comment count/saved state QA đã khôi phục; viewport trả về 1280×2856/density 480, QA app dừng. APK QA tạm được dọn sau khi chụp để đủ dung lượng; ảnh/logs và bản chính được giữ. Dừng ở D5.

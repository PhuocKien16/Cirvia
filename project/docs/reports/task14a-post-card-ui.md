Task 14A — PostCard UI refinement, 14/11/2026

PostCard dùng lại thiết kế Cirvia hiện có: surface trắng, màu mint từ `AppTheme.primaryColor` (#20BFA9), viền nhẹ, góc card 18dp và padding ngang 16dp. Avatar 44dp dùng ảnh thật hoặc fallback của `ProfileAvatar`; tên nổi bật hơn, thời gian nhỏ và xám. Không thêm username hoặc chỉ báo quyền riêng tư.

Văn bản 15sp, line height 1.5, không giới hạn số dòng. Bài chỉ có ảnh không giữ khoảng trống dành cho văn bản. Giữ cách tải URL ảnh, kích thước ảnh 220dp và error fallback hiện có; bo ảnh 14dp, giới hạn nhãn địa điểm dài để tránh tràn. Like/comment count đọc trực tiếp từ post, cùng một hàng màu xám. Bốn thao tác có chiều rộng bằng nhau, chiều cao tối thiểu 56dp, icon 20dp, nhãn tiếng Việt và phản hồi nhấn Material.

Các file triển khai và test:

| File | Thay đổi |
| --- | --- |
| [post_card_widget.dart](../../../mobile/lib/features/posts/presentation/widgets/post_card_widget.dart) | Header, spacing, surface, ảnh, engagement summary; giữ nguyên callbacks và menu |
| [post_interaction_bar.dart](../../../mobile/lib/features/posts/presentation/widgets/post_interaction_bar.dart) | Bốn cột Expanded, cùng component nút; tooltip Share chưa khả dụng |
| [bookmark_button.dart](../../../mobile/lib/features/posts/presentation/widgets/bookmark_button.dart) | Hiện Lưu/Đã lưu, spinner và trạng thái disabled trong cột cố định; giữ nguyên xử lý toggle, session và snackbar lỗi |
| [author_identity.dart](../../../mobile/lib/features/profile/presentation/widgets/author_identity.dart) | Thêm nameStyle tùy chọn; PostCard truyền style riêng, các nơi khác giữ mặc định |
| [post_action_button.dart](../../../mobile/lib/features/posts/presentation/widgets/post_action_button.dart) | Widget mới dùng chung cho cả bốn thao tác, trạng thái active/loading/disabled và tap feedback |
| [post_card_layout_test.dart](../../../mobile/test/post_card_layout_test.dart) | 7 test mới: bố cục, ảnh, callbacks, loading, chống nhấn lưu lặp, lỗi và quyền lưu không khả dụng |

`PostCardWidget` tiếp tục dùng chung cho Home Feed, bài viết Profile và Saved Posts. `PostInteractionBar` tiếp tục dùng ở cả PostCard và Post Detail. Tái sử dụng `AuthorIdentity`, `ProfileAvatar`, `BookmarkButton` và các design token của `AppTheme`; không tạo một PostCard riêng cho Saved Posts. Không sửa source của screen Feed/Profile/Detail, controller, repository, model, router, auth, API, schema, migration, dependency hoặc check script.

Bookmark vẫn đọc `stateFor(post)`, lắng nghe cùng `SavedPostsController`, chờ server acknowledgement và khóa nút bằng `isBusy(post.id)`. Xử lý toggle, lỗi, session, reconcile và chống gửi trùng của Task 14 giữ nguyên. Khi không được lưu, cột Lưu vẫn hiện nhưng disabled, không gửi request. Share giữ nguyên snackbar “Tính năng chia sẻ đang được phát triển”, thêm tooltip “Chia sẻ chưa khả dụng”; không tạo hành vi chia sẻ giả.

Các kiểm tra thực sự đã chạy:

| Kiểm tra | Kết quả |
| --- | --- |
| `flutter test --no-pub test/saved_posts_test.dart` | 13/13 pass |
| `flutter test --no-pub --reporter expanded` | **147/147 pass**, gồm 140 test hiện có và 7 test mới |
| `flutter analyze --no-pub`, trước khi sửa | 0 error, 0 warning, 25 info; exit 1 do lint info |
| `flutter analyze --no-pub`, sau cùng | **0 error, 0 warning, 23 info có sẵn ngoài file thay đổi**; exit 1, chưa phải analyze sạch |
| `dart format` trên 6 file Dart của task | Thành công |
| `flutter run --no-pub -d emulator-5554 --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1` | Gradle assembleDebug, cài APK và chạy app thành công |
| Diff whitespace và đối chiếu hash với workspace đầu task | Các file triển khai không có lỗi whitespace; thay đổi source chỉ nằm trong 5 widget và 1 file test đã liệt kê |

Widget tests dùng Roboto của SDK để đo chữ thực tế. Các ca bố cục chạy ở cả 360dp và 430dp, cỡ chữ 100% và 130%, với bài ngắn, văn bản tiếng Việt dài, tên tác giả dài, bài có ảnh và bài chỉ có ảnh. Kiểm tra bốn tap target bằng nhau và ít nhất 48dp, hai count cùng hàng, ảnh decode thành công và không có layout exception. Các fixture chỉ nằm trong test, không thêm mock data vào app.

Test tương tác kiểm tra Like/unlike và count, điều hướng Bình luận/Detail, menu chỉnh sửa, thông báo Share; kiểm tra hai bookmark cùng post đồng bộ, spinner không làm lệch hàng, nhấn lặp chỉ gửi một lần, lỗi server giữ trạng thái đúng và hiện snackbar. Bộ test Task 14 tiếp tục kiểm tra repository, reconcile, stale responses, đổi tài khoản, block và danh sách Saved Posts.

Ảnh dưới đây chụp trực tiếp bằng Android screencap, PNG nguyên bản, không chỉnh sửa hoặc dựng lại. Dùng cùng emulator và phiên API thật trên cổng 8888, với dữ liệu/tài khoản đã tồn tại; không khởi chạy backend/database khác, không tạo bài hoặc tài khoản để chụp. Density 480 (3x): 1080×2400 tương ứng 360dp, 1290×2400 tương ứng 430dp. Hai ảnh trước được chụp trước khi sửa widget; ảnh sau dùng APK mới và cùng bài viết.

| Màn hình / tình huống | 360dp | 430dp |
| --- | --- | --- |
| Feed trước | [Trước](assets/task14a-post-card/before-feed-360.png) | [Trước](assets/task14a-post-card/before-feed-430.png) |
| Feed sau, bài ngắn, đã thích và đã lưu | [Sau](assets/task14a-post-card/after-feed-360.png) | [Sau](assets/task14a-post-card/after-feed-430.png) |
| Feed với ảnh thật | [Ảnh](assets/task14a-post-card/after-image-360.png) | [Ảnh](assets/task14a-post-card/after-image-430.png) |
| Profile, PostCard có ảnh và avatar thật | [Profile](assets/task14a-post-card/after-profile-360.png) | [Profile](assets/task14a-post-card/after-profile-430.png) |
| Saved Posts, cùng PostCard đã lưu | [Đã lưu](assets/task14a-post-card/after-saved-360.png) | [Đã lưu](assets/task14a-post-card/after-saved-430.png) |
| Post Detail, đã lưu | [Detail](assets/task14a-post-card/after-detail-saved-360.png) | [Detail](assets/task14a-post-card/after-detail-430.png) |

Các thao tác kiểm tra trên app thật: [unlike, count giảm từ 3 xuống 2](assets/task14a-post-card/after-unliked-360.png), thích lại về 3; [điều hướng Bình luận](assets/task14a-post-card/after-comments-360.png); [Share hiện thông báo chưa hỗ trợ](assets/task14a-post-card/after-share-unavailable-360.png); [bỏ lưu tại Feed](assets/task14a-post-card/after-feed-unsaved-360.png) → [Detail đọc trạng thái chưa lưu](assets/task14a-post-card/after-detail-unsaved-360.png) → lưu lại tại Detail → thấy bài trong Saved Posts ở cả hai chiều rộng. Kết thúc đã phục hồi trạng thái thích/lưu ban đầu của bài kiểm tra; thao tác lưu lại cập nhật thời điểm lưu theo hành vi hiện có.

Không phát hiện overflow ở các màn hình và chiều rộng đã kiểm tra. Phiên dữ liệu thật hiện có không chứa bài tiếng Việt dài/tên rất dài để chụp riêng; các trường hợp này được xác minh bằng widget tests. Share tiếp tục chưa được triển khai. Analyze còn 23 lint info ở code cũ; build có cảnh báo tương thích toolchain Gradle/AGP/Kotlin hiện có. Không nâng phiên bản hoặc sửa các vùng ngoài task để xử lý chúng.

Git diff riêng Task 14A được so với bản sao workspace đầu lượt, vì repository đã có nhiều thay đổi Task 07–14 chưa commit. Phần triển khai/test: **6 file Dart, +705/−287 dòng** (4 file sửa, 2 file mới); kèm báo cáo này và **17 PNG**. Các file đã có sẵn nhưng đang untracked, như BookmarkButton/AuthorIdentity/PostInteractionBar, được tính là sửa so với workspace ban đầu. Không tính thay đổi có sẵn vào kết quả Task 14A và không stage/commit/reset các thay đổi đó.

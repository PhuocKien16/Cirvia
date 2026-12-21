# Task 14 — Saved Posts / Bookmark

Ngày 14/11/2026. Source và kiểm thử hoàn tất. Người dùng đã chốt **giữ database chính chưa thay đổi, dùng bản kiểm thử đã xác minh**. V9/backend mới chỉ được xác minh trên database riêng; triển khai chính nằm ngoài phạm vi đã chọn. MariaDB chính cổng 3306 không kết nối được ở preflight.

## Kết quả

- Bookmark trực tiếp ở cuối hàng Thích / Bình luận / Chia sẻ trên Feed, Post Detail và các Profile PostCard đủ quyền. Viền trung tính khi chưa lưu, tô mint khi đã lưu; tooltip tiếng Việt, vùng bấm tối thiểu 48dp, khóa bấm liên tục, chỉ đổi trạng thái sau server xác nhận.
- Một SavedPostsController được inject dùng chung; đồng bộ icon, đọc lại sau refresh/return/resume, xử lý kết quả mạng chưa rõ, loại phản hồi cũ theo session/read order/mutation epoch. Logout xóa cache; phản hồi Feed/Detail của tài khoản cũ không thể quay lại tài khoản mới.
- My Profile giữ cover → avatar chồng mép → tên → bio → ngày tham gia thật → đúng hai thống kê Bài viết/Bạn bè → hai nút Chỉnh sửa hồ sơ/Lời mời kết bạn → tabs Bài viết/Đã lưu → nội dung. Không thêm thống kê thứ ba, không có Bài chưa xóa/Bài công khai. Danh sách Đã lưu dùng PostCard, API pagination, loading/error/retry/empty/load-more thật.
- Tab và dữ liệu Đã lưu chỉ có trên My Profile. Profile người khác tiếp tục bảo vệ friends count/list: không đủ quyền hiện “Chỉ bạn bè”; backend không trả count riêng tư. Không thêm API nhận owner ID cho saves.

```mermaid
flowchart LR
  UI[Feed · Detail · Profile] --> State[Shared SavedPostsController]
  State --> Repo[SavedPostApiRepository]
  Repo --> API[JWT SavedPostController]
  API --> Service[SavedPostService · ordered locks]
  Service --> DB[(MySQL saved_posts)]
```

## Hợp đồng và quyền

| API | Kết quả |
| --- | --- |
| POST /api/v1/posts/{postId}/save | 200 `{postId,isSaved:true,canSave:true}`; idempotent, không đổi saved timestamp khi gọi trùng |
| DELETE /api/v1/posts/{postId}/save | 200 `{postId,isSaved:false,canSave:true}`; absent relation vẫn thành công nếu bài đủ quyền |
| GET /api/v1/posts/saved?page=0&size=10 | Page riêng của JWT viewer, PublicPostResponseDto; saved created_at DESC, relation id DESC |

Page 0–10000, size 1–50; sai tham số trả 400, thiếu/sai JWT trả 401, block trả 403 khi ghi, bài/author không khả dụng trả 404. Literal `/saved` không bị bind sang `/{id}`. Feed/detail/profile DTO thêm `isSaved`, `canSave`; query saved IDs và blocked author IDs theo cả page, không thêm saved query cho từng PostCard. Query likes/comments cũ giữ nguyên, không tuyên bố đã tối ưu toàn bộ N+1 của Posts.

Owner chỉ lấy từ JWT; client userId không được tin cậy. Saved list không trả email tác giả, saver IDs, saved list người khác hoặc public save counter. DB lọc PUBLISHED, deleted_at NULL, author ACTIVE và block hai chiều trước LIMIT/count; không lọc sau phân trang.

Người dùng đã chốt: “khi đã chặn nhau thì sẽ kh thể lưu bài viết hay kết bạn và xem bài viết của nhau”. Vì vậy Task 14 thay ngoại lệ shared-feed cũ của Task 11: Feed loại bài của người bị block, Detail trả 404, Save/Unsave trả 403 ở cả hai chiều. Giữ dữ liệu bài, bình luận, báo cáo và saved references; bỏ chặn không khôi phục kết bạn. Đã cập nhật kỳ vọng test Task 11 theo chính sách mới.

## V9 và database

SQL đầy đủ: [0013-saved-posts.sql](../decisions/0013-saved-posts.sql). Source: [V9__create_saved_posts.sql](../../../backend/src/main/resources/db/migration/V9__create_saved_posts.sql). Hai file có cùng SHA-256 `9C3001DB5C46BA52B6B0E4F573F7189B720D73F999D64744F3E3B79CCB7A6C0A`.

Tạo `saved_posts(id,user_id,post_id,created_at TIMESTAMP(6))`, UNIQUE(user_id,post_id), index(user_id,created_at,id), index(post_id). Hai FK ON DELETE RESTRICT phù hợp soft delete, không cascade nội dung; physical delete user/post có saved reference sẽ bị chặn. Không sửa V1–V8, không backfill hoặc rewrite user/post hiện có.

MySQL 8.4.13 riêng cổng 3308:

- `cirvia_task14_verify_20261114`: database mới cho integration tests, Flyway V1–V9 đều success; Hibernate validate pass; SHOW CREATE xác nhận unique/index/FK/RESTRICT. Test tự tạo fixture accounts/posts trong database này.
- `cirvia_task14_ui_20261114`: bản sao `cirvia_task12a_mysql_20261113`, Flyway nâng V8→V9. Runtime seed-demo=false. Dùng hai account kiểm thử A/B đã có (120/121) và published post 40 đã có; không tạo thêm user/post để chụp ảnh. Source và bản sao đều giữ 122 users, 40 posts, trong đó 35 published. A lưu post 40, B không có saves.
- Database chính: **không áp dụng V9**, không khởi chạy build mới trỏ chính, theo lựa chọn cuối của người dùng ngày 14/11/2026. Nếu có yêu cầu triển khai chính sau này, cần được cho phép riêng, backup và kiểm tra lại V9 còn trống ở Flyway history trước khi chạy.

Writes khóa Users theo ID tăng dần như blocking, kiểm tra block bằng current locking read rồi khóa Post và saved relation; tránh snapshot cũ của MySQL REPEATABLE READ. UNIQUE là bảo vệ cuối, các duplicate/concurrent commands thành công mà không dựa vào catch constraint trong transaction rollback-only.

## Kiểm tra đã chạy

| Kiểm tra | Kết quả thực tế |
| --- | --- |
| `flutter test --no-pub` | **140 pass**, gồm 13 Saved Posts tests mới và regression Profile/actions/privacy/notification/blocking/comments/auth |
| `flutter analyze --no-pub` | **0 error, 0 warning, 25 info còn tồn tại** ở các vùng cũ; exit 1 do lint info, chưa phải analyze sạch |
| `flutter build apk --debug --no-pub --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:18080/api/v1` | Debug APK build thành công; giữ dependency/Gradle/AGP/Kotlin hiện có |
| Maven full suite trên MySQL riêng | **66 pass, 0 failure/error/skip** |
| Maven full suite trên H2 | **63 pass, 3 skip dành riêng MySQL, 0 failure/error** |
| MySQL SavedPostIntegrationTest sau bổ sung validation tham số sai kiểu | **6 pass**, gồm POST path sai kiểu và page/size không hợp lệ trả 400 |
| Maven `package -DskipTests` | JAR build thành công; kết quả tests báo riêng ở trên |
| OpenAPI | SnakeYAML parse pass, không duplicate key, mọi local `$ref` resolve được |
| `scripts/check_structure.ps1` | Architecture scaffold OK |
| Task-only whitespace diff | Pass; global `git diff --check` còn lỗi blank EOF có sẵn tại prompt `project/prompts/MOBILE-UI.md:58`, không sửa input của người dùng |

Maven dùng bản offline 3.9.9 sẵn có. Full H2: `mvn -o -q -l target/task14-h2-full.log test -Dspring.test.mockmvc.print=NONE -Dlogging.level.org.hibernate.SQL=INFO`. MySQL thêm datasource `jdbc:mysql://127.0.0.1:3308/cirvia_task14_verify_20261114`, user root trên engine riêng, driver `com.mysql.cj.jdbc.Driver`, `ddl-auto=validate`, empty dialect override để tự nhận MySQL, `flyway.enabled=true`; không dùng cấu hình database chính.

Backend tests kiểm tra idempotency/timestamp, JWT A/B isolation, forged userId, private DTO, concurrent 4 POST và 4 DELETE đều 200/không duplicate row; ties/pagination/count sau hide/delete/block/suspension; block hai chiều chặn Feed/Detail/Save/friendship; hidden own post không có canSave; missing/invalid JWT, ID/page/size validation; saved-state batch một query/page.

Flutter tests kiểm tra server acknowledgement, rapid taps, stale GET trước/trong mutation, thứ tự read, uncertain network write reconciliation, revoked content, bỏ lưu bài cuối, paging/retry, account switching/in-flight responses, local block invalidation, authenticated repository mapping, hai icon cùng bài đồng bộ, 48dp và không overflow 360/430dp. Profile tests giữ đúng hai statistics và hai nút, friend navigation/privacy, Saved tab chỉ của mình.

## Android và ảnh thật

AVD Medium_Phone_API_37.0 được chạy riêng trên emulator-5556, **read-only**, API loopback 18080/database UI riêng. Density 480 (3x), lần lượt 1080×2400 và 1290×2400 tương ứng 360dp/430dp. Ảnh PNG nguyên bản, không chỉnh sửa. Runtime chứa dữ liệu REST/MySQL thật; test fixtures Flutter chỉ nằm trong mobile/test.

| Tình huống | Bằng chứng |
| --- | --- |
| Profile trước Task 14 | [Ảnh baseline Task 12A, ngày 13/11; tài khoản khác](assets/task12a-profile-ui/after-360.png) |
| Profile sau Task 14, giữ hierarchy và thêm tabs | [360dp](assets/task14-saved-posts/profile-360-posts.png), [430dp](assets/task14-saved-posts/profile-430-saved-header.png) |
| Feed cùng bài chưa lưu → đã lưu | [360dp chưa lưu](assets/task14-saved-posts/feed-360-unsaved.png), [360dp đã lưu](assets/task14-saved-posts/feed-360-saved.png) |
| Saved PostCard với icon mint | [360dp](assets/task14-saved-posts/saved-360-card.png), [430dp](assets/task14-saved-posts/saved-430-card.png) |
| Detail đọc cùng trạng thái và bỏ lưu | [Đã lưu](assets/task14-saved-posts/detail-360-saved.png), [Bỏ lưu](assets/task14-saved-posts/detail-360-unsaved.png) |
| Quay lại sau khi bỏ lưu bài cuối | [Danh sách rỗng](assets/task14-saved-posts/saved-360-empty-after-unsave.png) |
| Force-stop/start app, restore session A và đọc lại DB | [430dp vẫn đã lưu](assets/task14-saved-posts/feed-430-restart-saved.png) |
| Logout A → login B, cùng bài không bị mang trạng thái A | [Feed B chưa lưu](assets/task14-saved-posts/feed-430-account-b-unsaved.png), [Đã lưu B rỗng](assets/task14-saved-posts/saved-430-account-b-empty.png) |
| Public Profile không có Saved, giữ friends-only privacy | [Chỉ bạn bè, không private count](assets/task14-saved-posts/public-430-private-friends-no-saved-tab.png) |

API HTTP chạy thật cũng kiểm tra A save/get, B list rỗng, A unsave thành công. Không có ảnh Feed trước Task 14; ảnh Feed “chưa lưu” ở bảng trên thuộc phiên bản mới. Một số file ảnh cũ của dataset sao chép không có trên máy chủ kiểm thử nên PostCard dùng placeholder sẵn có; không đổi image URL mapping hoặc sửa dữ liệu bài để chụp ảnh.

## Phạm vi và phần còn lại

Không đổi Web Admin, dependencies/lockfiles, auth contract, CI/rules/check scripts hoặc migration đã áp dụng. Giữ các thay đổi Task 07–12A đang có trong workspace, không stage/commit/reset. Hàng tương tác cũ ba action được thay bằng PostInteractionBar dùng chung để có thêm bookmark và vừa chiều rộng nhỏ; không dựng một PostCard trùng lặp cho Saved.

Diff triển khai Task 14 tại thời điểm bàn giao kiểm thử, trước cập nhật ghi nhận lựa chọn phạm vi: **43 file text** (17 thêm, 26 sửa), **+1639/−225 dòng**; cộng báo cáo này và 14 ảnh PNG (~1,98 MB). Số liệu này không gộp các thay đổi Task 07–12A có sẵn trong `git diff` của workspace.

Hoàn tất trong phạm vi source và database kiểm thử đã được người dùng chọn; không còn chờ phê duyệt triển khai chính cho Task 14. Database/backend/app chính giữ nguyên. Backend/API và emulator/MySQL do lượt triển khai khởi động đã được dừng sau xác minh; các database riêng và artifacts được giữ để kiểm tra lại. APK trong mobile/build là bản API kiểm thử cổng 18080. Lượt ghi nhận quyết định này chỉ cập nhật tài liệu, không khởi động dịch vụ hoặc chạy migration.

Danh sách file của Task 14 (so với snapshot đầu lượt, tách khỏi thay đổi có sẵn) được liệt kê dưới đây; cộng báo cáo này và 14 ảnh ở `assets/task14-saved-posts/`.

- modified: [backend/src/main/java/vn/cirvia/blocking/README.md](../../../backend/src/main/java/vn/cirvia/blocking/README.md)
- modified: [backend/src/main/java/vn/cirvia/blocking/repository/UserBlockRepository.java](../../../backend/src/main/java/vn/cirvia/blocking/repository/UserBlockRepository.java)
- modified: [backend/src/main/java/vn/cirvia/blocking/service/BlockPolicyService.java](../../../backend/src/main/java/vn/cirvia/blocking/service/BlockPolicyService.java)
- modified: [backend/src/main/java/vn/cirvia/common/config/SecurityConfig.java](../../../backend/src/main/java/vn/cirvia/common/config/SecurityConfig.java)
- added: [backend/src/main/java/vn/cirvia/posts/controller/SavedPostController.java](../../../backend/src/main/java/vn/cirvia/posts/controller/SavedPostController.java)
- added: [backend/src/main/java/vn/cirvia/posts/dto/BookmarkStateDto.java](../../../backend/src/main/java/vn/cirvia/posts/dto/BookmarkStateDto.java)
- modified: [backend/src/main/java/vn/cirvia/posts/dto/PostResponseDto.java](../../../backend/src/main/java/vn/cirvia/posts/dto/PostResponseDto.java)
- added: [backend/src/main/java/vn/cirvia/posts/entity/SavedPost.java](../../../backend/src/main/java/vn/cirvia/posts/entity/SavedPost.java)
- modified: [backend/src/main/java/vn/cirvia/posts/README.md](../../../backend/src/main/java/vn/cirvia/posts/README.md)
- modified: [backend/src/main/java/vn/cirvia/posts/repository/PostRepository.java](../../../backend/src/main/java/vn/cirvia/posts/repository/PostRepository.java)
- added: [backend/src/main/java/vn/cirvia/posts/repository/SavedPostRepository.java](../../../backend/src/main/java/vn/cirvia/posts/repository/SavedPostRepository.java)
- modified: [backend/src/main/java/vn/cirvia/posts/service/PostService.java](../../../backend/src/main/java/vn/cirvia/posts/service/PostService.java)
- added: [backend/src/main/java/vn/cirvia/posts/service/SavedPostService.java](../../../backend/src/main/java/vn/cirvia/posts/service/SavedPostService.java)
- modified: [backend/src/main/java/vn/cirvia/users/dto/PublicPostResponseDto.java](../../../backend/src/main/java/vn/cirvia/users/dto/PublicPostResponseDto.java)
- modified: [backend/src/main/resources/db/migration/README.md](../../../backend/src/main/resources/db/migration/README.md)
- added: [backend/src/main/resources/db/migration/V9__create_saved_posts.sql](../../../backend/src/main/resources/db/migration/V9__create_saved_posts.sql)
- modified: [backend/src/test/java/vn/cirvia/blocking/UserBlockingIntegrationTest.java](../../../backend/src/test/java/vn/cirvia/blocking/UserBlockingIntegrationTest.java)
- added: [backend/src/test/java/vn/cirvia/posts/SavedPostIntegrationTest.java](../../../backend/src/test/java/vn/cirvia/posts/SavedPostIntegrationTest.java)
- modified: [mobile/lib/app/di/service_locator.dart](../../../mobile/lib/app/di/service_locator.dart)
- modified: [mobile/lib/app/router/app_router.dart](../../../mobile/lib/app/router/app_router.dart)
- modified: [mobile/lib/features/feed/presentation/screens/feed_screen.dart](../../../mobile/lib/features/feed/presentation/screens/feed_screen.dart)
- modified: [mobile/lib/features/posts/data/dto/post_dto.dart](../../../mobile/lib/features/posts/data/dto/post_dto.dart)
- modified: [mobile/lib/features/posts/data/mappers/post_mapper.dart](../../../mobile/lib/features/posts/data/mappers/post_mapper.dart)
- added: [mobile/lib/features/posts/data/repositories/saved_post_api_repository.dart](../../../mobile/lib/features/posts/data/repositories/saved_post_api_repository.dart)
- added: [mobile/lib/features/posts/domain/models/bookmark_state.dart](../../../mobile/lib/features/posts/domain/models/bookmark_state.dart)
- modified: [mobile/lib/features/posts/domain/models/post_model.dart](../../../mobile/lib/features/posts/domain/models/post_model.dart)
- added: [mobile/lib/features/posts/domain/repositories/saved_post_repository.dart](../../../mobile/lib/features/posts/domain/repositories/saved_post_repository.dart)
- modified: [mobile/lib/features/posts/presentation/controllers/post_controller.dart](../../../mobile/lib/features/posts/presentation/controllers/post_controller.dart)
- added: [mobile/lib/features/posts/presentation/controllers/saved_posts_controller.dart](../../../mobile/lib/features/posts/presentation/controllers/saved_posts_controller.dart)
- modified: [mobile/lib/features/posts/presentation/screens/post_detail_screen.dart](../../../mobile/lib/features/posts/presentation/screens/post_detail_screen.dart)
- added: [mobile/lib/features/posts/presentation/widgets/bookmark_button.dart](../../../mobile/lib/features/posts/presentation/widgets/bookmark_button.dart)
- modified: [mobile/lib/features/posts/presentation/widgets/post_card_widget.dart](../../../mobile/lib/features/posts/presentation/widgets/post_card_widget.dart)
- added: [mobile/lib/features/posts/presentation/widgets/post_interaction_bar.dart](../../../mobile/lib/features/posts/presentation/widgets/post_interaction_bar.dart)
- added: [mobile/lib/features/posts/presentation/widgets/saved_posts_panel.dart](../../../mobile/lib/features/posts/presentation/widgets/saved_posts_panel.dart)
- modified: [mobile/lib/features/posts/README.md](../../../mobile/lib/features/posts/README.md)
- modified: [mobile/lib/features/profile/presentation/controllers/profile_controller.dart](../../../mobile/lib/features/profile/presentation/controllers/profile_controller.dart)
- modified: [mobile/lib/features/profile/presentation/screens/profile_screen.dart](../../../mobile/lib/features/profile/presentation/screens/profile_screen.dart)
- modified: [mobile/lib/features/profile/README.md](../../../mobile/lib/features/profile/README.md)
- modified: [mobile/test/profile_layout_test.dart](../../../mobile/test/profile_layout_test.dart)
- added: [mobile/test/saved_posts_test.dart](../../../mobile/test/saved_posts_test.dart)
- modified: [project/contracts/openapi.yaml](../../../project/contracts/openapi.yaml)
- added: [project/docs/decisions/0013-saved-posts.md](../../../project/docs/decisions/0013-saved-posts.md)
- added: [project/docs/decisions/0013-saved-posts.sql](../../../project/docs/decisions/0013-saved-posts.sql)

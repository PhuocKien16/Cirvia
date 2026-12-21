# T31 — Post/Comment reactions và Comment Emoji Picker

Hoàn tất: **20/11/2026**, Asia/Bangkok. Audit, phê duyệt và áp dụng V15: 19/11/2026.

**DONE — source và kiểm thử tự động, tuần tự T31A → T31B → T31C → T31D.** Android build/run/clean, hai emulator và nghiệm thu hình ảnh trên thiết bị chưa chạy theo giới hạn người dùng. Không T32, không commit/push.

| Giai đoạn | Trạng thái | Kết quả |
|---|---|---|
| T31A | DONE | Audit source/contracts/schema, phương án V15/API/legacy Likes, chờ đúng approval gate |
| T31B | DONE | Backend thực, V15 áp dụng sau backup, kiểm quyền/concurrency/tương thích |
| T31C | DONE | State/UI dùng chung Feed, Detail, own/public Profile, Saved và bình luận; 50/50 test giai đoạn |
| T31D | DONE | Emoji picker thực, cursor/draft/IME/grapheme; 43/43 test mục tiêu và full suite cuối 562/562 |

## Phê duyệt và database

**APPROVED AND EXECUTED.** Chủ dự án xác nhận: **“Duyệt V15 và áp dụng sau backup”**. Trạng thái BLOCKED của bản T31A đã được giải quyết bằng phê duyệt này.

- Migration active: backend/src/main/resources/db/migration/V15__post_comment_reactions.sql, đúng từng byte SQL đã review ở ADR 0039. Không sửa V1–V14, repair, outOfOrder hoặc clean database.
- Tạo full backup trên E, khôi phục sang schema mới cirvia_t31_validation_20261119_001, áp dụng V15 và validate. Migrate lần hai thực hiện 0 migration.
- Trước áp dụng database chính đã tạo backup mới, xác minh checksum: .local-backups/t31/cirvia-before-v15-20261119-233041.sql, **87.722 bytes**, SHA-256 **B637451183B9A9C8D3ED354FEDCCA67D7A01EECCEA6BC60EBB6900322237FC3B**. Backup/evidence được Git-ignore, credential tạm đã xóa; không log dump hoặc secret.
- Database chính cirvia chuyển V14 → V15 lúc 23:30 ngày 19/11/2026; Flyway validate V1–V15 thành công. Chỉ một migration được thực hiện.
- Giữ nguyên **26** cặp Like và created_at; fingerprint trước/sau **b08b811d9c3bfe0fd3bfa67cc8aef93b52681667bb627ccee3ec141870a6e4a1**. Row counts mọi bảng cũ giữ nguyên. Cả 26 dòng đọc ra type=LIKE; bảng comment_reactions ban đầu rỗng. Không UPDATE/INSERT backfill hoặc fixture trong DB chính.
- posts.text/comments.text vẫn utf8mb4_unicode_ci, không charset migration. SELECT Unicode round trip và đọc lại bình luận emoji đã persist trên DB cô lập từ JVM mới sau khi tiến trình test kết thúc: PASS.

Schema thêm post_likes.reaction_type DEFAULT LIKE, CHECK đúng bảy loại, index(post_id,reaction_type); thêm comment_reactions với PK(user_id,comment_id), FK users/comments, CHECK và index(comment_id,reaction_type). FK/uniqueness được kiểm trên MariaDB thật. Comments PROPOSED trong SQL là lịch sử review, giữ nguyên để bảo toàn checksum đã áp dụng.

Evidence: .guard/t31/backup-manifest.json, isolated-migration.json, live-migration.json, live-migration.log, schema-final.txt, unicode-persistence.log.

## API và tương thích

Contract active: [reactions.openapi.json](../../contracts/reactions.openapi.json), được root OpenAPI tham chiếu. PUT nhận đúng {"type":"LOVE"}, enum LIKE, LOVE, CARE, HAHA, WOW, SAD, ANGRY; identity chỉ lấy từ principal, từ chối userId/field lạ.

| Method | Endpoint |
|---|---|
| PUT / DELETE | /api/v1/posts/{postId}/reaction |
| GET | /api/v1/posts/{postId}/reactions |
| PUT / DELETE | /api/v1/posts/{postId}/comments/{commentId}/reaction |
| GET | /api/v1/posts/{postId}/comments/{commentId}/reactions |

Sáu operations trên bốn path. Thành công 200 trả totalCount, counts đủ bảy keys, myReaction, likeCount, isLiked. Post/Comment DTO thêm nullable reactionSummary; không thay field cũ. 400 invalid request, 404 target không khả dụng, 409 lỗi cạnh tranh cần re-read; anonymous Posts vẫn 403 theo entrypoint cũ. Summary private/no-store, không có author/content/media/reactor identities.

- Legacy POST/DELETE /posts/{id}/like giữ 200 {liked,likeCount}. POST set LIKE; DELETE chỉ gỡ LIKE, giữ LOVE/etc. likeCount chỉ đếm LIKE, isLiked chỉ đúng khi myReaction=LIKE; totalCount là tổng bảy loại.
- Ví dụ A LIKE + B LOVE: total=2, likeCount=1; B isLiked=false, myReaction=LOVE. Đổi loại update một record, không delete rồi insert; timestamp cũ giữ nguyên. Lặp PUT/DELETE idempotent, không thêm notification/moderation job.
- Blocked legacy POST vẫn 403 như trước. Legacy DELETE trên target không khả dụng vẫn cleanup LIKE của chính actor, trả 200 với count=0; new reaction endpoints trả generic 404 cho hidden/deleted/block/wrong post/root/suspended author.
- Giữ chính sách lịch sử bình luận trên bài bên thứ ba của T11/T14: thread đã được phép xem vẫn tồn tại; comment/root không đủ quyền reaction có reactionSummary=null, không có nút hoạt động. Posts bị block không truy cập qua comment/reaction endpoints. Không đổi chính sách này để vượt test.

## Kiến trúc và UI

Backend giữ controller → service → repository. ReactionService gọi public PostReactionAccessService/CommentReactionAccessService, ordered User locks và target/root locks, READ_COMMITTED, bound-parameter upsert với PK bảo vệ uniqueness. Comments gọi public ReactionSummaryService, không truy cập Likes repository trực tiếp. Aggregate theo batch ≤250 IDs, không query từng card/comment. Không sửa SecurityConfig, auth/session, Friends/Blocks, Notifications, Reports hoặc AI workflows.

Flutter dùng một ReactionController được inject qua ReactionScope. Post/Comment/Profile/Saved API repositories publish response thật qua domain ReactionReadObserver với session/read/mutation stamps; response cũ không ghi đè thao tác/phiên mới. Tap set LIKE/gỡ type đã chọn; long press chọn bảy emoji/nhãn Việt; summary có tổng/top icons và breakdown được re-authorize. Spinner/double-tap guard, chỉ đổi count sau server confirmation; uncertain outcome GET reconcile. Denied target xóa cached count, logout bỏ embedded summary cũ. Không per-card HTTP fetch khi render page bình thường, mock runtime, dependency/lockfile hoặc router mới.

Giữ PostCard/PostInteractionBar bốn cột, Share T30, InlinePostDiscussion một cấp reply và CommunityTheme #2563EB. PostCard thật được kiểm ở 360/430dp, text scale 1/2, không overflow. Legacy callbacks vẫn hoạt động ở composition không có integration scope; runtime app cấp scope/repository thật.

Comment composer dùng UnicodeEmojiPicker/EmojiEditing chung; ChatEmojiPicker T29 giữ API wrapper cũ. Chèn tại cursor, thay selection theo grapheme, giữ newline/draft, dịch composing range ngoài vùng sửa, commit composing overlap an toàn. Backspace không tách surrogate/ZWJ/skin tone/flag/combining mark. Toggle keyboard/picker giữ focus/reply draft. Giữ max=1.000 UTF-16 của API cũ, không đổi schema/validation backend; gửi lỗi giữ draft và retry thật.

## Kiểm thử thực tế

| Nhóm | Kết quả cuối |
|---|---|
| MariaDB restored V15, ReactionIntegrationTest | **12 passed, 0 failure/error/skip**, BUILD SUCCESS |
| H2 regressions: reaction/contract/blocks/comments/posts/saved/reports/Chat REST/WebSocket/media | **68 tests: 67 passed, 1 skipped, 0 failure/error**, BUILD SUCCESS |
| AutomaticModerationIntegrationTest, ModerationVisibilityIntegrationTest, ModerationDisabledApiTest | **15 passed, 0 failure/error/skip**, BUILD SUCCESS |
| Flutter T31C target set | **50 passed** |
| Flutter T31D emoji/reaction/D5/Chat target set | **43 passed** |
| Flutter full unit/widget suite cuối | **562 passed, 0 failures**, All tests passed |
| Flutter analyze --no-pub --no-fatal-infos | **Exit 0**, 0 error/warning, còn 5 info baseline ngoài T31 |
| Fresh JVM JDBC Unicode reload, isolated DB | **PASS**, writes=0 |
| Scope/whitespace/protected build/dependencies/migrations | **PASS**, inventory 1.723 file mobile/build giữ nguyên |

Một H2 skip là test race REPEATABLE READ cũ của UserBlockingIntegrationTest chỉ chạy trên MySQL. New T31 MariaDB concurrency test bốn request đồng thời đã chạy và qua. Chat MP4/ảnh/private media và WebSocket thật trong nhóm hồi quy dùng fixture FFmpeg/ffprobe có sẵn, không skip chúng.

Năm info cũ: bốn deprecated members trong report_modal_bottom_sheet.dart, một prefer_const_constructors tại post_controller_test.dart; không sửa hai file đó. Các lỗi ban đầu về JPA logical-column mapping, legacy cleanup rollback và required argument trong fixture PostCard mới đã sửa. Lượt cuối không còn lỗi; không sửa guard/rule/snapshot để bỏ kiểm tra.

Tests chứng minh one-row set/switch/remove, total không tăng khi đổi, hai actor, retries/concurrency, legacy data/timestamp, comment/root/wrong post, unauth/spoof/invalid type, block/Admin/hidden/delete, unavailable counts, batching, không notify/moderate lại, Unicode commit/reload; Flutter stale/session responses, unknown network outcome, cursor/grapheme/draft/reply/send failure và layout component thật.

Commands tái hiện, dùng SDK/Maven có sẵn:

    powershell -NoProfile -ExecutionPolicy Bypass -File .guard/t31/run-reactions.ps1 -Database mariadb
    powershell -NoProfile -ExecutionPolicy Bypass -File .guard/t31/sync-tests.ps1
    flutter analyze --no-pub --no-fatal-infos .guard/t31/test-project
    Set-Location .guard/t31/test-project
    flutter test --no-pub --reporter expanded

Maven dùng -o, -Dspring.flyway.enabled=false và temp trên E. Nhóm H2 chính dùng -Dtest=ReactionIntegrationTest,ReactionContractTest,UserBlockingIntegrationTest,ChatRestIntegrationTest,ChatWebSocketIntegrationTest,CommentReplyDeleteSecurityTest,PostFlowTest,MultiUserPermissionsConsistencyTest,MultiUserInteractionFlowTest,SavedPostIntegrationTest,ReportSecurityIntegrationTest. Nhóm bổ sung dùng -Dtest=AutomaticModerationIntegrationTest,ModerationVisibilityIntegrationTest,ModerationDisabledApiTest.

Trong phiên gọi Dart executable + flutter_tools.snapshot với đúng arguments Flutter trên để dùng SDK lockfile ngoài sandbox. PUB_CACHE dùng .guard/t29/pub-cache có sẵn, TMP/TEMP/test mirror trong .guard/t31 trên E. Không ghi mobile/build, không chuyển cache sang C. Helper source-file Java dùng -Dfile.encoding=UTF-8 khi xác minh literal Unicode trên Windows; không đổi encoding/config ứng dụng hoặc dữ liệu.

Evidence: .guard/t31/backend-mariadb.log, backend-regression-h2.log, backend-moderation-regression.log, flutter-phase-c.log, flutter-phase-d.log, flutter-reaction-final.log, flutter-tests-full.log, flutter-analyze-final.log, scope-review.json, changed-files.json.

## Giới hạn và phần chưa nghiệm thu

- Không chạy Android build/run/clean, Gradle, emulator hoặc app process restart; không tuyên bố pixel-perfect Stitch hay E2E hai tài khoản. Cursor/composing/keyboard đã kiểm unit/widget; IME/font native cần nghiệm thu thiết bị khi được phép.
- Baseline không có edit-comment API/UI; không phát sinh feature edit hoặc giả kết quả edited-comment test. Emoji đã kiểm create/reply/reload.
- Không thêm realtime reactions/reaction notifications; state giữa tài khoản cập nhật qua REST refresh theo scope đã duyệt. Chat realtime T28–T30 giữ nguyên.
- Phiên Backend IDE port 8888 chưa dùng để nghiệm thu endpoints mới; audit OpenAPI trước đó timeout. API mới đã kiểm Spring integration/JWT/session/DB cô lập. Cần chạy backend source T31 và APK T31 sau khi được phép build; không tự restart phiên IDE của người dùng.
- Không còn lỗi test mở. Rollback sau khi có LOVE/etc. cần compatibility/forward fix giữ dữ liệu như ADR 0039, không tự chạy binary Like cũ hoặc DROP/restore.

## Manual E2E hai tài khoản Android — chưa chạy

1. Khi được phép chạy Android, dùng A/B ACTIVE cùng xem được bài PUBLISHED thật, backend source T31. Nếu kiểm Share/Chat T30 cùng lượt, A/B phải ACCEPTED theo chính sách Chat.
2. A tap LIKE → một record, long press LOVE → total không đổi, tap LOVE → gỡ một lần. B chọn CARE; xem breakdown và myReaction riêng. Kiểm legacy POST/DELETE /like đúng semantics trên.
3. Refresh Feed, Detail, own/public Profile, Saved: tổng/type/myReaction khớp, Share và bốn cột còn nguyên. Lặp trên root comment/reply, giữ parent/thread/delete/report.
4. Ngắt mạng lúc gửi, double tap/retry, logout/login tài khoản khác: không tăng trùng, không giả success hoặc phục hồi summary phiên cũ.
5. Hide/delete/block target/root: generic 404, unavailable summary/button không lộ counts; history bên thứ ba theo policy cũ. Friend/Chat notifications, reports/moderation/saved không bị ảnh hưởng.
6. Nhập draft tiếng Việt nhiều dòng, đặt cursor/range giữa câu, thêm/xóa ZWJ/skin tone/flag, đổi keyboard, reply, gửi lỗi rồi retry; reload/restart app kiểm Unicode và IME/font/keyboard 360/430dp.

## Exact files changed

Delta dưới đây so với baseline trước T31A, không phải toàn bộ git diff của T22–T30 đã uncommitted. Bao gồm artifacts A và source sau approval; SQL proposal và active V15 cùng bytes đã duyệt. Evidence/backup Git-ignored không tính vào source runtime.

```text
backend/src/main/java/vn/cirvia/comments/README.md
backend/src/main/java/vn/cirvia/comments/controller/CommentController.java
backend/src/main/java/vn/cirvia/comments/dto/CommentResponseDto.java
backend/src/main/java/vn/cirvia/comments/repository/CommentRepository.java
backend/src/main/java/vn/cirvia/comments/service/CommentReactionAccessService.java
backend/src/main/java/vn/cirvia/comments/service/CommentService.java
backend/src/main/java/vn/cirvia/likes/README.md
backend/src/main/java/vn/cirvia/likes/ReactionType.java
backend/src/main/java/vn/cirvia/likes/controller/LikeController.java
backend/src/main/java/vn/cirvia/likes/controller/ReactionController.java
backend/src/main/java/vn/cirvia/likes/controller/ReactionExceptionHandler.java
backend/src/main/java/vn/cirvia/likes/dto/ReactionSummaryDto.java
backend/src/main/java/vn/cirvia/likes/dto/SetReactionRequest.java
backend/src/main/java/vn/cirvia/likes/entity/CommentReaction.java
backend/src/main/java/vn/cirvia/likes/entity/CommentReactionId.java
backend/src/main/java/vn/cirvia/likes/entity/PostLike.java
backend/src/main/java/vn/cirvia/likes/repository/ReactionRepository.java
backend/src/main/java/vn/cirvia/likes/service/LikeService.java
backend/src/main/java/vn/cirvia/likes/service/ReactionService.java
backend/src/main/java/vn/cirvia/likes/service/ReactionSummaryService.java
backend/src/main/java/vn/cirvia/posts/dto/PostResponseDto.java
backend/src/main/java/vn/cirvia/posts/service/PostReactionAccessService.java
backend/src/main/java/vn/cirvia/posts/service/PostService.java
backend/src/main/resources/db/migration/README.md
backend/src/main/resources/db/migration/V15__post_comment_reactions.sql
backend/src/test/java/vn/cirvia/likes/ReactionContractTest.java
backend/src/test/java/vn/cirvia/likes/ReactionIntegrationTest.java
mobile/lib/app/app.dart
mobile/lib/app/di/service_locator.dart
mobile/lib/features/chat/presentation/widgets/chat_emoji_picker.dart
mobile/lib/features/comments/README.md
mobile/lib/features/comments/data/dto/comment_dto.dart
mobile/lib/features/comments/data/mappers/comment_mapper.dart
mobile/lib/features/comments/data/repositories/comment_api_repository.dart
mobile/lib/features/comments/domain/models/comment_model.dart
mobile/lib/features/comments/presentation/controllers/comment_controller.dart
mobile/lib/features/comments/presentation/widgets/inline_post_discussion.dart
mobile/lib/features/posts/data/dto/post_dto.dart
mobile/lib/features/posts/data/mappers/post_mapper.dart
mobile/lib/features/posts/data/repositories/post_api_repository.dart
mobile/lib/features/posts/data/repositories/saved_post_api_repository.dart
mobile/lib/features/posts/domain/models/post_model.dart
mobile/lib/features/posts/presentation/widgets/post_action_button.dart
mobile/lib/features/posts/presentation/widgets/post_card_widget.dart
mobile/lib/features/posts/presentation/widgets/post_interaction_bar.dart
mobile/lib/features/profile/data/repositories/profile_api_repository.dart
mobile/lib/features/reactions/README.md
mobile/lib/features/reactions/data/reaction_api_repository.dart
mobile/lib/features/reactions/data/reaction_dto.dart
mobile/lib/features/reactions/domain/reaction.dart
mobile/lib/features/reactions/domain/reaction_repository.dart
mobile/lib/features/reactions/presentation/reaction_controller.dart
mobile/lib/features/reactions/presentation/reaction_scope.dart
mobile/lib/features/reactions/presentation/reaction_widgets.dart
mobile/lib/shared/widgets/emoji_editing.dart
mobile/lib/shared/widgets/unicode_emoji_picker.dart
mobile/test/comment_emoji_test.dart
mobile/test/reaction_test.dart
project/contracts/README.md
project/contracts/openapi.yaml
project/contracts/proposed/t31-reactions.md
project/contracts/reactions.openapi.json
project/docs/decisions/0039-t31-reactions-proposal.md
project/docs/decisions/0039-t31-reactions-proposal.sql
project/docs/reports/t31-reactions-emoji.md
```

# T31.6 — Comment reactions và composer UI

Ngày: **20/11/2026**, Asia/Bangkok. Thực hiện theo file T31_6 được người dùng chỉ định (heading bên trong file còn ghi T31.5), ảnh tham chiếu và **phê duyệt bổ sung Backend theo ADR 0041**. Phê duyệt mở rộng danh sách cho cả Post và Comment, với DTO phẳng theo yêu cầu mới nhất. Chỉ phạm vi này; không T32, không commit/push.

| Phase | Trạng thái | Kết quả |
|---|---|---|
| A — Compact actions | DONE | Một hàng cho cả root/reply; nền reaction trong suốt; Trả lời/menu giữ chức năng |
| B — Summary | DONE | Top 1–2 loại theo count giảm dần, tie theo enum, tổng mọi loại, zero/unknown/denied ẩn |
| C — Reactor list | DONE sau phê duyệt 0041 | Backend Post/Comment + Flutter danh sách thật, avatar/tên/reaction, tabs, pagination, Profile, loading/error/retry/empty và kiểm tra quyền |
| D — Composer | DONE | Emoji ở suffix bên phải trong input, Send bên ngoài; dùng picker/draft/selection hiện có |
| E — Verification | DONE tự động / PARTIAL Android | **89/89 test Flutter**, **25/25 Backend MariaDB**, **13/13 API/contract H2**; analyze không error/warning, 5 info cũ; chưa nghiệm thu trên Android |

## Thay đổi UI

`CommentActionRow` được gọi từ `_tile` dùng chung cho root và replies trong InlinePostDiscussion. Hàng hiển thị reaction của viewer hoặc Thích, tiếp theo Trả lời; cụm summary và menu nằm bên phải. Không còn hàng reaction/summary riêng hoặc nền xanh lớn quanh action. Tap/long press vẫn dùng ReactionController T31, không cộng count lạc quan. Menu delete/report và kiểm tra owner giữ nguyên.

Mỗi action có vùng chạm khoảng 44 dp. Ở màn hẹp hoặc chữ lớn, label reaction dài dùng emoji có tooltip/semantic đầy đủ; chữ bình luận giữ nguyên kích thước. Summary dùng tối đa hai emoji của loại có count dương, thứ tự LIKE/LOVE/CARE/HAHA/WOW/SAD/ANGRY để phá hòa. Số hiển thị là `totalCount` từ Backend, không phải tổng hai loại đứng đầu. Số lớn dùng định dạng gọn và semantic tổng nguyên chính xác. Không phát sinh tên/avatar giả.

ReactionButton thêm `compact/iconOnly` tùy chọn cho bình luận; giao diện Post mặc định không đổi. Màu lấy từ CommunityTheme hiện có, gồm Light/Dark và Electric Blue; không thêm palette/token mới.

Emoji button được chuyển từ bên trái input vào `InputDecoration.suffixIcon`. Chỉ có một nút emoji; Send vẫn bên ngoài bên phải. Controller, FocusNode, TextField key, multiline, reply target, giới hạn 1.000 UTF-16, pending/error/success và UnicodeEmojiPicker/EmojiEditing giữ nguyên. Không sửa composer Chat.

## API thật theo phê duyệt 0041

Đã đối chiếu Backend ReactionController/Repository/Service, active `reactions.openapi.json`, Flutter models/DTO/repository/controller và User public projection.

API T31 được giữ nguyên:

```text
GET    /api/v1/posts/{postId}/comments/{commentId}/reactions
PUT    /api/v1/posts/{postId}/comments/{commentId}/reaction  {type}
DELETE /api/v1/posts/{postId}/comments/{commentId}/reaction
```

Audit Entity PostLike/CommentReaction/User, Repository/Service/Controller và contract xác nhận dữ liệu V15 đủ dùng; API cũ chỉ có aggregate và mutation. Sau khi owner phê duyệt 0041, bổ sung hai API đọc:

```text
GET /api/v1/posts/{postId}/reactions/users
    ?type=LIKE&page=0&size=20
GET /api/v1/posts/{postId}/comments/{commentId}/reactions/users
    ?type=LIKE&page=0&size=20
```

Không truyền `type` = Tất cả; lọc đủ LIKE/LOVE/CARE/HAHA/WOW/SAD/ANGRY. Page mặc định 0, size mặc định 20, giới hạn 1–50; page vượt cuối trả rỗng, offset dùng long. Response: `items[{userId,displayName,avatarUrl,reactionType}]`, `totalElements`, `totalPages`, `currentPage`, `visibleSummary:{totalCount,counts}`. Avatar nullable lấy từ tham chiếu avatar công khai hiện có; không email, role, token, trạng thái riêng tư hoặc JPA entity.

Backend dùng access services T31 kiểm bài viết/comment/root, mismatch IDs, visibility/deletedAt, author ACTIVE và block. Lọc reactor ACTIVE/block hai chiều trước count và paging; tài khoản xóa vật lý không còn trong join. Viewer chỉ lấy từ principal; bound parameters; projection join, không N+1. Count và rows mỗi response dùng read-only REPEATABLE_READ, thứ tự userId ASC; `Cache-Control: private, no-store`.

Counts danh sách được phép xem có thể thấp hơn aggregate T31. Tab dùng visibleSummary mọi loại trước filter; totalElements theo filter. Không ghi visibleSummary đè count/Like cũ. Không có snapshot xuyên các page: khi counts thay đổi Flutter tải lại page 0 và dedupe userId. Không thêm notifications/realtime reaction.

Sheet `Người đã bày tỏ cảm xúc` dùng cùng component cho Post/Comment. Có avatar/tên/reaction thật, Tất cả và các tab count dương, Xem thêm, pull-to-refresh, lỗi/retry và empty thật. Chạm user mở `/public-profile` hoặc `/profile` của chính viewer, truyền userId qua router hiện có; quay lại đọc lại quyền/dữ liệu, giữ điều hướng và bottom navigation T31.5. Đóng sheet refresh aggregate riêng.

Repository/DTO/controller nằm ngoài widget; không HTTP trực tiếp trong UI. Generation/session loại phản hồi muộn, đổi tab xóa rows cũ, mutation target chờ kết quả rồi tải lại, loại reaction biến mất quay về Tất cả. 401/403/404 xóa danh tính/count cũ và vô hiệu hóa aggregate reads bắt đầu trước lần thu hồi quyền. Đổi phiên kết thúc sheet cũ, không thử lại bằng tài khoản mới. Retry khi target đang denied không bị hủy bởi thông báo từ target khác.

[ADR 0041](../decisions/0041-t31_6-comment-reactions-ui.md) ghi phê duyệt/tác động. [Active OpenAPI](../../contracts/reactions.openapi.json) đã được root tham chiếu. Draft comment-only/DTO lồng chỉ còn là lịch sử review, được đánh dấu superseded. **Không đổi Entity, schema hoặc Flyway, không migration mới.**

## Kiểm thử thực tế

Flutter chạy trên source mirror **`.guard/t31_6_reactors/test-project` trên E**, dùng SDK/dependencies có sẵn, không nâng package hoặc pub get. Hash source mirror khớp source thật. Chỉ static analysis và các test mục tiêu theo FAST EXECUTION.

```text
flutter analyze --no-pub --no-fatal-infos .guard/t31_6_reactors/test-project
flutter test --no-pub --reporter expanded \
  test/reactor_list_test.dart test/t31_6_comment_ui_test.dart \
  test/reaction_test.dart test/comment_emoji_test.dart \
  test/d5_post_detail_test.dart test/t31_5_profile_navigation_test.dart
```

Các lệnh Flutter được gọi qua `dart.exe flutter_tools.snapshot --suppress-analytics` của SDK đã cài, với PUB_CACHE/TEMP trên E; không gọi Android toolchain. Kết quả cuối: **89 passed, 0 failed**, exit 0. Evidence: `.guard/t31_6_reactors/focused-final-tests.log`.

Trong đó 21 test T31.6 kiểm tra:

- Root/reply cùng một hàng ở 320/360/393 dp, chữ 100%/200%, cả Light/Dark; keyboard inset và suffix/send không chồng nhau.
- Summary zero, một loại, bốn loại, tie order, top-2 và tổng gồm loại không hiển thị.
- Tap/long press, đổi/gỡ, lỗi mutation giữ count server và không nhân đôi.
- Comment sheet gọi đúng GET reactions/users; tab/count/row thật, loading/error/retry, zero mới, denied refresh xóa danh tính/counts cũ.
- Reply draft/selection replacement bằng emoji Unicode không tự gửi; menu owner; suffix/send disabled lúc submit; thành công mới xóa draft.

23 test `reactor_list_test.dart` kiểm tra REST paths Post/Comment và query, codec chặt chẽ, dữ liệu công khai, phân trang/retry/dedupe, thay đổi counts, phản hồi muộn khi đổi tab/session, mutation target, loại reaction biến mất, 401/403/404, vô hiệu hóa aggregate response cũ, retry không bị target khác hủy, dispose, Post sheet ở 320/360/393 dp Light/Dark với chữ 200%, paging và mở đúng route Profile rồi đọc lại quyền khi quay về.

45 test hồi quy còn lại kiểm API T31, state/session/permissions, PostCard/Share, bình luận inline/replies, Unicode/IME/draft/limit và Profile/bottom navigation T31.5. Fixtures/MockClient chỉ trong test; runtime vẫn dùng repository thật.

Analyze exit 0, **0 error, 0 warning**, 5 info có trước: hai withOpacity và hai Radio deprecated trong report sheet, một prefer_const trong post_controller_test. Evidence: `.guard/t31_6_reactors/analyze-final.log`. JSON active/draft và local `$ref` được kiểm tra; ReactionContractTest kiểm root OpenAPI tham chiếu đủ tám operation và V15 nguyên vẹn. So sánh ngữ nghĩa xác nhận cả sáu operation/schema cũ không đổi.

Backend dùng Maven có sẵn, offline, `spring.flyway.enabled=false`, test classes `ReactionIntegrationTest,ReactorListIntegrationTest,ReactionContractTest`. H2 tạo dữ liệu trong memory; MariaDB dùng schema thử nghiệm **có sẵn** `cirvia_t31_validation_20261119_001`, `ddl-auto=validate`; test từ chối URL ngoài prefix schema này. Không migrate/tạo schema, không dùng database ứng dụng cho fixtures.

| Kiểm tra | Kết quả thực tế | Evidence |
|---|---|---|
| H2 ReactionIntegrationTest | 12/12 pass; lượt đầu tổng suite còn một assertion mới lệch schema lỗi, đã sửa assertion | `backend-h2.log` |
| H2 ReactorListIntegrationTest + ReactionContractTest sau sửa | 13/13 pass, BUILD SUCCESS | `backend-h2-rerun.log` |
| MariaDB cả ba suite | **25/25 pass**, 0 failure/error/skipped, BUILD SUCCESS | `backend-mariadb.log`, `mariadb-reports/` |
| Cấu trúc repo | pass | `python scripts/check_structure.py` |

Evidence Backend nằm dưới `.guard/t31_6_reactors/`. Kiểm API cả hai target với bảy loại/filter, page mặc định/cuối/vượt cuối/page rất lớn, count toàn tập visible trước type filter, order/PK, spoof actor, DTO đúng bốn trường, no-store, block hai chiều, SUSPENDED, post/root/comment ẩn/xóa, mismatch, admin không bypass, tên/avatar cập nhật, đổi/gỡ reaction và Like cũ không mất timestamp. Query counts/items theo batch, không đọc từng profile. Cảnh báo hiện có từ JVM CDS, dialect/version metadata MariaDB và PageImpl của API cũ không làm test thất bại; không sửa cấu hình ngoài phạm vi.

## Phạm vi và nghiệm thu còn lại

Baseline sau khi owner duyệt Backend: `.guard/t31_6_reactors/baseline.json`; audit: `scope-audit.json`, `source-final-sha256.json` trong cùng thư mục. Bổ sung này đổi 17 file source/contract/docs module đã có và thêm 9 file source/test, cùng ADR/báo cáo. Không xóa file. Entity/migrations, Backend ngoài likes, Mobile app/core/router/shared, Web Admin, Chat/Notifications/Friends/Share, theme gốc, pubspec/lockfile, Android config và scripts/rules không đổi so với baseline này. Không sửa guard/allowlist để vượt kiểm tra.

Không chạy Android build/run/clean hoặc Gradle; không cài APK. Hình tham chiếu được dùng để đối chiếu vị trí/độ gọn, chưa có ảnh nghiệm thu trên thiết bị cho mã mới. Còn cần kiểm end-to-end trên Android: backend được khởi động lại với mã mới, hai tài khoản thật, paging/block, native touch/long press, emoji font/IME, keyboard, TalkBack và đổi Light/Dark. Đây là phần nghiệm thu thiết bị chưa chạy, không phải thiếu API hoặc dùng mock runtime.

Inventory `mobile/build` trong phần triển khai được duyệt 0041: **1.735 → 1.735 file**, không thêm/xóa/đổi metadata. Trước phê duyệt, giai đoạn UI đã ghi nhận biến động do một yêu cầu Gradle caller chưa xác định; evidence cũ vẫn ở `.guard/t31_6/mobile-build-diff.json` và `gradle-evidence.txt`. Không dùng APK đó làm bằng chứng nghiệm thu và không xóa/khôi phục output của tiến trình khác.

## File thay đổi

- Backend `backend/src/main/java/vn/cirvia/likes/`: `controller/ReactionController.java`, `repository/ReactionRepository.java`, `service/ReactionService.java`, `README.md`; thêm `dto/ReactorDto.java`, `dto/ReactorPageDto.java`, `dto/VisibleReactionSummaryDto.java`.
- Backend test `backend/src/test/java/vn/cirvia/likes/`: thêm `ReactorListIntegrationTest.java`, cập nhật `ReactionContractTest.java` từ sáu lên tám operation.
- Flutter `mobile/lib/features/reactions/`: `data/reaction_api_repository.dart`, thêm `data/reactor_dto.dart`; `domain/reaction_repository.dart`, thêm `domain/reactor.dart`; `presentation/reaction_controller.dart`, `presentation/reaction_widgets.dart`, `presentation/comment_reaction_summary.dart`; thêm `presentation/reactor_list_controller.dart`, `presentation/reactor_list_sheet.dart`; cập nhật `README.md`.
- Flutter tests: thêm `mobile/test/reactor_list_test.dart`; cập nhật `mobile/test/reaction_test.dart` và `mobile/test/t31_6_comment_ui_test.dart` cho repository/API danh sách đã duyệt.
- Contract: `project/contracts/reactions.openapi.json`, `project/contracts/openapi.yaml`, `project/contracts/README.md`, `project/contracts/proposed/t31_6-comment-reactors.openapi.json` (đánh dấu bản cũ superseded).
- Docs: `project/docs/decisions/0041-t31_6-comment-reactions-ui.md` và báo cáo này.

UI A/B/D trước phê duyệt đã thêm `mobile/lib/features/comments/presentation/widgets/comment_action_row.dart`, nối vào `inline_post_discussion.dart` và chuyển emoji suffix. Hai file này được giữ nguyên trong phần bổ sung Backend 0041.

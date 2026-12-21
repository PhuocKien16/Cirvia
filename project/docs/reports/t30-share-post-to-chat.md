# T30 — Share Post to Chat

Ngày: 19/11/2026, Asia/Bangkok.

**DONE — triển khai source và kiểm thử tự động T30.** Android build/run/clean, kiểm thử hai emulator và nghiệm thu giao diện trên thiết bị **chưa chạy**, theo giới hạn người dùng. Không triển khai T31.

## Kết quả

- Chia sẻ ở PostInteractionBar dùng chung Feed, Post Detail, Profile và Saved mở sheet “Chia sẻ bài viết” → “Gửi qua tin nhắn”. Dùng Friends REST thật, search có debounce, avatar/tên, một recipient, phân trang, loading/empty/error/retry. Giữ fallback cũ khi composition không cấp dependency; runtime app cấp dependency thật qua PostShareScope.
- Dùng lại unique conversation T27, persist một SHARED_POST với postId, không snapshot nội dung. Retry giữ UUID theo recipient/conversation và backend so khớp postId; không thông báo thành công trước response persisted. Đổi phiên loại kết quả đến muộn.
- Shared Post Card có label, tác giả, excerpt, cover khi được phép. Nhấn card kiểm lại preview và tải source bằng PostRepository rồi đi route `/post-detail`; back về đúng Chat. Giữ theme Cirvia/Electric Blue qua CommunityTheme, TEXT/IMAGE/VIDEO/composer T29 và bốn cột hành động bài viết.
- Luồng after-commit T28, unread/read cursor và generic last-message preview T29/D4 dùng nguyên pipeline, không tạo thêm bảng hoặc friend notification cho Chat. Realtime chỉ mang reference, không metadata bài viết.
- Backend kiểm participant/ACTIVE/Friends/blocks và quyền xem bài của cả hai trước send. Preview mới kiểm quyền hiện tại; hidden/deleted/deleted_at/block/suspended author trả unavailable với author/excerpt/thumbnail null. History giữ reference, không làm lộ nội dung qua tin cũ.

## API/schema audit

Database thực tế đã được kiểm **chỉ đọc**, xác nhận V14 success và `SHOW CREATE TABLE chat_messages` có shared_post_id, FK/index và CHECK cho SHARED_POST. **Không cần migration, không có SQL proposal cần duyệt; không chạy Flyway migrate/repair hoặc DDL.** Migrations hiện hữu giữ nguyên.

| Operation | Hợp đồng T30 |
|---|---|
| `GET /api/v1/friends?q=&page=&size=` | Giữ nguyên Friends ACCEPTED/ACTIVE và block policy |
| `POST /api/v1/conversations` | Giữ nguyên `{recipientId}`, canonical pair |
| `POST /api/v1/conversations/{id}/messages` | Thêm optional `sharedPostId`, chỉ dùng với `type=SHARED_POST`; body/attachmentId null; 201 new, 200 replay, 409 UUID payload conflict |
| `GET /api/v1/conversations/{id}/messages` | DTO đã có sharedPostId, giờ trả reference đúng; không thêm snapshot |
| `GET /api/v1/conversations/{id}/shared-posts?messageIds=...` | Mới, batch tối đa 50, participant only, no-store; array `{messageId,postId,available,authorDisplayName,textExcerpt,thumbnailUrl}` |
| `/ws/chat` | Giữ subprotocol/auth/subscription T28; MESSAGE_CREATED/CONVERSATION_UPDATED/MESSAGE_READ như T29 |
| `GET /api/v1/posts/{id}` | Giữ post-detail authorization hiện có; dùng cho open |

Preview batch dùng public PostSharingService trong Posts, không truy cập repository Posts trực tiếp từ Chat. Một batch dùng tối đa ba query nội dung: messages, authorized posts join author/block filters, authorized ordered media. Không N+1 detail per message hoặc đưa IDs không được phép sang query media. Không đổi storage/private Chat media/Cloudinary.

## Kiểm thử thực tế

| Lượt kiểm tra cuối | Kết quả |
|---|---|
| Backend H2 — ChatContractTest, ChatRestIntegrationTest, ChatMediaInspectorTest, ChatWebSocketIntegrationTest | **38 passed, 0 failure/error/skip**, BUILD SUCCESS |
| Backend MariaDB 10.11.16 — cùng bốn class, database kiểm thử có sẵn `cirvia_t27_validation_20261119_001`, Hibernate validate, Flyway disabled | **38 passed, 0 failure/error/skip**, BUILD SUCCESS |
| Flutter 8 file test liên quan | **72 passed, 0 failure**, All tests passed; `.guard/t30/flutter-tests-final.log` |
| Flutter analyze `--no-pub --no-fatal-infos` | Exit 0; **0 error/warning mới**, còn 5 info baseline ngoài T30 |
| Source scope/whitespace/migration/build inventory | `.guard/t30/scope-review.json`; không xóa source, không added-line whitespace error; migration và inventory 1.715 file mobile/build giữ nguyên |

Backend REST tests mới chứng minh reference đúng DB, không copy body/attachment, canonical pair replay, UUID conflict, recipient unread/read ACK, forbidden third party/batch IDs, hide/delete/soft-delete/block/unfriend, metadata null khi denied, và từ chối share khi một participant không xem được bài. WebSocket test thật dùng HTTP + raw WS xác nhận message đã commit, sharedPostId đúng, unread 1→0, read receipt và không phát event replay. FFmpeg/ffprobe fixture MP4 và protected media regression đều chạy, không skip.

Flutter tests mới kiểm JSON thật, unavailable metadata stripping, picker loading/search/empty/error/retry, một recipient, UUID retry, chặn double tap, chờ commit, session switch, batch cap 50, bỏ late preview, revalidate source khi open, shared action → picker → chat, card không render author/text/ảnh khi denied, và card trong Chat 360dp mở source route rồi back. Các test Chat REST/realtime/media/notification/badge/layout và PostCard/D5 chạy cùng lượt hồi quy.

Commands tái hiện (SDK/Maven dùng bản đã có, không cài dependency):

```powershell
# Backend: runner local trong vùng build evidence, không chạy Flyway.
powershell -NoProfile -ExecutionPolicy Bypass -File .guard/t30/run-backend.ps1 -Database h2
powershell -NoProfile -ExecutionPolicy Bypass -File .guard/t30/run-backend.ps1 -Database mariadb
# Maven tương đương trong runner:
# mvn -o -f backend/pom.xml -Dspring.flyway.enabled=false -Dtest=ChatContractTest,ChatRestIntegrationTest,ChatWebSocketIntegrationTest,ChatMediaInspectorTest test

# Mirror source trên E, giữ nguyên mobile/build:
powershell -NoProfile -ExecutionPolicy Bypass -File .guard/t30/sync-tests.ps1
flutter analyze --no-pub --no-fatal-infos .guard/t30/test-project
Set-Location .guard/t30/test-project
flutter test --no-pub --reporter expanded test/post_share_test.dart test/chat_rest_test.dart test/chat_realtime_test.dart test/chat_layout_test.dart test/chat_media_test.dart test/chat_entry_notifications_test.dart test/post_card_layout_test.dart test/d5_post_detail_test.dart
```

Trong phiên đã gọi trực tiếp Dart executable + flutter_tools.snapshot với các arguments Flutter trên vì launcher SDK bị giới hạn truy cập lockfile. Đã cấp quyền chạy công cụ test; output Flutter nằm ở mirror trên E, không Android build. PUB_CACHE dùng cache `.guard/t29/pub-cache` có sẵn, TMP/TEMP `.guard/t30/tmp`. Không chuyển cache sang C.

Năm info baseline: bốn deprecated-member trong report_modal_bottom_sheet.dart (withOpacity/Radio groupValue/onChanged), một prefer_const_constructors ở post_controller_test.dart. Không sửa các module đó. Lượt test đầu gặp assertion lịch sử loại SHARED_POST chưa hỗ trợ và Share chưa có DI; đã cập nhật case invalid payload và giữ fallback cũ, các lượt cuối qua. Không sửa guard/rule/snapshot để bỏ kiểm tra.

Evidence local: `.guard/t30/schema-audit.txt`, `backend-h2.log`, `backend-mariadb.log`, `h2-reports`, `mariadb-reports`, `flutter-analyze-final.log`, `flutter-tests-final.log`, `source-before.json`, `scope-review.json`.

## Giới hạn và bước nghiệm thu Android chưa chạy

Preview không lưu trong ChatMessage hay storage thiết bị. Controller xóa metadata khi rời route/background/logout, trước revalidation và khi lỗi, bỏ response phiên/revision cũ. Mọi preview request và post open kiểm quyền hiện tại. Không có post-visibility invalidation push trong T28: thay đổi moderation từ phiên khác được nhận khi reload/return/resume/tap hoặc foreground poll 15 giây. Không tuyên bố UI thu hồi nội dung tức thời trước lần đọc mới; không mở rộng T30 sang thay AI moderation hoặc mô hình public post media.

Sau khi chủ dự án cho phép build/chạy bản Android T30, kiểm hai tài khoản A/B đã ACCEPTED:

1. Backend chạy source T30; A và B mở Chat bằng hai phiên/device riêng. Dùng bài PUBLISHED thật mà cả hai xem được.
2. A lần lượt mở Feed/Detail/Profile → Chia sẻ → Gửi qua tin nhắn, tìm B, chọn B, gửi. Chỉ nhận success sau server; mở đúng conversation cũ, không tạo reversed pair.
3. B thấy card qua WS, unread tăng một và D4 Tin nhắn hiển thị nhãn chia sẻ; mở D4 chưa đọc hộ Chat. Mở conversation ở cuối lịch sử giảm badge và gửi read receipt cho A.
4. B nhấn card mở bài gốc, back về Chat. Đóng/mở lại app để kiểm persistence và resolve reference mới; thử ảnh cover thất bại với fallback an toàn.
5. Ẩn/xóa bài bằng workflow hiện có. Refresh/resume/open card ở A/B trả unavailable, không author/text/photo. Kiểm phản ánh foreground poll; ghi nhận giới hạn 15 giây ở trên.
6. Kiểm mất mạng lúc send → retry cùng UUID chỉ có một tin; block/unfriend giữa chọn và gửi bị từ chối. TEXT/IMAGE/VIDEO và read receipt vẫn hoạt động.

Không có lỗi test còn mở. Chưa có nghiệm thu hình ảnh trên thiết bị, hai emulator đồng thời hoặc app process restart Android. Không chạy Android build/run/clean, không tạo lại mobile/build, không package/deploy hoặc commit thay đổi người dùng.

## File thay đổi

Danh sách dưới đây chỉ phản ánh delta T30 so với snapshot source ngay đầu task, bao gồm file đang uncommitted trước đó; không dùng git diff tổng của các task cũ làm kết quả T30.

```text
backend/src/main/java/vn/cirvia/chat/README.md
backend/src/main/java/vn/cirvia/chat/controller/ChatController.java
backend/src/main/java/vn/cirvia/chat/dto/ChatDtos.java
backend/src/main/java/vn/cirvia/chat/policy/ChatInput.java
backend/src/main/java/vn/cirvia/chat/repository/ChatMessageRepository.java
backend/src/main/java/vn/cirvia/chat/service/ChatService.java
backend/src/main/java/vn/cirvia/posts/repository/PostRepository.java
backend/src/main/java/vn/cirvia/posts/service/PostSharingService.java
backend/src/test/java/vn/cirvia/chat/ChatContractTest.java
backend/src/test/java/vn/cirvia/chat/ChatRestIntegrationTest.java
backend/src/test/java/vn/cirvia/chat/realtime/ChatWebSocketIntegrationTest.java
mobile/lib/app/app.dart
mobile/lib/app/router/app_router.dart
mobile/lib/features/chat/data/chat_codec.dart
mobile/lib/features/chat/data/repositories/chat_api_repository.dart
mobile/lib/features/chat/domain/models/chat_models.dart
mobile/lib/features/chat/domain/repositories/chat_share_repository.dart
mobile/lib/features/chat/presentation/controllers/chat_shared_posts_controller.dart
mobile/lib/features/chat/presentation/controllers/post_share_controller.dart
mobile/lib/features/chat/presentation/screens/chat_conversation_screen.dart
mobile/lib/features/chat/presentation/widgets/post_share_scope.dart
mobile/lib/features/chat/presentation/widgets/post_share_sheet.dart
mobile/lib/features/chat/presentation/widgets/shared_post_card.dart
mobile/lib/features/posts/presentation/widgets/post_interaction_bar.dart
mobile/test/post_share_test.dart
project/contracts/README.md
project/contracts/chat.openapi.json
project/contracts/openapi.yaml
project/docs/decisions/0038-t30-share-post-to-chat.md
project/docs/reports/t30-share-post-to-chat.md
```

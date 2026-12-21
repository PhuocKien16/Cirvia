# T31.7 — S1 audit, đề xuất và Viewer presentation

**Checkpoint S1 lịch sử.** Owner sau đó đã duyệt riêng 0043-A Backend và 0043-B V17; trạng thái triển khai/kiểm thử/migration mới nhất ở [báo cáo T31.7](t31_7-stories-implementation.md). Các trạng thái “chờ duyệt” bên dưới mô tả thời điểm S1.

Ngày: 20/11/2026, Asia/Bangkok. Tiếp tục sau T31.6 Chat/Voice đã hoàn tất mã nguồn/autotest và V16 được áp dụng sau backup. [Báo cáo T31.6](t31_6-voice-implementation.md) ghi phần Android native QA chưa chạy vì chưa có phép build.

**T31.7 PARTIAL: S1 hoàn tất; S2 Backend / S3 tích hợp Flutter / S4 QA chưa triển khai.** Cần hai phê duyệt riêng cho [0043-A Backend/API](../decisions/0043-t31_7-stories-private-chat-replies-proposal.md) và 0043-B Flyway V17. Yêu cầu này đến từ mục Architecture and approval gates và Work sequence của [prompt T31.7](../../prompts/webadmin/Cirvia_T31_7_Stories_24h_Instagram_Style_Codex.md): “Get approval for schema and API scope before backend implementation”; “Flyway changes require separate explicit approval”. Phê duyệt AUDIO/V16 tại 0042 không bao gồm Stories; chỉ dẫn tiếp tục không phải phê duyệt V17 riêng.

## Audit và phương án để duyệt

Đã đối chiếu code/schema/contract thực: chưa có Story entity, table hoặc API. Chat có TEXT/IMAGE/VIDEO/SHARED_POST/AUDIO, chưa có Story reference. Feed dùng PostController; Friends/Block/ACTIVE và private Chat media có service boundaries dùng lại được. Không dùng SHARED_POST hoặc public Chat media để giả Story reply.

[ADR 0043](../decisions/0043-t31_7-stories-private-chat-replies-proposal.md) và [hợp đồng dự thảo](../../contracts/proposed/t31_7-stories.md) trình bày đầy đủ endpoint/upload limits/quota/retention/privacy/atomic Chat reply/test plan:

- 0043-A: Story ảnh/video +24h do server tính, own/ACCEPTED friends/ACTIVE/không block; private GET/HEAD/Range, seen thật, xóa của owner và pagination. Ảnh ≤5 MiB/20MP; video ≤15s/10 MiB/1080p; tối đa 5 Story active và 10 upload init/24h/owner.
- Reply tạo message STORY_REPLY thật trong Chat 1–1, atomic get/create/send, UUID retry, WS/unread/thông báo hiện có. Text vẫn trong lịch sử; media/preview phải kiểm quyền và expiry mới. Không snapshot thumbnail/caption/media URL vào message.
- 0043-B: V17 ba bảng story_uploads/stories/story_views và nullable chat_messages.story_id/FK/index/message-shape CHECK. Không sửa migration cũ; test DB riêng, backup/verify/restore/preservation trước áp dụng DB chính nếu owner duyệt phạm vi đó.
- Media hết hạn bị chặn ngay dù cleanup chậm; cleanup bytes trong 24h tiếp theo, giữ key khi lỗi để retry; tombstone tối đa 30 ngày, giải phóng reference qua public Chat service trước purge, giữ text Chat. Client dùng serverNow và monotonic deadline, che media khi expiry/session/revalidation thất bại.

Chưa tạo file V17, chưa DDL, chưa đổi active OpenAPI/type Chat cho Story, chưa tạo Backend Story. Đề xuất chưa phải hợp đồng server đang hoạt động.

## Viewer presentation theo ảnh tham chiếu

Đã thêm [story_viewer_frame.dart](../../../mobile/lib/features/stories/presentation/widgets/story_viewer_frame.dart), chỉ là widget nhận dữ liệu/callback từ controller sẽ tích hợp sau duyệt. Header avatar/tên/age/đóng, media bo góc và segmented progress; tap trái/phải, giữ pause, vuốt xuống đóng. Footer “Trả lời tin...” ở cuối, emoji suffix bên trong, Send luôn bên phải; dùng Cirvia CommunityTheme/Electric Blue và widget có sẵn, Light/Dark.

Input/keyboard-safe, emoji giữ caret/selection; submit rõ ràng, giữ bản nháp khi lỗi, khóa nhấn trùng và bỏ Future muộn khi đổi Story/unavailable. Khi unavailable không mount media, author/avatar/progress/footer; chỉ hiện thông báo chung. Callback chưa nối thì input/Gửi disabled. Widget không quyết định quyền, không tự chạy thời hạn, không HTTP/native I/O; server/controller thật vẫn cần triển khai sau duyệt.

Không gắn Viewer hoặc rail/create/reply giả vào Feed/router. Không dùng ảnh cảnh núi của prompt làm dữ liệu runtime. Các ColoredBox/tên/response thay thế chỉ có trong widget tests, không có mock Story repository hoặc fake conversation/message event trong app.

## Kiểm thử thực tế

**11/11 widget tests pass**, exit 0:

- Sáu trường hợp 320/360/393 dp × Light/Dark, chữ 200%, keyboard inset 280; emoji trong input, Send ngoài bên phải, không overflow.
- Navigation/hold pause/swipe/close; emoji selection và không tự gửi; submit trùng, thất bại/retry và giữ draft.
- Unavailable loại media/author/progress/reply; Future cũ không xóa draft mới hoặc báo gửi thành công sau đổi Story; own Story không footer và callback chưa nối không giả gửi được.

Chạy trên source mirror `.guard/t31_7_ui/test-project` bằng Flutter SDK/cache sẵn có, PUB_CACHE/TEMP trên E:

```text
flutter test --no-pub --reporter expanded test/story_viewer_frame_test.dart
flutter analyze --no-pub --no-fatal-infos .guard/t31_7_ui/test-project
python scripts/check_structure.py
```

Analyze toàn source **exit 0, 0 error/warning**, 5 info có trước ở report sheet và post_controller_test. Hai info braces ở Viewer trong lần analyze đầu đã được sửa; lần cuối chỉ còn 5 info cũ. Evidence `.guard/t31_7_ui/viewer-tests.log`, `analyze.log`; phạm vi/hash và kiểm tra mobile/build ở `.guard/t31_6_audio/scope-audit.json`. Test/analyze không phải Android build hoặc QA thiết bị.

## File và phần chưa hoàn thành

Thêm widget/test `mobile/lib/features/stories/presentation/widgets/story_viewer_frame.dart`, `mobile/test/story_viewer_frame_test.dart`; thêm ADR 0043, contract draft và báo cáo S1 này. Báo cáo T31.6 cập nhật trạng thái để tránh nhầm S1 với feature hoàn chỉnh. Không sửa Backend/schema/auth/guard/Web Admin/package/lockfile trong S1.

Chờ phê duyệt riêng 0043-A và 0043-B trước S2. Sau đó mới tích hợp rail, create/upload, private image/video Viewer, seen, expiry/server clock, Story reply/card/route, realtime/unread và end-to-end tests theo kế hoạch. Chưa thể nghiệm thu publish/view/reply thật ở S1. Không Android build/run/clean, Gradle/emulator/cài APK hoặc tạo lại mobile/build; không chuyển T32.

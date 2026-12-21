# posts

D6A uses PostComposer for 0–5 ordered local/remote images and PostMediaCarousel through the shared PostCardWidget on all five post surfaces. Full-screen viewing supports swipe/zoom and keeps the carousel index/scroll context; no previous/next arrows or video controls. PostController uploads sequentially, reports actual per-file progress, preserves draft inputs on failure and requests cleanup of unused new uploads. PostApiRepository matches multipart filename to encoded bytes because Android can resize PNG content into JPEG.
Feature người dùng. presentation/screens và widgets chỉ hiển thị; presentation/controllers quản lý trạng thái; domain/models và repositories giữ mô hình/interface; data/dto, mappers, repositories thực hiện API/mock.
UI không tự quyết định quyền hoặc gọi network.

Task 14 uses SavedPostApiRepository and one injected SavedPostsController for
Feed, Detail, own/public profile cards and My Profile's private Đã lưu tab.
Post DTOs carry viewer-only isSaved/canSave. BookmarkButton commits only a server
acknowledgement, disables rapid taps and shows Vietnamese errors. Session,
request order and mutation epochs reject late responses; logout clears state.
Unknown network outcomes reconcile by reading detail. Relationship changes
invalidate reads/list; locally blocked authors disappear immediately and the
backend enforces feed/detail/save access. Refresh, app resume and navigation back
reload server truth. Saved list has real pagination/empty/error/retry states.
PostInteractionBar keeps all three existing actions plus a 48dp bookmark at 360
and 430dp. No HTTP in widgets, local persisted saves, fake data or public counters.

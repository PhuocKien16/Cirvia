# Stories — real API integration

Approved 0043-A and 0043-B. Runtime DI uses StoryApiRepository/ApiClient; no Story mock repository in app code. Test ports/fixtures exist only in mobile/test.

Domain owns Story/rail/draft/repository/picker interfaces. Data strictly decodes current API/media paths, uploads authenticated bytes and uses ImagePicker with actual center crop4:5 PNG. Generated cache files are deleted only when recorded as owned by the adapter. Controllers own networking, native picker/player operations, session, draft and retry; widgets/screens use shared Cirvia theme/ProfileAvatar/UnicodeEmojiPicker.

Rail receives real own/friend groups and seen flags, not post authors. Create supports gallery photo/video and existing camera photo; explicit crop writes new bytes, preview alone does not rewrite the file. Server remains authoritative for type/codec/size/duration/quota. Upload progress uses sent bytes; retry preserves UUID/intent, cancel is not success, navigation is locked while commit outcome is pending. Error/permission states retain caption.

Viewer uses serverNow/expiresAt with a conservative monotonic deadline. Keyboard/hold/progress pause never extends expiry. Resume reauthorizes before display; periodic authorization preserves a focused Unicode draft. Expiry/session/background/route leave clears image state, evicts MemoryImage and disposes player. Late responses are discarded. Own menu/dialog pauses progress while expiry continues.

Reply persists STORY_REPLY through existing private Chat, validates the canonical returned message and refreshes Inbox. Stable UUID survives retry/revalidation. ChatStoryRepliesController resolves current short-lived previews; StoryReplyCard displays authorized author/caption/media type plus reply text without caching a thumbnail/media snapshot. Tap revalidates before Viewer loads bytes; unavailable hides reference metadata and retains private Chat text.

AppRouter allocates controllers once per route for /create-story and /story-viewer. Existing bottom navigation and Light/Dark/#2563EB tokens are reused. No package/lockfile/Android edits in T31.7. Actual test/analyze/live HTTP+WebSocket results and Android QA limitations: project/docs/reports/t31_7-stories-implementation.md.

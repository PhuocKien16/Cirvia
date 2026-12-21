# Stories 24h — 0043 / V17

Owner separately approved Backend 0043-A and V17. Active contracts: project/contracts/stories.openapi.json and the additive Chat contract. No public media/raw BLOBs.

Controller → StoryService/StoryMediaService/ChatService → own repositories. StoryAccessService is the public permission boundary used by Chat. User/Friend/Block access uses public services; repositories never join another module's tables. Entities reuse the existing UTC microsecond JDBC type as a technical mapping, not a foreign data repository. PrivateMediaFacade shares native validation/private filesystem primitives; Story retains its own upload rows, keys and cleanup.

Access: owner or ACCEPTED friend, both ACTIVE, no block in either direction; admin does not bypass. Each metadata/media/seen/reply/preview checks current access. StoryClock sets publish +24h; expiry precedes cleanup and is checked inside streaming reads. Authenticated private GET/HEAD/Range, no-store/nosniff; no credential query/public/static URL.

IMAGE JPEG/PNG/WebP ≤5 MiB/20MP; VIDEO MP4 H.264 + optional AAC ≤15s/10 MiB/1080p, including full decoded duration validation. UUID reserve → bounded bytes/SHA-256 → version/5-minute lease → READY → atomic unique claim. Staging1h, 10 init/rolling24h including failed/deleted, 5 active Stories. Ordered User locks serialize quota/claim. Changed retry intent conflicts.

Feed groups paginate by latest createdAt/id. Candidate scans are bounded, with bulk public social checks; an empty page can still have nextCursor. Seen ACK uses the Story lock and `(story_id,viewer_id)` uniqueness; own views do not count. Count is owner-only; no fake viewer list/view notification.

Story reply delegates top-level transaction/retry to ChatService: ordered User → conversation → Story locks, atomic canonical get/create + STORY_REPLY, recheck before insert. Failed pair transactions end before retry and leave no empty conversation/event. Existing AFTER_COMMIT events, sequence/read/unread and Chat inbox notifications are reused. Exact replay returns committed history without another write/event, including an unavailable Story reference; purge ends Story-ID replay lookup.

Chat persists text + nullable story_id only. Batch previews check membership then current Story access, returning story=null when unavailable; media/author/caption are not message/WS snapshots. Generic notification preview is “Đã trả lời tin của bạn”. Cleanup releases only Story pointers, retaining private message text/type/read cursors.

Cleanup batches100 every60s by default, independent of access expiry. Failed deletes retain keys. Unpublished quota rows stay at least24h, tombstones30d; purge releases Chat pointers before deleting views/Story/upload. FK RESTRICT never cascades Chat history. Cleanup deadlines are targets under healthy scheduler/storage; failed operations retain retry state without reopening media.

Defaults: app.stories.cleanup-enabled=true, cleanup-delay-ms=60000; existing private root/FFprobe/FFmpeg config applies. SecurityConfig adds the401 entry point only for new Story paths; existing auth/session behavior remains. Test results, verified V17 backup/preservation and device limitations: project/docs/reports/t31_7-stories-implementation.md.

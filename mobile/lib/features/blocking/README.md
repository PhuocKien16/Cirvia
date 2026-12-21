# blocking — Task 11

Real BlockingApiRepository → BlockingController → screens/widgets, injected through ServiceLocator. No HTTP or block rules in widgets, no runtime mock users/statuses. Actions use FriendRequestController's per-user mutation lock and only update after the server confirms. Blocked list uses server pagination, IDs, avatars/names and timestamps with retry/empty/loading/error states. Dialog confirmation is required for block and unblock.

Profile uses the existing relationship endpoint's UNAVAILABLE/blockedByMe fields: only the caller's own block is exposed. Restricted profiles erase cached posts/identity and show a generic unavailable screen with one's own unblock action. Search, friends/count, pending detail and Task 10A notification state refresh/invalidate through existing relationship revisions. Session clear discards in-flight responses and public profile caches.

Unblock sends DELETE, then reads authoritative relationship state; reverse blocking remains UNAVAILABLE. DELETE 204 followed by profile/relationship 404 still confirms removal of the caller's direction while the target is unavailable, not restored friendship. Widget/controller/API tests are in mobile/test/user_blocking_test.dart; all fixtures remain inside tests.

The approved shared community feed remains visible. New direct interactions may be rejected by the server with Vietnamese feedback. Replies submit the selected comment ID so the backend can check its author before flattening; UI grouping continues to use the root. No changes to dependencies, auth/session storage or Web Admin.

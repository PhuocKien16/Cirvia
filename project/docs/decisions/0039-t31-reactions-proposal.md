# 0039 — T31A: Reactions audit and approval proposal

Date: 19/11/2026, Asia/Bangkok. **APPROVED AND EXECUTED.** Owner explicitly approved: **“Duyệt V15 và áp dụng sau backup”**. V15 was verified on a restored isolated copy and applied to the main database after a fresh verified backup; 26 legacy Like pairs/timestamps and all previous table row counts remained unchanged. Evidence: `.guard/t31/live-migration.json`, `backup-manifest.json`, `isolated-migration.json`. The audit/proposal below preserves the reviewed design; current phase results are in the T31 report. No T32.

## Actual inventory

| Area | Present | Missing / impact |
|---|---|---|
| Database | Flyway V1–V14 successful; MariaDB 10.11.16 through MySQL Connector/J; post_likes PK(user_id,post_id), two real FKs, created_at | No reaction_type or comment reaction/like table; V15 is the next candidate, not allocated/applied |
| Existing data | 26 post_likes rows; baseline SHA-256 of ordered user/post/created_at in local evidence | Must preserve every pair and original timestamp; no clear/reseed/copy into competing source |
| Posts API | POST/DELETE `/api/v1/posts/{postId}/like`; 200 `{liked,likeCount}`; Post DTO has `likeCount`/`isLiked` | No set/switch/summary reaction API; contract root describes legacy endpoints |
| Likes implementation | LikeController → LikeService → PostLikeRepository; batch summary per post page | PostLike has no enum/type; current unlike deletes own row without checking target visibility and then returns count |
| Comments API | GET/POST `/api/v1/posts/{postId}/comments`, DELETE `.../{commentId}`; one-level replies | No reactions, comment like fields, edit endpoint or edit UI |
| Comment privacy | Published/nondeleted post/comment/root checks in public query; block/ACTIVE checks on creation | GET controller/service currently has no viewer parameter; adding personalized reaction summaries requires current viewer authorization before returning counts |
| Notifications | FriendNotificationService only; types FRIEND_REQUEST/FRIEND_ACCEPTED; Chat notifications follow T29 | No current like/reaction notification workflow; do not add notifications or spam on switch/retry |
| Flutter post surfaces | Feed, Detail, own/public Profile and Saved all use PostCardWidget/PostInteractionBar | Like mutation/count state currently exists across PostController/ProfileController/Detail; reaction state must use a shared controller rather than duplicate these paths |
| Flutter comment surfaces | InlinePostDiscussion includes root/reply tiles and shared multiline composer | No comment reaction button or emoji action; no separate standalone Comments screen in current flow |
| Emoji | T29 ChatEmojiPicker, Unicode palettes, cursor insertion/backspace and existing tests; Flutter characters support already available | Reuse/extract shared picker with compatibility wrapper; guard grapheme selection/composing/focus and keyboard layout |

Relevant source: `backend/src/main/java/vn/cirvia/{likes,comments,posts,blocking,users,auth,notifications,moderation}`, Post/Comment contracts, `mobile/lib/features/{posts,comments,feed,profile,chat}` and associated tests were inspected. The source README is historical; current entities/migrations/services are the implementation evidence.

JDBC audit ran read-only with rollback, **WRITE_STATEMENTS_EXECUTED=0**, without starting Spring/Hibernate/Flyway. `SHOW CREATE TABLE` confirms the actual structure. Both content columns are `utf8mb4_unicode_ci`; a SELECT-only prepared-statement round trip preserves Vietnamese, combining marks, skin-tone/ZWJ/family/flag/heart emoji and UTF-8 bytes. This does **not** claim a persisted comment/restart test. No charset migration is proposed.

Read-only request to the running server's `/v3/api-docs` timed out. Runtime API availability is unverified; no endpoint was inferred from a successful live response. Evidence: `.guard/t31/schema-audit.txt`, `.guard/t31/runtime-api-audit.json`, source baseline and Git inventory.

## Proposed schema: extend existing associations

Review [exact proposed SQL](0039-t31-reactions-proposal.sql). It is outside active migration locations.

1. Add `post_likes.reaction_type VARCHAR(8) ASCII BIN NOT NULL DEFAULT 'LIKE'`, a CHECK for exactly seven types and `(post_id,reaction_type)` summary index. Preserve PK, FKs and created_at. Existing rows automatically represent LIKE through the default, without an UPDATE/INSERT data backfill.
2. Create `comment_reactions` with PK(user_id,comment_id), actual users/comments FKs, the same seven-type CHECK, created_at and `(comment_id,reaction_type)` index. No extra polymorphic table, duplicate post-reaction table or stored counter.
3. Keep existing content/Chat/media/notifications/session/moderation tables and all applied migrations unchanged. Existing FK CASCADE convention is retained; ordinary hide/delete operations remain soft deletes and do not purge stored reactions.

Both DB constraints and service validation enforce LIKE, LOVE, CARE, HAHA, WOW, SAD, ANGRY. Storage uses canonical ASCII IDs; emoji belong to the presentation catalog, never a substitute for a validated type.

## Legacy compatibility decision included in approval

Keep legacy **Like** semantics exact: `likeCount` counts **LIKE only**, `isLiked` means viewer's active reaction is **LIKE**. All 26 current rows remain LIKE, so all pre-existing counts/flags are identical immediately after migration. New UI uses reactionSummary.totalCount / myReaction for all seven types.

| Legacy operation / field | Proposed semantics |
|---|---|
| POST `.../like` | Idempotently set LIKE through the common reaction service; a pre-existing LOVE switches atomically to LIKE; response stays 200 `{liked:true,likeCount}` |
| DELETE `.../like` | Remove caller's LIKE only. If their active type is LOVE/etc., leave it intact; still 200 `{liked:false,likeCount}`. New DELETE `/reaction` removes any active type |
| Post DTO `likeCount` / `isLiked` | LIKE-only count and viewer LIKE flag; existing field types/names stay intact |
| New `reactionSummary` | Total, seven-type counts and viewer's single type; added optional field on Post/Comment DTOs, not a replacement for legacy fields |

Example: A LIKE + B LOVE → totalCount=2, LIKE=1, LOVE=1, legacy likeCount=1. B's isLiked=false, myReaction=LOVE. B calling old DELETE /like leaves LOVE intact; old POST /like switches LOVE→LIKE, total stays 2 and likeCount becomes 2.

Current DELETE /like can return an actual count for an unavailable target. Preserve its 200 response shape and own-LIKE cleanup behavior, but sanitize unavailable/hidden/blocked target count to 0 rather than disclose the real count. New reaction endpoints reject unavailable targets with a generic 404. This narrowly scoped compatibility/security behavior is part of the proposal, not implemented yet.

## API and architecture after approval

[Draft API](../../contracts/proposed/t31-reactions.md) defines proposed routes, request/response and errors. None is installed in active OpenAPI/controller code yet.

- Keep controller → service → repository. Extend the `likes` module to own both associations and the canonical ReactionType; do not create a second Post service or duplicate caches.
- Public access services in Posts and Comments return authorized target context. New reaction code must not copy the existing cross-module repository coupling. Separate access services from content/summary services to avoid a PostService ↔ ReactionService dependency cycle.
- Derive user from JWT/session, reject actor IDs in request, require current ACTIVE/visibility/block access. Comments additionally require the actual post/comment relationship and visible root parent; guessing a comment ID under another post yields generic 404. ADMIN receives no private-content bypass.
- Mutations use ordered UserLockService locks for actor/relevant authors, then post/root/comment locks in stable order, current checks under READ_COMMITTED, then PK-scoped reaction upsert/delete. Legacy adapters use the same mutation path. Switch updates one row; retries with the same type/remove are idempotent. Do not implement toggle on the server.
- Read summaries for an authorized page use bounded grouped queries plus viewer CASE/lookup; reuse that result for legacy fields. No query per PostCard/comment and no content/author fields in summary responses. Add viewer context and current authorization to the existing comment read path before exposing personalized summaries.
- Existing like operations do not emit social notifications. Keep that policy; no new notification rows or changes to Chat events. Reaction mutations do not rerun content moderation.
- Reuse existing JWT entrypoint. Anonymous Posts routes currently receive a security-filter 403 before controller (the controller's null-principal 401 is not the filter policy). Do not change global SecurityConfig just to advertise a different status.

## Migration / backfill / re-run plan after explicit approval

1. Re-audit Flyway/vendor/metadata and reserve V15 only if still next. Stop if another migration/table/column/constraint occupies the names. Never enable outOfOrder or overwrite applied bytes.
2. Obtain a verified full backup on E with checksum; record row count and ordered `(user_id,post_id,created_at)` fingerprint during a maintenance window. Current audit observed 26 rows, but remeasure at execution rather than assume this number stays constant.
3. Validate approved DDL on an isolated copy, including PK/enum/FK rejection, existing rows default LIKE, all seven IDs, legacy CRUD and total stability. This validation also needs approval because it creates schema; it has **not** run now.
4. Install the reviewed SQL as a new V15 only after approval; apply with normal Flyway validation, no repair or editing V1–V14. Keep traffic paused while migration and the compatible backend become active.
5. Before new reaction writes: verify unchanged pair/timestamp fingerprint, row count and original counts/flags, every legacy row type=LIKE, no null/invalid types, empty new comment table and expected constraints/indexes. Record Flyway V15 success/checksum.
6. Backfill is the deterministic column DEFAULT; there is no bulk-copy job or duplicate-record insertion to rerun. Flyway skips successful V15 on a second migrate/validate. **Do not rerun raw ALTER/CREATE SQL.** MySQL/MariaDB DDL can partially commit: on failure, stop and compare metadata/checksums/backup; an explicit recovery plan must account for only missing steps. No automatic DROP or Flyway repair.

## Rollback and data preservation

- Before enabling non-LIKE writes, reverting application code while leaving the additive schema in place is compatible with the existing Like rows/default. Preserve the extra column/table rather than drop them.
- After LOVE/etc. exist, the original backend counts all post_likes rows as Likes and deletes any row on unlike, so a blind old-binary rollback is **not safe**. Prefer a forward fix or a compatibility build that disables new UI/mutations but understands reaction_type. Preserve/export all new reactions and original timestamps; no silent conversion to LIKE.
- A physical backup restore, DROP column/table, or purging new reactions is destructive and is **not authorized by this proposal**. Such recovery needs a separate review/approval; no rollback script is scheduled or executed.

## T31C/D plan, pending B

Shared ReactionButton/Picker/Summary use CommunityTheme (#2563EB), the seven requested emoji/labels, tap default LIKE/remove, long-press choose/switch and an accessible picker alternative. Keep post action columns, Share T30, thread structure and existing layout. One injected target-scoped controller synchronizes Post/Comment DTOs across Feed/Detail/Profile/Saved, serializes writes, ignores old-session results and reconciles uncertain outcomes from backend summaries.

T31D will reuse the existing emoji palette through a shared component with a backward-compatible ChatEmojiPicker wrapper. Preserve selection, Vietnamese draft, composition/focus, newline, reply context, send validation, safe area and grapheme boundaries; no package/lockfile upgrade is planned. `CreateCommentRequest.@Size(max=1000)` currently uses UTF-16 length; retain that existing limit rather than silently reinterpret it. There is no edit-comment endpoint/UI: do not invent a claim that editing or its moderation path already works. Testing edited comments is not applicable to the current flow; adding a comment-edit feature would be a separately scoped decision.

Test gates after approval: set/switch/remove/idempotency, two-user breakdown, concurrent legacy/new requests, real targets/root replies, blocked/missing/hidden/deleted access, no metadata/count leakage, data preservation, grouped query counts, notification/moderation/Share/Chat/Saved regressions; Unicode comment create/reload and picker cursor/grapheme/keyboard tests. No Android build/run/clean or commit/push is included.

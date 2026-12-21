# T31 reaction API — approved review history

Source audit: [ADR 0039](../../docs/decisions/0039-t31-reactions-proposal.md). The owner approved “Duyệt V15 và áp dụng sau backup”; V15 and T31 were implemented afterward. This document retains the reviewed design. The current implemented contract is [reactions.openapi.json](../reactions.openapi.json), referenced by active openapi.yaml. This historical draft is not a runtime router.

## Proposed operations

| Method | Proposed route | Behavior |
|---|---|---|
| PUT | `/api/v1/posts/{postId}/reaction` | Set/switch caller's one active post reaction |
| DELETE | `/api/v1/posts/{postId}/reaction` | Remove caller's active reaction, any type; repeated delete harmless |
| GET | `/api/v1/posts/{postId}/reactions` | Current authorized post summary |
| PUT | `/api/v1/posts/{postId}/comments/{commentId}/reaction` | Set/switch caller's one active comment reaction |
| DELETE | `/api/v1/posts/{postId}/comments/{commentId}/reaction` | Remove caller's active comment reaction; repeated delete harmless |
| GET | `/api/v1/posts/{postId}/comments/{commentId}/reactions` | Current authorized comment summary, including valid one-level replies |

PUT request is exactly `{ "type": "LOVE" }`. Type is one of LIKE, LOVE, CARE, HAHA, WOW, SAD, ANGRY; reject null/unknown/case variants and unsupported fields such as userId. DELETE/GET have no actor/body parameter. Identity is exclusively authenticated principal/session.

All successful operations return 200 with the authoritative summary:

```json
{
  "totalCount": 2,
  "counts": {"LIKE": 1, "LOVE": 1, "CARE": 0, "HAHA": 0, "WOW": 0, "SAD": 0, "ANGRY": 0},
  "myReaction": "LOVE",
  "likeCount": 1,
  "isLiked": false
}
```

This is a contract example, not a mock/runtime result. Always emit seven count keys, including zeros; totalCount=sum(counts), likeCount=counts.LIKE, isLiked=(myReaction==LIKE). myReaction may be null. No author details, content, media, reacting-user lists or IDs in the summary.

Existing Post and Comment DTOs would add optional `reactionSummary` with this shape. Their existing fields remain. For posts, top-level legacy `likeCount`/`isLiked` equal the values in reactionSummary. Existing list operations batch-compute summaries for their authorized result set; they must not request one summary per item from Flutter.

## Authorization and errors

- Require active authenticated actor; no ADMIN bypass. Post must be PUBLISHED/nondeleted/accessible under current two-way block rules and relevant account policy.
- For comments, check actual post/comment association, comment availability, parent/root validity and block access to relevant authors. Check before counts or mutation. Missing, hidden, deleted or inaccessible targets return generic 404 without counts/content.
- 400 invalid request/type/ID; 404 unavailable target; 409 only for a real concurrency conflict that cannot be reconciled. Repeated same PUT/DELETE succeeds idempotently, not 409.
- Preserve the current Posts security entrypoint: anonymous requests are rejected by the filter with 403; do not promise 401 without a separately reviewed security change. Auth/session failure handling follows existing backend behavior.
- Summary responses are viewer-specific: `Cache-Control: private, no-store`. Do not expose counts for unavailable targets through response/error/notifications.

## Existing Like API remains

POST/DELETE `/api/v1/posts/{postId}/like` remain 200 `{liked:boolean,likeCount:number}`. POST maps to LIKE, DELETE removes LIKE only, non-LIKE rows remain. Counts/flags remain LIKE-only. The unavailable-target legacy DELETE response retains 200 but uses zero count; it never discloses the real private count. Exact semantics and rollback limitation are part of ADR 0039 approval.

No comment-edit, reaction notification, reactor-list, realtime-reaction, group-chat or new authentication API is proposed. Existing notification policy emits no Like events. No changes to Chat/Share endpoints or Web Admin contract.

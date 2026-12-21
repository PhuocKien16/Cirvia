# blocking — Task 11

Directional user_blocks, UNIQUE(blocker, blocked), RESTRICT FKs and no-self CHECK. V8 approved only for isolated verification databases; main database not deployed. No reasons, suspension or content deletion.

UserBlockService commands take actor from the authenticated controller, lock Users in sorted order through UserLockService, then call FriendRequestService to retain/cancel/remove the canonical relationship and resolve Task 10A pending notifications in the same transaction. POST is idempotent 200; DELETE is idempotent 204 and affects only the actor's direction. Unblock may remove a block of a now-suspended target and never restores friendship or pending requests.

BlockPolicyService is independent of UserService/PostService so it cannot introduce a dependency cycle. Normal reads use the pair policy; direct social writes check currentBetween with a locking read after ordered User locks. This matters on MySQL REPEATABLE READ when a previous post SELECT established an older snapshot. Search/friends/pending repositories filter blocked pairs in the database, including matching counts.

Task 14 user clarification supersedes the original shared-feed exception: either block direction denies viewing each other's posts in feed/detail, saving, full profile/user posts, ordinary search/friends visibility, friend requests and new direct likes/comments/replies. Keep stored content/comments/reporting/history. Reply checks include selected author and stored root author. Unlike and deletion of one's own content retain existing permissions. No push/chat/general notifications. See decision 0013 and updated integration tests.

Contracts in project/contracts/openapi.yaml; approved decision 0009; tests in src/test/java/vn/cirvia/blocking. Tests include authenticated A/B/C, both directions, DTO privacy, pagination, retry, concurrent block/send/accept/unblock, deterministic old-snapshot like/comment and notification-failure transaction rollback. Runtime never seeds blocking fixtures.

# T31 reactions

Domain defines the seven canonical types, one Post/Comment target, server summary and a read-observer boundary.
Data calls the real PUT/DELETE reaction and GET reactions REST operations through ApiClient; no mock runtime.
Presentation uses one injected ReactionController via ReactionScope. Post/Comment/Profile/Saved repositories
publish batched DTO summaries with session/read/mutation stamps. Old page responses cannot overwrite a new
mutation or login; logout discards embedded summaries too. Mutation counts change only after server confirmation;
uncertain outcomes reconcile with GET. No per-card HTTP requests on normal page rendering.

ReactionButton/ReactionSummaryView reuse PostActionButton and CommunityTheme; tap LIKE/remove, long-press for
seven choices, summary tap for the authorized reactor list. PostCard/PostInteractionBar and comment tiles
are the shared surfaces. Existing legacy Like callbacks remain for compositions without the integration scope.

Comment emoji UI uses shared UnicodeEmojiPicker/EmojiEditing, also behind the T29 ChatEmojiPicker compatibility
wrapper. No dependencies, lockfile, Android config or navigation routes are changed for T31. See ADR 0039/report.

ADR 0041 adds the approved Post/Comment GET reactions/users APIs. Reactor/VisibleReactionSummary/ReactorPage
are decoded in the data layer; widgets use ReactorListController through the existing injected repository.
The sheet shows server-filtered public identities, All/type tabs, pagination, retry and empty states. It uses
ProfileAvatar and existing Profile routes; returning revalidates the list. Generation/session stamps discard
late tab/page responses; target mutations reload page zero, later-page count changes restart paging, and
401/403/404 or session changes remove cached identities. Visible counts never overwrite the legacy aggregate;
closing the sheet refreshes that aggregate separately. No mock runtime, backend schema or Android build change.

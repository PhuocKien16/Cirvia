# moderation — FIX-T25B

`/moderation` uses the existing W1 shell/ADMIN guard and the real Backend V13 history APIs. Presentation calls an
injected `ModerationRepository` through `createModerationState`/`useModeration`; only its API adapter uses core HTTP.
No runtime mock, local history, synthetic KPI or manual OpenAI request exists in this feature.

Read calls: `/admin/moderation/status`, `/analyses`, `/analyses/{id}`, `/statistics`. Search/filter/page execute
on the server. Cards and status chart use full-result statistics, never a page's row count. Blank numeric ranking
stays blank; raw category scores (0–1) and rule priority are shown separately. Model flags remain nullable.

The UI distinguishes API_MISSING, SCHEMA_MISSING, database/network/server failures, disabled/missing key,
provider failure/timeout, genuine successful empty history, and successful records. ADMIN session changes clear
list/detail/status immediately; stale responses cannot rehydrate them. Source text is shown only for the analyzed
fingerprint, and content links reuse existing post detail/comment management. Reports and content controls stay
separate from AI advice. No fabricated manual review state or unsupported enforcement operation is offered.

T25-POLISH localizes category/reason labels at presentation while retaining technical keys and query values.
Raw category numbers are available in the detail's JSON section; Cirvia's optional 0–100 score remains separate
and null while ranking is disabled. `sourceState` from the Backend distinguishes edited/deleted/parent-deleted,
unavailable and superseded analyses; 403 is an access error and clears cached data. An unavailable source never
shows a positive publication badge. No thresholds/weights, MySQL/Flyway or T26 workflow are changed.
Scoring proposal: [decision 0034](../../../../project/docs/decisions/0034-t25-polish-risk-scoring-proposal.md).

Historical scaffold: [T25B report](../../../../project/docs/reports/t25b-ai-moderation-center.md).
Current pipeline: [FIX-T25B decision](../../../../project/docs/decisions/0033-fix-t25b-durable-history.md).

T31.8 adds actual durable queue/global counts, exact model and local-time date filters, correct analysis attempt
numbers and persistence-pending warnings. ModerationQueue, ModerationTestLab and ModerationRetryDialog reuse
PrimeVue and Cirvia tokens. Test Lab and retry use injected API repositories through separate session-scoped
application state; components make no HTTP calls. Authorization failure clears the center's protected data too.
Test Lab handles synthetic text only and displays real result/failure without adding production history/KPI.
Manual reanalysis requires explicit confirmation, current job version and reason; it uses the owner-approved V18
durable audit, UUID replay, rate/cooldown limits and after-commit dispatch. No automatic enforcement is added.
Risk score stays unconfigured/null; raw 0–1 values are model signals, not verified violation probability.
Contract: project/contracts/moderation.openapi.json. Vietnamese implementation/evaluation:
[T31.8 report](../../../../docs/ai/CIRVIA_AI_UPGRADE_AND_EVALUATION.md).

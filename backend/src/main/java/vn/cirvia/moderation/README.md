# moderation — T31.8 (nâng cấp từ FIX-T25B)

V13 was explicitly approved and applied after a verified backup on 18/11/2026. `moderation_jobs` is a durable
transactional outbox; `moderation_analyses` stores real provider attempts and policy results. The implementation
and current read contract supersede the in-memory-only limitations in the original T25A report.

Automatic, observe-only text classification. `PostService.createPost/updatePost` and `CommentService.createComment`
call `ModerationTrigger` with the saved ID and trimmed text. Only after a successful commit does the trigger submit
to the bounded `DurableModerationService` worker. Job registration joins the source transaction; rollback removes
the job too. Provider failures never rollback committed content. A dispatcher recovers queued jobs and expired
worker leases after restart. No bulk analysis/backfill of existing content is triggered at startup.
Comment edit has no existing backend endpoint and is not added by T25A.

`ModerationProvider` abstracts transport. `OpenAiModerationProvider` uses the existing Spring RestClient for only
`POST https://api.openai.com/v1/moderations`, text/model only, with bounded payload/response, connect/read timeouts,
at most two attempts and limited backoff. 401/403, quota, long Retry-After and invalid schema are not busy-retried.
`TextRedactor` minimizes recognizable email/phone/credential patterns; no profile/session/attachment data is sent.
No raw text, Authorization header, API key, response body or provider exception message is logged.

`ModerationPolicy` keeps raw flags/scores/input types separate from advisory action/priority/reasons/version.
Severe category flags bypass any low ranking score. Numeric priority is disabled by default and has no default
thresholds; explicit versioned configuration/calibration is required. WARNING is not emitted without an approved
policy. Missing/failed scans never produce ALLOW. `ReviewOrdering` is a comparator, not a heap.

Dedup includes target type/ID, exact content fingerprint, configured model, rule/ranking version and redaction
version. Valid completed results are reused across restart; errors use a short cooldown. Changed content supersedes
the previous job. Real results received during a concurrent edit remain in history, with old text unavailable;
they never classify the edited text. No source text is copied into moderation tables. JDBC owns only the two new
tables; public source services in posts/comments provide authorized context without cross-module repository access.

If the two tables are absent, the legacy bounded `ModerationEngine` remains an explicitly non-durable fallback.
The ADMIN status reports SCHEMA_MISSING and the UI does not misrepresent its RAM observations as stored history.
Storage errors return safe errors, not invented empty pages.

ADMIN-only GETs: `/api/v1/admin/moderation/status`, `/analyses`, `/analyses/{id}`, `/statistics`.
List/stats filter in SQL over latest current jobs or all historical attempts; aggregates cover the whole filtered
result. Hidden context is ADMIN-only; deleted or changed text is null. USER/public DTOs expose no internal results.
Exact DTOs, filters and nullable/error semantics are in `project/contracts/openapi.yaml`.

T25-POLISH adds read-only `sourceState` to list/detail: CURRENT, EDITED, DELETED, PARENT_DELETED,
UNAVAILABLE, ANALYSIS_SUPERSEDED. It uses authorized source metadata/fingerprint, without storing a new
column. Missing source does not imply deletion; deletion of the parent post does not imply deletion of the
comment itself. Access restriction remains a 403 boundary, not a fabricated record state. Source adapters
return an internal availability enum; the worker's available/unavailable behavior is unchanged.
Numeric scoring is still disabled pending approved weights/thresholds. Proposal and implementation scope:
[decision 0034](../../../../../../../project/docs/decisions/0034-t25-polish-risk-scoring-proposal.md).

Default `CIRVIA_MODERATION_ENABLED=false`. Backend-only `OPENAI_API_KEY` and `CIRVIA_MODERATION_MODEL` configure
the provider. Spring imports Git-ignored `backend/.env.local` from root cwd or `.env.local` from backend cwd as
properties (`NAME=value`, no shell `export` or surrounding quotes). Process environment takes precedence.
`.env.example` remains a template; never put keys in VITE variables. Status exposes only a keyConfigured boolean,
not the key or its value/length. A successful call in a different PowerShell session does not configure the JVM.
Local config import is inactive for the test profile; application-test.yml defaults moderation off and key blank.
Provider tests opt into their isolated test configuration/HTTP stub; normal tests never use a developer's real key.
T31.8 adds the ADMIN-only synthetic Test Lab and explicitly audited manual retry described below.
No auto-hide/delete/lock, warning notification or Report review transition is added.

## T31.8

The V13 transactional outbox/source fingerprint and observe-only boundary are preserved. Initial job cycles
have at most two worker claims; each claim has at most two HTTP attempts. Only TIMEOUT, NETWORK_ERROR and
UPSTREAM_UNAVAILABLE schedule one further claim using next_attempt_at and the configured failure cooldown.
Old FAILED rows without a scheduled next_attempt_at are not silently retried. Authentication/quota/model/schema
errors are visible and never automatically busy-retried. An expired final lease stops FAILED; the queue reports
WORKER_OUTCOME_UNKNOWN when no analysis was stored for that claim, without fabricating a provider result.

If a real result cannot be written, DurableModerationService retains only its result/decision/job metadata in a
bounded process-local cache (workers + queueCapacity), reserves capacity before provider I/O and retries the same
database write before making further provider calls. Complete is idempotent by job/attempt, including an uncertain
commit acknowledgment. Status exposes persistencePending; a successful analysis KPI requires a stored analysis.
Shutdown/crash can lose that RAM result; lease recovery is bounded, not exactly-once provider billing.

BudgetedModerationProvider applies shared process-local limits: default 30 analysis admissions/minute, 400/hour,
at most two concurrent; each admission may use two HTTP attempts. Configure app.moderation.budget.per-minute
and per-hour within validated bounds. These are operational caps, not calibrated model policy or cluster-wide quotas.

ADMIN GET /jobs returns actual durable queue rows/global counts. Analyses/statistics also filter exact configured
or returned model and from/to timestamps; analysisAttempt identifies the actual stored attempt independently of
job lifetime attempts. Category reasons are stable-sorted; missing ranking input stays unscored, unknown weights
are rejected. Numeric ranking remains off and needs separate calibration/approval (0034).

ADMIN POST /test-lab accepts only synthetic text (3000 UTF-16 units), acknowledgment and UUID. It uses the same
provider/policy but has NO persistence/content/report/notification dependency. Limits: 6 new requests/minute,
20/hour/Admin, 2 concurrent, bounded cache 256 results / 256 active actor budgets. Exact actor/UUID/fingerprint
replay returns the same real result for 15 minutes in this process; conflicts/in-progress return 409. No history/KPI
write. Real transport smoke evidence is separate from stubbed tests and does not measure accuracy.

Owner approved decision 0044 / V18 after backup. It only creates moderation_admin_requests (audit metadata).
POST /jobs/{id}/retry checks current ACTIVE ADMIN, job/source/fingerprint/config/version, explicit reason and UUID.
Audit and requeue commit atomically, dispatch after commit; exact replay never requeues. Limits: 3 new requests
per Admin/hour (durable audit), 30 second per-job cooldown. Each audited cycle adds at most two worker claims
without resetting historical attempts. GET /jobs/{id}/requests pages genuine audit metadata. No bulk replay or
content backfill. Missing V18 leaves automatic V13 moderation available and manual retry unavailable.

Provider failure attempts=0 means no confirmed adapter attempt count for PROVIDER_FAILURE, not a guarantee
that an unexpected transport failure could not have incurred a charge. UI labels it unknown.

New contracts: project/contracts/moderation.openapi.json and additive fields in openapi.yaml.
Vietnamese audit/evaluation: docs/ai/CIRVIA_AI_CURRENT_WORKFLOW.md and CIRVIA_AI_UPGRADE_AND_EVALUATION.md.

Historical schema review and policy rationale are in
[ADR 0028](../../../../../../../project/docs/decisions/0028-t25a-moderation-proposal.md).
Implementation, deployment and tests: [FIX-T25B decision](../../../../../../../project/docs/decisions/0033-fix-t25b-durable-history.md).

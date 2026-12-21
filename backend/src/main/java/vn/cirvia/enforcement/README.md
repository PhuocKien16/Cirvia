# enforcement — T26A checkpoint A

Only isolated, side-effect-free transition policies exist. Nothing in this module is a Spring bean, controller,
entity or repository. No live request calls these policies, changes visibility, writes audit rows or creates notifications.

- `EnforcementPolicy`: ACTIVE ADMIN, mandatory reason, expected revision, HIDE/RESTORE plans using the existing
  PUBLISHED/HIDDEN/DELETED enum. No resurrection, no restore through an unavailable parent or an unattributed
  legacy hide; same-state plans have changed=false. The public-visibility predicate includes both comment parents.
- `AppealPolicy`: owner-only submission for a recorded active HIDE, one appeal per decision, ACTIVE ADMIN review,
  terminal-state/stale checks. Proposed SUBMITTED/ACCEPTED/REJECTED statuses are not persisted enums yet.
  Accepting an appeal has no visibility or notification side effect.

Actor/snapshot inputs must later come from authenticated server state and locked public module services. Pure
tests do not prove HTTP authorization, transactional concurrency, notification deduplication or query/media safety.
Callers must skip side effects for unchanged plans; durable command keys, audits and inbox rows require approval.

Checkpoint matrix, proposed SQL/API, numbering and media compatibility gate:
[ADR 0030](../../../../../../../project/docs/decisions/0030-t26a-enforcement-proposal.md).
Actual tests and blocked integration: [T26A report](../../../../../../../project/docs/reports/t26a-enforcement-backend.md).

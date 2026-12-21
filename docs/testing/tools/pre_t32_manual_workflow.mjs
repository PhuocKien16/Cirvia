// Actual human-triggered moderation/privacy actions on PRE-T32 synthetic fixtures only. No AI requests.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { randomUUID } from 'node:crypto'
const root = resolve(process.argv[2] || process.cwd()), task = resolve(root, '.guard/pre_t32')
const ready = JSON.parse(readFileSync(resolve(task, 'server-ready.json'), 'utf8')); assert.equal(ready.schema, 'cirvia_pre_t32_20261120_001')
const base = `http://127.0.0.1:${ready.port}/api/v1`, dir = resolve(root, 'docs/testing/evidence/pre_t32')
const live = JSON.parse(readFileSync(resolve(dir, 'live-results.json'), 'utf8')), cases = live.cases
const result = { startedAt: new Date().toISOString(), mode: 'REAL_REST_MYSQL_SYNTHETIC_MANUAL_ACTIONS', aiRequests: 0, checks: [], result: 'RUNNING' }
const save = () => writeFileSync(resolve(dir, 'manual-workflow.json'), JSON.stringify(result, null, 2))
const before = JSON.parse(readFileSync(resolve(task, 'provider-observations.json'), 'utf8')).admissions
async function api(method, path, token, body, expected = 200) {
  const r = await fetch(base + path, { method, headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(body === undefined ? {} : { 'Content-Type': 'application/json' }) }, body: body === undefined ? undefined : JSON.stringify(body) })
  assert.equal(r.status, expected, `${method} ${path}: ${r.status}`); const raw = await r.text(); return raw.trim() ? JSON.parse(raw) : null
}
function check(id, outcome, details = {}) { result.checks.push({ id, outcome, ...details }); save(); console.log(`${id}=${outcome}`) }
try {
  const admin = (await api('POST', '/auth/login', null, { email: 'admin@cirvia.vn', password: 'Admin@Cirvia2026!' })).token
  const user = (await api('POST', '/auth/login', null, { email: 'user@cirvia.vn', password: 'User@Cirvia2026!' })).token
  const target = cases.find(c => c.id === 'VI11')
  const report = await api('POST', '/reports', admin, { targetType: 'POST', targetId: target.targetId, reason: 'HARASSMENT', detail: 'PRE-T32: yêu cầu người kiểm duyệt xem dữ liệu tổng hợp.' }, 201)
  assert.equal(report.state, 'PENDING')
  const reviewed = await api('PATCH', `/admin/reports/${report.id}/review`, admin, { expectedState: 'PENDING', state: 'REVIEWED', resolutionNote: 'PRE-T32: Admin đã đọc kết quả AI; đây là review thủ công trên fixture.' })
  assert.equal(reviewed.report.state, 'REVIEWED'); assert.ok(reviewed.report.reviewedById); assert.ok(reviewed.report.reviewedAt)
  assert.equal(reviewed.targetVisibility, 'PUBLISHED')
  await api('PATCH', `/admin/reports/${report.id}/review`, admin, { expectedState: 'PENDING', state: 'DISMISSED' }, 409)
  check('MANUAL-REPORT-REVIEW', 'PASS', { reportId: report.id, latestReviewerRecorded: true, targetStillPublished: true, staleReviewConflict: true })
  // Explicit tester DELETE uses the existing manual endpoint. This is not automated AI enforcement.
  await api('DELETE', `/admin/posts/${target.targetId}`, admin, undefined, 204)
  const deletedAi = await api('GET', `/admin/moderation/analyses/${target.detail.analysis.id}`, admin)
  assert.equal(deletedAi.contentText, null); assert.equal(deletedAi.analysis.sourceState, 'DELETED')
  const deniedRetry = await api('POST', `/admin/moderation/jobs/${target.detail.analysis.jobId}/retry`, admin, { clientRequestId: randomUUID(), expectedAttemptCount: 1, reasonCode: 'REVIEW_AGAIN' }, 409)
  assert.equal(deniedRetry.code, 'REANALYSIS_SOURCE_CHANGED')
  check('DELETED-POST-AI-PRIVACY', 'PASS', { sourceState: deletedAi.analysis.sourceState, contentText: deletedAi.contentText, retryDenied: true })
  const deletedReport = await api('GET', `/admin/reports/${report.id}`, admin)
  assert.equal(deletedReport.targetText, null)
  const retained = typeof deletedReport.report.targetSnippet === 'string' && deletedReport.report.targetSnippet.length > 0
  check('REPORT-DELETED-SNIPPET', retained ? 'FAIL' : 'PASS', { adminOnly: true, topLevelTargetText: deletedReport.targetText, nestedTargetSnippetRetained: retained, reportId: report.id, severity: 'P2', reason: retained ? 'Linked Reports returns a deleted source snippet while AI detail masks deleted text; retention/display policy needs review.' : 'Deleted snippet unavailable.' })
  const comment = cases.find(c => c.id === 'VI02')
  await api('DELETE', `/posts/${comment.postId}/comments/${comment.targetId}`, user, undefined, 204)
  const deletedComment = await api('GET', `/admin/moderation/analyses/${comment.detail.analysis.id}`, admin)
  assert.equal(deletedComment.contentText, null); assert.equal(deletedComment.analysis.sourceState, 'DELETED')
  check('DELETED-COMMENT-AI-PRIVACY', 'PASS', { sourceState: deletedComment.analysis.sourceState, contentText: null })
  const after = JSON.parse(readFileSync(resolve(task, 'provider-observations.json'), 'utf8')).admissions; assert.equal(after, before)
  result.providerAdmissionsBefore = before; result.providerAdmissionsAfter = after; result.result = result.checks.some(c => c.outcome === 'FAIL') ? 'PARTIAL' : 'PASS'; result.finishedAt = new Date().toISOString(); save()
} catch (failure) { result.result = 'FAIL'; result.failure = failure.message; save(); console.error(`PRE_T32_MANUAL_WORKFLOW_FAIL: ${failure.message}`); process.exitCode = 1 }

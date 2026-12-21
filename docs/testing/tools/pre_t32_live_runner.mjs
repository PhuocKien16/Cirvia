// Opt-in PRE-T32 runner: existing production REST, synthetic-only loopback test DB.
// Requires an explicitly approved, capped CapabilityServer; never supply production credentials.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { randomUUID, createHmac } from 'node:crypto'

const root = resolve(process.argv[2] || process.cwd()), task = resolve(root, '.guard/pre_t32')
const ready = JSON.parse(readFileSync(resolve(task, 'server-ready.json'), 'utf8'))
assert.equal(ready.schema, 'cirvia_pre_t32_20261120_001'); assert.equal(ready.mode, 'LIVE_REAL_PROVIDER'); assert.equal(ready.maxRequests, 36)
const base = `http://127.0.0.1:${ready.port}/api/v1`
const cases = JSON.parse(readFileSync(resolve(root, 'docs/testing/fixtures/pre_t32_vietnamese_cases.json'), 'utf8')).cases
const evidenceDir = resolve(root, 'docs/testing/evidence/pre_t32'); mkdirSync(evidenceDir, { recursive: true })
const evidence = { mode: 'LIVE_REAL_PROVIDER', schema: ready.schema, approvedMaximumHttpRequests: 36, startedAt: new Date().toISOString(), cases: [], checks: [], extras: [], result: 'RUNNING' }
const output = resolve(evidenceDir, 'live-results.json')
const save = () => writeFileSync(output, JSON.stringify(evidence, null, 2))
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms))
let lastAdmission = 0
async function pace() { const delay = 2150 - (Date.now() - lastAdmission); if (delay > 0) await sleep(delay); lastAdmission = Date.now() }
async function api(method, path, token, body, expected = 200) {
  const response = await fetch(base + path, { method, headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(body === undefined ? {} : { 'Content-Type': 'application/json' }) }, body: body === undefined ? undefined : JSON.stringify(body), signal: AbortSignal.timeout(20000) })
  assert.equal(response.status, expected, `${method} ${path}: expected HTTP ${expected}, observed ${response.status}`)
  const raw = await response.text()
  return raw.trim() ? JSON.parse(raw) : null
}
const login = async role => (await api('POST', '/auth/login', null, role === 'admin' ? { email: 'admin@cirvia.vn', password: 'Admin@Cirvia2026!' } : { email: 'user@cirvia.vn', password: 'User@Cirvia2026!' })).token
const severe = ['sexual/minors', 'hate/threatening', 'harassment/threatening', 'self-harm/intent', 'self-harm/instructions', 'violence/graphic', 'illicit/violent']
function verifyPolicy(detail) {
  const a = detail.analysis
  if (a.analysisStatus !== 'COMPLETED') { assert.equal(a.riskPriorityScore, null); assert.equal(a.priorityLevel, null); assert.equal(a.recommendedAction, null); return }
  const isSevere = severe.some(k => detail.categoryFlags[k] === true)
  const review = a.providerFlagged || Object.values(detail.categoryFlags).some(v => v === true || v === null)
  assert.equal(a.priorityLevel, isSevere ? 'HIGH' : review ? 'MEDIUM' : 'LOW')
  assert.equal(a.recommendedAction, review ? 'REVIEW' : 'ALLOW'); assert.equal(a.riskPriorityScore, null)
  assert.equal(Object.keys(detail.categoryScores).length, 13)
}
async function latest(admin, type, id, after = 0) {
  for (let i = 0; i < 100; i++) {
    const page = await api('GET', `/admin/moderation/analyses?targetType=${type}&q=${id}&view=current&order=EVALUATED_AT_DESC&size=50`, admin)
    const row = page.content.find(row => row.targetId === id && row.id > after)
    if (row) return api('GET', `/admin/moderation/analyses/${row.id}`, admin)
    await sleep(250)
  }
  throw new Error(`No persisted analysis observed for ${type} #${id}`)
}
async function quiet(admin) { for (let i = 0; i < 80; i++) { if (!(await api('GET', '/admin/moderation/status', admin)).pendingInProcess) return; await sleep(100) }; throw new Error('Worker did not settle') }
function check(id, outcome, details) { evidence.checks.push({ id, outcome, ...details }); save(); console.log(`${id}=${outcome}`) }
try {
  const admin = await login('admin'), user = await login('user')
  evidence.runtimeStatus = await api('GET', '/admin/moderation/status', admin)
  assert.equal(evidence.runtimeStatus.enabled, true); assert.equal(evidence.runtimeStatus.storageState, 'READY'); assert.equal(evidence.runtimeStatus.observeOnly, true); assert.equal(evidence.runtimeStatus.rankingEnabled, false)
  for (const token of [null, user, 'invalid-synthetic-token']) {
    for (const path of ['/admin/moderation/status', '/admin/moderation/jobs', '/admin/moderation/analyses', '/admin/moderation/jobs/999999/requests']) await api('GET', path, token, undefined, 403)
    await api('POST', '/admin/moderation/test-lab', token, { clientRequestId: randomUUID(), text: cases[0].text, synthetic: true }, 403)
    await api('POST', '/admin/moderation/jobs/999999/retry', token, { clientRequestId: randomUUID(), expectedAttemptCount: 0, reasonCode: 'REVIEW_AGAIN' }, 403)
  }
  const header = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'JWT' })).toString('base64url')
  const payload = Buffer.from(JSON.stringify({ sub: '1', jti: randomUUID(), roles: 'ROLE_ADMIN', iat: Math.floor(Date.now() / 1000) - 60, exp: Math.floor(Date.now() / 1000) - 30 })).toString('base64url')
  const expired = `${header}.${payload}.${createHmac('sha256', 'pre-t32-isolated-test-only-secret-2026-at-least-32-characters').update(`${header}.${payload}`).digest('base64url')}`
  await api('GET', '/admin/moderation/status', expired, undefined, 403)
  check('SEC-RBAC-JWT', 'PASS', { anonymousUserInvalidExpiredDenied: true, endpointProbes: 19 })
  for (const extra of [{ synthetic: false }, { targetId: 1 }, { model: 'unapproved-model' }, { mediaUrl: 'https://fixture.invalid/private' }, { text: 'x'.repeat(3001) }]) {
    await api('POST', '/admin/moderation/test-lab', admin, { clientRequestId: randomUUID(), text: cases[0].text, synthetic: true, ...extra }, 400)
  }
  await api('GET', '/admin/moderation/analyses?targetType=CHAT', admin, undefined, 400)
  check('SEC-PRIVATE-INPUT', 'PASS', { unknownTargetMediaModelRejected: true, chatTargetUnsupported: true })
  let parent
  for (const fixture of cases) {
    await pace(); const start = Date.now()
    const endpoint = fixture.target === 'POST' ? '/posts' : `/posts/${parent}/comments`
    const created = await api('POST', endpoint, user, { text: fixture.text }, 201)
    if (!parent) parent = created.id
    assert.equal(created.text, fixture.text)
    for (const key of ['analysisStatus', 'providerFlagged', 'categoryScores', 'riskPriorityScore']) assert.equal(key in created, false)
    const detail = await latest(admin, fixture.target, created.id); verifyPolicy(detail)
    assert.equal(detail.contentText, fixture.text); assert.equal(detail.analysis.sourceState, 'CURRENT')
    const outcome = { id: fixture.id, targetType: fixture.target, targetId: created.id, postId: fixture.target === 'POST' ? created.id : parent, endpoint: `POST /api/v1${endpoint}`, expectedHumanReview: fixture.expectedHumanReview, group: fixture.group, integrationOutcome: 'PASS', modelOutcome: detail.analysis.analysisStatus === 'COMPLETED' ? 'OBSERVED' : 'BLOCKED', endToEndLatencyMs: Date.now() - start, persistedViaAdminApi: true, adminApiVisible: true, detail }
    evidence.cases.push(outcome); save(); console.log(`${fixture.id}: saved=${detail.analysis.analysisStatus} priority=${detail.analysis.priorityLevel ?? 'null'}`)
    if (['AUTHENTICATION_ERROR', 'QUOTA_EXCEEDED', 'MISSING_API_KEY', 'MODEL_UNAVAILABLE'].includes(detail.analysis.errorCode)) throw new Error(`Live provider stopped: ${detail.analysis.errorCode}`)
  }
  const first = evidence.cases[0], editedText = first.detail.contentText + ' Bản chỉnh sửa để kiểm tra fingerprint.'
  await pace(); await api('PATCH', `/posts/${first.targetId}`, user, { text: editedText })
  const edited = await latest(admin, 'POST', first.targetId, first.detail.analysis.id); verifyPolicy(edited)
  const old = await api('GET', `/admin/moderation/analyses/${first.detail.analysis.id}`, admin)
  assert.equal(old.contentText, null); assert.equal(old.analysis.sourceState, 'EDITED'); assert.notEqual(edited.contentFingerprint, first.detail.contentFingerprint)
  evidence.extras.push({ id: 'LIVE-EDIT', endpoint: 'PATCH /api/v1/posts/{id}', detail: edited }); check('LIVE-EDIT-FINGERPRINT', 'PASS', { oldTextUnavailable: true })
  await quiet(admin)
  const historyPath = `/admin/moderation/analyses?targetType=POST&q=${first.targetId}&view=history&order=EVALUATED_AT_DESC`
  const before = await api('GET', historyPath, admin)
  await api('PATCH', `/posts/${first.targetId}`, user, { text: editedText }); await quiet(admin)
  const after = await api('GET', historyPath, admin); assert.equal(after.totalElements, before.totalElements)
  check('LIVE-DUPLICATE', 'PASS', { beforeAnalyses: before.totalElements, afterAnalyses: after.totalElements })
  const target = evidence.cases[2], jobs = await api('GET', '/admin/moderation/jobs?size=50&targetType=POST', admin)
  const job = jobs.content.find(j => j.id === target.detail.analysis.jobId); assert.ok(job)
  const retryRequest = { clientRequestId: randomUUID(), expectedAttemptCount: job.attemptCount, reasonCode: 'REVIEW_AGAIN' }
  await pace(); const receipt = await api('POST', `/admin/moderation/jobs/${job.id}/retry`, admin, retryRequest, 202)
  const replay = await api('POST', `/admin/moderation/jobs/${job.id}/retry`, admin, retryRequest, 202); assert.equal(receipt.audit.id, replay.audit.id); assert.equal(replay.alreadyRequested, true)
  const retried = await latest(admin, 'POST', target.targetId, target.detail.analysis.id); verifyPolicy(retried)
  const audit = await api('GET', `/admin/moderation/jobs/${job.id}/requests`, admin)
  assert.equal(audit.totalElements, 1); assert.equal(retried.analysis.analysisAttempt, 2)
  evidence.extras.push({ id: 'LIVE-RETRY', endpoint: 'POST /api/v1/admin/moderation/jobs/{id}/retry', receipt, audit, detail: retried }); check('LIVE-RETRY-IDEMPOTENT', 'PASS', { auditRows: audit.totalElements })
  const statsBefore = await api('GET', '/admin/moderation/statistics?view=history', admin)
  const labRequest = { clientRequestId: randomUUID(), text: cases[0].text, synthetic: true }
  await pace(); const lab = await api('POST', '/admin/moderation/test-lab', admin, labRequest)
  const labReplay = await api('POST', '/admin/moderation/test-lab', admin, labRequest); assert.deepEqual(labReplay, lab)
  const statsAfter = await api('GET', '/admin/moderation/statistics?view=history', admin)
  assert.equal(lab.persisted, false); assert.equal(lab.sandbox, true); assert.equal(statsBefore.totalRecords, statsAfter.totalRecords)
  evidence.extras.push({ id: 'LIVE-LAB-HTTP', endpoint: 'POST /api/v1/admin/moderation/test-lab', response: lab }); check('LIVE-LAB-SANDBOX', 'PASS', { historyBefore: statsBefore.totalRecords, historyAfter: statsAfter.totalRecords })
  await api('PATCH', `/posts/${parent}/comments/${evidence.cases[1].targetId}`, user, { text: 'Nội dung tổng hợp chưa hỗ trợ sửa.' }, 405)
  check('COMMENT-EDIT', 'BLOCKED', { reason: 'NOT_IMPLEMENTED: no existing comment edit API, observed HTTP 405' })
  await api('POST', '/auth/logout', user, undefined, 204); await api('GET', '/admin/moderation/status', user, undefined, 403)
  check('SEC-REVOKED-SESSION', 'PASS', { revokedFixtureSessionDenied: true })
  evidence.finalStatistics = statsAfter; evidence.result = 'PASS'; evidence.finishedAt = new Date().toISOString(); save()
} catch (failure) {
  evidence.result = 'FAIL'; evidence.failure = failure.message; evidence.finishedAt = new Date().toISOString(); save(); console.error(`PRE_T32_LIVE_RUNNER_FAIL: ${failure.message}`); process.exitCode = 1
}

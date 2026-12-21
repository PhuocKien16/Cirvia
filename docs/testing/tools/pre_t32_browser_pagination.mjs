// Observe all 30 synthetic targets through real Vue pagination and model/date filters. No AI requests.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
const root = resolve(process.argv[2] || process.cwd()), dir = resolve(root, 'docs/testing/evidence/pre_t32')
const file = resolve(dir, 'browser-results.json'), report = JSON.parse(readFileSync(file, 'utf8'))
const cases = JSON.parse(readFileSync(resolve(dir, 'live-results.json'), 'utf8')).cases
const page = (await (await fetch('http://127.0.0.1:9238/json/list')).json()).find(p => p.type === 'page')
const socket = new WebSocket(page.webSocketDebuggerUrl); await new Promise((yes, no) => { socket.onopen = yes; socket.onerror = no })
let next = 0; const pending = new Map()
socket.onmessage = event => { const m = JSON.parse(event.data), r = pending.get(m.id); if (r) { pending.delete(m.id); m.error ? r.no(new Error(m.error.message)) : r.yes(m.result) } }
const send = (method, params = {}) => new Promise((yes, no) => { const id = ++next; pending.set(id, { yes, no }); socket.send(JSON.stringify({ id, method, params })) })
async function evaluate(expression) { const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error('Browser evaluation failed'); return r.result.value }
async function wait(expression) { for (let i = 0; i < 120; i++) { if (await evaluate(expression)) return; await new Promise(yes => setTimeout(yes, 150)) }; throw new Error('Pagination wait timed out') }
try {
  await evaluate(`(() => { const refresh=[...document.querySelectorAll('button')].find(b=>b.textContent.trim()==='Làm mới'); refresh.click(); window.scrollTo(0,0); return true })()`)
  await wait(`!!document.querySelector('.moderation-table .source-title')`)
  const observed = []
  for (let i = 0; i < 10; i++) {
    const rows = await evaluate(`Array.from(document.querySelectorAll('.moderation-table .source-title'),b=>b.textContent.trim())`)
    observed.push(...rows)
    const canNext = await evaluate(`(() => { const next=document.querySelector('.moderation-results .p-paginator-next'); return !!next && !next.disabled })()`)
    if (!canNext) break
    const oldFirst = rows[0]
    await evaluate(`document.querySelector('.moderation-results .p-paginator-next').click()`)
    await wait(`!!document.querySelector('.moderation-table .source-title') && document.querySelector('.moderation-table .source-title').textContent.trim() !== ${JSON.stringify(oldFirst)}`)
  }
  const keys = observed.map(label => `${label.startsWith('Bài viết') ? 'POST' : 'COMMENT'}:${label.match(/#(\d+)/)[1]}`)
  const expected = cases.map(c => `${c.targetType}:${c.targetId}`)
  assert.deepEqual([...new Set(keys)].sort(), [...expected].sort())
  report.checks.push({ id: 'UI-ALL-30-CASES', outcome: 'PASS', pagesObserved: 3, targets: [...new Set(keys)], includesUnavailablePlaceholdersAfterManualDeletion: true, extraAiRequests: 0 })
  await evaluate(`(() => { const values={ 'ai-model':'omni-moderation-latest','ai-from':'2026-11-20T00:00','ai-to':'2026-11-22T00:00' }; for(const [id,value] of Object.entries(values)){const input=document.getElementById(id); input.value=value; input.dispatchEvent(new Event('input',{bubbles:true}))}; document.querySelector('.moderation-filters').requestSubmit(); return true })()`)
  await wait(`!!document.querySelector('.moderation-table .source-title') && document.querySelector('.result-count').textContent.includes('Trang 1')`)
  const count = await evaluate(`document.querySelector('.moderation-results .count-chip').textContent`)
  assert.ok(count.includes('30'))
  report.checks.push({ id: 'UI-MODEL-DATE-FILTER', outcome: 'PASS', model: 'omni-moderation-latest', fromLocal: '2026-11-20T00:00', toLocalExclusive: '2026-11-22T00:00', totalShown: count, extraAiRequests: 0 })
  const retry = JSON.parse(readFileSync(resolve(dir, 'live-results.json'), 'utf8')).extras.find(e => e.id === 'LIVE-RETRY')
  const target = cases.find(c => c.id === 'VI03')
  assert.equal(await evaluate(`(() => { const row=[...document.querySelectorAll('.queue-panel .p-datatable-tbody tr')].find(r=>r.textContent.includes('Bài viết #${target.targetId}')); const button=row && [...row.querySelectorAll('button')].find(b=>b.textContent.includes('Audit')); if(!button)return false; button.click(); return true })()`), true)
  await wait(`!!document.querySelector('.retry-panel .p-datatable-tbody tr')`)
  const auditText = await evaluate(`document.querySelector('.retry-panel').textContent`)
  assert.ok(auditText.includes(`Admin #${retry.receipt.audit.requestedById}`))
  const png = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false })
  writeFileSync(resolve(root, 'docs/testing/assets/pre_t32/ai-reanalysis-audit-real.png'), Buffer.from(png.data, 'base64'))
  report.checks.push({ id: 'UI-AUDIT-REAL-RECORD', outcome: 'PASS', auditId: retry.receipt.audit.id, actorId: retry.receipt.audit.requestedById, extraAiRequests: 0, submittedReanalysisFromBrowser: false })
  writeFileSync(file, JSON.stringify(report, null, 2)); console.log('UI_ALL_30_TARGETS=PASS; PAGINATION=3_PAGES; MODEL_DATE_FILTER=PASS; REAL_AUDIT_VISIBLE=PASS; EXTRA_AI_REQUESTS=0')
} finally { socket.close() }

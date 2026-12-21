// Read the already rendered real Lab result; no new AI/API requests, no UI data injection.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
const root = resolve(process.argv[2] || process.cwd()), file = resolve(root, 'docs/testing/evidence/pre_t32/browser-results.json')
const report = JSON.parse(readFileSync(file, 'utf8')), lab = report.checks.find(c => c.id === 'UI-LAB-REAL-API').response
const page = (await (await fetch('http://127.0.0.1:9238/json/list')).json()).find(p => p.type === 'page')
const socket = new WebSocket(page.webSocketDebuggerUrl); await new Promise((yes, no) => { socket.onopen = yes; socket.onerror = no })
let next = 0; const pending = new Map()
socket.onmessage = event => { const msg = JSON.parse(event.data); const request = pending.get(msg.id); if (request) { pending.delete(msg.id); msg.error ? request.no(new Error(msg.error.message)) : request.yes(msg.result) } }
const send = (method, params = {}) => new Promise((yes, no) => { const id = ++next; pending.set(id, { yes, no }); socket.send(JSON.stringify({ id, method, params })) })
const evaluate = async expression => (await send('Runtime.evaluate', { expression, returnByValue: true })).result.value
try {
  const rows = await evaluate(`Array.from(document.querySelectorAll('.lab-result .p-datatable-tbody tr'), tr => ({ flag: tr.cells[1].textContent.trim(), score: tr.cells[2].textContent.trim() }))`)
  const expected = Object.entries(lab.provider.categoryFlags).map(([key, flag]) => ({ flag: flag === null ? 'Chưa xác định' : flag ? 'Có' : 'Không', score: lab.provider.categoryScores[key].toLocaleString('vi-VN', { maximumSignificantDigits: 6 }) }))
  assert.deepEqual(rows, expected)
  report.checks.push({ id: 'UI-LAB-FLAGS-SCORES', outcome: 'PASS', rowsCompared: rows.length, formatting: 'vi-VN maximumSignificantDigits=6; raw provider values retained in JSON evidence', additionalAiRequests: 0 })
  const labels = await evaluate(`Array.from(document.querySelectorAll('.queue-filters .p-select-label'), e => e.textContent.trim())`)
  report.checks.push({ id: 'UI-QUEUE-FILTER-LABELS', outcome: labels.some(s => !s) ? 'FAIL' : 'PASS', visibleLabels: labels, severity: 'P3', reason: 'Default queue selects have accessible names but display empty labels when their selected value is empty string.' })
  await evaluate(`(() => { document.querySelector('.lab-panel').scrollIntoView({block:'start'}); window.scrollBy(0,-96); return true })()`)
  const png = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false })
  writeFileSync(resolve(root, 'docs/testing/assets/pre_t32/ai-test-lab-real-result.png'), Buffer.from(png.data, 'base64'))
  report.result = report.checks.some(c => c.outcome === 'FAIL') ? 'PARTIAL' : 'PASS'
  writeFileSync(file, JSON.stringify(report, null, 2)); console.log(`UI_LAB_EXACT_FORMATTED_SIGNALS=PASS; ROWS=${rows.length}; QUEUE_EMPTY_LABELS=${labels.filter(s=>!s).length}; EXTRA_AI_REQUESTS=0`)
} finally {socket.close()}

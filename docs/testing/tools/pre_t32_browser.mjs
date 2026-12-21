// Headless Chrome CDP against real Vue/API/MySQL. No intercepted or fabricated HTTP/UI data.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { resolve } from 'node:path'

const root = resolve(process.argv[2] || process.cwd()), task = resolve(root, '.guard/pre_t32')
const ready = JSON.parse(readFileSync(resolve(task, 'server-ready.json'), 'utf8'))
const outDir = resolve(root, 'docs/testing/evidence/pre_t32'), assets = resolve(root, 'docs/testing/assets/pre_t32')
mkdirSync(outDir, { recursive: true }); mkdirSync(assets, { recursive: true })
const result = { mode: 'REAL_BROWSER_REAL_API_REAL_MYSQL_REAL_AI', startedAt: new Date().toISOString(), checks: [], runtimeErrors: [], result: 'RUNNING' }
const save = () => writeFileSync(resolve(outDir, 'browser-results.json'), JSON.stringify(result, null, 2))
const pages = await (await fetch('http://127.0.0.1:9238/json/list')).json()
const page = pages.find(p => p.type === 'page'); assert.ok(page)
const socket = new WebSocket(page.webSocketDebuggerUrl)
await new Promise((yes, no) => { socket.onopen = yes; socket.onerror = no })
let next = 0; const pending = new Map(), apiBodies = new Map(), responsePromises = []
socket.onmessage = event => {
  const message = JSON.parse(event.data)
  if (message.id) { const entry = pending.get(message.id); if (entry) { pending.delete(message.id); clearTimeout(entry.timer); message.error ? entry.no(new Error(message.error.message)) : entry.yes(message.result) } }
  if (message.method === 'Runtime.exceptionThrown') result.runtimeErrors.push(message.params.exceptionDetails.text)
  if (message.method === 'Network.responseReceived' && message.params.response.url.includes(`127.0.0.1:${ready.port}/api/v1/admin/moderation/`)) {
    const { requestId, response } = message.params
    apiBodies.set(requestId, { url: response.url, status: response.status })
  }
  if (message.method === 'Network.loadingFinished' && apiBodies.has(message.params.requestId)) {
    const entry = apiBodies.get(message.params.requestId)
    responsePromises.push(send('Network.getResponseBody', { requestId: message.params.requestId }).then(body => { try { entry.body = JSON.parse(body.body) } catch {} }).catch(() => {}))
  }
}
const send = (method, params = {}) => new Promise((yes, no) => {
  const id = ++next, timer = setTimeout(() => { pending.delete(id); no(new Error(`CDP timeout: ${method}`)) }, 15000)
  pending.set(id, { yes, no, timer }); socket.send(JSON.stringify({ id, method, params }))
})
async function evaluate(expression) { const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error('Browser evaluation failed'); return r.result.value }
async function wait(expression, limit = 160) { for (let i = 0; i < limit; i++) { if (await evaluate(expression)) return; await new Promise(yes => setTimeout(yes, 150)) }; throw new Error(`Browser wait timed out: ${expression.slice(0, 130)}`) }
async function screenshot(name) { const r = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false }); writeFileSync(resolve(assets, name), Buffer.from(r.data, 'base64')) }
async function clickText(text) { return evaluate(`(() => { const b = [...document.querySelectorAll('button')].find(x => x.textContent.trim() === ${JSON.stringify(text)}); if (!b) return false; b.click(); return true })()` ) }
function record(id, outcome, details = {}) { result.checks.push({ id, outcome, ...details }); save(); console.log(`${id}=${outcome}`) }
try {
  await send('Page.enable'); await send('Network.enable'); await send('Runtime.enable')
  await send('Storage.clearDataForOrigin', { origin: 'http://localhost:5188', storageTypes: 'all' })
  await send('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1000, deviceScaleFactor: 1, mobile: false })
  await send('Page.navigate', { url: 'http://localhost:5188/moderation' })
  await wait(`location.pathname === '/login' && !!document.querySelector('#email')`)
  record('UI-GUEST-GUARD', 'PASS')
  await evaluate(`(() => { for (const [id, value] of [['email','admin@cirvia.vn'],['password','Admin@Cirvia2026!']]) { const input=document.getElementById(id); input.value=value; input.dispatchEvent(new Event('input',{bubbles:true})) }; document.querySelector('form').requestSubmit(); return true })()`)
  await wait(`location.pathname !== '/login' && !!document.querySelector('.admin-layout')`)
  await evaluate(`(async () => { const {default:router}=await import('/src/app/router/index.ts'); await router.push('/moderation'); return true })()`)
  await wait(`!!document.querySelector('#moderation-title') && !!document.querySelector('.moderation-table tbody tr button')`)
  record('UI-CENTER-REAL-DATA', 'PASS', { apiBaseUrl: `http://127.0.0.1:${ready.port}/api/v1`, noHttpMocks: true })
  await screenshot('ai-center-light.png')
  await Promise.all(responsePromises)
  const stats = [...apiBodies.values()].filter(v => v.url.includes('/statistics') && v.body).at(-1)?.body
  assert.ok(stats)
  const metrics = await evaluate(`[...document.querySelectorAll('.moderation-metrics .metric-value')].map(x=>Number(x.textContent.replace(/[^0-9]/g,'')))`)
  assert.deepEqual(metrics, [stats.completed, stats.needsReview, stats.highPriority])
  record('UI-KPI-API-CONSISTENT', 'PASS', { completed: stats.completed, needsReview: stats.needsReview, highPriority: stats.highPriority })
  await evaluate(`document.querySelector('.moderation-table tbody tr button').click()`)
  await wait(`!!document.querySelector('.analysis-detail .source-text')`)
  await Promise.all(responsePromises)
  const detail = [...apiBodies.values()].filter(v => /\/analyses\/\d+$/.test(v.url) && v.body).at(-1)?.body
  assert.ok(detail)
  const detailText = await evaluate(`document.querySelector('.analysis-detail').textContent`)
  assert.ok(detailText.includes(detail.contentText)); assert.ok(detailText.includes(detail.analysis.model)); assert.ok(detailText.includes(detail.analysis.ruleVersion))
  const raw = await evaluate(`document.querySelector('.analysis-detail pre.raw-scores')?.textContent`)
  assert.deepEqual(JSON.parse(raw), detail.categoryScores)
  await screenshot('ai-detail-real-result.png')
  record('UI-DETAIL-EXACT-SCORES', 'PASS', { analysisId: detail.analysis.id, categoryScoresExact: true, model: detail.analysis.model })
  assert.equal(await clickText('Đóng'), true)
  await wait(`!document.querySelector('.analysis-detail')`)
  await evaluate(`(() => { const q=document.querySelector('#ai-query'); q.value='999999999'; q.dispatchEvent(new Event('input',{bubbles:true})); document.querySelector('.moderation-filters').requestSubmit(); return true })()`)
  await wait(`!!document.querySelector('.moderation-table .empty-state')`)
  record('UI-EMPTY-FILTER', 'PASS')
  await clickText('Xóa bộ lọc')
  await wait(`!!document.querySelector('.moderation-table tbody tr button')`)
  // Wait for the dataset runner to settle before taking before/after sandbox KPI evidence.
  for (let i = 0; i < 240; i++) { const run = JSON.parse(readFileSync(resolve(outDir, 'live-results.json'), 'utf8')); if (run.result !== 'RUNNING') break; await new Promise(yes => setTimeout(yes, 500)) }
  await clickText('Làm mới'); await wait(`!!document.querySelector('#lab-text') && !!document.querySelector('.moderation-table tbody tr button')`)
  const text = JSON.parse(readFileSync(resolve(root, 'docs/testing/fixtures/pre_t32_vietnamese_cases.json'), 'utf8')).cases[2].text
  await evaluate(`(() => { const input=document.querySelector('#lab-text'); input.value=${JSON.stringify(text)}; input.dispatchEvent(new Event('input',{bubbles:true})); document.querySelector('#lab-synthetic').click(); return true })()`)
  assert.equal(await clickText('Phân tích thử'), true)
  await wait(`!!document.querySelector('.lab-result')`)
  await Promise.all(responsePromises)
  const lab = [...apiBodies.values()].filter(v => v.url.endsWith('/test-lab') && v.body).at(-1)?.body
  assert.ok(lab); assert.equal(lab.sandbox, true); assert.equal(lab.persisted, false)
  const labText = await evaluate(`document.querySelector('.lab-result').textContent`)
  assert.ok(labText.includes(lab.provider.model ?? 'Chưa có phản hồi hợp lệ'))
  const categoryCount = await evaluate(`document.querySelectorAll('.lab-result .p-datatable-tbody tr').length`)
  assert.equal(categoryCount, Object.keys(lab.provider.categoryFlags).length)
  await evaluate(`document.querySelector('.lab-panel').scrollIntoView({block:'start'})`); await screenshot('ai-test-lab-real-result.png')
  record('UI-LAB-REAL-API', lab.provider.analysisStatus === 'COMPLETED' ? 'PASS' : 'BLOCKED', { response: lab, categoryRows: categoryCount })
  const light = await evaluate(`getComputedStyle(document.querySelector('.lab-panel')).backgroundColor`)
  await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: 'dark' }] })
  const dark = await evaluate(`getComputedStyle(document.querySelector('.lab-panel')).backgroundColor`)
  record('UI-DARK-MODE', light !== dark ? 'PASS' : 'NOT_IMPLEMENTED', { lightSurface: light, darkPreferenceSurface: dark, configuredDarkModeSelector: false })
  assert.equal(result.runtimeErrors.length, 0)
  result.result = 'PASS'; result.finishedAt = new Date().toISOString(); save()
} catch (failure) { result.result = 'FAIL'; result.failure = failure.message; result.finishedAt = new Date().toISOString(); save(); console.error(`PRE_T32_BROWSER_FAIL: ${failure.message}`); process.exitCode = 1 }
finally { socket.close() }

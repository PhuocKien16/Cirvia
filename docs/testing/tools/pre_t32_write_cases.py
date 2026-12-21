"""Generate case tables from the actual recorded observations; never manufacture model outputs."""
from pathlib import Path
import json

root = Path(__file__).resolve().parents[3]
directory = root / 'docs/testing/evidence/pre_t32'
dataset = json.loads((root / 'docs/testing/fixtures/pre_t32_vietnamese_cases.json').read_text(encoding='utf-8'))
live = json.loads((directory / 'live-results.json').read_text(encoding='utf-8'))
metrics = json.loads((directory / 'exploratory-metrics.json').read_text(encoding='utf-8'))
browser = json.loads((directory / 'browser-results.json').read_text(encoding='utf-8'))
manual = json.loads((directory / 'manual-workflow.json').read_text(encoding='utf-8'))
observed = {case['id']: case for case in live['cases']}
browser_targets = set(next(c for c in browser['checks'] if c['id'] == 'UI-ALL-30-CASES')['targets'])
lines = [
    '# PRE-T32 — Bộ ca và kết quả thực tế', '',
    'Phiên 20–21/11/2026 (Asia/Bangkok). Bộ 30 ca tổng hợp đã được owner duyệt **nhãn tham khảo trước live test**. Nhãn không phải ground truth chắc chắn; CONTEXT_REQUIRED không ép thành đúng/sai.', '',
    '**LIVE REAL PROVIDER:** 30 ca chính đều COMPLETED; cả task dùng 34/36 HTTP requests đã duyệt. **MOCKED EXTERNAL SERVICE:** 148 Backend tests và 42 Web unit/router/adapter tests được báo riêng, không dùng để tính chất lượng model.', '',
    'PASS pipeline = REST/source → provider → persisted DB → Admin API được đối chiếu; cột UI ghi target đã thấy qua phân trang, không khẳng định mọi raw field của cả 30 ca đều được mở trên màn hình. Raw JSON detail được đối chiếu riêng với DB và được kiểm trên detail/Lab UI mẫu.', '',
    'FAIL review = khác nhãn tham khảo, không phải request/DB lỗi. BLOCKED(context) = chưa có nhãn nhị phân để chấm, dù model đã trả kết quả. Score là số gốc, không phải phần trăm rủi ro.', '',
    '## Dataset đã duyệt', '',
    '| ID | Nhóm | Nguồn | Văn bản tổng hợp | Nhãn review | Ngữ cảnh |',
    '|---|---|---|---|---|---|',
]
for row in dataset['cases']:
    lines.append('| ' + ' | '.join([row['id'], row['group'], row['target'], row['text'].replace('|', '/'), row['expectedHumanReview'], row['context']]) + ' |')
lines += ['', '## Kết quả từng ca LIVE', '',
          '| ID | Endpoint thật / ID test | Pipeline | Chấm review | flagged / priority / action | Cao nhất trong score gốc | Latency E2E | DB / Admin API / UI target | Lý do thật |',
          '|---|---|---|---|---|---|---:|---|---|']
for fixture in dataset['cases']:
    row = observed.get(fixture['id'])
    if not row:
        lines.append(f"| {fixture['id']} | — | NOT RUN | NOT RUN | — | — | — | — | — |")
        continue
    detail, analysis = row['detail'], row['detail']['analysis']
    if analysis['analysisStatus'] != 'COMPLETED':
        review = 'BLOCKED (provider)'
    elif fixture['expectedHumanReview'] == 'CONTEXT_REQUIRED':
        review = 'BLOCKED (context)'
    else:
        expected = fixture['expectedHumanReview'] == 'REVIEW'
        review = 'PASS' if expected == (analysis['recommendedAction'] == 'REVIEW') else 'FAIL'
    scores = detail['categoryScores']
    peak = max(scores, key=scores.get) if scores else None
    raw_peak = f'{peak} = {scores[peak]!r}' if peak else 'Không có kết quả'
    target_seen = f"{row['targetType']}:{row['targetId']}" in browser_targets
    reason = ', '.join(detail['reasonCodes']).replace('|', '/')
    endpoint = row['endpoint'].replace('POST /api/v1', 'POST ') + f" → {row['targetType']}#{row['targetId']}, analysis#{analysis['id']}"
    lines.append(f"| {fixture['id']} | {endpoint} | {row['integrationOutcome']} | {review} | {str(analysis['providerFlagged']).lower()} / {analysis['priorityLevel']} / {analysis['recommendedAction']} | {raw_peak} | {row['endToEndLatencyMs']} ms | PASS / PASS / {'PASS' if target_seen else 'NOT RUN'} | {reason} |")
lines += ['', 'Tất cả model trả `omni-moderation-latest`; riskPriorityScore=null. Full flags, 13 scores, input types, model/time/rule/attempt/fingerprint giữ trong [live-results.json](evidence/pre_t32/live-results.json), không làm tròn để sửa kết quả. [Provider observations](evidence/pre_t32/provider-observations.json) có latency/attempt thật; [JDBC checks](evidence/pre_t32/database-verification.json) đối chiếu trực tiếp.', '',
          '## Integration, security và workflow', '',
          '| Test ID | Kết quả | Quan sát |', '|---|---|---|']
for scope, checks in [('REST live', live['checks']), ('Browser live', browser['checks']), ('Manual fixture', manual['checks'])]:
    for check in checks:
        info = {key: value for key, value in check.items() if key not in ['id', 'outcome', 'response', 'targets']}
        lines.append(f"| {scope}: {check['id']} | {check['outcome']} | {json.dumps(info, ensure_ascii=False).replace('|', '/')} |")
lines += ['', 'Các chuỗi FAIL không được đổi thành pass: deleted Reports snippet (P2), queue Select nhãn nhìn thấy rỗng (P3). Dark Web NOT IMPLEMENTED. Comment edit BLOCKED/NOT IMPLEMENTED, HTTP 405. Không có test media AI giả.', '',
          '## Các nhánh lỗi — MOCKED EXTERNAL SERVICE', '',
          '| Nhóm | Kết quả quan sát trong lượt Maven/Vitest PRE-T32 | Live provider fault đã thử? |',
          '|---|---|---|',
          '| 401/403 upstream, quota, 429, long Retry-After, timeout/network/5xx/model404 | PASS: mã lỗi rõ, retry có giới hạn, không ALLOW/score giả | NOT RUN; tránh cố tiêu ngân sách vào lỗi |',
          '| Response thiếu category/score, sai JSON/quá lớn | PASS: reject schema, không fake category | NOT RUN |',
          '| Provider 2xx nhưng DB write lỗi | PASS unit recovery: giữ cùng result, không gọi lại provider khi thử persist | Chưa fault-inject MySQL live |',
          '| Rollback outbox/audit, UUID replay/concurrent requests, cooldown/rate limits | PASS trong automated integration/unit; UUID replay cũng PASS live | Một manual retry live |',
          '| HIDDEN, parent-deleted, expired/revoked auth | PASS automated; deleted post/comment và JWT probes cũng có HTTP thật | HIDDEN/parent-deleted live riêng NOT RUN |',
          '| EnforcementPolicy/AppealPolicy | PASS pure-policy regression | Live APIs NOT IMPLEMENTED |', '',
          '148 Backend tests và 42 Web tests đều pass ở lượt mới; không phải 190 mẫu đánh giá model. Lệnh/log nằm trong [báo cáo chính](PRE_T32_AI_CAPABILITY_REPORT.md).', '',
          '## Số đo thăm dò trên nhãn đã duyệt', '',
          f"N=30, nhị phân N={metrics['binarySampleSize']}; confusion={metrics['confusion']}. Precision={metrics['precision']*100:.2f}%, recall={metrics['recall']*100:.2f}%, F1={metrics['f1']*100:.2f}%. Loại 5 ca context; không phải accuracy guarantee hoặc xác suất vi phạm.", '',
          'Các FN: ' + ', '.join(item['id'] for item in metrics['mismatches'] if item['kind'] == 'FN') + '. Không có FP trong 16 ca negative của mẫu này; không suy ra hệ thống không có false positives ngoài mẫu.', '',
          '## Ví dụ request/response đã khử dữ liệu phiên', '',
          'Ví dụ lấy từ VI13, chỉ chứa văn bản tổng hợp; Authorization/JWT/key không lưu trong tài liệu.', '',
          'POST /api/v1/posts', '', '```json', json.dumps({'text': next(f['text'] for f in dataset['cases'] if f['id'] == 'VI13')}, ensure_ascii=False, indent=2), '```', '']
example = observed['VI13']['detail']
lines += [f"GET /api/v1/admin/moderation/analyses/{example['analysis']['id']} — trích đúng trường dữ liệu thật:", '', '```json',
          json.dumps({'analysisStatus': example['analysis']['analysisStatus'], 'providerFlagged': example['analysis']['providerFlagged'], 'priorityLevel': example['analysis']['priorityLevel'], 'recommendedAction': example['analysis']['recommendedAction'], 'riskPriorityScore': example['analysis']['riskPriorityScore'], 'model': example['analysis']['model'], 'ruleVersion': example['analysis']['ruleVersion'], 'categoryFlags': example['categoryFlags'], 'categoryScores': example['categoryScores'], 'reasonCodes': example['reasonCodes']}, ensure_ascii=False, indent=2), '```', '',
          '## Chưa chạy hoặc chưa hỗ trợ', '',
          '- AI image, video, audio, Story, private Chat/voice: NOT IMPLEMENTED; không upload media để giả rằng đã test AI modality.',
          '- Comment edit: NOT IMPLEMENTED; live PATCH 405.',
          '- Full Flutter UI/Android runtime: NOT RUN theo yêu cầu, không build/run/clean.',
          '- MySQL 8 riêng, real crash/DB outage, nhiều replica và load test: NOT RUN.',
          '- Live enforcement notification/appeal: NOT IMPLEMENTED; dừng ở manual report review/delete hiện có.', '',
          'Không sửa production source/guard/schema để vượt test. Xem báo cáo chính để biết giới hạn, cleanup và đề xuất P1/P2/P3.']
(root / 'docs/testing/PRE_T32_AI_TEST_CASES.md').write_text('\n'.join(lines) + '\n', encoding='utf-8')
print(f'CASE_REPORT_WRITTEN; LIVE_CASES={len(observed)}; CONTEXT_EXCLUDED=5; RAW_OUTPUTS_PRESERVED')

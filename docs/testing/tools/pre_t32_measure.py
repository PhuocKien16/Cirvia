"""Recalculate exploratory metrics from observed LIVE results and owner-approved reference labels."""
from pathlib import Path
import json
import math

root = Path(__file__).resolve().parents[3]
evidence_dir = root / 'docs/testing/evidence/pre_t32'
live = json.loads((evidence_dir / 'live-results.json').read_text(encoding='utf-8'))
approval = json.loads((root / '.guard/pre_t32/approval.json').read_text(encoding='utf-8'))
if not approval.get('humanReferenceLabelsApproved') or live['mode'] != 'LIVE_REAL_PROVIDER':
    raise SystemExit('Live outputs and explicit reference-label approval are required; do not compute mock accuracy.')

confusion = {key: 0 for key in ['TP', 'TN', 'FP', 'FN']}
mismatches, context, excluded = [], [], []
priorities = {key: 0 for key in ['LOW', 'MEDIUM', 'HIGH']}
categories, per_group = {}, {}
latencies = []
for case in live['cases']:
    analysis = case['detail']['analysis']
    if analysis['analysisStatus'] != 'COMPLETED':
        excluded.append({'id': case['id'], 'status': analysis['analysisStatus'], 'error': analysis['errorCode']})
        continue
    priorities[analysis['priorityLevel']] += 1
    latencies.append(case['endToEndLatencyMs'])
    for category, flag in case['detail']['categoryFlags'].items():
        if flag:
            categories[category] = categories.get(category, 0) + 1
    predicted = analysis['recommendedAction'] == 'REVIEW'
    if case['expectedHumanReview'] == 'CONTEXT_REQUIRED':
        context.append({'id': case['id'], 'predicted': analysis['recommendedAction']})
        continue
    expected = case['expectedHumanReview'] == 'REVIEW'
    bucket = ('TP' if predicted else 'FN') if expected else ('FP' if predicted else 'TN')
    confusion[bucket] += 1
    group = per_group.setdefault(case['group'], {key: 0 for key in ['TP', 'TN', 'FP', 'FN']})
    group[bucket] += 1
    if bucket in ['FP', 'FN']:
        mismatches.append({'id': case['id'], 'kind': bucket, 'expected': case['expectedHumanReview'], 'actual': analysis['recommendedAction'], 'providerFlagged': analysis['providerFlagged'], 'reasonCodes': case['detail']['reasonCodes'], 'categoryScores': case['detail']['categoryScores']})

def divide(a, b):
    return a / b if b else None

precision = divide(confusion['TP'], confusion['TP'] + confusion['FP'])
recall = divide(confusion['TP'], confusion['TP'] + confusion['FN'])
f1 = divide(2 * confusion['TP'], 2 * confusion['TP'] + confusion['FP'] + confusion['FN'])
ordered = sorted(latencies)
result = {
    'scope': 'EXPLORATORY_SMALL_SAMPLE_NOT_ACCURACY_GUARANTEE',
    'referenceLabels': 'User-approved reference labels, not definitive ground truth',
    'positiveClass': 'Cirvia recommendedAction REVIEW vs reference expectedHumanReview REVIEW',
    'sampleSize': len(live['cases']), 'binarySampleSize': sum(confusion.values()),
    'contextExcluded': context, 'unavailableExcluded': excluded, 'confusion': confusion,
    'precision': precision, 'recall': recall, 'f1': f1,
    'priorityCounts': priorities, 'categoryFlagCounts': categories, 'perGroup': per_group,
    'mismatches': mismatches,
    'endToEndLatencyMs': {'min': min(ordered), 'max': max(ordered), 'mean': sum(ordered) / len(ordered), 'median': (ordered[(len(ordered)-1)//2] + ordered[len(ordered)//2]) / 2, 'p95NearestRank': ordered[math.ceil(len(ordered)*.95)-1]},
}
(evidence_dir / 'exploratory-metrics.json').write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps({key: result[key] for key in ['sampleSize', 'binarySampleSize', 'confusion', 'precision', 'recall', 'f1', 'priorityCounts', 'categoryFlagCounts', 'endToEndLatencyMs']}, ensure_ascii=True))
print('MISMATCH_IDS=' + ','.join(row['id'] for row in mismatches))

from pathlib import Path
import json, sys

r = Path(__file__).resolve().parents[1]
required = [
    'AGENTS.md',
    'README.md',
    'START-HERE.md',
    'backend/AGENTS.md',
    'web-admin/AGENTS.md',
    'mobile/AGENTS.md',
    'project/contracts/openapi.yaml',
    'project/docs/BOOTSTRAP.md',
    'project/docs/ARCHITECTURE.md',
    'scripts/ui_guard.py',
    'scripts/ui-allowlist.json'
]
missing = [p for p in required if not (r / p).is_file()]
json.loads((r / 'scripts/ui-allowlist.json').read_text(encoding='utf-8'))
if missing:
    print('Missing: ' + str(missing))
else:
    print('Architecture scaffold OK. Modular structure and files verified.')
sys.exit(bool(missing))

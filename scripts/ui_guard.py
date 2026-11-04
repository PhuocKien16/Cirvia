"""Snapshot-based UI scope check. Run from any directory; Python 3 stdlib only."""
import argparse, fnmatch, hashlib, json, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
STATE = ROOT / '.guard' / 'ui-snapshot.json'
SKIP = {'.git', '.guard', 'node_modules', 'dist', 'target', 'build', '.dart_tool', '.gradle', '__pycache__', '.idea'}
def inventory():
    result = {}
    for p in ROOT.rglob('*'):
        rel = p.relative_to(ROOT)
        if any(part in SKIP for part in rel.parts):
            continue
        if p.is_symlink():
            raise ValueError('Symlink not supported: ' + rel.as_posix())
        if p.is_file():
            result[rel.as_posix()] = hashlib.sha256(p.read_bytes()).hexdigest()
    return result
parser = argparse.ArgumentParser()
parser.add_argument('command', choices=['snapshot', 'check'])
parser.add_argument('--target', choices=['web', 'mobile'])
args = parser.parse_args()
try:
    if args.command == 'snapshot':
        if not args.target:
            parser.error('snapshot requires --target')
        if STATE.exists():
            parser.error('Snapshot exists. Review/finish prior task before manually removing .guard/ui-snapshot.json.')
        patterns = json.loads((ROOT/'scripts/ui-allowlist.json').read_text())[args.target]
        STATE.parent.mkdir(exist_ok=True)
        STATE.write_text(json.dumps({'target':args.target,'patterns':patterns,'files':inventory()}, indent=2))
        print('Snapshot created. Do not replace it during this UI task.')
    else:
        old = json.loads(STATE.read_text())
        new = inventory()
        changed = sorted(k for k in set(old['files']) | set(new) if old['files'].get(k) != new.get(k))
        blocked = [k for k in changed if not any(fnmatch.fnmatchcase(k,p) for p in old['patterns']) or Path(k).name in {'AGENTS.md','GEMINI.md'}]
        for k in changed:
            print(('BLOCK ' if k in blocked else 'UI    ') + k)
        print(f'{len(changed)} changed; {len(blocked)} outside UI scope. Build/tests still required.')
        sys.exit(1 if blocked else 0)
except (OSError, ValueError, KeyError) as exc:
    print(str(exc), file=sys.stderr)
    sys.exit(2)

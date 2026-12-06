#!/usr/bin/env python3
"""Run the Tetris regression scripts, audit and native build tests in parallel.

Each subprocess must exit successfully and print its success marker. An empty
report fails. Missing or stale XEX and label files require a fresh MADS build.
Run python tools/run_tests.py from the project root (or use an absolute path).
Exit status is zero on success and one on failure or a missing build.
"""
import json, os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)


def ok_all_ok(out, err): return 'ALL OK' in out
def ok_build(out, err): return err.rstrip().endswith('OK')


def ok_audit(out, err):
    try:
        return json.loads(out)['detected_issues'] == []
    except (ValueError, KeyError):
        return False


# (name, script arguments, working directory, output check)
TESTS = [
    ('test_game.py', ['test_game.py'], TOOLS, ok_all_ok),
    ('test_piece_pm.py', ['test_piece_pm.py'], TOOLS, ok_all_ok),
    ('test_ui.py', ['test_ui.py'], TOOLS, ok_all_ok),
    ('test_irq.py', ['test_irq.py'], TOOLS, ok_all_ok),
    ('test_spec.py', ['test_spec.py'], TOOLS, ok_all_ok),
    ('audit_tetris.py', [os.path.join('tools', 'audit_tetris.py')], ROOT, ok_audit),
    ('test_build.py', [os.path.join('tools', 'test_build.py')], ROOT, ok_build),
]


def run(test):
    name, args, cwd, ok = test
    start = time.time()
    p = subprocess.run([sys.executable] + args, cwd=cwd, capture_output=True,
                       text=True, encoding='utf-8', errors='replace')
    out, err = p.stdout or '', p.stderr or ''
    passed = p.returncode == 0 and bool(out or err) and ok(out, err)
    return name, passed, time.time() - start, out, err


def main():
    asm = os.path.join(ROOT, 'tetris.asm')
    stale = [f for f in ('tetris.xex', 'tetris.lab')
             if not os.path.exists(os.path.join(ROOT, f))
             or os.path.getmtime(os.path.join(ROOT, f)) < os.path.getmtime(asm)]
    if stale:
        print('FAIL: %s missing or older than tetris.asm. Rebuild first:' % ', '.join(stale))
        print('      mads tetris.asm -o:tetris.xex -t:tetris.lab')
        return 1
    with ThreadPoolExecutor(max_workers=len(TESTS)) as pool:
        results = list(pool.map(run, TESTS))
    failed = 0
    for name, passed, secs, out, err in results:
        print('%-4s %-18s %5.1f s' % ('ok' if passed else 'FAIL', name, secs))
        if not passed:
            failed += 1
            tail = (out + err).strip().splitlines()[-15:]
            print('\n'.join('      ' + line for line in tail) or '      (no output)')
    print('ALL OK' if not failed else 'FAILED %d of %d' % (failed, len(results)))
    return 1 if failed else 0


if __name__ == '__main__':
    raise SystemExit(main())

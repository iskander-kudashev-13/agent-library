#!/usr/bin/env python3
"""Sorts linked git worktrees and removes only the safe ones.

  wt.py report <repo> [--days 3] [--base origin/a,origin/b] [--fetch] [--prs] [--size]
  wt.py clean  <repo> --yes [--days 3] [--base origin/a,origin/b] [--prs] [--only path,path]

SAFE means all of: work is merged (HEAD is in the remote default branch, or every commit has an equal one
there, or with --prs HEAD equals the head of a merged PR), nothing uncommitted, no ignored files that exist
only here, not locked, no process works in it, no activity for --days.
Removal is `git worktree remove` without --force. Branches are kept.
"""
import filecmp, json, os, re, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor

REBUILT = re.compile(r'(^|/)(node_modules|dist|build|out|\.next|\.turbo|\.vite|\.cache|coverage|bin|obj|target|tmp|\.venv|venv|'
                     r'__pycache__|\.pytest_cache|\.ruff_cache|\.mypy_cache|\.idea|\.vercel|\.playwright-mcp|\.build|test-results|'
                     r'playwright-report)(/|$)|\.(log|tsbuildinfo|pyc)$|(^|/)(\.DS_Store|next-env\.d\.ts|\.eslintcache)$')


def git(cwd, *a, timeout=60):
    r = subprocess.run(['git', '--no-optional-locks', '-C', cwd, *a], capture_output=True, text=True, timeout=timeout)
    return r.returncode, r.stdout.strip('\n')


def worktrees(repo):
    code, out = git(repo, 'worktree', 'list', '--porcelain')
    if code:
        sys.exit(f'not a git repository: {repo}')
    items = []
    for block in out.split('\n\n'):
        d = {}
        for line in block.splitlines():
            k, _, v = line.partition(' ')
            d[k] = v or True
        if d:
            items.append(d)
    return items


def busy_dirs():
    r = subprocess.run(['lsof', '-d', 'cwd', '-Fn'], capture_output=True, text=True)
    dirs = {os.path.realpath(l[1:]) for l in r.stdout.splitlines() if l.startswith('n')}
    if not dirs:
        sys.exit('cannot list running processes, stopping')
    return dirs


def merged_prs(repo):
    if not shutil.which('gh'):
        sys.exit('--prs needs the gh CLI')
    r = subprocess.run(['gh', 'pr', 'list', '--state', 'merged', '--limit', '1000', '--json', 'number,headRefOid'],
                       cwd=repo, capture_output=True, text=True, timeout=150)
    if r.returncode:
        sys.exit('gh: ' + r.stderr.strip())
    return {p['headRefOid']: p['number'] for p in json.loads(r.stdout)}


def inspect(w, main, base, busy, prs, days):
    path = w['worktree']
    r = {'path': path, 'branch': str(w.get('branch', 'detached')).replace('refs/heads/', ''), 'why': []}
    if 'prunable' in w or not os.path.isdir(path):
        r['state'] = 'GONE'
        r['why'].append('folder no longer exists')
        return r
    real = os.path.realpath(path)
    stop = r['why']
    if 'locked' in w:
        stop.append('locked')
    if any(b == real or b.startswith(real + os.sep) for b in busy):
        stop.append('a process works in it')
    code, dirty = git(path, 'status', '--porcelain')
    if code:
        stop.append('git status failed')
    else:
        # a symlinked node_modules is not work, clean removes the link
        link = os.path.islink(os.path.join(path, 'node_modules'))
        real_dirty = [l for l in dirty.splitlines() if not (link and l == '?? node_modules')]
        r['link'] = link and len(real_dirty) < len(dirty.splitlines())
        if real_dirty:
            stop.append(f'{len(real_dirty)} uncommitted')
    code, ign = git(path, 'ls-files', '--others', '--ignored', '--exclude-standard', '--directory')
    if code:
        stop.append('cannot list ignored files')
    lost = []
    for x in ign.splitlines():
        x = x.strip('"')
        if REBUILT.search(x):
            continue
        a, b = os.path.join(path, x), os.path.join(main, x)
        same = os.path.islink(a) or (os.path.isfile(a) and os.path.isfile(b) and filecmp.cmp(a, b, shallow=False))
        if not same:
            lost.append(x)
    if lost:
        stop.append('ignored files only here: ' + ', '.join(lost[:3]) + (f' +{len(lost) - 3}' if len(lost) > 3 else ''))
    head = w.get('HEAD', '')
    how = None
    into = next((b for b in base if git(path, 'merge-base', '--is-ancestor', head, b)[0] == 0), None)
    if into:
        how = 'merged into ' + into
    elif head in prs:
        how = f'merged as PR {prs[head]}'
    else:
        fewest = None
        for b in base:
            code, ch = git(path, 'cherry', b, head)
            ahead = sum(l.startswith('+') for l in ch.splitlines())
            if code == 0 and ch and not ahead and not git(path, 'rev-list', '--merges', f'{b}..{head}')[1]:
                how = 'same changes in ' + b
                break
            if code == 0 and (fewest is None or ahead < fewest[0]):
                fewest = (ahead, b)
        if not how:
            stop.append(f'{fewest[0]} commits not in {fewest[1]}' if fewest else 'cannot compare commits')
    code, gd = git(path, 'rev-parse', '--absolute-git-dir')
    times = [os.path.getmtime(p) for p in (os.path.join(gd, n) for n in ('HEAD', 'logs/HEAD')) if os.path.exists(p)]
    age = (time.time() - max(times)) / 86400 if times else 0
    r['age'] = age
    if age < days:
        stop.append(f'active {age:.1f} days ago')
    r['state'] = 'KEEP' if stop else 'SAFE'
    if how:
        r['how'] = how
    return r


def scan(repo, days, prs, base):
    ws = worktrees(repo)
    main = ws[0]['worktree']
    code = 0
    if base:
        base = base.split(',')
        for b in base:
            if git(main, 'rev-parse', '-q', '--verify', 'refs/remotes/' + b)[0]:
                sys.exit(f'--base must be remote branches, not found: {b}')
    else:
        code, base = git(main, 'symbolic-ref', '--short', 'refs/remotes/origin/HEAD')
    if code:
        base = next((b for b in ('origin/main', 'origin/master', 'origin/develop') if git(main, 'rev-parse', '-q', '--verify', b)[0] == 0), None)
        if not base:
            sys.exit('cannot find the remote default branch')
    base = base if isinstance(base, list) else [base]
    busy = busy_dirs()
    with ThreadPoolExecutor(6) as ex:
        return main, base, list(ex.map(lambda w: inspect(w, main, base, busy, prs, days), ws[1:]))


def gb(path):
    r = subprocess.run(['du', '-sk', path], capture_output=True, text=True)
    return int(r.stdout.split()[0]) / 1048576 if r.stdout else 0


def main(a):
    if len(a) < 2 or a[0] not in ('report', 'clean'):
        sys.exit(__doc__)
    opt = lambda n, d: a[a.index(n) + 1] if n in a else d
    days = float(opt('--days', 3))
    repo = os.path.abspath(os.path.expanduser(a[1]))
    if '--fetch' in a:
        print('fetch', 'ok' if git(repo, 'fetch', '--quiet', 'origin')[0] == 0 else 'failed, using local data')
    prs = merged_prs(repo) if '--prs' in a else {}
    root, base, rows = scan(repo, days, prs, opt('--base', None))
    safe = [r for r in rows if r['state'] == 'SAFE']
    if a[0] == 'report':
        for r in sorted(rows, key=lambda r: r['state'], reverse=True):
            print(f"{r['state']}  {os.path.basename(r['path'])}  [{r['branch']}]  {'; '.join([r.get('how', '')] + r['why']).strip('; ')}")
        c = {s: sum(r['state'] == s for r in rows) for s in ('SAFE', 'KEEP', 'GONE')}
        size = f", {sum(ThreadPoolExecutor(4).map(gb, [r['path'] for r in safe])):.1f} GB" if '--size' in a else ''
        bases = ', '.join(base)
        print(f'\n{root}, base {bases}: SAFE {c["SAFE"]}{size}, KEEP {c["KEEP"]}, GONE {c["GONE"]}')
        return
    if '--yes' not in a:
        sys.exit('clean needs --yes. Run report first and show it to the owner.')
    only = {os.path.realpath(os.path.expanduser(p)) for p in opt('--only', '').split(',') if p}
    done = 0
    for r in safe:
        if only and os.path.realpath(r['path']) not in only:
            continue
        nm = os.path.join(r['path'], 'node_modules')
        target = os.readlink(nm) if r.get('link') else None
        if target:
            os.unlink(nm)
        x = subprocess.run(['git', '-C', root, 'worktree', 'remove', r['path']], capture_output=True, text=True)
        if target and x.returncode and os.path.isdir(r['path']):
            os.symlink(target, nm)
        done += x.returncode == 0
        print('removed' if x.returncode == 0 else 'FAILED ', r['path'], x.stderr.strip())
    print(f'removed {done}, branches kept')


main(sys.argv[1:])

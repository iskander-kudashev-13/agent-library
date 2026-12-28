#!/usr/bin/env python3
"""Which personal skills a project sees in full. Nothing is deleted or switched off:
the rest stay available by name ("name-only" in skillOverrides).

  scope.py detect  <project>               stack signals and the current scope
  scope.py search  <word> [word...]        find skills by name and description
  scope.py apply   <project> a,b,c [--dry-run]
  scope.py add     <project> a,b           show more skills in full
  scope.py reset   <project>               show everything again
"""
import json, os, re, shutil, subprocess, sys, time

HOME = os.path.expanduser('~')
ROOT = os.environ.get('SKILLS_DIR', os.path.join(HOME, '.claude/skills'))
CORE = ['orchestrate', 'next-stage', 'skill-scope', 'worktree-cleanup', 'verify-ui', 'db', 'ship']


def catalog():
    out = {}
    for d in sorted(os.listdir(ROOT)):
        p = os.path.join(ROOT, d, 'SKILL.md')
        if not os.path.isfile(p):
            continue
        s = open(p, errors='ignore').read()
        fm = re.match(r'---\s*\n(.*?)\n---', s, re.S)
        head = fm.group(1) if fm else ''
        n = re.search(r'^name:\s*["\']?([^\n"\']+)', head, re.M)
        m = re.search(r'^description:\s*(.*?)(?=^[\w-]+:|\Z)', head, re.S | re.M)
        desc = re.sub(r'\s+', ' ', m.group(1)).strip('>|"\' ') if m else ''
        out[d] = {'names': {d, n.group(1).strip() if n else d}, 'desc': desc, 'path': p}
    return out


def root_of(project):
    p = os.path.abspath(os.path.expanduser(project))
    if not os.path.isdir(p):
        sys.exit(f'no such folder: {p}')
    r = subprocess.run(['git', '-C', p, 'worktree', 'list', '--porcelain'], capture_output=True, text=True)
    return r.stdout.splitlines()[0][9:] if r.returncode == 0 and r.stdout else p


def settings_path(root):
    return os.path.join(root, '.claude/settings.local.json')


def load(root):
    p = settings_path(root)
    if not os.path.exists(p):
        return {}
    try:
        return json.load(open(p))
    except ValueError as e:
        sys.exit(f'{p} is not valid JSON, not touching it: {e}')


def save(root, data):
    p = settings_path(root)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    if os.path.exists(p):
        shutil.copy2(p, p + time.strftime('.bak-%Y%m%d-%H%M%S'))
    tmp = p + '.tmp'
    with open(tmp, 'w') as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write('\n')
    os.replace(tmp, p)
    if subprocess.run(['git', '-C', root, 'check-ignore', '-q', p]).returncode == 1:
        print(f'warning: git does not ignore {p}')


def names_on(cat, wanted):
    bad = [w for w in wanted if not any(w in c['names'] for c in cat.values())]
    if bad:
        sys.exit('unknown skills: ' + ', '.join(bad) + '. Use: scope.py search <word>')
    return {d for d, c in cat.items() if c['names'] & set(wanted)}


def write_scope(root, cat, on, dry):
    data = load(root)
    ov = dict(data.get('skillOverrides') or {})
    keep = {'off', 'user-invocable-only'}
    for d, c in cat.items():
        for n in c['names']:
            if ov.get(n) in keep:
                continue
            if d in on:
                ov.pop(n, None)
            else:
                ov[n] = 'name-only'
    full = sum(len(c['desc']) for c in cat.values())
    now = sum(len(cat[d]['desc']) for d in on)
    print(f'{root}\n  in full: {len(on)}: {", ".join(sorted(on))}\n  by name only: {len(cat) - len(on)}'
          f'\n  descriptions: {full} -> {now} characters')
    if dry:
        print('  dry run, nothing written')
        return
    data['skillOverrides'] = ov
    save(root, data)
    print('  written to', settings_path(root))


def detect(root):
    skip = {'node_modules', '.git', 'dist', 'build', 'worktrees', 'vendor', '.next', 'bin', 'obj', '.venv'}
    marks = {}
    pkg = set()
    for r, d, f in os.walk(root):
        depth = r[len(root):].count(os.sep)
        d[:] = [x for x in d if x not in skip and depth < 4]
        for x in f:
            key = {'go.mod': 'go', 'pubspec.yaml': 'flutter', 'pyproject.toml': 'python', 'requirements.txt': 'python',
                   'Cargo.toml': 'rust', 'Dockerfile': 'docker', 'docker-compose.yml': 'docker',
                   'docker-compose.yaml': 'docker', 'vercel.json': 'vercel'}.get(x)
            if x.endswith('.csproj'):
                key = 'dotnet'
            elif x.endswith('.sql'):
                key = 'sql'
            if x == 'package.json':
                key = 'node'
                try:
                    j = json.load(open(os.path.join(r, x)))
                    deps = {**(j.get('dependencies') or {}), **(j.get('devDependencies') or {})}
                    pkg |= {k for k in ('react', 'next', 'vue', 'react-native', 'expo', 'electron', 'framer-motion', 'motion',
                                        'three', 'remotion', 'tailwindcss', 'pg', 'mongodb', 'stripe', 'playwright',
                                        'vitest', 'hono', 'express') if k in deps}
                except (ValueError, OSError):
                    pass
            if key:
                marks[key] = marks.get(key, 0) + 1
    docs = [x for x in ('CLAUDE.md', 'AGENTS.md', 'README.md', 'docs') if os.path.exists(os.path.join(root, x))]
    ov = load(root).get('skillOverrides') or {}
    own = os.path.join(root, '.claude/skills')
    cat = catalog()
    print('project:', root)
    print('stack:', ', '.join(f'{k} ({v})' for k, v in sorted(marks.items())) or 'unknown')
    print('packages:', ', '.join(sorted(pkg)) or '-')
    print('read first:', ', '.join(docs) or '-')
    print('project skills:', ', '.join(sorted(os.listdir(own))) if os.path.isdir(own) else '-')
    if ov:
        full = [d for d, c in cat.items() if not any(ov.get(n) for n in c['names'])]
        print(f'scope: set, in full {len(full)}:', ', '.join(full))
    else:
        print('scope: not set, all', len(cat), 'personal skills compete for room')


def main(a):
    if not a or a[0] not in ('detect', 'search', 'apply', 'add', 'reset') or len(a) < 2:
        sys.exit(__doc__)
    cmd, dry = a[0], '--dry-run' in a
    a = [x for x in a if x != '--dry-run']
    cat = catalog()
    if cmd == 'search':
        words = ' '.join(a[1:]).lower().split()
        hits = []
        for d, c in cat.items():
            t = c['desc'].lower()
            score = sum(3 * (w in d.lower()) + (w in t) for w in words)
            if score:
                hits.append((-score, d, c))
        for _, d, c in sorted(hits, key=lambda h: h[:2])[:25]:
            print(f'{d}: {c["desc"][:170]}')
        if not hits:
            print('nothing found')
        return
    root = root_of(a[1])
    if cmd == 'detect':
        return detect(root)
    if cmd == 'reset':
        data = load(root)
        ov = {k: v for k, v in (data.get('skillOverrides') or {}).items() if v != 'name-only'}
        data.pop('skillOverrides', None)
        if ov:
            data['skillOverrides'] = ov
        save(root, data)
        return print('all personal skills are in full again:', root)
    if len(a) < 3:
        sys.exit(__doc__)
    on = names_on(cat, [x.strip() for x in a[2].split(',') if x.strip()])
    if cmd == 'add':
        ov = load(root).get('skillOverrides') or {}
        if not ov:
            sys.exit('no scope yet, use apply')
        on |= {d for d, c in cat.items() if not any(ov.get(n) for n in c['names'])}
    else:
        on |= {d for d, c in cat.items() if c['names'] & set(CORE)}
    write_scope(root, cat, on, dry)


main(sys.argv[1:])

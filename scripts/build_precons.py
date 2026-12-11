#!/usr/bin/env python3
"""Builds precons.json for Deckforge from Forge's Commander precon decklists.

Forge (https://github.com/Card-Forge/forge) keeps every official Commander precon as a .dck file in
forge-gui/res/quest/commanderprecons/, named "<Deck name> [<SET>] [<year>].dck", with [Commander] and [Main] sections
of "<qty> <card name>|<set>|<art>" lines. This reads them all into one compact file for the precon check.

Usage: python scripts/build_precons.py [path/to/commanderprecons] [path/to/precons.json]
With no folder it makes a shallow sparse clone of Forge into a temporary folder (needs git).

precons.json:
  at      when it was built (UTC)
  source  where the lists come from
  names   card names, referred to by index
  decks   [{n: deck name, set: set code, y: year, cmd: [name indexes], cards: [[name index, qty], ...]}], newest first
"""
import datetime
import json
import pathlib
import re
import subprocess
import sys
import tempfile

REPO = 'https://github.com/Card-Forge/forge.git'
FOLDER = 'forge-gui/res/quest/commanderprecons'
FILE = re.compile(r'^(?P<n>.+?) \[(?P<set>[A-Z0-9]+)\] \[(?P<y>\d{4})\]\.dck$')
LINE = re.compile(r'^(\d+)\s+([^|]+?)\s*(?:\|.*)?$')


def clone(dest):
    run = lambda *a: subprocess.run(a, check=True, cwd=dest, capture_output=True)
    subprocess.run(['git', 'clone', '--depth', '1', '--filter=blob:none', '--sparse', REPO, str(dest)], check=True, capture_output=True)
    run('git', 'sparse-checkout', 'set', FOLDER)
    return pathlib.Path(dest) / FOLDER


def read(path):
    sec, cmd, cards = '', [], {}
    for raw in path.read_text(encoding='utf-8', errors='replace').splitlines():
        line = raw.strip()
        if not line:
            continue
        if line.startswith('['):
            sec = line.strip('[]').lower()
            continue
        if sec not in ('commander', 'main'):
            continue
        m = LINE.match(line)
        if not m:
            continue
        # Forge marks the foil copy of a commander with a trailing "+" (Meren of Clan Nel Toth+).
        q, name = int(m.group(1)), m.group(2).strip().rstrip('+').strip()
        if sec == 'commander':
            if name not in cmd:
                cmd.append(name)
        cards[name] = cards.get(name, 0) + q
    return cmd, cards


def build(folder):
    names, idx, decks = [], {}, []

    def ix(n):
        if n not in idx:
            idx[n] = len(names)
            names.append(n)
        return idx[n]

    for p in sorted(pathlib.Path(folder).glob('*.dck')):
        m = FILE.match(p.name)
        if not m:
            continue
        cmd, cards = read(p)
        if not cmd or sum(cards.values()) < 60:
            continue
        decks.append({'n': m.group('n').strip(), 'set': m.group('set'), 'y': int(m.group('y')),
                      'cmd': [ix(c) for c in cmd], 'cards': [[ix(c), q] for c, q in cards.items()]})
    decks.sort(key=lambda d: (-d['y'], d['n']))
    return {'at': datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds'),
            'source': 'https://github.com/Card-Forge/forge (' + FOLDER + ')', 'names': names, 'decks': decks}


def main():
    out = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else pathlib.Path(__file__).resolve().parent.parent / 'precons.json')
    if len(sys.argv) > 1 and sys.argv[1]:
        data = build(sys.argv[1])
    else:
        with tempfile.TemporaryDirectory() as tmp:
            data = build(clone(pathlib.Path(tmp) / 'forge'))
    if len(data['decks']) < 50:
        sys.exit(f"Only {len(data['decks'])} precons found; leaving {out} as it was")
    old = json.loads(out.read_text()) if out.exists() else None
    if old and old.get('names') == data['names'] and old.get('decks') == data['decks']:
        print('No change')
        return
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
    print(f"{len(data['decks'])} precons, {len(data['names'])} card names -> {out}")


if __name__ == '__main__':
    main()

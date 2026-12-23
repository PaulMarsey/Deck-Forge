#!/usr/bin/env python3
"""Reads Forge's card scripts (forge-gui/res/cardsfolder) into card data shaped like Scryfall's, for the cards named.

Used by build_precon_stats.mjs, so precons are read by the same card reader as your own decks. Fields: name ("Front //
Back" for two-faced cards), type_line, mana_cost ("{2}{B}{B}"), cmc, color_identity, oracle_text, card_faces, power,
toughness and produced_mana. Colour identity comes from mana costs, mana symbols in the rules text and colour
indicators; produced mana from "Add ..." text and basic land types.

Usage: python scripts/forge_cards.py path/to/cardsfolder names.json out.json
  names.json is a list of card names (front faces are fine); out.json maps each front-face name (lower case, no
  accents) to card data.
"""
import json
import pathlib
import re
import sys
import unicodedata

TYPES = {'Artifact', 'Battle', 'Creature', 'Enchantment', 'Instant', 'Kindred', 'Tribal', 'Land', 'Planeswalker', 'Sorcery'}
SUPER = {'Legendary', 'Basic', 'Snow', 'World', 'Ongoing', 'Host'}
BASIC = {'Plains': 'W', 'Island': 'U', 'Swamp': 'B', 'Mountain': 'R', 'Forest': 'G'}
COLW = {'white': 'W', 'blue': 'U', 'black': 'B', 'red': 'R', 'green': 'G'}
TWO = ('DoubleFaced', 'Modal', 'Split', 'Adventure', 'Flip', 'Omen')


def tline(s):
    w = s.split()
    main = [x for x in w if x in TYPES or x in SUPER]
    subs = [x for x in w if x not in TYPES and x not in SUPER]
    return ' '.join(main) + (' — ' + ' '.join(subs) if subs else '')


def cost(mc):
    """Forge "2 B B" / "1 W/U" / "X G" -> ("{2}{B}{B}", mana value)."""
    if not mc or mc.strip() in ('no cost', ''):
        return '', 0
    out, v = [], 0
    for p in mc.split():
        out.append('{' + p + '}')
        if p.isdigit():
            v += int(p)
        elif p in ('X', 'Y', 'Z'):
            pass
        elif re.match(r'^\d+/[WUBRG]$', p):
            v += int(p.split('/')[0])
        else:
            v += 1
    return ''.join(out), v


def symbols(text):
    return set(re.findall(r'[WUBRG]', ''.join(re.findall(r'\{([^}]*)\}', text or ''))))


def produced(oracle, types):
    out = set()
    for line in (oracle or '').split('\n'):
        for m in re.finditer(r'\badd\b([^.]*)', line, re.I):
            seg = m.group(1)
            if re.search(r'any colou?r|any combination of colou?rs|of any one colou?r', seg, re.I):
                out |= set('WUBRG')
            out |= set(re.findall(r'\{([WUBRGC])\}', seg))
    for t, c in BASIC.items():
        if re.search(r'\b' + t + r'\b', types):
            out.add(c)
    return ''.join(x for x in 'WUBRGC' if x in out)


def read_file(path):
    faces = []
    for face in path.read_text(errors='ignore').split('\nALTERNATE\n'):
        d = {}
        for line in face.split('\n'):
            if ':' in line:
                k, v = line.split(':', 1)
                if k in ('Name', 'ManaCost', 'Types', 'PT', 'Oracle', 'AlternateMode', 'Colors', 'Loyalty') and k not in d:
                    d[k] = v.strip()
        if 'Name' in d:
            faces.append(d)
    return faces


def to_card(faces):
    a = faces[0]
    two = len(faces) > 1 and a.get('AlternateMode', '') in TWO
    fs = faces if two else faces[:1]
    mcs = [cost(f.get('ManaCost', '')) for f in fs]
    ci = set()
    for f in fs:
        ci |= symbols('{' + '}{'.join(f.get('ManaCost', '').split()) + '}') if f.get('ManaCost', '') not in ('', 'no cost') else set()
        ci |= symbols(f.get('Oracle', ''))
        for w in re.split(r'[ ,]+', f.get('Colors', '').lower()):
            if w in COLW:
                ci.add(COLW[w])
    orc = [f.get('Oracle', '').replace('\\n', '\n') for f in fs]
    types = [tline(f.get('Types', '')) for f in fs]
    c = {'name': ' // '.join(f['Name'] for f in fs), 'type_line': ' // '.join(types), 'mana_cost': mcs[0][0],
         'cmc': mcs[0][1] if a.get('AlternateMode') != 'Split' else sum(v for _, v in mcs),
         'color_identity': [x for x in 'WUBRG' if x in ci], 'oracle_text': orc[0] if not two else '',
         'produced_mana': list(produced('\n'.join(orc), ' '.join(types))), 'legalities': {'commander': 'legal'}, 'game_changer': False}
    if two:
        c['card_faces'] = [{'name': f['Name'], 'type_line': t, 'oracle_text': o, 'mana_cost': m} for f, t, o, (m, _) in zip(fs, types, orc, mcs)]
    pt = a.get('PT', '')
    if '/' in pt:
        c['power'], c['toughness'] = pt.split('/', 1)
    return c


def key(n):
    """Front face, lower case, accents dropped: the way Deckforge keys card names."""
    n = unicodedata.normalize('NFD', n.split(' // ')[0].strip())
    return ''.join(ch for ch in n if not unicodedata.combining(ch)).lower()


def build(folder, names):
    want = {key(n) for n in names}
    out = {}
    for f in pathlib.Path(folder).rglob('*.txt'):
        faces = read_file(f)
        if not faces:
            continue
        k = key(faces[0]['Name'])
        if k in want and k not in out:
            out[k] = to_card(faces)
    return out


if __name__ == '__main__':
    folder, names_f, out_f = sys.argv[1:4]
    names = json.loads(pathlib.Path(names_f).read_text())
    data = build(folder, names)
    pathlib.Path(out_f).write_text(json.dumps(data, ensure_ascii=False))
    print(f'{len(data)} of {len(set(key(n) for n in names))} cards found')

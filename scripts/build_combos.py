#!/usr/bin/env python3
"""Builds combos.json for Deckforge from Commander Spellbook's bulk export.

Commander Spellbook (https://commanderspellbook.com) publishes every combo as one JSON document and asks tools to
fetch it on a schedule of their own and read it locally, crediting them. This keeps only what Deckforge's bracket
checks need: combos of up to two cards, or three where one piece could be the commander (so two cards in the 99),
that don't need a generic "template" piece (any sac outlet and so on), with what they do and how much mana they need.

Usage: python scripts/build_combos.py [path/to/variants.json.gz] [path/to/combos.json]
With no input path it downloads the export. Needs ijson (pip install ijson), which reads the file as a stream.

combos.json:
  at        when Spellbook built the export
  names     card names, referred to by index
  features  what combos do ("Infinite colorless mana"), referred to by index
  combos    [id, pieces, must-be-commander mask, starts-in-library mask, mana value needed, flags, features, bracket tag]
            Masks have bit i set for piece i. Flags: 1 wins or goes infinite on its own (Spellbook "standalone"),
            2 matters in context, 4 has notable prerequisites, 8 lock, 16 extra turns, 32 skip turns,
            64 controls every opponent, 128 controls an opponent.
"""
import gzip
import json
import re
import sys
import urllib.request

import ijson

URL = 'https://json.commanderspellbook.com/variants.json.gz'
AGENT = 'Deckforge combo update (https://github.com/PaulMarsey/Deck-Forge)'
# The same patterns Spellbook's bracket estimate uses (spellbook/models/variant.py).
SKIP_TURNS = re.compile(r'(?:infinite(?:ly)? )?skip (?:(?:all )?(?:your |their )|infinite )?(?:future )?turns?', re.I)
CONTROL_ALL = re.compile(r'you control (?:your|(up to )?three) opponents', re.I)
CONTROL_SOME = re.compile(r'you control (?:one|an|(?:up to )?two) opponents', re.I)
EXTRA_TURNS = re.compile(r'extra turns?|infinite turns', re.I)
LEGEND = re.compile(r'legendary.*(creature|planeswalker)', re.I)


def build(stream):
    names, name_ix, features, feature_ix, combos, meta = [], {}, [], {}, [], {}

    def index(table, lookup, value):
        if value not in lookup:
            lookup[value] = len(table)
            table.append(value)
        return lookup[value]

    def events():
        for prefix, event, value in ijson.parse(stream, use_float=True):
            if prefix == 'timestamp' and event == 'string':
                meta['at'] = value
            yield prefix, event, value

    seen = 0
    for v in ijson.items(events(), 'variants.item'):
        seen += 1
        if not (v.get('legalities') or {}).get('commander', True) or v.get('requires'):
            continue
        uses = v.get('uses') or []
        if not uses or any((u.get('quantity') or 1) != 1 for u in uses):
            continue
        pieces, cmd_mask, lib_mask, could_lead = [], 0, 0, False
        for i, u in enumerate(uses):
            card = u.get('card') or {}
            pieces.append(card.get('name', ''))
            if u.get('mustBeCommander'):
                cmd_mask |= 1 << i
            if 'L' in (u.get('zoneLocations') or []):
                lib_mask |= 1 << i
            elif u.get('mustBeCommander') or LEGEND.search(card.get('typeLine') or ''):
                could_lead = True
        needed = sum(1 for i in range(len(pieces)) if not lib_mask >> i & 1)
        if needed > 3 or (needed == 3 and not could_lead):
            continue
        produced = [((p.get('feature') or {}).get('name', ''), (p.get('feature') or {}).get('status', '')) for p in v.get('produces') or []]
        standalone = any(s == 'S' for _, s in produced)
        contextual = any(s in ('S', 'C') for _, s in produced)
        if not contextual:
            continue
        text = ' | '.join(n for n, _ in produced)
        flags = (1 if standalone else 0) | 2 | (4 if v.get('notablePrerequisites') else 0) \
            | (8 if 'lock' in text.lower() else 0) | (16 if EXTRA_TURNS.search(text) else 0) \
            | (32 if SKIP_TURNS.search(text) else 0) | (64 if CONTROL_ALL.search(text) else 0) \
            | (128 if CONTROL_SOME.search(text) else 0)
        shown = [n for n, s in produced if s == 'S'] + [n for n, s in produced if s == 'C']
        combos.append([
            v.get('id', ''),
            [index(names, name_ix, n) for n in pieces],
            cmd_mask,
            lib_mask,
            int(v.get('manaValueNeeded') or 0),
            flags,
            [index(features, feature_ix, n) for n in shown[:3]],
            v.get('bracketTag') or '',
        ])
    combos.sort(key=lambda c: c[0])
    return {'at': meta.get('at', ''), 'source': 'https://commanderspellbook.com', 'names': names, 'features': features, 'combos': combos}, seen


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else None
    out = sys.argv[2] if len(sys.argv) > 2 else 'combos.json'
    raw = open(src, 'rb') if src else urllib.request.urlopen(urllib.request.Request(URL, headers={'User-Agent': AGENT}), timeout=600)
    with raw, gzip.GzipFile(fileobj=raw) as stream:
        doc, seen = build(stream)
    # A broken or truncated download shouldn't replace a good file.
    if seen < 1000 and not src:
        sys.exit(f'Only {seen} combos in the export: not replacing {out}')
    with open(out, 'w', encoding='utf8') as f:
        json.dump(doc, f, separators=(',', ':'), ensure_ascii=False)
    print(f'{len(doc["combos"])} of {seen} combos kept, {len(doc["names"])} cards, export from {doc["at"]}')


if __name__ == '__main__':
    main()

#!/usr/bin/env node
// Builds precon_stats.json for Deckforge's "Against the precons" comparison.
//
// Every precon in precons.json is read with the app's own code, lifted out of index.html: the card reader (readCard,
// fromScry), the Game Changers list, the combo finder and pcStats. So a precon is measured exactly the way your deck
// is, and a change to the reader shows up here at the next weekly run.
//
// Usage: node scripts/build_precon_stats.mjs cards.json [precons.json] [combos.json] [precon_stats.json]
//   cards.json  card data for the precons' cards, from scripts/forge_cards.py
//
// precon_stats.json:
//   at     when it was built (UTC)
//   keys   the numbers in each deck's s, in order (pcStats in index.html says what each is)
//   decks  [{n: deck name, set, y: year, c: commander(s), ci: colour identity, s: [numbers]}], as in precons.json
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const [cardsF, preconsF = path.join(root, 'precons.json'), combosF = path.join(root, 'combos.json'), outF = path.join(root, 'precon_stats.json')] = process.argv.slice(2);
if (!cardsF) { console.error('Usage: node scripts/build_precon_stats.mjs cards.json [precons.json] [combos.json] [out.json]'); process.exit(2); }

const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8');
const cut = (from, to) => {
  const a = html.indexOf(from), b = html.indexOf(to, a);
  if (a < 0 || b < 0) throw new Error(`Can't find "${from}" … "${to}" in index.html: update build_precon_stats.mjs`);
  return html.slice(a, b);
};
const src = [
  cut('const norm=', '\n'),
  cut('function fromScry(', '/* ---------- reading a card ---------- */'),
  cut('/* ---------- reading a card ---------- */', 'const rereadAll='),
  cut('/* ---------- combos ---------- */', '/* ---------- Commander brackets ---------- */'),
  cut('const BRN=', 'function gcOver('),
].join('\n');
const combosJson = JSON.parse(fs.readFileSync(combosF, 'utf8'));
const fakeFetch = () => Promise.resolve({ ok: true, json: () => Promise.resolve(combosJson) });
const app = new Function('fetch', src + ';return{norm,fromScry,loadCombos,findCombos,pcStats,PCK}')(fakeFetch);
await app.loadCombos();

const cards = JSON.parse(fs.readFileSync(cardsF, 'utf8'));
const pre = JSON.parse(fs.readFileSync(preconsF, 'utf8'));
const meta = new Map();
const card = name => {
  const k = app.norm(name);
  if (!meta.has(k)) meta.set(k, cards[k] ? app.fromScry(cards[k]) : null);
  return meta.get(k);
};
const isLand = m => /\bland\b/i.test(String(m.t || '').split(' // ')[0]) && !/creature/i.test(String(m.t || '').split(' // ')[0]);
const BASIC = /^(snow-covered )?(plains|island|swamp|mountain|forest|wastes)$/;

const decks = [], missing = new Set();
for (const d of pre.decks) {
  const cmds = d.cmd.map(i => card(pre.names[i])).filter(Boolean);
  const sp = [], ln = [], keys = [];
  let nBas = 0;
  for (const [i, q] of d.cards) {
    if (d.cmd.includes(i)) continue;
    const name = pre.names[i], k = app.norm(name);
    if (BASIC.test(k)) { nBas += q; continue; }
    const m = card(name);
    if (!m) { missing.add(name); continue; }
    keys.push(k);
    for (let j = 0; j < q; j++) (isLand(m) ? ln : sp).push(m);
  }
  if (!cmds.length || sp.length + ln.length + nBas < 85) continue;
  const combos = app.findCombos(cmds.map(m => app.norm(m.n)), keys) || [];
  const st = app.pcStats(sp, ln, nBas, cmds, combos);
  const ci = [...new Set(cmds.flatMap(m => String(m.ci || '').split('')))];
  decks.push({ n: d.n, set: d.set, y: d.y, c: cmds.map(m => m.n).join(' & '), ci: 'WUBRG'.split('').filter(x => ci.includes(x)).join(''), s: app.PCK.map(k => st[k]) });
}
if (decks.length < 50) { console.error(`Only ${decks.length} precons could be read; leaving ${outF} as it was`); process.exit(1); }
const out = { at: new Date().toISOString().replace(/\.\d+Z$/, 'Z'), keys: app.PCK, decks };
const old = fs.existsSync(outF) ? JSON.parse(fs.readFileSync(outF, 'utf8')) : null;
if (old && JSON.stringify(old.keys) === JSON.stringify(out.keys) && JSON.stringify(old.decks) === JSON.stringify(out.decks)) { console.log('No change'); process.exit(0); }
fs.writeFileSync(outF, JSON.stringify(out) + '\n');
console.log(`${decks.length} precons -> ${outF}${missing.size ? ` (${missing.size} card${missing.size == 1 ? '' : 's'} without data: ${[...missing].slice(0, 5).join(', ')})` : ''}`);

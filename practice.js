// Deckforge practice table: a goldfish table for one deck, with an optional interaction events table.
// Loaded on demand by index.html, which calls DFPractice.open(deck, opts). There's no rules engine: you play the cards, the
// table keeps the zones, mana, life and turns. If events are on, it rolls a d20 at the start of each of your turns from
// turn 3, so the deck meets removal, counterspells, wipes and attacks roughly as often as it would at a real table.
(() => {
'use strict';
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
// A small seeded random (mulberry32), so a test can replay the same shuffle and rolls.
const rng = seed => { let a = seed >>> 0; return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296 } };

// ---- reading a card
const isLand = c => /\bland\b/i.test(c.t || ''), isCre = c => /\bcreature\b/i.test(c.t || ''), isSpell = c => /\b(instant|sorcery)\b/i.test(c.t || '');
const isAE = c => /\b(artifact|enchantment)\b/i.test(c.t || '') && !isCre(c) && !isLand(c);
const pw = (c, k = 0) => { const p = parseInt(String(c.pt || '').split('/')[0], 10); return (isNaN(p) ? 0 : p) + k };
const tough = (c, k = 0) => { const p = parseInt(String(c.pt || '').split('/')[1], 10); return (isNaN(p) ? 0 : p) + k };
const isAnswer = c => (/\binstant\b/i.test(c.t || '') || /(^|\n|, )flash\b/i.test(c.o || '')) && (/X/.test(c.roles || '') || /counter target|destroy target|exile target|return target|hexproof|indestructible|protection from|phase(?:s)? out/i.test(c.o || ''));
const kw = (c, w) => new RegExp('(^|\\n|, )' + w + '\\b', 'i').test(c.o || '');
// How much mana a permanent makes when tapped: lands 1 (or what their "Add" says), rocks and dorks what their "{T}: Add" says.
function manaOf(c) {
  const m = /\{T\}(?:, [^:]*)?: Add ([^.\n]*)/.exec(c.o || '');
  if (!m) return isLand(c) ? 1 : 0;
  const sym = (m[1].match(/\{[WUBRGC]\}/g) || []).length, word = /\b(two|three)\b/i.exec(m[1]);
  return Math.max(1, sym || (word ? (word[1].toLowerCase() == 'two' ? 2 : 3) : 1));
}

// ---- the events table: d20 at the start of your turn from turn 3, rows by intensity
const TABLE = {
  light: [[1, 12, 'quiet'], [13, 14, 'kill'], [15, 15, 'art'], [16, 16, 'counter'], [17, 17, 'bounce'], [18, 19, 'attack'], [20, 20, 'wipe']],
  normal: [[1, 9, 'quiet'], [10, 11, 'kill'], [12, 12, 'exile'], [13, 13, 'art'], [14, 14, 'counter'], [15, 15, 'bounce'], [16, 16, 'discard'], [17, 17, 'gy'], [18, 19, 'attack'], [20, 20, 'wipe']],
  heavy: [[1, 6, 'quiet'], [7, 9, 'kill'], [10, 10, 'exile'], [11, 11, 'art'], [12, 13, 'counter'], [14, 14, 'bounce'], [15, 15, 'discard'], [16, 16, 'gy'], [17, 18, 'attack'], [19, 19, 'steal'], [20, 20, 'wipe']]
};
const WIPE_FROM = { light: 6, normal: 5, heavy: 4 };   // a 20 before this turn is an attack instead
const MODES = { off: 'Off', light: 'Light', normal: 'Normal', heavy: 'Heavy' };
const EV = {
  quiet: { t: 'A quiet turn', d: 'Nobody bothers you this turn.' },
  kill: { t: 'Removal', d: 'An opponent destroys your best creature.', tg: 'cre', to: 'gy' },
  exile: { t: 'Exile removal', d: 'An opponent exiles your best creature.', tg: 'cre', to: 'ex' },
  art: { t: 'Artifact or enchantment removal', d: 'An opponent destroys your best artifact or enchantment.', tg: 'ae', to: 'gy' },
  counter: { t: 'Counterspell held up', d: 'An opponent will counter the next spell you cast this turn.' },
  bounce: { t: 'Bounce', d: 'An opponent returns your best nonland permanent to your hand.', tg: 'perm', to: 'hand' },
  discard: { t: 'Discard', d: 'You discard a card at random.' },
  gy: { t: 'Graveyard hate', d: 'An opponent exiles your graveyard.' },
  attack: { t: 'An attack', d: 'An opponent attacks you.' },
  steal: { t: 'Theft', d: 'An opponent gains control of your best creature.', tg: 'cre', to: 'stolen' },
  wipe: { t: 'Board wipe', d: 'An opponent destroys all creatures.' }
};
const rowsText = mode => TABLE[mode].map(([a, b, k]) => [a == b ? String(a) : `${a}–${b}`, EV[k].t + (k == 'wipe' ? ` (before turn ${WIPE_FROM[mode]}, an attack)` : '')]);

let G = null, root = null;
const zoneOf = id => ['hand', 'bf', 'gy', 'ex', 'stolen', 'lib'].find(z => G[z].some(x => (x.c || x).id == id));
const find = id => { for (const z of ['hand', 'gy', 'ex', 'stolen', 'lib']) { const c = G[z].find(x => x.id == id); if (c) return { z, c } } const b = G.bf.find(x => x.c.id == id); if (b) return { z: 'bf', c: b.c, b }; const k = G.cz.find(x => x.c.id == id); return k ? { z: 'cz', c: k.c, k } : null };
const log = s => G.log.push(`T${G.turn}: ${s}`);
const toast = s => { const t = root.querySelector('.pt-toast'); t.textContent = s; t.classList.add('on'); clearTimeout(toast.h); toast.h = setTimeout(() => t.classList.remove('on'), 2200) };

// ---- moving cards
function take(id) {   // removes a card from wherever it is and returns it
  for (const z of ['hand', 'gy', 'ex', 'stolen', 'lib']) { const i = G[z].findIndex(x => x.id == id); if (i >= 0) return G[z].splice(i, 1)[0] }
  const i = G.bf.findIndex(x => x.c.id == id); if (i >= 0) return G.bf.splice(i, 1)[0].c;
  return null;
}
// A commander that would leave the battlefield or hand for the graveyard, exile or a library goes back to the command zone.
function move(id, to, opt = {}) {
  const c = take(id); if (!c) return;
  if (c.tok && to != 'bf') { log(`${c.n} (token) is gone`); return }
  if (c.cmd && ['gy', 'ex', 'stolen', 'lib', 'bot'].includes(to) && !opt.keep) { const k = G.cz.find(x => x.c.id == c.id); if (k) k.out = false; log(`${c.n} goes back to the command zone`); return }
  if (to == 'bf') G.bf.push({ c, tap: !!opt.tap, cnt: opt.cnt || 0, sick: isCre(c) && !kw(c, 'haste') });
  else if (to == 'lib') G.lib.unshift(c);
  else if (to == 'bot') G.lib.push(c);
  else G[to].push(c);
}
function draw(n = 1) { for (let i = 0; i < n; i++) { if (!G.lib.length) { toast('Your library is empty'); return } G.hand.push(G.lib.shift()); G.drawn++ } }
function shuffle(a) { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(G.r() * (i + 1));[a[i], a[j]] = [a[j], a[i]] } return a }

// ---- mana: what's floating, what's untapped, paying a cost by tapping lands first
const sources = () => G.bf.filter(b => !b.tap && manaOf(b.c) > 0 && !(isCre(b.c) && !isLand(b.c) && b.sick));
const avail = () => G.pool + sources().reduce((a, b) => a + manaOf(b.c), 0);
function pay(n) {
  if (avail() < n) return false;
  let need = n; const p = Math.min(G.pool, need); G.pool -= p; need -= p;
  const order = sources().sort((a, b) => (isLand(b.c) - isLand(a.c)) || (manaOf(a.c) - manaOf(b.c)));
  for (const b of order) { if (need <= 0) break; const m = manaOf(b.c); b.tap = true; if (m > need) G.pool += m - need; need -= m }
  return true;
}

// What you'd have during the opponents' turns: the mana left open at the end of your turn, and your cheapest answer.
function readiness() {
  const open = avail(), ans = G.hand.filter(isAnswer).sort((a, b) => (a.cmc || 0) - (b.cmc || 0))[0] || null;
  return { open, ans: ans ? { n: ans.n, cmc: ans.cmc || 0 } : null, ready: !!ans && (ans.cmc || 0) <= open };
}
const readyText = r => !r ? '' : `You left ${r.open} mana open${r.ans ? r.ready ? `, enough for ${r.ans.n} (${r.ans.cmc}).` : `; your cheapest answer, ${r.ans.n}, costs ${r.ans.cmc}.` : ' and held no instant-speed answer.'}`;

// ---- the best target for an event: commanders and expensive, big cards first
const score = b => (b.c.cmd ? 30 : 0) + (b.c.cmc || 0) * 2 + pw(b.c, b.cnt) + (b.c.tok ? -3 : 0);
const targets = kind => G.bf.filter(b => EV[kind].tg == 'cre' ? isCre(b.c) : EV[kind].tg == 'ae' ? isAE(b.c) : !isLand(b.c));
const best = kind => targets(kind).sort((a, b) => score(b) - score(a))[0] || null;

function roll() {
  const d = 1 + Math.floor(G.r() * 20), row = TABLE[G.mode].find(([a, b]) => d >= a && d <= b);
  let kind = row[2]; if (kind == 'wipe' && G.turn < WIPE_FROM[G.mode]) kind = 'attack';
  const ev = { d, kind, note: '', ready: G.lastReady };
  if (EV[kind].tg) { const b = best(kind); if (b) ev.target = b.c.id; else { ev.note = `${EV[kind].t}, but there's nothing to hit.`; ev.kind = 'quiet' } }
  if (kind == 'discard') { if (G.hand.length) ev.target = G.hand[Math.floor(G.r() * G.hand.length)].id; else { ev.note = "Discard, but your hand is empty."; ev.kind = 'quiet' } }
  if (kind == 'gy' && !G.gy.length) { ev.note = 'Graveyard hate, but your graveyard is empty.'; ev.kind = 'quiet' }
  if (kind == 'wipe' && !G.bf.some(b => isCre(b.c))) { ev.note = 'A board wipe, but you have no creatures.'; ev.kind = 'quiet' }
  if (ev.kind == 'attack') ev.dmg = Math.max(2, 2 + Math.round(G.turn * 1.2) + (G.mode == 'heavy' ? 2 : G.mode == 'light' ? -1 : 0));
  G.ev = ev; G.stats.rolls.push([G.turn, d, ev.kind]);
}
function resolveEvent(answered, targetId) {
  const ev = G.ev; if (!ev) return; const k = ev.kind, S = G.stats.ev[k] = G.stats.ev[k] || { hit: 0, answered: 0 };
  if (k != 'quiet') G.stats.evlog.push({ t: G.turn, k, ready: !!ev.ready?.ready, open: ev.ready?.open ?? 0, answered: !!answered });
  if (k != 'quiet') answered ? S.answered++ : S.hit++;
  if (answered) log(`${EV[k].t}: you answered it`);
  else if (k == 'counter') { G.cn = true; log('An opponent holds up a counterspell') }
  else if (k == 'attack') { G.life -= ev.dmg; log(`An opponent attacks you for ${ev.dmg}`); if (G.life <= 0) toast('You are at 0 life') }
  else if (k == 'gy') { const n = G.gy.length; G.ex.push(...G.gy.splice(0)); log(`Your graveyard is exiled (${n} cards)`) }
  else if (k == 'wipe') { const cre = G.bf.filter(b => isCre(b.c)).map(b => b.c); for (const c of cre) move(c.id, 'gy'); log(`A board wipe destroys ${cre.length} creature${cre.length == 1 ? '' : 's'}`) }
  else if (k == 'discard') { const c = find(targetId ?? ev.target)?.c; if (c) { move(c.id, 'gy'); log(`You discard ${c.n}`) } }
  else if (EV[k].tg) { const c = find(targetId ?? ev.target)?.c; if (c) { log(`${EV[k].t}: ${c.n}`); move(c.id, EV[k].to) } }
  G.ev = null; G.pick = null; render();
}

// ---- turns and the game
function start(deck, opts) {
  const seed = opts.seed ?? (Date.now() ^ (Math.random() * 1e9));
  let id = 0; const mk = c => ({ ...c, id: ++id });
  G = { deck, opts, r: rng(seed), lib: [], hand: [], bf: [], gy: [], ex: [], stolen: [], cz: deck.cmds.map(c => ({ c: { ...mk(c), cmd: true }, casts: 0, out: false })),
    turn: 0, life: 40, opp: [0, 1, 2].map(() => ({ life: 40, cmd: 0, out: false })), pool: 0, land: 0, drawn: 0, mull: 0, mode: opts.mode || 'normal',
    phase: 'mull', log: [], cn: false, ev: null, pick: null, atk: null, sel: null, bottom: 0, dealt: 0,
    stats: { cmdTurn: 0, casts: 0, win: 0, ev: {}, rolls: [], landsBy: {}, open: [], ready: [], evlog: [] }, saved: false, lastReady: null };
  G.lib = shuffle(deck.cards.map(mk)); draw(7); G.drawn = 0;
}
function keep() {
  const n = Math.max(0, G.mull - 1);   // the first mulligan is free in Commander
  if (n > 0 && G.phase == 'mull') { G.phase = 'bottom'; G.bottom = n; G.sel = new Set(); render(); return }
  G.phase = 'play'; nextTurn();
}
function mulligan() { G.lib.push(...G.hand.splice(0)); shuffle(G.lib); draw(7); G.drawn = 0; G.mull++; render() }
function nextTurn() {
  if (G.phase != 'play') return;
  if (G.ev) { toast('Deal with the event first'); return }
  if (G.turn >= 1) { const r = readiness(); G.stats.open.push(r.open); G.stats.ready.push(r.ready); G.lastReady = r }
  G.turn++; G.land = 0; G.pool = 0; G.cn = false; G.atk = null;
  for (const b of G.bf) { b.tap = false; b.sick = false }
  if (G.turn > 1) draw(1);   // the player going first skips the first draw
  G.stats.landsBy[G.turn] = G.bf.filter(b => isLand(b.c)).length;
  if (G.mode != 'off' && G.turn >= 3) roll();
  render();
}
function cast(id, free) {
  const f = find(id); if (!f) return; const c = f.c;
  if (isLand(c) && f.z == 'hand') {
    if (G.land >= 1 && !free) return sheet('Another land?', `<p>You've already played a land this turn.</p>`, [['Play it anyway', () => { cast(id, true) }], ['Cancel']]);
    move(id, 'bf'); G.land++; log(`Land: ${c.n}`); return render();
  }
  const k = f.z == 'cz' ? f.k : null, cost = (c.cmc || 0) + (k ? 2 * k.casts : 0);
  if (!free && !pay(cost)) return sheet('Not enough mana', `<p>${esc(c.n)} costs ${cost}${k && k.casts ? ` with ${2 * k.casts} commander tax` : ''}; you have ${avail()} untapped.</p>`, [['Cast it anyway', () => cast(id, true)], ['Cancel']]);
  const done = () => {
    if (k) { k.casts++; k.out = true; G.stats.casts++; if (!G.stats.cmdTurn) G.stats.cmdTurn = G.turn; G.bf.push({ c, tap: false, cnt: 0, sick: !kw(c, 'haste') }); log(`Cast ${c.n} from the command zone (${cost})`) }
    else if (isSpell(c)) { move(id, 'gy'); log(`Cast ${c.n}`) }
    else { move(id, 'bf'); log(`Cast ${c.n}`) }
    render();
  };
  if (G.cn) { G.cn = false; return sheet('Countered?', `<p>An opponent counters ${esc(c.n)}.</p>`, [['It\'s countered', () => { const S = G.stats.ev.counter = G.stats.ev.counter || { hit: 0, answered: 0 }; log(`${c.n} is countered`); if (k) { k.casts++; log(`${c.n} goes back to the command zone`) } else move(id, 'gy'); render() }, 'hot'], ["I'd answer it", () => { const S = G.stats.ev.counter = G.stats.ev.counter || { hit: 0, answered: 0 }; S.answered++; S.hit = Math.max(0, S.hit - 1); done() }]]) }
  done();
}
function attack(to) {
  const atk = G.bf.filter(b => G.atk.has(b.c.id)); if (!atk.length) { G.atk = null; return render() }
  const live = G.opp.map((o, i) => i).filter(i => !G.opp[i].out);
  let total = 0;
  for (const b of atk) {
    const p = Math.max(0, pw(b.c, b.cnt)); let i = to;
    if (to == 'split') i = live.slice().sort((a, b) => G.opp[b].life - G.opp[a].life)[0];
    if (i == null || G.opp[i].out) continue;
    G.opp[i].life -= p; if (b.c.cmd) G.opp[i].cmd += p; total += p;
    if (!kw(b.c, 'vigilance')) b.tap = true;
  }
  G.dealt += total; log(`Attack with ${atk.length} for ${total}${to == 'split' ? ', spread out' : ` at opponent ${to + 1}`}`);
  G.atk = null; checkOuts(); render();
}
function checkOuts() {
  G.opp.forEach((o, i) => { if (!o.out && (o.life <= 0 || o.cmd >= 21)) { o.out = true; log(`Opponent ${i + 1} is out${o.cmd >= 21 ? ' to commander damage' : ''}`) } });
  if (G.opp.every(o => o.out) && !G.stats.win) { G.stats.win = G.turn; save(); summary() }
}
const KEY = 'deckforge.practice', cmdMV = () => Math.max(0, ...G.deck.cmds.map(c => c.cmc || 0));
const games = () => { try { return JSON.parse(localStorage.getItem(KEY) || '[]') } catch (e) { return [] } };
// A game is saved once: when it's won, ended, or closed after turn 2. "On curve" means the commander was first cast by the
// turn matching its mana value (you're on the play, so turn 4 for a four-drop).
function save() {
  if (G.saved || G.turn < 2) return; G.saved = true;
  const E = G.stats.evlog, mv = cmdMV();
  const rec = { at: Date.now(), deck: G.deck.name, cmd: G.deck.cmds.map(c => c.n), mv, turns: G.turn, win: G.stats.win, cmdTurn: G.stats.cmdTurn, onCurve: !!G.stats.cmdTurn && G.stats.cmdTurn <= mv,
    mode: G.mode, mull: G.mull, life: G.life, dealt: G.dealt, lands4: G.stats.landsBy[4] ?? null, ev: G.stats.ev,
    open: G.stats.open.length ? +(G.stats.open.reduce((a, b) => a + b, 0) / G.stats.open.length).toFixed(2) : 0, readyTurns: G.stats.ready.filter(Boolean).length, turnsEnded: G.stats.ready.length,
    evN: E.length, evReady: E.filter(x => x.ready).length, evAnswered: E.filter(x => x.answered).length };
  try { const a = games(); a.push(rec); localStorage.setItem(KEY, JSON.stringify(a.slice(-200))) } catch (e) { }
}
const avgOf = (xs, f) => xs.length ? xs.reduce((a, x) => a + f(x), 0) / xs.length : 0, r1 = x => Math.round(x * 10) / 10;
// The last ten saved games with this deck, in plain sentences.
function lastTen() {
  const L = games().filter(g => g.deck == G.deck.name).slice(-10); if (!L.length) return { L, html: '' };
  const cast = L.filter(g => g.cmdTurn), cur = L.filter(g => g.onCurve).length, wins = L.filter(g => g.win), ev = L.reduce((a, g) => a + (g.evN || 0), 0), rd = L.reduce((a, g) => a + (g.evReady || 0), 0), te = L.reduce((a, g) => a + (g.turnsEnded || 0), 0), rt = L.reduce((a, g) => a + (g.readyTurns || 0), 0), l4 = L.filter(g => g.lands4 != null);
  const nm = G.deck.cmds.map(c => c.n.split(/,| of /)[0]).join(' & ');
  return { L, html: `<h4 class="pt-h">Your last ${L.length} game${L.length == 1 ? '' : 's'} with this deck</h4><ul class="pt-sum">
    <li><b>${cur} of ${L.length}</b> cast ${esc(nm)} on curve (by turn ${L[L.length - 1].mv ?? cmdMV()})${cast.length ? `; first cast on turn ${r1(avgOf(cast, g => g.cmdTurn))} on average` : ''}${cast.length < L.length ? `; never cast in ${L.length - cast.length}` : ''}</li>
    <li>${ev ? `When an event hit, you had the mana and an instant-speed answer <b>${rd} of ${ev}</b> times (${Math.round(rd / ev * 100)}%)` : 'No events hit you'}; you ended ${rt} of ${te} turns ready to answer, leaving ${r1(avgOf(L, g => g.open || 0))} mana open on average</li>
    <li>${wins.length ? `Won ${wins.length} of ${L.length}, on turn ${r1(avgOf(wins, g => g.win))} on average` : L.length == 1 ? 'Not won' : `No wins in these ${L.length}`}${l4.length ? `; ${r1(avgOf(l4, g => g.lands4))} lands at the start of turn 4` : ''}; ${((m) => `${m} mulligan${m == 1 ? '' : 's'} a game`)(r1(avgOf(L, g => g.mull || 0)))}</li></ul>` };
}
function logSheet() {
  const L = games().filter(g => g.deck == G.deck.name).slice(-10).reverse();
  sheet('Practice log', L.length ? `<table class="pt-t pt-lg"><thead><tr><th>Game</th><th>Commander</th><th>Events ready</th><th>Win</th></tr></thead><tbody>${L.map(g => `<tr><td>${new Date(g.at).toLocaleDateString(undefined, { day: 'numeric', month: 'short' })}</td><td>${g.cmdTurn ? `T${g.cmdTurn}${g.onCurve ? ' ✓' : ''}` : '–'}</td><td>${g.evN ? `${g.evReady} of ${g.evN}` : '–'}</td><td>${g.win ? 'T' + g.win : '–'}</td></tr>`).join('')}</tbody></table>${lastTen().html}` : '<p>No saved games with this deck yet.</p>',
    [['Done'], ...(L.length ? [['Clear this deck\'s log', () => sheet('Clear the log?', `<p>This removes every saved practice game with ${esc(G.deck.name)}. It can't be undone.</p>`, [['Clear it', () => { try { localStorage.setItem(KEY, JSON.stringify(games().filter(g => g.deck != G.deck.name))) } catch (e) { } toast('Log cleared') }, 'hot'], ['Keep it', null, 'ghost']]), 'ghost']] : [])]);
}

// ---- drawing the table
const tile = (c, o = {}) => `<button type="button" class="pc${o.tap ? ' tap' : ''}${o.sel ? ' sel' : ''}${o.sick ? ' sick' : ''}${o.small ? ' sm' : ''}" data-id="${c.id}" data-z="${o.z || ''}" aria-label="${esc(c.n)}${o.tap ? ', tapped' : ''}">${c.img ? `<img src="${esc(c.img)}" alt="" loading="lazy" onerror="this.remove()">` : ''}<span class="pn">${esc(c.n)}</span>${!isLand(c) && !c.tok ? `<span class="pm">${c.cmc || 0}</span>` : ''}${c.pt ? `<span class="pp">${o.cnt ? `${pw(c, o.cnt)}/${tough(c, o.cnt)}` : esc(c.pt)}</span>` : ''}${o.cnt ? `<span class="pk">${o.cnt > 0 ? '+' : ''}${o.cnt}</span>` : ''}</button>`;
const bfTile = b => `<div class="pw${b.tap ? ' tap' : ''}">${tile(b.c, { tap: b.tap, cnt: b.cnt, z: 'bf', sel: G.atk?.has(b.c.id) || G.pick && EV[G.pick].tg && targets(G.pick).includes(b), sick: b.sick && isCre(b.c), small: isLand(b.c) })}</div>`;
function render() {
  if (!root) return;
  const cre = G.bf.filter(b => isCre(b.c)), oth = G.bf.filter(b => !isCre(b.c) && !isLand(b.c)), lands = G.bf.filter(b => isLand(b.c) && !isCre(b.c));
  const opp = G.opp.map((o, i) => `<button type="button" class="po${o.out ? ' out' : ''}" data-a="opp" data-i="${i}" aria-label="Opponent ${i + 1}: ${o.life} life">O${i + 1} <b>${o.out ? 'out' : o.life}</b>${o.cmd ? `<small>${o.cmd} cmd</small>` : ''}</button>`).join('');
  let ev = '';
  if (G.ev) {
    const e = G.ev, E = EV[e.kind], tg = e.target && find(e.target)?.c;
    const btns = e.kind == 'quiet' ? [['OK', 'evOk']] : e.kind == 'counter' ? [['Got it', 'evApply'], ["I'd answer it", 'evAnswer']] : e.kind == 'attack' ? [[`Take ${e.dmg}`, 'evApply'], ["I'd block or answer it", 'evAnswer']] : [['Apply', 'evApply'], ...(E.tg ? [['Another target', 'evPick']] : []), ["I'd answer it", 'evAnswer']];
    ev = `<div class="pt-ev" role="status"><div class="pd" aria-label="d20 roll">${e.d}</div><div class="pe"><b>${esc(E.t)}</b><span>${esc(e.note || (e.kind == 'attack' ? `An opponent attacks you for ${e.dmg}.` : E.d))}${tg ? ` <em>${esc(tg.n)}</em>` : ''}</span>${e.kind != 'quiet' && e.ready ? `<span class="pr${e.ready.ready ? ' ok' : ''}">${esc(readyText(e.ready))}</span>` : ''}${G.pick ? '<span class="ph">Tap the card it hits.</span>' : ''}</div><div class="pb">${btns.map(([l, a], i) => `<button type="button" class="${i ? 'ghost' : ''}" data-a="${a}">${esc(l)}</button>`).join('')}</div></div>`;
  }
  const cz = G.cz.map(k => `<div class="pz">${tile(k.c, { z: 'cz', tap: k.out })}<small>${k.out ? (G.bf.some(b => b.c.id == k.c.id) ? 'on the battlefield' : 'out of the zone') : `tax ${2 * k.casts}`}</small></div>`).join('');
  let body;
  if (G.phase == 'mull' || G.phase == 'bottom') {
    body = `<div class="pt-mull"><h3>${G.phase == 'bottom' ? `Put ${G.bottom} card${G.bottom == 1 ? '' : 's'} on the bottom` : `Opening hand${G.mull ? ` (mulligan ${G.mull})` : ''}`}</h3>
      <div class="ph-row">${G.hand.map(c => tile(c, { z: 'mull', sel: G.sel?.has(c.id) })).join('')}</div>
      ${G.phase == 'bottom' ? `<div class="pb"><button type="button" data-a="bottomOk" ${G.sel.size != G.bottom ? 'disabled' : ''}>Put ${G.sel.size} on the bottom</button></div>` :
      `<p class="pt-note">${G.hand.filter(isLand).length} land${G.hand.filter(isLand).length == 1 ? '' : 's'} in hand. Your first mulligan is free.</p>
      <div class="pb"><button type="button" data-a="keep">Keep</button><button type="button" class="ghost" data-a="mull">Mulligan</button></div>
      <fieldset class="pt-mode"><legend>Interaction events</legend>${Object.entries(MODES).map(([k, l]) => `<label><input type="radio" name="ptMode" value="${k}" ${G.mode == k ? 'checked' : ''}> ${l}</label>`).join('')}</fieldset>
      <p class="pt-note">${G.mode == 'off' ? 'Plain goldfish: nobody interferes.' : `From turn 3, a d20 at the start of each of your turns. <button type="button" class="linkb" data-a="table">See the table</button>`}</p>`}</div>`;
  } else {
    body = `${ev}<div class="pt-bf">
      <div class="pt-line">${cz}<div class="pt-mana"><b>${avail()}</b> mana available${G.pool ? ` (${G.pool} floating)` : ''}<small>${G.land ? 'Land played' : 'No land yet this turn'}${G.cn ? ' · next spell will be countered' : ''}</small></div></div>
      ${cre.length ? `<h4>Creatures (${cre.length})</h4><div class="pt-grid">${cre.map(bfTile).join('')}</div>` : ''}
      ${oth.length ? `<h4>Other permanents (${oth.length})</h4><div class="pt-grid">${oth.map(bfTile).join('')}</div>` : ''}
      <h4>Lands (${lands.length})</h4><div class="pt-grid sm">${lands.map(bfTile).join('') || '<p class="pt-note">None yet.</p>'}</div>
      ${G.stolen.length ? `<h4>Stolen from you (${G.stolen.length})</h4><div class="pt-grid">${G.stolen.map(c => tile(c, { z: 'stolen' })).join('')}</div>` : ''}
    </div>
    <div class="pt-hand" aria-label="Your hand">${G.hand.map(c => tile(c, { z: 'hand' })).join('') || '<p class="pt-note">Your hand is empty.</p>'}</div>
    <div class="pt-bar">${G.atk ? `<button type="button" class="ghost" data-a="atkCancel">Cancel</button><span class="pt-atk">${G.atk.size} attacking for ${G.bf.filter(b => G.atk.has(b.c.id)).reduce((a, b) => a + Math.max(0, pw(b.c, b.cnt)), 0)}</span><button type="button" data-a="atkGo" ${G.atk.size ? '' : 'disabled'}>Choose who</button>` :
      `<div class="pt-tools"><button type="button" class="ghost" data-a="atk">Attack</button><button type="button" class="ghost" data-a="draw">Draw</button><button type="button" class="ghost" data-a="tok">Token</button><button type="button" class="ghost" data-a="lib">Library ${G.lib.length}</button><button type="button" class="ghost" data-a="gy">Graveyard ${G.gy.length}</button><button type="button" class="ghost" data-a="exl">Exile ${G.ex.length}</button><button type="button" class="ghost" data-a="menu" aria-label="More">⋯</button></div><button type="button" class="pt-next" data-a="next" ${G.phase != 'play' ? 'disabled' : ''}>Next turn</button>`}</div>`;
  }
  root.querySelector('.pt-main').innerHTML = body;
  root.querySelector('.pt-top').innerHTML = `<div class="pt-r1"><button type="button" class="ghost px" data-a="close" aria-label="Close the practice table">✕</button><span class="pt-turn">${G.phase == 'play' ? `Turn ${G.turn}` : G.phase == 'over' ? 'Game over' : 'Practice'}</span><button type="button" class="ghost pt-evb" data-a="table" aria-label="Interaction events: ${MODES[G.mode]}">Events: ${MODES[G.mode]}</button></div><div class="pt-r2"><button type="button" class="po me" data-a="me" aria-label="Your life: ${G.life}">You <b>${G.life}</b></button>${opp}</div>`;
}

// ---- the bottom sheet for choices
function sheet(title, html, btns = [['Close']]) {
  const s = root.querySelector('.pt-sheet');
  s.innerHTML = `<div class="ps" role="dialog" aria-label="${esc(title)}"><h3>${esc(title)}</h3><div class="psb">${html}</div><div class="pb">${btns.map(([l, , cls], i) => `<button type="button" class="${cls || (i ? 'ghost' : '')}" data-sb="${i}">${esc(l)}</button>`).join('')}</div></div>`;
  s.classList.add('on'); s._b = btns; s.querySelector('button')?.focus();
}
const closeSheet = () => root.querySelector('.pt-sheet').classList.remove('on');
const list = (cards, z) => `<div class="pt-list">${cards.map(c => `<button type="button" class="pl" data-id="${c.id}" data-z="${z}">${esc(c.n)}<small>${esc(String(c.t || '').split('—')[0].trim())}${isLand(c) ? '' : ' · ' + (c.cmc || 0)}</small></button>`).join('') || '<p class="pt-note">Nothing here.</p>'}</div>`;

function cardSheet(id, z) {
  const f = find(id); if (!f) return; const c = f.c, b = f.b;
  const info = `<p class="pt-o">${esc(c.t || '')}${c.pt ? ' · ' + esc(c.pt) : ''}</p>${c.o ? `<p class="pt-o">${esc(c.o).replace(/\n/g, '<br>')}</p>` : ''}`;
  const go = (to, opt) => () => { move(id, to, opt); log(`${c.n} → ${({ gy: 'graveyard', ex: 'exile', hand: 'hand', lib: 'top of library', bot: 'bottom of library', bf: 'battlefield' })[to]}`); render() };
  if (z == 'hand') return sheet(c.n, info, [[isLand(c) ? 'Play land' : `Cast (${c.cmc || 0})`, () => cast(id)], ['Put onto the battlefield', () => { move(id, 'bf'); log(`${c.n} put onto the battlefield`); render() }, 'ghost'], ['Discard', go('gy'), 'ghost'], ['Top of library', go('lib'), 'ghost'], ['Cancel', null, 'ghost']]);
  if (z == 'cz') { const k = f.k; return k.out ? sheet(c.n, info + '<p>Your commander is on the battlefield.</p>') : sheet(c.n, info, [[`Cast (${(c.cmc || 0) + 2 * k.casts})`, () => cast(id)], ['Cancel', null, 'ghost']]) }
  if (z == 'bf') {
    const m = manaOf(c), btn = [[b.tap ? 'Untap' : m ? `Tap for ${m} mana` : 'Tap', () => { b.tap = !b.tap; if (b.tap && m) G.pool += m; render() }]];
    if (/\btreasure\b/i.test(c.n)) btn.unshift(['Sacrifice for 1 mana', () => { take(id); G.pool++; log('Sacrificed a Treasure'); render() }]);
    btn.push(['+1/+1 counter', () => { b.cnt++; render() }, 'ghost']); if (b.cnt) btn.push(['Remove a counter', () => { b.cnt--; render() }, 'ghost']);
    btn.push(['Graveyard', go('gy'), 'ghost'], ['Exile', go('ex'), 'ghost'], ['Hand', go('hand'), 'ghost']);
    if (c.cmd) btn.push(['Command zone', () => { take(id); const k = G.cz.find(x => x.c.id == id); k.out = false; log(`${c.n} goes back to the command zone`); render() }, 'ghost']);
    btn.push(['Cancel', null, 'ghost']); return sheet(c.n + (b.cnt ? ` (${b.cnt > 0 ? '+' : ''}${b.cnt})` : ''), info, btn);
  }
  if (z == 'gy' || z == 'ex' || z == 'stolen') return sheet(c.n, info, [['Hand', go('hand')], ['Battlefield', go('bf'), 'ghost'], ...(z != 'ex' ? [['Exile', go('ex'), 'ghost']] : [['Graveyard', go('gy'), 'ghost']]), ['Top of library', go('lib'), 'ghost'], ['Cancel', null, 'ghost']]);
  if (z == 'lib') return sheet(c.n, info, [['Hand', () => { move(id, 'hand'); shuffle(G.lib); log(`Searched for ${c.n}`); render() }], ['Battlefield', () => { move(id, 'bf', { tap: isLand(c) }); shuffle(G.lib); log(`Searched for ${c.n}, onto the battlefield`); render() }, 'ghost'], ['Graveyard', () => { move(id, 'gy'); shuffle(G.lib); render() }, 'ghost'], ['Cancel', null, 'ghost']]);
}
// Token presets from the deck's own text ("create a 1/1 red Goblin creature token"), plus amass and the common artifacts.
function tokenSheet() {
  const seen = new Map(), all = [...G.deck.cards, ...G.deck.cmds];
  for (const c of all) for (const m of String(c.o || '').matchAll(/create (?:a|an|one|two|three|four|five|x|\d+) (?:tapped )?(\d+|x)\/(\d+|x) ([a-z ,]+?) creature tokens?/gi)) {
    const name = m[3].replace(/\b(white|blue|black|red|green|colorless|and|,)\b/gi, '').replace(/\s+/g, ' ').trim(); if (name && seen.size < 6) seen.set(name + m[1] + m[2], { n: name.replace(/\b\w/g, x => x.toUpperCase()), pt: `${m[1]}/${m[2]}`.replace(/x/gi, '0') })
  }
  for (const n of ['Treasure', 'Clue', 'Food']) if (all.some(c => new RegExp('create[^.]*\\b' + n + '\\b', 'i').test(c.o || ''))) seen.set(n, { n, t: 'Token Artifact — ' + n });
  const amass = all.some(c => /\bamass\b/i.test(c.o || ''));
  const P = [...seen.values()];
  const html = `${amass ? `<p><b>Amass Orcs</b> puts counters on your Army, making a 0/0 Orc Army first if you have none.</p><div class="pb">${[1, 2, 3, 4, 5].map(n => `<button type="button" class="ghost" data-amass="${n}">Amass ${n}</button>`).join('')}</div>` : ''}
    ${P.length ? `<p>From your deck:</p><div class="pb">${P.map((t, i) => `<button type="button" class="ghost" data-tk="${i}">${esc(t.n)}${t.pt ? ' ' + t.pt : ''}</button>`).join('')}</div>` : ''}
    <p>Or make one:</p><div class="pt-form"><input id="ptTn" placeholder="Name, e.g. Spirit" aria-label="Token name"><input id="ptTp" placeholder="1/1" aria-label="Power and toughness" size="4"><input id="ptTq" type="number" min="1" max="20" value="1" aria-label="How many" size="3"></div>`;
  sheet('Make a token', html, [['Make it', () => { const n = root.querySelector('#ptTn').value.trim() || 'Token', p = root.querySelector('#ptTp').value.trim(), q = Math.max(1, Math.min(20, +root.querySelector('#ptTq').value || 1)); for (let i = 0; i < q; i++) mkToken({ n, pt: /\d+\/\d+/.test(p) ? p : '' }); log(`${q} ${n} token${q == 1 ? '' : 's'}`); render() }], ['Cancel', null, 'ghost']]);
  root.querySelector('.pt-sheet')._P = P;
}
let tokId = 100000;
const mkToken = t => { const c = { id: ++tokId, n: t.n, t: t.t || ('Token Creature — ' + t.n), pt: t.pt || '', cmc: 0, o: '', tok: true }; G.bf.push({ c, tap: false, cnt: t.cnt || 0, sick: isCre(c) }); return c };
function doAmass(n) {
  const army = G.bf.find(b => /\barmy\b/i.test(b.c.n));
  if (army) army.cnt += n; else mkToken({ n: 'Orc Army', pt: '0/0', cnt: n });
  log(`Amass Orcs ${n}`); render();
}
function libSheet() {
  sheet('Library', `<p>${G.lib.length} cards. Search shuffles afterwards.</p><input id="ptLq" placeholder="Search by name or type" aria-label="Search your library"><div id="ptLl">${list([...G.lib].sort((a, b) => a.n.localeCompare(b.n)), 'lib')}</div>`,
    [['Draw a card', () => { draw(1); render() }], ['Look at the top 3', () => topN(3), 'ghost'], ['Mill 1', () => { const c = G.lib[0]; if (c) { move(c.id, 'gy'); log(`Milled ${c.n}`) } render() }, 'ghost'], ['Shuffle', () => { shuffle(G.lib); toast('Shuffled'); render() }, 'ghost'], ['Close', null, 'ghost']]);
  const q = root.querySelector('#ptLq'); q.oninput = () => { const v = q.value.toLowerCase(); root.querySelector('#ptLl').innerHTML = list([...G.lib].filter(c => (c.n + ' ' + c.t).toLowerCase().includes(v)).sort((a, b) => a.n.localeCompare(b.n)), 'lib') };
}
function topN(n) {
  const top = G.lib.slice(0, n);
  sheet(`Top ${top.length} of your library`, `<p>First card is the top. Tap a card to move it.</p>${list(top, 'top')}`, [['Done']]);
}
function topSheet(id) {
  const c = find(id)?.c; if (!c) return;
  sheet(c.n, '', [['Keep on top'], ['Bottom', () => { move(id, 'bot'); render(); topN(3) }, 'ghost'], ['Hand', () => { move(id, 'hand'); render() }, 'ghost'], ['Graveyard', () => { move(id, 'gy'); render(); topN(3) }, 'ghost']]);
}
function lifeSheet(who) {
  const o = who == 'me' ? null : G.opp[who], name = o ? `Opponent ${+who + 1}` : 'You';
  const ch = d => () => { if (o) { o.life += d; checkOuts() } else G.life += d; render(); lifeSheet(who) };
  sheet(`${name}: ${o ? o.life : G.life} life${o?.cmd ? `, ${o.cmd} commander damage` : ''}`, '', [['−5', ch(-5), 'ghost'], ['−1', ch(-1), 'ghost'], ['+1', ch(1), 'ghost'], ['+5', ch(5), 'ghost'], ...(o && !o.out ? [['Out of the game', () => { o.out = true; log(`${name} is out`); checkOuts(); render() }, 'ghost']] : []), ['Done']]);
}
function tableSheet() {
  const m = G.mode == 'off' ? 'normal' : G.mode;
  sheet(`Interaction events: ${MODES[G.mode]}`, `<p>${G.mode == 'off' ? "Events are off. Turn them on before you keep your hand, or here." : `From turn 3, a d20 at the start of each of your turns. Each event picks a sensible target; you can apply it, pick another target or say you'd have answered it.`}</p>
    <table class="pt-t"><tbody>${rowsText(m).map(([r, t]) => `<tr><td>${r}</td><td>${esc(t)}</td></tr>`).join('')}</tbody></table>
    <fieldset class="pt-mode"><legend>Intensity</legend>${Object.entries(MODES).map(([k, l]) => `<label><input type="radio" name="ptMode2" value="${k}" ${G.mode == k ? 'checked' : ''}> ${l}</label>`).join('')}</fieldset>`, [['Done']]);
}
function summary() {
  save(); G.phase = 'over'; render();
  const E = Object.entries(G.stats.ev).filter(([k]) => k != 'quiet'), hit = E.reduce((a, [, v]) => a + v.hit, 0), ans = E.reduce((a, [, v]) => a + v.answered, 0);
  sheet(G.stats.win ? `You won on turn ${G.stats.win}` : `Stopped after turn ${G.turn}`, `<ul class="pt-sum">
    <li>${G.stats.cmdTurn ? `${esc(G.deck.cmds.map(c => c.n.split(/,| of /)[0]).join(' & '))} first cast on turn ${G.stats.cmdTurn}${G.stats.casts > 1 ? `, ${G.stats.casts} casts in all` : ''}` : 'Your commander was never cast'}</li>
    <li>${G.dealt} damage dealt; ${G.opp.filter(o => o.out).length} of 3 opponents out; you ended on ${G.life} life</li>
    <li>${G.bf.filter(b => isLand(b.c)).length} lands in play${G.stats.landsBy[4] != null ? `; ${G.stats.landsBy[4]} at the start of turn 4` : ''}; ${G.mull ? `${G.mull} mulligan${G.mull == 1 ? '' : 's'}` : 'kept seven'}</li>
    <li>${G.mode == 'off' ? 'No interaction events' : `${MODES[G.mode]} events: ${hit} hit you${ans ? `, ${ans} answered` : ''}${E.length ? ` (${E.map(([k, v]) => `${EV[k].t.toLowerCase()} ${v.hit + v.answered}`).join(', ')})` : ''}${G.stats.evlog.length ? `; you had mana and an answer ready for ${G.stats.evlog.filter(x => x.ready).length} of ${G.stats.evlog.length}` : ''}`}</li>
    <li>${G.stats.cmdTurn ? (G.stats.cmdTurn <= cmdMV() ? `On curve: cast by turn ${cmdMV()}` : `Behind curve: a ${cmdMV()}-drop cast on turn ${G.stats.cmdTurn}`) : `Not cast, so not on curve`}</li></ul>${lastTen().html}`,
    [['Play again', () => { const d = G.deck, o = { ...G.opts, mode: G.mode, seed: undefined }; start(d, o); render() }], ['Close', () => close(), 'ghost'], ['Keep looking', null, 'ghost']]);
}

// ---- input
function onClick(e) {
  const t = e.target.closest('button,input'); if (!t || !root.contains(t)) return;
  const s = root.querySelector('.pt-sheet');
  if (t.dataset.sb != null) { const b = s._b[+t.dataset.sb]; closeSheet(); b?.[1]?.(); return }
  if (t.dataset.amass) { closeSheet(); doAmass(+t.dataset.amass); return }
  if (t.dataset.tk) { const p = s._P[+t.dataset.tk]; closeSheet(); mkToken(p); log(`${p.n} token`); render(); return }
  if (t.name == 'ptMode' || t.name == 'ptMode2') { G.mode = t.value; if (t.name == 'ptMode2') { closeSheet(); tableSheet() } render(); return }
  const a = t.dataset.a, id = t.dataset.id, z = t.dataset.z;
  if (id && z == 'mull') { if (G.phase == 'bottom') { G.sel.has(+id) ? G.sel.delete(+id) : G.sel.size < G.bottom && G.sel.add(+id); render() } return }
  if (id && z == 'top') { closeSheet(); topSheet(+id); return }
  if (id && G.pick && z == 'bf') { const k = G.pick, b = G.bf.find(x => x.c.id == +id); if (b && (!EV[k].tg || targets(k).includes(b))) resolveEvent(false, +id); else toast(`${EV[k].t} can't hit that`); return }
  if (id && G.atk && z == 'bf') { const b = G.bf.find(x => x.c.id == +id); if (!b || !isCre(b.c)) return; if (b.tap) return toast(`${b.c.n} is tapped`); if (b.sick) return toast(`${b.c.n} only just arrived`); G.atk.has(+id) ? G.atk.delete(+id) : G.atk.add(+id); render(); return }
  if (id) { if (s.classList.contains('on')) closeSheet(); cardSheet(+id, z); return }
  switch (a) {
    case 'close': return close();
    case 'keep': return keep();
    case 'mull': return mulligan();
    case 'bottomOk': for (const x of G.sel) move(x, 'bot'); G.sel = null; G.phase = 'play'; return nextTurn();
    case 'next': return nextTurn();
    case 'draw': draw(1); return render();
    case 'atk': if (G.ev) return toast('Deal with the event first'); G.atk = new Set(); toast('Tap the creatures that attack'); return render();
    case 'atkCancel': G.atk = null; return render();
    case 'atkGo': { const live = G.opp.map((o, i) => [o, i]).filter(([o]) => !o.out); return sheet('Attack whom?', '', [...live.map(([o, i]) => [`Opponent ${i + 1} (${o.life})`, () => attack(i)]), ...(live.length > 1 ? [['Spread it out', () => attack('split'), 'ghost']] : []), ['Cancel', null, 'ghost']]) }
    case 'tok': return tokenSheet();
    case 'lib': return libSheet();
    case 'gy': return sheet(`Graveyard (${G.gy.length})`, list(G.gy, 'gy'));
    case 'exl': return sheet(`Exile (${G.ex.length})`, list(G.ex, 'ex'));
    case 'me': return lifeSheet('me');
    case 'opp': return lifeSheet(+t.dataset.i);
    case 'table': return tableSheet();
    case 'menu': return sheet('Practice', '', [['End the game', () => summary()], ['Practice log', () => logSheet(), 'ghost'], ['Start again', () => { start(G.deck, { ...G.opts, mode: G.mode, seed: undefined }); render() }, 'ghost'], ['Game log', () => sheet('Game log', `<ol class="pt-log">${G.log.map(l => `<li>${esc(l)}</li>`).join('')}</ol>`), 'ghost'], ['Close the table', close, 'ghost'], ['Cancel', null, 'ghost']]);
    case 'evOk': return resolveEvent(false);
    case 'evApply': return resolveEvent(false);
    case 'evAnswer': return resolveEvent(true);
    case 'evPick': G.pick = G.ev.kind; toast('Tap the card it hits'); return render();
  }
}
function onKey(e) { if (e.key == 'Escape') { const s = root.querySelector('.pt-sheet'); if (s.classList.contains('on')) closeSheet(); else close() } }

const CSS = `#pt{position:fixed;inset:0;z-index:60;background:var(--soot,#15100d);color:var(--parchment,#f1e6d8);display:flex;flex-direction:column;font:15px/1.35 system-ui,sans-serif}
#pt button{min-height:40px;font:inherit}#pt .ghost{background:transparent}
.pt-top{padding:6px 10px 8px;padding-top:max(6px,env(safe-area-inset-top));background:var(--well,#1a1512);border-bottom:1px solid var(--seam,#463b33);flex:none}
.pt-r1{display:flex;align-items:center;gap:8px}.pt-r2{display:grid;grid-template-columns:repeat(4,1fr);gap:6px;margin-top:6px}
.pt-turn{font-weight:700;font-size:17px;color:var(--hot,#ffdca6);white-space:nowrap;flex:none}
.po{display:flex;align-items:center;justify-content:center;gap:4px;padding:2px 6px;min-width:0;border-radius:99px;border:1px solid var(--seam-hi,#5e5248);background:var(--iron,#26201c);color:inherit;white-space:nowrap;flex:none}
.po b{font-size:16px}.po small{color:var(--ember,#ff6a4a);font-size:12px}.po.me{border-color:var(--quench,#8fd17c)}.po.out{opacity:.45;text-decoration:line-through}
.pt-evb{margin-left:auto;white-space:nowrap;flex:none}.px{width:40px;padding:0;flex:none}
.pt-main{flex:1;display:flex;flex-direction:column;min-height:0}
.pt-bf{flex:1;overflow:auto;padding:8px 10px 12px}.pt-bf h4{margin:10px 0 6px;font-size:13px;color:var(--ash,#b9a896);font-weight:600}
.pt-line{display:flex;gap:12px;align-items:flex-end;flex-wrap:wrap}.pz{display:flex;flex-direction:column;align-items:center;gap:2px}.pz small,.pt-mana small{display:block;color:var(--ash,#b9a896);font-size:12px}
.pt-mana b{font-size:22px;color:var(--spark,#ffc46b)}
.pt-grid{display:flex;flex-wrap:wrap;gap:6px}
.pw{position:relative;width:66px;height:92px;flex:none}.pw.tap{width:92px}.pt-grid.sm .pw{width:52px;height:72px}.pt-grid.sm .pw.tap{width:72px}
.pc{position:relative;display:block;width:66px;height:92px;padding:0;border-radius:6px;overflow:hidden;border:1px solid var(--seam-hi,#5e5248);background:var(--iron,#26201c);color:inherit;text-align:left;flex:none}
.pw .pc{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%)}.pw.tap .pc{transform:translate(-50%,-50%) rotate(90deg);opacity:.78}
.pc.sm{width:52px;height:72px}.pc img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.pc .pn{position:absolute;left:0;right:0;bottom:0;padding:2px 3px;font-size:10px;line-height:1.15;background:linear-gradient(transparent,rgba(17,12,10,.92) 30%);max-height:3.6em;overflow:hidden}
.pc .pm{position:absolute;top:2px;right:2px;font-size:11px;min-width:16px;text-align:center;border-radius:99px;background:rgba(17,12,10,.85)}
.pc .pp{position:absolute;bottom:2px;right:2px;font-size:11px;font-weight:700;padding:0 3px;border-radius:3px;background:var(--parchment,#f1e6d8);color:#15100d;z-index:1}
.pc .pk{position:absolute;top:2px;left:2px;font-size:11px;font-weight:700;padding:0 4px;border-radius:99px;background:var(--quench,#8fd17c);color:#15100d}
.pc.sel{outline:3px solid var(--molten,#ff8a2a);outline-offset:1px}.pc.sick::after{content:'new';position:absolute;top:18px;left:2px;font-size:10px;padding:0 3px;border-radius:3px;background:var(--steel,#8fb4d9);color:#15100d}
.pt-hand{display:flex;gap:6px;overflow-x:auto;padding:8px 10px;border-top:1px solid var(--seam,#463b33);background:var(--soot-deep,#110c0a);flex:none;min-height:122px}
.pt-hand .pc,.ph-row .pc{width:76px;height:106px}.pt-hand .pn{font-size:11px}
.pt-bar{display:flex;gap:8px;padding:8px 10px;padding-bottom:max(8px,env(safe-area-inset-bottom));background:var(--well,#1a1512);border-top:1px solid var(--seam,#463b33);flex:none;align-items:center;scrollbar-width:none}
.pt-tools{flex:1;display:flex;gap:6px;overflow-x:auto;scrollbar-width:none;min-width:0}.pt-tools::-webkit-scrollbar{display:none}.pt-bar button{white-space:nowrap;flex:none}.pt-next{flex:none;padding:0 16px}.pt-atk{flex:1;text-align:center;color:var(--spark,#ffc46b);white-space:nowrap}
.pt-ev{display:flex;gap:10px;align-items:center;margin:8px 10px 0;padding:10px;border-radius:10px;border:1px solid var(--ember,#ff6a4a);background:var(--iron,#26201c);flex-wrap:wrap}
.pd{width:44px;height:44px;flex:none;display:grid;place-items:center;font-weight:800;font-size:20px;color:var(--on-molten,#2a1206);background:var(--molten,#ff8a2a);clip-path:polygon(50% 0,100% 25%,100% 75%,50% 100%,0 75%,0 25%)}
.pe{flex:1;min-width:180px}.pe b{display:block}.pe span{color:var(--ash,#b9a896)}.pe em{color:var(--hot,#ffdca6);font-style:normal;font-weight:600}.ph{display:block;color:var(--spark,#ffc46b)!important}
.pb{display:flex;gap:6px;flex-wrap:wrap}
.pt-mull{padding:14px 12px;overflow:auto}.pt-mull h3{margin:0 0 10px}.ph-row{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px}
.pt-note{color:var(--ash,#b9a896);font-size:14px}.pt-mode{border:1px solid var(--seam,#463b33);border-radius:8px;margin:12px 0 0;display:flex;gap:12px;flex-wrap:wrap}.pt-mode label{display:flex;gap:6px;align-items:center;min-height:40px}#pt input[type=radio]{width:auto;min-height:0;height:auto;margin:0;padding:0;box-shadow:none;accent-color:var(--molten,#ff8a2a)}
.pt-sheet{position:absolute;inset:0;z-index:10;background:rgba(10,7,6,.6);display:none;align-items:flex-end;justify-content:center}.pt-sheet.on{display:flex}
.ps{width:min(560px,100%);max-height:80vh;overflow:auto;background:var(--well,#1a1512);border:1px solid var(--seam-hi,#5e5248);border-radius:14px 14px 0 0;padding:14px 14px max(14px,env(safe-area-inset-bottom))}
.ps h3{margin:0 0 8px}.pt-o{color:var(--ash,#b9a896);font-size:14px;margin:4px 0}.psb{margin-bottom:10px}
.pt-list{display:flex;flex-direction:column;gap:4px;max-height:44vh;overflow:auto}.pl{text-align:left;padding:6px 10px;border-radius:6px;border:1px solid var(--seam,#463b33);background:var(--iron,#26201c);color:inherit}.pl small{display:block;color:var(--ash,#b9a896);font-size:12px}
.pt-t{border-collapse:collapse;width:100%;margin:6px 0}.pt-t td{padding:4px 8px;border-bottom:1px solid var(--seam,#463b33)}.pt-t td:first-child{width:4.5em;color:var(--spark,#ffc46b);font-weight:700}
.pt-form{display:flex;gap:6px}.pt-form input{min-height:40px;padding:0 8px;border-radius:6px;border:1px solid var(--seam-hi,#5e5248);background:var(--iron,#26201c);color:inherit;min-width:0}.pt-form input:first-child{flex:1}
#ptLq{width:100%;min-height:40px;margin:0 0 8px;padding:0 8px;border-radius:6px;border:1px solid var(--seam-hi,#5e5248);background:var(--iron,#26201c);color:inherit}
.pt-sum{padding-left:18px}.pt-sum li{margin:6px 0}.pt-h{margin:14px 0 4px;font-size:15px;color:var(--hot,#ffdca6)}.pr{display:block;margin-top:2px;color:var(--ember,#ff6a4a)!important}.pr.ok{color:var(--quench,#8fd17c)!important}.pt-lg th{text-align:left;font-size:12px;color:var(--ash,#b9a896);padding:4px 8px}.pt-lg td:first-child{width:auto;color:inherit;font-weight:400}.pt-log{max-height:50vh;overflow:auto;padding-left:22px;font-size:14px}
.pt-toast{position:absolute;z-index:11;left:50%;bottom:150px;transform:translateX(-50%);padding:8px 14px;border-radius:99px;background:var(--parchment,#f1e6d8);color:#15100d;opacity:0;pointer-events:none;transition:opacity .2s}.pt-toast.on{opacity:1}
@media (prefers-reduced-motion:reduce){.pt-toast{transition:none}}
@media (min-width:900px){.pw,.pc{width:90px;height:125px}.pw.tap{width:125px}.pt-grid.sm .pw,.pc.sm{width:70px;height:97px}.pt-grid.sm .pw.tap{width:97px}
 .pt-hand .pc,.ph-row .pc{width:104px;height:145px}.pt-hand{min-height:162px}.pc .pn{font-size:12px}.pt-r2{max-width:720px}}`;

function open(deck, opts = {}) {
  close();
  if (!document.getElementById('ptCss')) { const st = document.createElement('style'); st.id = 'ptCss'; st.textContent = CSS; document.head.append(st) }
  root = document.createElement('div'); root.id = 'pt'; root.setAttribute('role', 'dialog'); root.setAttribute('aria-label', 'Practice table for ' + deck.name);
  root.innerHTML = '<div class="pt-top"></div><div class="pt-main"></div><div class="pt-sheet"></div><div class="pt-toast" aria-live="polite"></div>';
  document.body.append(root); document.body.style.overflow = 'hidden';
  root.addEventListener('click', onClick); root.addEventListener('change', onClick); document.addEventListener('keydown', onKey);
  start(deck, opts); render();
}
function close() { if (!root) return; if (G && G.phase == 'play') save(); root.remove(); root = null; document.body.style.overflow = ''; document.removeEventListener('keydown', onKey) }
window.DFPractice = { open, close, get state() { return G } };
})();

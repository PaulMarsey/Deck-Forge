/* Deckforge pod test: plays a Commander deck in simulated 4-player games against generic Bracket 2–4 decks, or against
   real decks (your own or precons), and works out its real curve: the turn each card can actually be cast.
   Cards are read from their Scryfall text (the same card data Deckforge stores), so most common abilities are
   modelled: mana and land restrictions, tapped lands, ramp, draw, tokens, +1/+1 counters, removal, board wipes,
   anthems, keywords and simple triggers. Opponents are stat-line decks tuned to Wizards' turn guidance for each
   bracket. Runs as a Web Worker in the app (postMessage {cmd:'run',...}) and as a module under Node for tests. */
(function () {
'use strict';
const ANY = 'WUBRG';
const NUM = { a: 1, an: 1, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, x: 3, 'that many': 2 };
const numOf = s => s == null ? 1 : (NUM[s] != null ? NUM[s] : (/^\d+$/.test(s) ? +s : 1));
const KWS = ['flying', 'trample', 'menace', 'vigilance', 'haste', 'lifelink', 'deathtouch', 'reach', 'first strike', 'double strike', 'indestructible', 'hexproof', 'defender'];
const BASIC_COL = { plains: 'W', island: 'U', swamp: 'B', mountain: 'R', forest: 'G', wastes: 'C' };
const norm = s => String(s).split(' // ')[0].normalize('NFD').replace(/[̀-ͯ]/g, '').trim().toLowerCase();
const escRe = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/* ---------- random numbers (seeded, so the pasted list and the swapped list meet the same games) ---------- */
function rngOf(seed) {
  let a = seed >>> 0 || 1;
  const r = () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  r.int = (lo, hi) => lo + Math.floor(r() * (hi - lo + 1));
  r.shuffle = arr => { for (let i = arr.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); const x = arr[i]; arr[i] = arr[j]; arr[j] = x; } return arr; };
  return r;
}

/* =========================================================== reading cards */
function parseCost(mc) {
  const pips = []; let g = 0, x = false;
  for (const m of String(mc || '').split(' // ')[0].matchAll(/\{([^}]+)\}/g)) {
    const s = m[1].toUpperCase();
    if (/^\d+$/.test(s)) g += +s;
    else if (s === 'X') x = true;
    else if (s.length === 1 && ANY.includes(s)) pips.push(s);
    else if (/^[WUBRG]\/[WUBRG]$/.test(s)) pips.push(s[0] + s[2]);
    else if (/^2\/[WUBRG]$/.test(s)) pips.push(s[2]);
    else g++;                                         // {C}, Phyrexian and anything odd count as generic
  }
  return { pips, g, x };
}

// Mana abilities of a permanent: a list of alternative modes {c:colours ('C' = colourless, '*' = chosen), n, r:restriction, f:filter, once}
function manaOf(of) {
  const out = [];
  for (const line of of.split('\n')) {
    const re = /(?:^|[.(]\s*)([^.:()]*?):\s*add ([^.]*)\./g; let mm;
    while ((mm = re.exec(line))) {
      const cost = mm[1], eff = mm[2];
      const tap = /\{t\}/.test(cost), sacSelf = /sacrifice (this|~)/.test(cost);
      if (!tap && !sacSelf) continue;
      if (/sacrifice (a|an|another) /.test(cost) && !sacSelf) continue;   // needs fodder: leave out
      if (/remove|exile/.test(cost)) continue;
      const inN = (cost.match(/\{(\d+)\}/g) || []).reduce((a, s) => a + +s.slice(1, -1), 0) + (cost.match(/\{[wubrg]\}/g) || []).length;
      let c = '', n = 1;
      if (/any colou?r among|colou?rs? among/.test(eff)) c = 'C';
      else if (/any colou?r|any one colou?r|any type that a land/.test(eff)) c = ANY;
      if (/(\w+) mana in any combination/.test(eff)) { c = ANY; n = numOf(eff.match(/(\w+) mana in any combination/)[1]); }
      if (/chosen colou?r/.test(eff)) c += '*';
      const br = (eff.match(/\{[wubrgc]\}/g) || []).map(s => s[1].toUpperCase());
      if (br.length) {
        if (/ or /.test(eff)) c += [...new Set(br)].join('');
        else { c += [...new Set(br)].join(''); n = Math.max(n, br.length); }
      }
      if (/for each|equal to|x mana/.test(eff)) n = Math.max(n, 2);
      if (!c) continue;
      let r = null;
      const sp = line.match(/spend this mana only (?:to cast|on|for) ([^.]*)/);
      if (sp) r = /artifact/.test(sp[1]) ? 'artifact' : /legendary/.test(sp[1]) ? 'legendary' : /instant|sorcery/.test(sp[1]) ? 'instsorc' : /creature spell of the chosen type|chosen type/.test(sp[1]) ? 'tribal' : /creature/.test(sp[1]) ? 'creature' : 'other';
      if (/can't be spent to cast (a )?nonartifact/.test(line)) r = 'nonart';
      const f = inN > 0 && n <= inN;                       // {1},{T}: add one mana of any colour
      if (inN > 0 && n > inN) n = n - inN;                 // Signets and the like: count the gain
      out.push({ c: [...new Set(c)].join(''), n, r, f, once: sacSelf && !tap });
    }
  }
  return out;
}

const TOKEN_KINDS = ['treasure', 'food', 'clue', 'blood', 'map', 'powerstone', 'mutagen', 'gold', 'junk', 'incubator', 'shard', 'vibranium', 'banana', 'lander'];
function tokensOf(s) {
  const out = [];
  const re = /creates? (a|an|one|two|three|four|five|x|that many|\d+) (tapped )?(?:(\d+|x|\*)\/(\d+|x|\*) )?([^.;]*?)tokens?\b([^.;]*)/g; let m;
  while ((m = re.exec(s))) {
    const n = numOf(m[1]), desc = m[5] + ' ' + m[6], named = (m[6].match(/named ([a-z]+)/) || [])[1] || '';
    const kind = TOKEN_KINDS.find(k => new RegExp('\\b' + k + '\\b').test(m[5] + ' ' + named));
    if (/copy of/.test(desc)) { out.push({ kind: 'copy', n }); continue; }
    if (m[3] != null || /creature/.test(m[5])) {
      const p = m[3] == null || /x|\*/.test(m[3]) ? 2 : +m[3], t = m[4] == null || /x|\*/.test(m[4]) ? 2 : +m[4];
      const kw = KWS.filter(k => new RegExp('with [^.]*\\b' + k).test(m[6]) || new RegExp('\\b' + k + '\\b').test(m[5]));
      out.push({ kind: 'creature', n, p, t, kw, art: /artifact/.test(m[5]) });
    } else if (kind) out.push({ kind, n });
    else out.push({ kind: 'other', n });
  }
  if (/\binvestigate\b/.test(s)) out.push({ kind: 'clue', n: /investigate twice/.test(s) ? 2 : 1 });
  const fab = s.match(/\bfabricate (\d+)/); if (fab) out.push({ kind: 'creature', n: +fab[1], p: 1, t: 1, kw: [], art: true });
  if (/sacrifice it at the beginning of the next end step|exile it at the beginning of the next end step/.test(s)) for (const t of out) t.temp = 1;
  return out;
}

function effOf(s) {
  const e = {};
  let m;
  if ((m = s.match(/draws? (a|one|two|three|four|five|x|\d+) cards?/))) e.draw = numOf(m[1]);
  else if (/draw cards equal to|draws? that many cards/.test(s)) e.draw = 2;
  else if (/\bdraw a card\b/.test(s)) e.draw = 1;
  const tk = tokensOf(s); if (tk.length) e.tokens = tk;
  if ((m = s.match(/put (a|one|two|three|four|x|\d+) \+1\/\+1 counters? on each (other )?creature you control/))) e.cEach = numOf(m[1]);
  else if ((m = s.match(/put (a|one|two|three|four|x|\d+) \+1\/\+1 counters? on (?:up to (?:one|two|three) )?(?:another )?target (?:attacking )?creature/))) e.cOne = numOf(m[1]);
  else if ((m = s.match(/put (a|one|two|three|four|x|\d+) \+1\/\+1 counters? on each of up to (\w+) target creatures/))) e.cEach = numOf(m[1]);
  else if ((m = s.match(/put (a|one|two|three|four|x|\d+) \+1\/\+1 counters? on (this|it|him|her|enchanted creature|equipped creature)\b/))) e.cSelf = numOf(m[1]);
  if (/\+1\/\+1 counters? on each of those creatures/.test(s)) e.cThose = 1;
  else if (/put a \+1\/\+1 counter on each of (them|those creatures)|choose up to that many target creatures/.test(s) && /\+1\/\+1 counter/.test(s)) e.cUpTo = 1;
  if (/double the number of (each kind of counter|\+1\/\+1 counters)/.test(s)) e.dbl = 1;
  if (/\bproliferate\b/.test(s)) e.prolif = 1;
  if ((m = s.match(/(?:you )?gain (\d+|x) life/))) e.gain = numOf(m[1]);
  if ((m = s.match(/each opponent loses (\d+|x|one|two|three) life/)) || (m = s.match(/deals? (\d+|x) damage to each opponent/))) e.drain = numOf(m[1]);
  if (/counter target (spell|noncreature spell|creature spell|activated)/.test(s)) e.counter = 1;
  if (/(destroy|exile) (up to one )?target (creature|nonland permanent|permanent|artifact or creature|creature or planeswalker|creature an opponent controls|nonland permanent an opponent controls|permanent an opponent controls)/.test(s) ||
      /deals? (\d+|x) damage to (any target|target creature)/.test(s) || /return target (creature|nonland permanent)[^.]*to its owner's hand/.test(s) ||
      /target creature gets -\d+\/-\d+|target creature gets -x\/-x/.test(s) || /owner puts it on (their choice of )?the top or bottom/.test(s) ||
      /damage equal to its power to (target|another target|up to one target) creature|fights (target|another target|up to one target) creature/.test(s) ||
      /for each opponent, choose up to one target creature[^.]*\.[^.]*deals? (x|\d+) damage to each of those creatures/.test(s)) {
    e.rem = /for each opponent|up to one target creature (each|that) (opponent|player)/.test(s) ? 3 : 1;
    if ((m = s.match(/deals? (\d+) damage to (?:any target|target creature)/))) e.remT = +m[1];
    if ((m = s.match(/mana value (\d+) or less/))) e.remMV = +m[1];
  }
  if (/(destroy|exile) all (other )?(nontoken )?(creatures|nonland permanents)|all creatures get -\d+\/-\d+|deals? \d+ damage to each creature|return all (other )?(nontoken )?(nonland permanents|creatures)|destroy all creatures/.test(s)) {
    e.wipe = { one: /your opponents control/.test(s), pow: (s.match(/power (\d+) or greater/) || [])[1] ? +(s.match(/power (\d+) or greater/)[1]) : 0,
      noCtr: /without (\+1\/\+1 )?counters/.test(s), bounce: /return all/.test(s) };
  } else if (/(destroy|exile) all creatures your opponents control|creatures your opponents control get -/.test(s)) e.wipe = { one: true, pow: 0 };
  if ((m = s.match(/search your library for (?:up to )?(a|one|two|three|x) basic lands? cards?/)) || (m = s.match(/search your library for (?:up to )?(a|one|two) (?:basic )?(?:forest|plains|island|swamp|mountain|land)[^.]*cards?/))) {
    const n = numOf(m[1]);
    if (/onto the battlefield/.test(s)) { e.landBf = /the other into your hand|one into your hand/.test(s) ? Math.max(1, n - 1) : n; e.landTap = /battlefield tapped/.test(s); if (/the other into your hand|one into your hand/.test(s)) e.landHand = 1; }
    else e.landHand = n;
  }
  if (/you may play an additional land/.test(s)) e.extraLand = 1;
  return e;
}
const effEmpty = e => !e || !Object.keys(e).length;

function compile(m) {
  const name = m.n || '', k = norm(name), bk = k.replace(/^snow-covered /, '');
  if (BASIC_COL[bk]) return { n: name, k, land: 1, basic: BASIC_COL[bk], types: new Set(['land']), mana: [{ c: BASIC_COL[bk], n: 1 }], tapped: 0, mod: ['basic land'], pips: [], g: 0, cmc: 0, p: 0, t: 0, kw: new Set(), trig: {}, act: [], subtypes: [], roles: '' };
  const tl = String(m.t || '').toLowerCase(), front = tl.split(' // ')[0];
  const nameRe = [name, name.split(' // ')[0], name.split(', ')[0], name.split(' // ')[0].split(', ')[0]].filter(Boolean)
    .sort((a, b) => b.length - a.length).map(x => escRe(x.toLowerCase())).join('|');
  const raw = String(m.o || '').toLowerCase().replace(new RegExp('\\b(' + nameRe + ')\\b', 'g'), 'this').replace(/[−–]/g, '-').replace(/[“”]/g, '"').replace(/\n\s*•/g, ' •');
  const ofull = raw.replace(/"[^"]*"/g, '""');          // abilities in quotes belong to tokens or other cards, not this one
  const o = ofull.replace(/\([^)]*\)/g, '');
  const types = new Set(['land', 'creature', 'artifact', 'enchantment', 'planeswalker', 'instant', 'sorcery', 'battle'].filter(x => new RegExp('\\b' + x + '\\b').test(front)));
  const c = parseCost(m.mc);
  const pt = String(m.pt || '').split('/');
  const sp = { n: name, k, types, land: types.has('land') ? 1 : 0, legendary: /legendary/.test(front), pips: c.pips, g: c.g, x: c.x,
    cmc: +m.cmc || (c.pips.length + c.g), p: pt.length == 2 ? (parseInt(pt[0]) || (pt[0].includes('*') ? 2 : 0)) : 0, t: pt.length == 2 ? (parseInt(pt[1]) || (pt[1].includes('*') ? 2 : 0)) : 0,
    kw: new Set(), roles: m.roles || '', mod: [], subtypes: (front.split('—')[1] || '').trim().split(/\s+/).filter(Boolean), trig: {}, act: [] };
  let mm0;
  sp.mdfcLand = !sp.land && / \/\/ [^/]*\bland\b/.test(tl);
  if (sp.land || sp.mdfcLand) {
    sp.mana = manaOf(ofull);
    if (!sp.mana.length && m.pm) sp.mana = [{ c: m.pm, n: 1 }];
    if (!sp.mana.length && /search your library for/.test(o) && /sacrifice/.test(o)) {
      const cols = Object.entries(BASIC_COL).filter(([b]) => new RegExp('\\b' + b + '\\b').test(o)).map(([, v]) => v).join('');
      sp.fetch = cols || ANY; sp.mana = [{ c: sp.fetch, n: 1 }]; sp.mod.push('fetches a land');
    }
    sp.tapped = /enters (the battlefield )?tapped/.test(o) ? (/unless|if you don't|you may pay|if you control/.test(o) ? 'cond' : 1) : 0;
    if (sp.fetch && /battlefield tapped/.test(o)) sp.tapped = 1;
    if (sp.mdfcLand) sp.tapped = /enters (the battlefield )?tapped/.test(o) ? 1 : 0;
    sp.choose = /choose a colou?r/.test(o);
    if (sp.land) { sp.mod.push(manaNote(sp)); return sp; }
  }
  // keywords: lines that are only keywords
  for (const line of o.split('\n')) {
    const bits = line.split(',').map(x => x.trim()).filter(Boolean);
    if (bits.length && bits.every(b => KWS.includes(b) || /^ward/.test(b) || /^protection from/.test(b))) for (const b of bits) if (KWS.includes(b)) sp.kw.add(b);
  }
  if (/\bthis (creature )?can't be blocked\b|\bcan't be blocked\.$/m.test(o)) sp.kw.add('unblockable');
  if (sp.kw.size) sp.mod.push([...sp.kw].join(', '));
  sp.mana = types.has('instant') || types.has('sorcery') ? [] : manaOf(ofull);
  if (sp.mana.length) sp.mod.push('makes mana');
  if (/lands you control have[^.]*any colou?r/.test(raw)) { sp.lantern = 1; sp.mod.push('fixes all lands'); }
  if ((mm0 = o.match(/can't attack or block unless its power is (\d+)/))) sp.minAtk = +mm0[1];
  const spell = types.has('instant') || types.has('sorcery');
  const add = (ctx, e, extra) => { if (effEmpty(e)) return; const prev = sp.trig[ctx]; sp.trig[ctx] = prev ? mergeEff(prev, e) : Object.assign(e, extra || {}); };
  if (spell) { add('spell', effOf(o.replace(/\n/g, ' '))); }
  if (/enchant (creature|nonland permanent|permanent|artifact or creature)/.test(o) && /can't attack or block|doesn't untap|can't attack\b|activated abilities can't be activated/.test(o) && !/enchanted creature gets \+/.test(o)) { sp.trig.etb = mergeEff(sp.trig.etb || {}, { rem: 1 }); sp.mod.push('removal (aura)'); }
  if (types.has('enchantment') && /^(i|ii|iii|iv|v)(, (ii|iii|iv|v))* —/m.test(o)) {
    sp.saga = {};
    for (const line of o.split('\n')) { const mm = line.match(/^((?:i|ii|iii|iv|v)(?:, (?:ii|iii|iv|v))*) — (.*)$/); if (!mm) continue; const e = effOf(mm[2]); for (const r of mm[1].split(', ')) sp.saga[['i', 'ii', 'iii', 'iv', 'v'].indexOf(r) + 1] = e; }
    sp.sagaLen = Math.max(...Object.keys(sp.saga).map(Number)); sp.mod.push('saga: ' + [...new Set(Object.values(sp.saga).map(effLabel).filter(Boolean))].join(', '));
  }
  if (!spell) for (const raw of o.split('\n')) {
    if (sp.saga && /^(i|ii|iii|iv|v)(, |\s—)/.test(raw)) continue;
    const line = raw.trim(); if (!line) continue;
    if (/^equip/.test(line)) { const em = line.match(/\{(\d+)\}/); sp.equipCost = em ? +em[1] : 2; continue; }
    if (/^[+-]?\d+:|^0:/.test(line) && types.has('planeswalker')) { const e = effOf(line); if (!effEmpty(e) && !/^-/.test(line)) add('upkeep', e); continue; }
    const act = !/^(when|whenever|at the beginning|if |as long as)/.test(line) && line.match(/^([^:"]+):\s*(.+)$/);
    if (act && /\{|tap|sacrifice|pay|remove|discard/.test(act[1])) {
      if (/^add /.test(act[2])) continue;
      const e = effOf(act[2]); if (effEmpty(e)) continue;
      const cost = act[1], cc = parseCost(cost);
      sp.act.push({ pips: cc.pips, g: cc.g + (cc.x ? 2 : 0), tap: /\{t\}/.test(cost), sorc: /activate only as a sorcery/.test(line),
        sac: /sacrifice (a|an|another) (\w+)/.test(cost) ? cost.match(/sacrifice (a|an|another) (\w+)/)[2] : (/sacrifice this/.test(cost) ? 'self' : null),
        rmCtr: /remove (a|an) \+1\/\+1 counter/.test(cost), eff: e, once: /activate only once each turn/.test(line) });
      continue;
    }
    if (/^(when|whenever) [^,]*this[^,]* enters/.test(line) || /^when this [^,]*enters/.test(line)) { add('etb', effOf(line)); if (/enters or attacks/.test(line)) add('attack', effOf(line)); continue; }
    if (/^whenever this[^,]* attacks/.test(line)) { add('attack', effOf(line)); continue; }
    if (/^whenever this[^,]* deals combat damage to a player/.test(line)) { add('dmg', effOf(line)); continue; }
    if (/^whenever (one or more |a |an )?[^.]*? you control (with [^,]* )?deals? combat damage to a player/.test(line)) { add('teamdmg', effOf(line), { cond: /counter/.test(line) ? 'ctr' : '', each: !/one or more/.test(line), artOnly: /artifact creatures/.test(line) }); continue; }
    if (/^at the beginning of (your|each) upkeep/.test(line)) { add('upkeep', effOf(line)); continue; }
    if (/^at the beginning of (your|each|the) end step/.test(line)) { add('end', effOf(line)); continue; }
    if (/^at the beginning of combat on your turn/.test(line)) { add('combat', effOf(line)); continue; }
    if (/^at the beginning of your (precombat |first |second |postcombat )?main phase/.test(line)) { add('main', effOf(line)); continue; }
    if (/^raid\b|^whenever you attack/.test(line) || /^whenever (one or more )?(other )?creatures you control attack/.test(line)) { add('teamattack', effOf(line)); continue; }
    if (/^whenever (a|one or more) (nontoken )?tokens? you control enters?|^whenever you create (a|one or more) tokens?/.test(line)) { add('tokenEnter', effOf(line), { once: /only once each turn/.test(line) }); continue; }
    if (/^whenever (an|another|one or more) (nontoken )?artifacts? (you control )?enters?/.test(line)) { add('artEnter', effOf(line)); continue; }
    if (/^alliance\b/.test(line) || /^whenever (another|a|an|one or more) (other )?(nontoken )?[a-z ,/]*?(creature|creatures|[a-z]+) (you control )?enters?\b/.test(line) && !/opponent/.test(line.split(',')[0])) {
      const e = effOf(line); if (/choose one/.test(line) && /\+1\/\+1 counter on this/.test(line)) { e.cSelf = 1; delete e.tokens; e.tokens = (effOf(line).tokens || []).slice(0, 1); if (!e.tokens.length) delete e.tokens; }
      add('creatureEnter', e); continue; }
    if (/^whenever you cast/.test(line)) { add('cast', effOf(line)); continue; }
    if (/^whenever you gain life/.test(line)) { add('gainLife', effOf(line)); continue; }
    if (/^whenever (a|another|this or another) (nontoken )?creature you control dies|^whenever (this or )?(another )?nontoken creature you control leaves/.test(line)) { add('dies', effOf(line)); continue; }
    if (/^whenever you draw/.test(line)) { add('drawT', effOf(line)); continue; }
    // statics
    let mm;
    if ((mm = line.match(/(other )?creatures you control get \+(\d+)\/\+(\d+)(?! until)/)) && !/until end of turn/.test(line)) { sp.anthem = { p: +mm[2], t: +mm[3], other: !!mm[1] }; sp.mod.push('anthem'); }
    if ((mm = line.match(/creatures you control (?:have|gain) ([a-z ,]+?)(?:\.|$)/)) && !/until end of turn/.test(line)) { const kw = KWS.filter(k => mm[1].includes(k)); if (kw.length) { sp.teamKw = kw; sp.mod.push('gives ' + kw.join(', ')); } }
    if (/that many plus one \+1\/\+1 counters/.test(line)) { sp.amp = '+1'; sp.mod.push('+1 counter on every counter'); }
    else if (/twice that many \+1\/\+1 counters|twice that many of each/.test(line) || /double the number of \+1\/\+1 counters that would be put/.test(line)) { sp.amp = 'x2'; sp.mod.push('doubles counters'); }
    if (/twice that many of those tokens|twice that many tokens/.test(line)) { sp.tokX = 'x2'; sp.mod.push('doubles tokens'); }
    else if ((mm = line.match(/those tokens plus an? (\w+) token/))) { sp.tokPlus = mm[1]; sp.mod.push('extra ' + mm[1] + ' with each token'); }
    if (/double all damage|deals double that damage|twice that much damage instead/.test(line)) { sp.dmgX = /with counters|with a counter/.test(line) ? 'ctr' : 'all'; sp.mod.push('doubles damage'); }
    if (/creatures you control with counters on them can't be blocked by more than one|can't be blocked by more than one creature/.test(line)) { sp.bff = 1; sp.mod.push('countered creatures hard to block'); }
    if ((mm = line.match(/(?:equipped|enchanted) creature gets \+(\d+)\/\+(\d+)/))) { sp.buff = { p: +mm[1], t: +mm[2] }; sp.mod.push('buffs a creature'); }
    if (/enters (the battlefield )?with (a|one|two|three|four|x|\d+) \+1\/\+1 counters?/.test(line)) { mm = line.match(/with (a|one|two|three|four|x|\d+) \+1\/\+1 counters?/); sp.enterCtr = mm[1] == 'x' ? 'x' : numOf(mm[1]); sp.mod.push('enters with counters'); }
    if (/you may play an additional land/.test(line)) { sp.extraLand = 1; sp.mod.push('extra land drops'); }
  }
  if ((sp.trig.etb || {}).tokens || (sp.trig.spell || {}).tokens) sp.mod.push('makes tokens');
  for (const [ctx, e] of Object.entries(sp.trig)) sp.mod.push(ctxLabel(ctx, e));
  for (const a of sp.act) sp.mod.push('ability: ' + effLabel(a.eff));
  if (types.has('planeswalker') && !sp.trig.upkeep) { sp.trig.upkeep = { draw: 1 }; sp.mod.push('planeswalker value'); }
  if (sp.enterCtr == null && /enters with x \+1\/\+1/.test(o)) sp.enterCtr = 'x';
  sp.mod = [...new Set(sp.mod.filter(Boolean))];
  return sp;
}
function mergeEff(a, b) { const o = Object.assign({}, a); for (const [k, v] of Object.entries(b)) o[k] = k == 'tokens' ? [...(a.tokens || []), ...v] : typeof v == 'number' ? (a[k] || 0) + v : v; return o; }
function effLabel(e) {
  const out = [];
  if (e.draw) out.push('draws'); if (e.tokens) out.push('tokens'); if (e.cEach) out.push('team counters'); if (e.cOne || e.cSelf || e.cUpTo) out.push('counters');
  if (e.dbl) out.push('doubles counters'); if (e.gain) out.push('life'); if (e.drain) out.push('drains'); if (e.rem) out.push('removal'); if (e.wipe) out.push('board wipe');
  if (e.counter) out.push('counterspell'); if (e.landBf || e.landHand) out.push('ramp'); if (e.prolif) out.push('proliferate');
  return out.join('/');
}
const CTXL = { spell: '', etb: 'on entering', attack: 'on attack', dmg: 'on combat damage', teamdmg: 'when your creatures connect', upkeep: 'each turn', end: 'each end step', combat: 'each combat', main: 'each turn', teamattack: 'when you attack', tokenEnter: 'when tokens enter', creatureEnter: 'when creatures enter', artEnter: 'when artifacts enter', cast: 'when you cast', gainLife: 'when you gain life', dies: 'when creatures die', drawT: 'when you draw' };
const ctxLabel = (c, e) => { const l = effLabel(e); return l ? (l + (CTXL[c] ? ' ' + CTXL[c] : '')) : ''; };
function manaNote(sp) {
  if (sp.basic) return 'basic';
  const free = sp.mana.filter(x => !x.r && !x.f).map(x => x.c).join('');
  const col = [...new Set(free.replace(/[C*]/g, ''))].join('') + (sp.choose ? '*' : '');
  const fixed = col.replace('*', '');
  return (col ? 'makes ' + (fixed && sp.choose ? fixed + ' or a chosen colour' : fixed || 'a chosen colour') : 'no coloured mana on its own') + (sp.tapped === 1 ? ', enters tapped' : sp.tapped ? ', sometimes tapped' : '');
}
// A land that can't make a coloured mana on its own (filters need another mana, restricted colours only for some spells).
function landColourless(sp) {
  if (!sp.land || sp.basic) return false;
  return !sp.mana.some(x => !x.r && !x.f && /[WUBRG*]/.test(x.c)) && !sp.choose && !sp.fetch;
}

/* =========================================================== mana */
function modeOk(mo, ctx) {
  const r = mo.r; if (!r) return true;
  if (r == 'nonart') return ctx.ability || ctx.artifact;
  if (ctx.ability) return false;
  return (r == 'artifact' && ctx.artifact) || (r == 'creature' && ctx.creature) || (r == 'legendary' && ctx.legendary) || (r == 'instsorc' && ctx.instsorc) || (r == 'tribal' && ctx.tribal);
}
function unitOpts(u, ctx, env) {
  if (u.land && env.lantern) return ANY + 'C';
  if (u.dork && (u.perm.sick || u.perm.tapped)) return '';
  let s = '';
  for (const mo of u.modes) if (!mo.f && modeOk(mo, ctx)) s += mo.c;
  return s;
}
const unitFilter = (u, ctx) => u.modes.some(mo => mo.f && modeOk(mo, ctx));
function solve(pips, g, units, ctx, env) {
  const av = [];
  for (const u of units) { if (u.tapped) continue; const o = unitOpts(u, ctx, env); const f = unitFilter(u, ctx); if (o || f) av.push({ u, o, f }); }
  if (av.length < pips.length + g) return null;
  const flex = a => a.o.replace('C', '').length + (a.u.once ? 8 : 0) + (a.f ? 1 : 0);
  av.sort((a, b) => flex(a) - flex(b));
  const can = (a, p) => { for (const ch of p) if (a.o.includes(ch)) return true; return false; };
  const order = pips.slice().sort((p, q) => av.filter(a => can(a, p)).length - av.filter(a => can(a, q)).length);
  const used = new Set();
  const bt = i => {
    if (i == order.length) {
      const rest = av.filter(a => !used.has(a) && a.o);
      if (rest.length < g) return null;
      return [...av.filter(a => used.has(a)), ...rest.slice(0, g)].map(a => a.u);
    }
    const p = order[i]; let tried = 0;
    for (const a of av) {
      if (used.has(a) || !can(a, p)) continue;
      used.add(a); const r = bt(i + 1); if (r) return r; used.delete(a);
      if (++tried >= 3) break;
    }
    let ft = 0;
    for (const f of av) {
      if (used.has(f) || !f.f) continue;
      let pt = 0;
      for (const a of av) {
        if (a === f || used.has(a) || !a.o) continue;
        used.add(f); used.add(a); const r = bt(i + 1); if (r) return r; used.delete(f); used.delete(a);
        if (++pt >= 2) break;
      }
      if (++ft >= 2) break;
    }
    return null;
  };
  return bt(0);
}

/* =========================================================== game state */
let PERM_ID = 0;
function perm(sp, o) {
  return Object.assign({ id: ++PERM_ID, sp, n: sp ? sp.n : 'Token', p: sp ? sp.p : 0, t: sp ? sp.t : 0, kw: new Set(sp ? sp.kw : []), tmp: new Set(), cre: sp ? sp.types.has('creature') : true,
    art: sp ? sp.types.has('artifact') : false, tok: false, cmdr: false, ctr: 0, tapped: false, sick: true, dmg: 0, used: false, buff: 0, onceT: -1, cmc: sp ? sp.cmc : 0 }, o || {});
}
const creatures = pl => pl.bf.filter(c => c.cre);
const has = (c, k) => c.kw.has(k) || c.tmp.has(k);
function anthemOf(pl, c) {
  let a = 0;
  if (pl.kind == 'gen') { for (const q of pl.bf) if (q.anthem) a++; return a; }
  for (const q of pl.bf) if (q.sp && q.sp.anthem && !(q.sp.anthem.other && q === c)) a += q.sp.anthem.p;
  return a;
}
const P = (pl, c) => Math.max(0, c.p + c.ctr + c.buff + anthemOf(pl, c));
const T = (pl, c) => c.t + c.ctr + c.buff + anthemOf(pl, c);
const boardPower = pl => creatures(pl).reduce((a, c) => a + P(pl, c), 0);
function engineScore(c) {
  const s = c.sp; if (!s) return c.engine ? 3 : 0;
  let v = 0;
  if (s.trig.tokenEnter || s.trig.creatureEnter || s.trig.artEnter) v += 4;
  if (s.amp || s.tokX || s.tokPlus) v += 4;
  if (s.dmgX) v += 5; if (s.anthem) v += 3; if (s.teamKw) v += 2; if (s.bff) v += 2;
  if (s.trig.upkeep || s.trig.end || s.trig.combat || s.trig.main) v += 2;
  if (s.trig.dmg || s.trig.teamdmg || s.trig.attack) v += 2;
  if (s.act.length) v += 1;
  return v;
}
function threat(pl, c) {
  let s = P(pl, c) * (has(c, 'flying') || has(c, 'menace') || has(c, 'trample') || has(c, 'unblockable') ? 1.5 : 1);
  const online = Math.min(1, Math.max(0, creatures(pl).length - 1) / 3);
  s += engineScore(c) * (pl.kind == 'gen' ? 0.5 : online);
  if (c.cmdr) s += pl.kind == 'gen' ? 5 : 2;
  if (c.tok && c.p <= 1 && !c.ctr) s -= 1;
  return s;
}

/* =========================================================== the deck under test */
function newPlayer(seat, kind, br) {
  return { seat, kind, br, life: 40, alive: true, lib: [], hand: [], gy: [], bf: [], cmd: [], cdmg: {}, units: [], landsBf: 0,
    food: 0, clue: 0, mut: 0, otherTok: 0, tokenTurn: -1, rocks: 0, openMana: 0, landPlays: 1,
    st: { dmg: 0, cmdrDeaths: 0, cmdrRound: null, drawn: 0, mana: [], stuck: [], onCurve: [], wipes: 0 } };
}
function setupDeck(G, pl, deck) {
  for (const c of deck.cards) for (let i = 0; i < c.q; i++) pl.lib.push(c.sp);
  pl.cmd = deck.cmds.map(sp => ({ sp, tax: 0 }));
  mulligan(G, pl, sp => sp.land || sp.mdfcLand);
}
function mulligan(G, pl, isLand) {
  let att = 0;
  for (; att < 3; att++) {
    G.rng.shuffle(pl.lib);
    const h = pl.lib.slice(-7), l = h.filter(isLand).length;
    if ((l >= 3 && l <= 5) || att == 2) break;
  }
  for (let i = 0; i < 7; i++) pl.hand.push(pl.lib.pop());
  if (att >= 2) { const w = pl.hand.slice().sort((a, b) => (b.cmc || 0) - (a.cmc || 0))[0]; pl.hand.splice(pl.hand.indexOf(w), 1); pl.lib.unshift(w); }
}
function env(pl) {
  return { lantern: pl.bf.some(q => q.sp && q.sp.lantern) };
}
function ctxOf(sp, ability, pl) {
  if (ability) return { ability: true };
  const tribal = pl && pl.tribes ? sp.subtypes.some(s => pl.tribes.has(s)) : false;
  return { artifact: sp.types.has('artifact'), creature: sp.types.has('creature'), legendary: sp.legendary, instsorc: sp.types.has('instant') || sp.types.has('sorcery'), tribal: sp.types.has('creature') && tribal };
}
function avail(pl) { const e = env(pl); return pl.units.filter(u => !u.tapped && (unitOpts(u, { ability: true }, e) || unitOpts(u, { artifact: true }, e))).length; }
function pay(G, pl, pips, g, ctx) {
  const sol = solve(pips, g, pl.units, ctx, env(pl));
  if (!sol) return false;
  for (const u of sol) {
    if (u.once) { pl.units.splice(pl.units.indexOf(u), 1); continue; }
    u.tapped = true;
    if (u.dork) u.perm.tapped = true;
  }
  return true;
}
function unitsFor(G, pl, sp, p, landTapped) {
  const out = [];
  const isLand = !!sp.land || (p && p.asLand);
  for (const mo0 of sp.mana || []) {
    let mo = Object.assign({}, mo0);
    if (mo.c.includes('*')) mo.c = mo.c.replace('*', p.chosen || 'G');
    for (let i = 0; i < (mo.n || 1); i++) out.push({ modes: [mo], tapped: !!landTapped, land: isLand, dork: !isLand && sp.types.has('creature'), perm: p, once: !!mo.once });
  }
  // alternative modes on one permanent (Castle Doom: {C} or a restricted colour) share one tap
  if (out.length > 1 && (sp.mana || []).every(m => (m.n || 1) == 1)) {
    const u = { modes: out.map(x => x.modes[0]), tapped: !!landTapped, land: isLand, dork: out[0].dork, perm: p, once: out.every(x => x.once) };
    return [u];
  }
  return out;
}

function neededColours(pl) {
  const e = env(pl), have = new Set();
  for (const u of pl.units) { for (const ch of unitOpts(u, {}, e)) have.add(ch); if (unitFilter(u, {})) for (const ch of ANY) have.add(ch); }
  const want = {};
  for (const sp of [...pl.hand, ...pl.cmd.map(x => x.sp)]) for (const p of sp.pips || []) if (![...p].some(ch => have.has(ch))) want[p[0]] = (want[p[0]] || 0) + 1;
  return Object.keys(want).sort((a, b) => want[b] - want[a]);
}
function deckColourOrder(pl) { return pl.colOrder || 'WUBRG'; }

function playLand(G, pl, forceSpellLand) {
  const lands = pl.hand.filter(sp => sp.land || (forceSpellLand && sp.mdfcLand));
  if (!lands.length) return false;
  const need = neededColours(pl);
  const castNow = castOptions(G, pl).filter(o => o.score >= 0);
  const cheapest = Math.min(99, ...castNow.map(o => o.sp.cmc || 0));
  const mana = avail(pl);
  let best = null, bs = -1e9;
  for (const sp of lands) {
    const cols = new Set();
    for (const mo of sp.mana || []) if (!mo.r) for (const ch of (mo.f ? ANY : mo.c)) cols.add(ch);
    if (sp.choose || sp.fetch) for (const ch of (sp.fetch || need[0] || deckColourOrder(pl)[0])) cols.add(ch);
    let s = 3 * need.filter(c => cols.has(c)).length + 0.3 * [...cols].filter(c => c != 'C').length;
    const tap = sp.tapped === 1 || (sp.mdfcLand && sp.tapped);
    if (tap) s -= cheapest <= mana + 1 ? 4 : 0.5;
    if (landColourless(sp)) s -= 1.5;
    if (sp.mdfcLand && !sp.land) s -= 6;
    if (s > bs) { best = sp; bs = s; }
  }
  pl.hand.splice(pl.hand.indexOf(best), 1);
  const p = perm(best, { cre: false, asLand: 1 });
  if (best.choose || best.fetch) {
    const fixed = (best.mana || []).filter(m => !m.r && !m.f).map(m => m.c.replace('*', '')).join('');
    const opts = best.fetch || ANY;
    p.chosen = need.find(c => opts.includes(c) && !fixed.includes(c)) || [...deckColourOrder(pl)].find(c => opts.includes(c) && !fixed.includes(c)) || opts[0];
  }
  let tapped = best.tapped === 1 || (best.mdfcLand && best.tapped);
  if (best.tapped === 'cond') tapped = G.rng() < (G.round <= 2 ? 0.45 : 0.25);
  pl.bf.push(p);
  pl.units.push(...unitsFor(G, pl, best.fetch ? Object.assign({}, best, { mana: [{ c: p.chosen, n: 1 }] }) : best, p, tapped));
  pl.landsBf++;
  return true;
}

/* ---------- effects ---------- */
function draw(G, pl, n) {
  for (let i = 0; i < n; i++) {
    if (!pl.lib.length) { lose(G, pl, 'decked'); return; }
    pl.hand.push(pl.lib.pop()); pl.st.drawn++;
    if (pl.kind == 'deck') for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.drawT) doEff(G, pl, q.sp.trig.drawT, q, { noDraw: 1 });
  }
}
function addCounters(G, pl, c, n) {
  if (n <= 0 || !pl.bf.includes(c)) return;
  for (const q of pl.bf) if (q.sp && q.sp.amp == '+1') n += 1;
  for (const q of pl.bf) if (q.sp && q.sp.amp == 'x2') n *= 2;
  c.ctr += n;
}
const bestCreature = (pl, ex) => creatures(pl).filter(c => c !== ex).sort((a, b) => (P(pl, b) + 3 * evasiveSelf(b)) - (P(pl, a) + 3 * evasiveSelf(a)))[0];
const evasiveSelf = c => has(c, 'flying') || has(c, 'menace') || has(c, 'unblockable') || has(c, 'trample') ? 1 : 0;

function gainLife(G, pl, n) {
  if (n <= 0) return;
  pl.life += n;
  if (pl.kind == 'deck') for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.gainLife) doEff(G, pl, q.sp.trig.gainLife, q, { amount: n });
}
function damagePlayer(G, src, pl, n, cmdr) {
  if (n <= 0 || !pl.alive) return;
  pl.life -= n; src.st.dmg += n;
  if (cmdr) { const k = src.seat + ':' + cmdr; pl.cdmg[k] = (pl.cdmg[k] || 0) + n; if (pl.cdmg[k] >= 21) lose(G, pl, 'commander damage'); }
  if (pl.life <= 0) lose(G, pl, 'life');
}
function lose(G, pl) {
  if (!pl.alive) return;
  pl.alive = false; G.elim[pl.seat] = G.round; pl.bf = []; pl.units = [];
}

function doEff(G, pl, e, src, o) {
  if (!e || !pl.alive) return;
  o = o || {};
  if (e.draw && !o.noDraw) draw(G, pl, e.draw);
  if (e.landBf) {
    for (let i = 0; i < e.landBf; i++) {
      const need = neededColours(pl), idx = pl.lib.findIndex(sp => sp.basic && (need.includes(sp.basic) || !need.length)) >= 0 ? pl.lib.findIndex(sp => sp.basic && (need.includes(sp.basic) || !need.length)) : pl.lib.findIndex(sp => sp.basic);
      if (idx < 0) break;
      const sp = pl.lib.splice(idx, 1)[0], p = perm(sp, { cre: false, asLand: 1 });
      pl.bf.push(p); pl.units.push(...unitsFor(G, pl, sp, p, e.landTap !== false)); pl.landsBf++;
    }
  }
  if (e.landHand) for (let i = 0; i < e.landHand; i++) {
    const need = neededColours(pl); let idx = pl.lib.findIndex(sp => sp.basic && need.includes(sp.basic)); if (idx < 0) idx = pl.lib.findIndex(sp => sp.basic);
    if (idx >= 0) pl.hand.push(pl.lib.splice(idx, 1)[0]);
  }
  if (e.extraLand) pl.landPlays = Math.max(pl.landPlays, 2);
  if (e.cEach) for (const c of creatures(pl)) addCounters(G, pl, c, e.cEach);
  if (e.cOne) { const c = bestCreature(pl); if (c) addCounters(G, pl, c, e.cOne); }
  if (e.cSelf && src && src.cre) addCounters(G, pl, src, e.cSelf);
  if (e.cUpTo && o.amount) for (const c of creatures(pl).sort((a, b) => P(pl, b) - P(pl, a)).slice(0, o.amount)) addCounters(G, pl, c, 1);
  if (e.prolif) for (const c of creatures(pl)) if (c.ctr > 0) addCounters(G, pl, c, 1);
  if (e.dbl) { const c = creatures(pl).filter(c => c.ctr >= 2).sort((a, b) => b.ctr - a.ctr)[0]; if (c) c.ctr *= 2; }
  if (e.gain) gainLife(G, pl, e.gain);
  if (e.drain) for (const op of G.others(pl)) damagePlayer(G, pl, op, e.drain);
  if (e.rem && !G.goldfish) for (let i = 0; i < e.rem; i++) if (!spotRemoval(G, pl, e.remT, e.remMV != null ? e.remMV : (o.mvCap != null ? o.mvCap : 99))) break;
  if (e.wipe && !G.goldfish) castWipe(G, pl, e.wipe);
  if (e.tokens) makeTokens(G, pl, e.tokens, src);
}

function makeTokens(G, pl, list, src) {
  if (!pl.alive || !list.length) return;
  let xm = 1;
  for (const q of pl.bf) if (q.sp && q.sp.tokX == 'x2') xm *= 2;
  const plus = pl.bf.filter(q => q.sp && q.sp.tokPlus).map(q => q.sp.tokPlus);
  let arts = 0, made = 0;
  const entered = [];
  for (const t of list) {
    const n = Math.min(8, t.n * xm);
    for (let i = 0; i < n; i++) {
      made++;
      if (t.kind == 'creature') { const c = perm(null, { n: 'Token', p: t.p, t: t.t, kw: new Set(t.kw || []), tok: true, art: !!t.art, cre: true, temp: !!t.temp }); pl.bf.push(c); entered.push(c); if (t.art) arts++; }
      else if (t.kind == 'copy') { const b = creatures(pl).filter(c => !c.tok && c.sp).sort((a, b) => b.p - a.p)[0]; if (b) { const c = perm(b.sp, { tok: true, temp: !!t.temp }); c.sp = Object.assign({}, b.sp, { trig: {}, act: [], tokPlus: null, tokX: null, amp: null, anthem: null, dmgX: null }); if (t.temp) c.kw.add('haste'); pl.bf.push(c); entered.push(c); } }
      else if (t.kind == 'treasure' || t.kind == 'gold') { pl.units.push({ modes: [{ c: ANY }], once: true, tapped: false, perm: null }); arts++; }
      else if (t.kind == 'powerstone' || t.kind == 'vibranium') { pl.units.push({ modes: [{ c: 'C', r: 'nonart' }], tapped: true, perm: null }); arts++; }
      else if (t.kind == 'banana') { pl.units.push({ modes: [{ c: 'RG' }], once: true, tapped: false, perm: null }); arts++; }
      else if (t.kind == 'food') { pl.food++; arts++; }
      else if (t.kind == 'clue') { pl.clue++; arts++; }
      else if (t.kind == 'mutagen') { pl.mut++; arts++; }
      else { pl.otherTok++; if (TOKEN_KINDS.includes(t.kind)) arts++; }
    }
  }
  for (const k of plus) { if (k == 'mutagen') pl.mut++; else if (k == 'treasure') pl.units.push({ modes: [{ c: ANY }], once: true, tapped: false, perm: null }); else pl.otherTok++; arts++; made++; }
  if (!made) return;
  pl.tokenTurn = G.gt;
  for (const c of entered) creatureEntered(G, pl, c);
  if (arts) for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.artEnter) for (let i = 0; i < Math.min(arts, 3); i++) doEff(G, pl, q.sp.trig.artEnter, q);
  for (const q of pl.bf.slice()) {
    const tr = q.sp && q.sp.trig.tokenEnter; if (!tr) continue;
    if (tr.once) { if (q.onceT == G.gt) continue; q.onceT = G.gt; }
    doEff(G, pl, Object.assign({}, tr, { tokens: null }), q);
    if (tr.tokens && !tr.once) {}             // token-on-token loops are left out
  }
}
function creatureEntered(G, pl, c) {
  for (const q of pl.bf.slice()) {
    if (q === c || !q.sp || !q.sp.trig.creatureEnter) continue;
    const e = q.sp.trig.creatureEnter;
    const key = q.id + ':' + G.gt; pl.ceT = pl.ceT || {}; pl.ceT[key] = (pl.ceT[key] || 0) + 1;
    if (pl.ceT[key] > 3) continue;
    doEff(G, pl, Object.assign({}, e, e.tokens ? { tokens: e.tokens.filter(t => t.kind != 'creature') } : {}), q);
  }
}

function destroy(G, pl, c, toHand) {
  const i = pl.bf.indexOf(c); if (i < 0) return;
  pl.bf.splice(i, 1);
  pl.units = pl.units.filter(u => u.perm !== c);
  if (c.cmdr) { for (const e of pl.cmd) if (e.sp.n == c.n) e.tax++; pl.st.cmdrDeaths++; }
  else if (!c.tok && c.sp) (toHand ? pl.hand : pl.gy).push(c.sp);
  else if (!c.tok && c.gcard) pl.gy.push(c.gcard);
  if (pl.kind == 'deck' && c.cre) for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.dies) doEff(G, pl, q.sp.trig.dies, q);
}
function wipe(G, pred, bounce) {
  for (const pl of G.players) { if (!pl.alive) continue; for (const c of creatures(pl).slice()) if (pred(pl, c)) destroy(G, pl, c, bounce); }
}
function spotRemoval(G, pl, dmg, mvCap) {
  let best = null, bo = null, bs = 3.5;
  for (const op of G.others(pl)) for (const c of creatures(op)) {
    if (dmg != null && T(op, c) > dmg) continue;
    if (c.cmc > mvCap) continue;
    const s = threat(op, c); if (s > bs) { best = c; bo = op; bs = s; }
  }
  if (best) { destroy(G, bo, best); return true; }
  return false;
}
function castWipe(G, pl, w) {
  if (countered(G, pl)) return;
  pl.st.wipes++;
  if (w.noCtr) wipe(G, (o, c) => !c.ctr && (!w.one || o !== pl), w.bounce);
  else if (w.pow) wipe(G, (o, c) => P(o, c) >= w.pow && (!w.one || o !== pl));
  else wipe(G, (o, c) => !w.one || o !== pl, w.bounce);
}
function wipeValue(G, pl, w) {
  let them = 0, me = 0;
  for (const op of G.players) { if (!op.alive) continue; for (const c of creatures(op)) {
    const hit = w.noCtr ? !c.ctr : w.pow ? P(op, c) >= w.pow : true;
    if (!hit || (w.one && op === pl)) continue;
    if (op === pl) me += P(op, c) + engineScore(c); else them += P(op, c);
  } }
  return them - me;
}
function countered(G, caster) {
  for (const op of G.others(caster)) {
    if (op.kind == 'gen') {
      const i = op.hand.findIndex(c => c.kind == 'counter');
      if (i >= 0 && op.openMana >= 2 && boardPower(op) >= 6) { op.gy.push(op.hand.splice(i, 1)[0]); op.openMana -= 2; return true; }
    } else if (op.kind == 'deck') {
      const i = op.hand.findIndex(sp => sp.trig.spell && sp.trig.spell.counter);
      if (i >= 0 && boardPower(op) >= 6 && pay(G, op, op.hand[i].pips, op.hand[i].g, ctxOf(op.hand[i], false, op))) { const sp = op.hand.splice(i, 1)[0]; op.gy.push(sp); doEff(G, op, Object.assign({}, sp.trig.spell, { counter: 0 }), null); return true; }
    }
  }
  return false;
}

/* ---------- casting ---------- */
function castOptions(G, pl) {
  const out = [];
  for (const sp of pl.hand) if (!sp.land) out.push({ sp, cmd: null, score: spellScore(G, pl, sp, null) });
  for (const e of pl.cmd) if (!pl.bf.some(q => q.cmdr && q.n == e.sp.n)) out.push({ sp: e.sp, cmd: e, score: spellScore(G, pl, e.sp, e) });
  return out;
}
function isRamp(sp) { return (sp.mana && sp.mana.length && !sp.land) || /R/.test(sp.roles) || (sp.trig.spell && (sp.trig.spell.landBf || sp.trig.spell.landHand)) || (sp.trig.etb && (sp.trig.etb.landBf || sp.trig.etb.landHand)); }
function spellScore(G, pl, sp, cmd) {
  const opp = Math.max(0, ...G.others(pl).map(boardPower)), mine = boardPower(pl);
  const s = sp.trig.spell || {};
  if (cmd) return 74 + engineScore({ sp }) * 0.5;
  if (sp.mdfcLand && pl.landsBf < 3 && !pl.hand.some(h => h.land)) return -1;
  if (isRamp(sp) && !sp.types.has('instant') && !(s.rem || s.wipe)) return sp.cmc >= 5 ? 45 : (G.round <= 6 ? 92 - sp.cmc : 24);
  if (s.wipe) return !G.goldfish && wipeValue(G, pl, s.wipe) >= 10 && opp >= 12 ? 88 : -1;
  if (s.counter) return -1;
  if (s.rem) { if (G.goldfish) return -1; const best = Math.max(0, ...G.others(pl).flatMap(op => creatures(op).map(c => threat(op, c)))); return best >= 6 ? 60 : -1; }
  if (sp.types.has('creature')) return 40 + 2 * sp.cmc + Math.min(10, engineScore({ sp }) * 1.5) + (sp.trig.etb && sp.trig.etb.rem && !G.goldfish ? 6 : 0);
  if (sp.types.has('planeswalker')) return 50 + sp.cmc;
  if (sp.buff) return creatures(pl).length ? 30 + sp.cmc : -1;
  if (engineScore({ sp }) > 0 || sp.trig.etb) return 38 + sp.cmc + engineScore({ sp });
  if (s.draw) return 30 + sp.cmc;
  if (s.tokens || s.cEach || s.drain) return 34 + sp.cmc;
  return 20 + sp.cmc;
}
function castLoop(G, pl) {
  for (let guard = 0; guard < 25 && pl.alive; guard++) {
    const opts = castOptions(G, pl).filter(o => o.score >= 0).sort((a, b) => b.score - a.score);
    let done = false;
    for (const o of opts) {
      const sp = o.sp; let g = sp.g + (o.cmd ? 2 * o.cmd.tax : 0), xv = 0;
      if (sp.x) { const a = avail(pl) - sp.pips.length - g; if (a < 2) continue; xv = a; g += a; }
      if (!pay(G, pl, sp.pips, g, ctxOf(sp, false, pl))) continue;
      if (!o.cmd) pl.hand.splice(pl.hand.indexOf(sp), 1);
      resolve(G, pl, sp, !!o.cmd, xv);
      done = true; break;
    }
    if (!done) break;
  }
}
function resolve(G, pl, sp, fromCmd, xv) {
  for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.cast) doEff(G, pl, q.sp.trig.cast, q);
  if (sp.types.has('instant') || sp.types.has('sorcery')) {
    const e = sp.trig.spell;
    if (e && e.rem == 3 && sp.x) { // X damage to one creature per opponent
      for (const op of G.others(pl)) { const c = creatures(op).filter(c => T(op, c) <= xv).sort((a, b) => threat(op, b) - threat(op, a))[0]; if (c) destroy(G, op, c); }
      doEff(G, pl, Object.assign({}, e, { rem: 0 }), null);
    } else doEff(G, pl, e, null, { x: xv });
    pl.gy.push(sp);
    return;
  }
  const p = perm(sp, { cmdr: fromCmd });
  pl.bf.push(p);
  if (fromCmd && pl.st.cmdrRound == null) pl.st.cmdrRound = G.round;
  if (sp.mana && sp.mana.length) pl.units.push(...unitsFor(G, pl, sp, p, false));
  if (sp.enterCtr) addCounters(G, pl, p, sp.enterCtr == 'x' ? xv : sp.enterCtr);
  if (sp.buff) { const c = bestCreature(pl, p); if (c) { c.buff += sp.buff.p; p.attached = c; } }
  if (p.cre) creatureEntered(G, pl, p);
  if (sp.types.has('artifact')) for (const q of pl.bf.slice()) if (q !== p && q.sp && q.sp.trig.artEnter) doEff(G, pl, q.sp.trig.artEnter, q);
  if (sp.trig.etb) doEff(G, pl, sp.trig.etb, p);
  if (sp.saga) { p.lore = 1; doEff(G, pl, sp.saga[1], p); }
}

/* ---------- activated abilities and token tokens ---------- */
function actCost(G, pl, a, src) {
  if (a.tap && (src.tapped || (src.cre && src.sick))) return false;
  if (a.once && src.actT == G.gt) return false;
  if (a.rmCtr && !creatures(pl).some(c => c.ctr > 0)) return false;
  if (a.sac && a.sac != 'self' && !sacFodder(pl, a.sac, src)) return false;
  return true;
}
function sacFodder(pl, what, src) {
  if (/token|artifact|food|clue|treasure|mutagen/.test(what)) return pl.food + pl.clue + pl.mut + pl.otherTok > 0;
  if (/creature/.test(what)) return creatures(pl).some(c => c.tok && c !== src);
  return false;
}
function payAct(G, pl, a, src) {
  if (!pay(G, pl, a.pips, a.g, { ability: true })) return false;
  if (a.tap) src.tapped = true;
  src.actT = G.gt;
  if (a.rmCtr) { const c = creatures(pl).filter(c => c.ctr > 0).sort((x, y) => P(pl, x) - P(pl, y))[0]; if (c) c.ctr--; }
  if (a.sac == 'self') destroy(G, pl, src);
  else if (a.sac) {
    if (/creature/.test(a.sac)) { const c = creatures(pl).filter(c => c.tok && c !== src).sort((x, y) => P(pl, x) - P(pl, y))[0]; if (c) destroy(G, pl, c); }
    else if (pl.otherTok) pl.otherTok--; else if (pl.clue) pl.clue--; else if (pl.food) pl.food--; else if (pl.mut) pl.mut--;
  }
  return true;
}
const actValue = a => (a.eff.draw || 0) * 3 + (a.eff.tokens ? a.eff.tokens.reduce((s, t) => s + (t.kind == 'creature' ? t.p + 1 : 1) * t.n, 0) : 0) + (a.eff.cEach ? 4 : 0) + (a.eff.cOne || a.eff.cSelf ? 1.5 : 0) + (a.eff.dbl ? 4 : 0) + (a.eff.drain || 0) * 1.5;
function useAbilities(G, pl, instantOnly) {
  const tokPayoffOnce = pl.bf.some(q => q.sp && q.sp.trig.tokenEnter && q.sp.trig.tokenEnter.once);
  const list = [];
  for (const q of pl.bf) if (q.sp) for (const a of q.sp.act) list.push({ q, a, v: actValue(a) });
  list.sort((x, y) => y.v - x.v);
  for (const { q, a } of list) {
    if (!pl.bf.includes(q) || a.eff.rem || a.eff.wipe) continue;
    if (instantOnly && a.sorc) continue;
    // instant token makers are saved for opponents' turns when a once-a-turn token payoff can use them
    if (!instantOnly && tokPayoffOnce && a.tap && !a.sorc && a.eff.tokens && pl.tokenTurn == G.gt) continue;
    for (let rep = 0; rep < (a.tap ? 1 : 2); rep++) {
      if (!actCost(G, pl, a, q)) break;
      if (!payAct(G, pl, a, q)) break;
      doEff(G, pl, a.eff, q);
      if (instantOnly) return true;
    }
  }
  return false;
}
function tokenChores(G, pl) {
  // Mutagen: {1},{T}, sacrifice: a +1/+1 counter (sorcery). Clues: {2}: draw. Food: {2}: gain 3 when it helps.
  while (pl.mut > 0 && creatures(pl).length && pay(G, pl, [], 1, { ability: true })) { pl.mut--; addCounters(G, pl, bestCreature(pl), 1); }
  while (pl.clue > 0 && pay(G, pl, [], 2, { ability: true })) { pl.clue--; draw(G, pl, 1); }
  const lifeMatters = pl.bf.some(q => q.sp && q.sp.trig.gainLife);
  while (pl.food > 0 && (lifeMatters || pl.life < 15) && pay(G, pl, [], 2, { ability: true })) { pl.food--; gainLife(G, pl, 3); }
}
function equip(G, pl) {
  for (const q of pl.bf) {
    if (!q.sp || !q.sp.equipCost || !q.sp.buff) continue;
    const c = bestCreature(pl); if (!c || q.attached === c) continue;
    if (!pay(G, pl, [], q.sp.equipCost, { ability: true })) continue;
    if (q.attached && pl.bf.includes(q.attached)) q.attached.buff -= q.sp.buff.p;
    c.buff += q.sp.buff.p; q.attached = c;
  }
}

/* =========================================================== combat */
function evasive(ap, a, dp) {
  if (has(a, 'unblockable')) return true;
  const bl = creatures(dp).filter(b => !b.tapped);
  if (has(a, 'flying') && !bl.some(b => has(b, 'flying') || has(b, 'reach'))) return true;
  const bff = ap.kind == 'deck' && a.ctr > 0 && ap.bf.some(q => q.sp && q.sp.bff);
  if (has(a, 'menace') && (bff || bl.length < 2)) return true;
  return !bl.length;
}
function mult(ap, a) {
  if (ap.kind != 'deck') return 1;
  for (const q of ap.bf) if (q.sp && q.sp.dmgX && (q.sp.dmgX == 'all' || a.ctr > 0)) return 2;
  return has(a, 'double strike') ? 2 : 1;
}
function canAttack(c) {
  if (!c.cre || c.tapped || (c.sick && !has(c, 'haste')) || c.used || has(c, 'defender')) return false;
  if (c.sp && c.sp.minAtk && c.p + c.ctr + c.buff < c.sp.minAtk) return false;
  return c.p + c.ctr + c.buff > 0;
}
function chooseDefender(G, pl, att) {
  let best = null, bs = -1e9;
  for (const d of G.others(pl)) {
    let s;
    if (d.kind == 'dummy') s = -d.life;
    else {
      const bl = creatures(d).filter(b => !b.tapped).sort((a, b) => T(d, b) - T(d, a));
      const ground = att.filter(a => !evasive(pl, a, d)).sort((a, b) => P(pl, b) - P(pl, a));
      let est = att.filter(a => evasive(pl, a, d)).reduce((x, a) => x + P(pl, a) * mult(pl, a), 0);
      est += ground.slice(bl.length).reduce((x, a) => x + P(pl, a) * mult(pl, a), 0);
      s = est + (est >= d.life ? 60 : 0) + 0.1 * boardPower(d) + (40 - d.life) * 0.15 + G.rng() * 3;
    }
    if (s > bs) { best = d; bs = s; }
  }
  return best;
}
function pickAttackers(G, pl, d) {
  const c = creatures(pl).filter(canAttack);
  if (d.kind == 'dummy') return c;
  const bl = creatures(d).filter(b => !b.tapped);
  const tot = c.reduce((x, a) => x + P(pl, a) * mult(pl, a), 0);
  if (tot >= d.life + bl.reduce((x, b) => x + P(d, b), 0) * 0.5) return c;
  let out = c.filter(a => evasive(pl, a, d) || !bl.some(b => T(d, b) > P(pl, a) && P(d, b) >= T(pl, a)));
  if (pl.life <= 15 && out.length >= 2) { const home = out.filter(a => !has(a, 'vigilance')).sort((x, y) => P(pl, x) - P(pl, y))[0]; if (home) out = out.filter(a => a !== home); }
  return out;
}
function combat(G, pl, d, att) {
  if (!att.length || !d.alive) return;
  for (const a of att) if (!has(a, 'vigilance')) a.tapped = true;
  if (pl.kind == 'deck') {
    for (const a of att) if (a.sp && a.sp.trig.attack) doEff(G, pl, a.sp.trig.attack, a);
    for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.teamattack) doEff(G, pl, q.sp.trig.teamattack, q);
    att = att.filter(a => pl.bf.includes(a));
  }
  const bl = creatures(d).filter(b => !b.tapped);
  let incoming = att.reduce((x, a) => x + P(pl, a) * mult(pl, a), 0);
  const blocks = new Map(), used = new Set();
  const bff = pl.kind == 'deck' && pl.bf.some(q => q.sp && q.sp.bff);
  for (const a of att.slice().sort((x, y) => P(pl, y) - P(pl, x))) {
    const pa = P(pl, a), ta = T(pl, a);
    if (has(a, 'unblockable')) continue;
    const legal = bl.filter(b => !used.has(b) && (!has(a, 'flying') || has(b, 'flying') || has(b, 'reach')));
    if (has(a, 'menace') && ((bff && a.ctr > 0) || legal.length < 2)) continue;
    if (!legal.length) continue;
    const danger = incoming >= d.life;
    const tval = c => threat(d, c);
    let ch = null;
    if (has(a, 'menace')) { if (danger || G.rng() < 0.3) ch = legal.slice().sort((x, y) => tval(x) - tval(y)).slice(0, 2); }
    else {
      const good = legal.filter(b => T(d, b) > pa && (P(d, b) >= ta || has(b, 'deathtouch')));
      const safe = legal.filter(b => T(d, b) > pa);
      const trade = legal.filter(b => (P(d, b) >= ta || has(b, 'deathtouch')) && tval(b) <= threat(pl, a));
      const pickMin = arr => [arr.slice().sort((x, y) => tval(x) - tval(y))[0]];
      if (good.length) ch = pickMin(good); else if (safe.length) ch = pickMin(safe);
      else if (trade.length && G.rng() < 0.6) ch = pickMin(trade); else if (danger) ch = pickMin(legal);
    }
    if (ch) { blocks.set(a, ch); for (const b of ch) used.add(b); incoming -= pa * mult(pl, a); }
  }
  const dealt = [];
  for (const a of att) {
    const m = mult(pl, a), pa = P(pl, a);
    const cmdr = a.cmdr ? a.n : null;
    if (blocks.has(a)) {
      const ch = blocks.get(a); let rem = pa * m;
      for (const b of ch) {
        a.dmg += has(b, 'deathtouch') ? 99 : P(d, b);
        const need = Math.max(0, T(d, b) - b.dmg);
        const hit = has(a, 'deathtouch') ? Math.min(rem, 1) : (has(a, 'trample') || b !== ch[ch.length - 1] ? Math.min(rem, need) : rem);
        b.dmg += has(a, 'deathtouch') && hit > 0 ? 99 : hit; rem -= hit;
      }
      if (has(a, 'trample') && rem > 0) { damagePlayer(G, pl, d, rem, cmdr); dealt.push(a); }
      if (has(a, 'lifelink')) gainLife(G, pl, pa * m);
    } else {
      damagePlayer(G, pl, d, pa * m, cmdr); dealt.push(a);
      if (has(a, 'lifelink')) gainLife(G, pl, pa * m);
    }
  }
  for (const x of [pl, d]) for (const c of creatures(x).slice()) if (c.dmg >= T(x, c) && !has(c, 'indestructible')) destroy(G, x, c);
  if (pl.kind == 'deck' && pl.alive && dealt.length) {
    for (const a of dealt) if (pl.bf.includes(a) && a.sp && a.sp.trig.dmg) doEff(G, pl, a.sp.trig.dmg, a);
    for (const q of pl.bf.slice()) {
      const tr = q.sp && q.sp.trig.teamdmg; if (!tr) continue;
      const hit = dealt.filter(a => (tr.cond != 'ctr' || a.ctr > 0) && (!tr.artOnly || a.art));
      if (!hit.length) continue;
      const times = tr.each ? Math.min(hit.length, 4) : 1;
      if (tr.draw) draw(G, pl, times * tr.draw);
      if (tr.cThose) for (const a of hit) if (pl.bf.includes(a)) addCounters(G, pl, a, 1);
      if (tr.cEach) for (const c of creatures(pl)) addCounters(G, pl, c, tr.cEach);
      if (tr.tokens) makeTokens(G, pl, tr.tokens, q);
      if (tr.drain) for (const op of G.others(pl)) damagePlayer(G, pl, op, tr.drain * times);
    }
  }
}

/* =========================================================== turns */
function deckTurn(G, pl) {
  G.gt++;
  for (const u of pl.units) u.tapped = false;
  for (const q of pl.bf) { q.tapped = false; q.sick = false; q.used = false; q.dmg = 0; q.tmp.clear(); }
  pl.landPlays = pl.bf.some(q => q.sp && q.sp.extraLand) ? 2 : 1;
  for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.upkeep) doEff(G, pl, q.sp.trig.upkeep, q);
  if (!(G.round == 1 && pl.seat == G.firstSeat)) draw(G, pl, 1);
  if (!pl.alive) return;
  for (const q of pl.bf.slice()) if (q.sp && q.sp.saga) { q.lore++; doEff(G, pl, q.sp.saga[q.lore], q); if (q.lore >= q.sp.sagaLen) destroy(G, pl, q); }
  for (let i = 0; i < pl.landPlays; i++) if (!playLand(G, pl, i == 0)) break;
  // stats: mana, colour-stuck spells, commander castable on curve
  if (G.round <= 10) {
    const m = avail(pl), e = env(pl);
    pl.st.mana[G.round] = m;
    let stuck = 0;
    for (const o of castOptions(G, pl)) { const sp = o.sp; if (sp.x) continue; const g = sp.g + (o.cmd ? 2 * o.cmd.tax : 0); if (sp.pips.length + g <= m && !solve(sp.pips, g, pl.units, ctxOf(sp, false, pl), e)) stuck++; }
    pl.st.stuck[G.round] = stuck ? 1 : 0;
    for (const c of pl.cmd) if (c.tax == 0 && m >= c.sp.cmc && G.round <= c.sp.cmc + 1 && pl.st.onCurve[G.round] == null) pl.st.onCurve[G.round] = solve(c.sp.pips, c.sp.g, pl.units, ctxOf(c.sp, false, pl), e) ? 1 : 0;
    // Real curve: could each of the deck's spells be cast now, with this turn's lands and ramp? A card that has the mana
    // but not the colours on the turn of its mana value is noted as held back by colours.
    if (G.curve && pl.tag === 0) for (const sp of pl.curveSp) {
      if (G.cv.has(sp)) continue;
      const need = sp.pips.length + sp.g;
      if (need <= m && solve(sp.pips, sp.g, pl.units, ctxOf(sp, false, pl), e)) G.cv.set(sp, G.round);
      else if (G.round === Math.max(1, sp.cmc) && need <= m) G.cs.add(sp);
    }
  }
  for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.main) doEff(G, pl, q.sp.trig.main, q);
  castLoop(G, pl);
  // a once-a-turn token payoff should fire before combat
  if (pl.tokenTurn != G.gt && pl.bf.some(q => q.sp && q.sp.trig.tokenEnter)) useAbilities(G, pl, true);
  tokenChores(G, pl);
  equip(G, pl);
  for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.combat) doEff(G, pl, q.sp.trig.combat, q);
  const att = creatures(pl).filter(canAttack);
  if (att.length && G.others(pl).length) { const d = chooseDefender(G, pl, att); combat(G, pl, d, pickAttackers(G, pl, d)); }
  if (!pl.alive) return;
  castLoop(G, pl);
  useAbilities(G, pl, false);
  tokenChores(G, pl);
  for (const q of pl.bf.slice()) if (q.sp && q.sp.trig.end) doEff(G, pl, q.sp.trig.end, q);
  for (const q of pl.bf.slice()) if (q.temp) destroy(G, pl, q);
  while (pl.hand.length > 7) { const w = pl.hand.slice().sort((a, b) => ((b.land && pl.landsBf >= 6) - (a.land && pl.landsBf >= 6)) || (b.cmc - a.cmc))[0]; pl.hand.splice(pl.hand.indexOf(w), 1); pl.gy.push(w); }
}
function deckOffTurn(G, pl) {
  if (!pl.alive) return;
  if (pl.bf.some(q => q.sp && q.sp.trig.tokenEnter && q.sp.trig.tokenEnter.once)) useAbilities(G, pl, true);
}

/* ---------- generic opponents ---------- */
// Tuned so pods of each bracket last about as long as Wizards' turn guidance of October 2025: Bracket 2 games go at
// least eight turns, Bracket 3 at least six, Bracket 4 at least four before anyone wins or loses. The December 14, 2026
// update renamed the brackets (2 Battlecruiser, 3 Clash, 4 High-Power) but these profiles still play to those lengths.
// Real decks can sit in the seats instead (run() with req.opps), each played by the same rules as the deck tested.
const PROFILE = {
  2: { lands: 37, tapP: .22, rocks: [[1, 2]].concat(Array(5).fill([2, 1]), Array(3).fill([3, 1])), curve: [2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 6, 6, 6, 7], pOf: (c, r) => Math.max(1, c - 1 + r.int(0, 1)), ev: .25, etbDraw: .2, engines: [4, 4], engTok: 1, anthems: [4], rem: [2, 3, 3, 4], nRem: 7, wipes: [4, 5], nWipe: 2, draws: 8, drawC: [3], counters: 0, cmdr: { cmc: 4, p: 4, t: 4, ev: false }, remThresh: 7 },
  3: { lands: 36, tapP: .12, rocks: [[1, 2]].concat(Array(7).fill([2, 1]), Array(2).fill([3, 1])), curve: [1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 5, 5, 5, 6, 6], pOf: c => c + 1, ev: .4, etbDraw: .35, engines: [3, 3, 3], engTok: 2, anthems: [3, 3], rem: [1, 2, 2, 3], nRem: 9, wipes: [4], nWipe: 3, draws: 8, drawC: [2, 3], counters: 2, cmdr: { cmc: 3, p: 3, t: 3, ev: true, draw: 1 }, remThresh: 6 },
  4: { lands: 33, tapP: .04, rocks: [[0, 1], [1, 2], [1, 2], [1, 1], [1, 1]].concat(Array(7).fill([2, 1])), curve: [1, 1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 6], pOf: c => c + 2, ev: .6, etbDraw: .5, engines: [2, 2, 3, 3], engTok: 3, anthems: [2, 3], rem: [1, 1, 2, 2], nRem: 11, wipes: [3, 4], nWipe: 2, draws: 9, drawC: [2], counters: 4, cmdr: { cmc: 3, p: 4, t: 4, ev: true, draw: 1 }, remThresh: 5 }
};
function setupGeneric(G, pl, br) {
  const P0 = PROFILE[br], r = G.rng, lib = [];
  for (let i = 0; i < P0.lands; i++) lib.push({ kind: 'land', cmc: 0, tapped: r() < P0.tapP });
  for (const [c, m] of P0.rocks) lib.push({ kind: 'rock', cmc: c, mana: m });
  for (const c of P0.curve) lib.push({ kind: 'creature', cmc: c, p: P0.pOf(c, r), t: c, ev: r() < P0.ev, draw: r() < P0.etbDraw ? 1 : 0 });
  for (const c of P0.engines) lib.push({ kind: 'engine', cmc: c });
  for (const c of P0.anthems) lib.push({ kind: 'anthem', cmc: c });
  for (let i = 0; i < P0.nRem; i++) lib.push({ kind: 'removal', cmc: P0.rem[r.int(0, P0.rem.length - 1)] });
  for (let i = 0; i < P0.nWipe; i++) lib.push({ kind: 'wipe', cmc: P0.wipes[r.int(0, P0.wipes.length - 1)] });
  for (let i = 0; i < P0.draws; i++) lib.push({ kind: 'draw', cmc: P0.drawC[r.int(0, P0.drawC.length - 1)], n: 2 });
  for (let i = 0; i < P0.counters; i++) lib.push({ kind: 'counter', cmc: 2 });
  while (lib.length < 99) { const c = r.int(3, 4); lib.push({ kind: 'creature', cmc: c, p: c, t: c, ev: false, draw: 0 }); }
  pl.lib = lib; pl.cmd = [{ sp: Object.assign({ n: 'Commander', kind: 'cmdr' }, P0.cmdr), tax: 0 }];
  mulligan(G, pl, c => c.kind == 'land');
}
function genTurn(G, pl) {
  G.gt++;
  const P0 = PROFILE[pl.br];
  for (const q of pl.bf) { q.tapped = false; q.sick = false; q.dmg = 0; q.tmp.clear(); q.used = false; }
  for (const q of pl.bf.slice()) {
    if (q.engine) pl.bf.push(perm(null, { n: 'Token', p: P0.engTok, t: P0.engTok, tok: true }));
    if (q.cmdr && q.cdraw) draw(G, pl, 1);
  }
  if (!(G.round == 1 && pl.seat == G.firstSeat)) draw(G, pl, 1);
  if (!pl.alive) return;
  let li = pl.hand.findIndex(c => c.kind == 'land' && !c.tapped); if (li < 0) li = pl.hand.findIndex(c => c.kind == 'land');
  let tl = 0;
  if (li >= 0) { const l = pl.hand.splice(li, 1)[0]; pl.landsBf++; tl = l.tapped ? 1 : 0; }
  let mana = pl.landsBf - tl + pl.rocks;
  const reserve = pl.hand.some(c => c.kind == 'counter') && G.round >= 4 ? 2 : 0;
  const spend = c => { if (c.cmc <= mana - reserve) { mana -= c.cmc; pl.hand.splice(pl.hand.indexOf(c), 1); return true; } return false; };
  const mine = boardPower(pl), opp = Math.max(0, ...G.others(pl).map(boardPower));
  for (const c of pl.hand.filter(c => c.kind == 'wipe')) if (opp >= Math.max(12, mine + 8) && spend(c)) { pl.gy.push(c); pl.st.wipes++; if (!countered(G, pl)) wipe(G, () => true); break; }
  for (const c of pl.hand.filter(c => c.kind == 'removal').sort((a, b) => a.cmc - b.cmc)) {
    let best = null, bo = null, bs = P0.remThresh;
    for (const op of G.others(pl)) for (const x of creatures(op)) { const s = threat(op, x); if (s > bs) { best = x; bo = op; bs = s; } }
    if (best && spend(c)) { pl.gy.push(c); destroy(G, bo, best); }
  }
  for (let guard = 0; guard < 20; guard++) {
    const opts = [];
    for (const c of pl.hand) {
      if (c.kind == 'rock' && G.round <= 7) opts.push([100 - c.cmc, c]);
      else if (c.kind == 'creature' || c.kind == 'engine' || c.kind == 'anthem') opts.push([40 + 2 * c.cmc, c]);
      else if (c.kind == 'draw') opts.push([30 + c.cmc, c]);
    }
    for (const e of pl.cmd) if (!pl.bf.some(q => q.cmdr)) opts.push([80, e]);
    opts.sort((a, b) => b[0] - a[0]);
    let done = false;
    for (const [, c] of opts) {
      if (c.sp) {
        const cost = c.sp.cmc + 2 * c.tax;
        if (cost <= mana - reserve) { mana -= cost; pl.bf.push(perm(null, { n: 'Commander', p: c.sp.p, t: c.sp.t, kw: new Set(c.sp.ev ? ['flying'] : []), cmdr: true, cdraw: !!c.sp.draw, cmc: c.sp.cmc, engine: false })); done = true; break; }
        continue;
      }
      if (!spend(c)) continue;
      if (c.kind == 'rock') { pl.rocks += c.mana; mana += c.mana; }
      else if (c.kind == 'creature') { pl.bf.push(perm(null, { n: 'Creature', p: c.p, t: c.t, kw: new Set(c.ev ? ['flying'] : []), cmc: c.cmc, gcard: c })); if (c.draw) draw(G, pl, 1); }
      else if (c.kind == 'engine') pl.bf.push(perm(null, { n: 'Engine', cre: false, engine: true, gcard: c }));
      else if (c.kind == 'anthem') pl.bf.push(perm(null, { n: 'Anthem', cre: false, anthem: true, gcard: c }));
      else if (c.kind == 'draw') { pl.gy.push(c); draw(G, pl, c.n); }
      done = true; break;
    }
    if (!done) break;
  }
  pl.openMana = mana;
  const att = creatures(pl).filter(canAttack);
  if (att.length && G.others(pl).length) { const d = chooseDefender(G, pl, att); combat(G, pl, d, pickAttackers(G, pl, d)); }
  while (pl.hand.length > 7) pl.hand.splice(pl.hand.indexOf(pl.hand.slice().sort((a, b) => (b.kind == 'land') * 10 + b.cmc - ((a.kind == 'land') * 10 + a.cmc))[0]), 1);
}

/* =========================================================== a game */
function playGame(seed, seats, opts) {
  opts = opts || {};
  const rng = rngOf(seed);
  const G = { rng, gt: 0, round: 0, elim: {}, goldfish: !!opts.goldfish, players: [], curve: !!opts.curve, cv: new Map(), cs: new Set() };
  G.others = pl => G.players.filter(o => o !== pl && o.alive);
  // seat order is shuffled for pods; the deck under test always sits somewhere random
  const order = opts.goldfish ? seats.map((s, i) => i) : rng.shuffle(seats.map((s, i) => i));
  order.forEach((si, seat) => {
    const s = seats[si], pl = newPlayer(seat, s.kind, s.br);
    pl.tag = si;
    if (s.kind == 'deck') { pl.colOrder = s.deck.colOrder; pl.tribes = s.deck.tribes; pl.curveSp = s.deck.curveSp || []; setupDeck(G, pl, s.deck); }
    else if (s.kind == 'gen') setupGeneric(G, pl, s.br);
    G.players.push(pl);
  });
  G.firstSeat = 0;
  const maxR = opts.maxRounds || 25;
  for (let r = 1; r <= maxR; r++) {
    G.round = r;
    for (const pl of G.players) {
      if (!pl.alive) continue;
      if (pl.kind == 'dummy') { G.gt++; for (const o of G.players) if (o.kind == 'deck') deckOffTurn(G, o); continue; }
      if (pl.kind == 'deck') deckTurn(G, pl);
      else { G.gt++; for (const o of G.players) if (o.kind == 'deck' && o.alive) deckOffTurn(G, o); G.gt--; genTurn(G, pl); }
      const alive = G.players.filter(p => p.alive && p.kind != 'dummy');
      if (opts.goldfish) { if (!G.players.some(p => p.alive && p.kind == 'dummy') || !alive.length) return G; }
      else if (alive.length <= 1) return G;
    }
  }
  return G;
}

/* =========================================================== running a test */
function prepDeck(d) {
  const cmds = (d.cmds || []).map(compile);
  const ckeys = new Set(cmds.map(c => c.k));
  const cards = [];
  for (const c of d.cards || []) { const sp = compile(c.m); if (ckeys.has(sp.k)) continue; cards.push({ sp, q: c.q || 1 }); }
  // colours the deck leans on, most pips first, for choosing colours on lands
  const pc = {}; for (const c of [...cards.map(x => x.sp), ...cmds]) for (const p of c.pips || []) for (const ch of p) if (ANY.includes(ch)) pc[ch] = (pc[ch] || 0) + (c.q || 1);
  const colOrder = Object.keys(pc).sort((a, b) => pc[b] - pc[a]).join('') + 'WUBRG';
  const tribes = new Set(cmds.flatMap(c => c.subtypes || []).filter(s => !/^(human|legendary)$/i.test(s)));
  // every distinct spell and the commanders, for the real curve
  const seen = new Set(), curveSp = [];
  for (const sp of [...cmds, ...cards.map(x => x.sp)]) if (!sp.land && !seen.has(sp.k)) { seen.add(sp.k); curveSp.push(sp); }
  return { name: d.name, cards, cmds, colOrder, tribes, curveSp, cmdK: new Set(cmds.map(c => c.k)) };
}
function manaCheck(deck) {
  const col = { W: 0, U: 0, B: 0, R: 0, G: 0 }, none = [], filter = [], restricted = [];
  const RL = { artifact: 'artifact spells', legendary: 'legendary spells', instsorc: 'instants and sorceries', creature: 'creature spells', tribal: 'creatures of one type', other: 'a narrow set of spells', nonart: 'artifacts' };
  let lands = 0, tapped = 0;
  for (const { sp, q } of deck.cards) {
    if (!sp.land) continue;
    lands += q; if (sp.tapped === 1) tapped += q;
    const free = new Set(); for (const m of sp.mana || []) if (!m.r && !m.f) for (const ch of m.c) free.add(ch);
    if (sp.choose || sp.fetch) for (const ch of sp.fetch || ANY) free.add(ch);
    for (const ch of free) if (col[ch] != null) col[ch] += q;
    if (landColourless(sp)) {
      const r = (sp.mana || []).find(m => m.r && /[WUBRG]/.test(m.c));
      if (r) restricted.push(sp.n + ' (colour only for ' + (RL[r.r] || 'some spells') + ')');
      else if ((sp.mana || []).some(m => m.f)) filter.push(sp.n);
      else none.push(sp.n);
    }
  }
  const used = new Set(deck.cmds.flatMap(c => c.pips.flatMap(p => [...p])));
  for (const { sp } of deck.cards) for (const p of sp.pips || []) for (const ch of p) used.add(ch);
  const unmodelled = deck.cards.filter(({ sp }) => !sp.land && !sp.mod.length && !sp.types.has('creature')).map(x => x.sp.n);
  const plain = deck.cards.filter(({ sp }) => !sp.land && sp.types.has('creature') && !sp.mod.length).map(x => x.sp.n);
  return { lands, tapped, none, filter, restricted, sources: Object.fromEntries(Object.entries(col).filter(([c]) => used.has(c))), unmodelled, plain };
}
const median = a => { const v = a.filter(x => x != null).sort((x, y) => x - y); return v.length ? v[Math.floor(v.length / 2)] : null; };
const mean = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : null;

function run(req, progress) {
  const decks = req.decks.map(prepDeck);
  // Opponents: generic decks of each bracket asked for, and "opp" for real decks. With exactly three real decks they
  // fill the three other seats every game; with more, each game draws three of them at random.
  const opps = (req.opps || []).map(prepDeck);
  const brs = req.brackets ? req.brackets.slice() : [3];
  if (opps.length) brs.push('opp');
  if (!brs.length && !req.curve && req.gold === 0) brs.push(3);
  const games = req.games == null ? 600 : req.games, goldN = req.gold == null ? 300 : req.gold;
  const total = decks.length * (brs.length * games + goldN);
  let done = 0, last = 0;
  const tick = () => { done++; if (progress && (done - last >= 25 || done == total)) { last = done; progress(done, total); } };
  const res = { decks: [], brackets: brs, games, gold: goldN };
  const outcomes = {};
  for (const [di, deck] of decks.entries()) {
    const r = { name: deck.name, mana: manaCheck(deck), pods: {}, gold: null };
    for (const br of brs) {
      const wins = [], firstOut = [], out = [], ends = [], cmdrD = [], cmdrR = [], stand = {};
      let draws = 0;
      for (let i = 0; i < games; i++) {
        const seed = (req.seed || 1) * 1000003 + (br == 'opp' ? 99 : br) * 7919 + i;
        let seats, pickd = [];
        if (br == 'opp') {
          const pr = rngOf(seed ^ 0x5bd1e995), pool = opps.slice();
          if (pool.length > 3) pr.shuffle(pool);
          pickd = pool.length >= 3 ? pool.slice(0, 3) : [0, 1, 2].map(j => pool[j % pool.length]);
          seats = [{ kind: 'deck', deck }, ...pickd.map(d => ({ kind: 'deck', deck: d }))];
        } else seats = [{ kind: 'deck', deck }, { kind: 'gen', br }, { kind: 'gen', br }, { kind: 'gen', br }];
        const G = playGame(seed, seats);
        const me = G.players.find(p => p.tag === 0), alive = G.players.filter(p => p.alive);
        const win = alive.length == 1 && alive[0] === me ? 1 : 0;
        if (alive.length != 1) draws++;
        for (const p of G.players) if (p.tag > 0 && pickd.length) {
          const nm = pickd[p.tag - 1].name, o = stand[nm] = stand[nm] || { games: 0, wins: 0 };
          o.games++; if (alive.length == 1 && alive[0] === p) o.wins++;
        }
        wins.push(win); ends.push(G.round);
        const fe = Math.min(...Object.values(G.elim));
        out.push(G.elim[me.seat] || null); firstOut.push(G.elim[me.seat] != null && G.elim[me.seat] == fe ? 1 : 0);
        cmdrD.push(me.st.cmdrDeaths); cmdrR.push(me.st.cmdrRound);
        tick();
      }
      (outcomes[br] = outcomes[br] || []).push(wins);
      r.pods[br] = { win: mean(wins), n: games, wins: wins.reduce((a, x) => a + x, 0), draws, firstOut: mean(firstOut), knockedOut: median(out), end: median(ends), cmdrDeaths: mean(cmdrD), cmdrRound: median(cmdrR), stand };
    }
    if (goldN) {
      const fk = [], all = [], cr = [], mana4 = [], stuck3 = [], onCurve = [], cvR = new Map(deck.curveSp.map(sp => [sp, []])), cvC = new Map();
      for (let i = 0; i < goldN; i++) {
        const G = playGame((req.seed || 1) * 7777 + i, [{ kind: 'deck', deck }, { kind: 'dummy' }, { kind: 'dummy' }, { kind: 'dummy' }], { goldfish: true, maxRounds: 20, curve: !!req.curve });
        if (req.curve) for (const sp of deck.curveSp) { cvR.get(sp).push(G.cv.has(sp) ? G.cv.get(sp) : 11); if (G.cs.has(sp)) cvC.set(sp, (cvC.get(sp) || 0) + 1); }
        const me = G.players[0], el = Object.values(G.elim);
        fk.push(el.length ? Math.min(...el) : null); all.push(el.length == 3 ? Math.max(...el) : null);
        cr.push(me.st.cmdrRound); if (me.st.mana[4] != null) mana4.push(me.st.mana[4]);
        if (me.st.stuck[3] != null) stuck3.push(me.st.stuck[3]);
        const oc = Object.values(me.st.onCurve).filter(v => v != null); if (oc.length) onCurve.push(oc[0]);
        tick();
      }
      r.gold = { firstKill: median(fk), allDead: median(all), noKill: all.filter(x => x == null).length / goldN, cmdrRound: median(cr), mana4: mean(mana4), stuck3: mean(stuck3), onCurve: mean(onCurve) };
      // per card: its mana value, the turn it's castable by in half of games (11 = not by turn 10), how often by the turn
      // of its mana value, and how often colours held it back on that turn
      if (req.curve) r.curve = deck.curveSp.map(sp => {
        const a = cvR.get(sp).slice().sort((x, y) => x - y), mv = Math.max(1, sp.cmc || 0);
        return { n: sp.n, mv: sp.cmc || 0, med: a[Math.floor(a.length / 2)], p: a.filter(x => x <= mv).length / a.length, col: (cvC.get(sp) || 0) / a.length, cmd: deck.cmdK.has(sp.k) ? 1 : 0, pips: sp.pips.map(p => p).join('') };
      });
    }
    res.decks.push(r);
  }
  // paired difference between each later deck and the first (same seeds), with its standard error;
  // delta is the second deck's, deltas[i] the i-th deck's (deltas[0] is null)
  if (decks.length >= 2) {
    res.deltas = [null];
    for (let j = 1; j < decks.length; j++) {
      const o = {};
      for (const br of brs) {
        const a = outcomes[br][0], b = outcomes[br][j], d = a.map((x, i) => b[i] - x), m = mean(d);
        const sd = Math.sqrt(d.reduce((s, x) => s + (x - m) * (x - m), 0) / Math.max(1, d.length - 1));
        o[br] = { d: m, se: sd / Math.sqrt(d.length) };
      }
      res.deltas.push(o);
    }
    res.delta = res.deltas[1];
  }
  return res;
}

const PodSim = { run, compile, manaOf, effOf, playGame, prepDeck, manaCheck, PROFILE, solve, rngOf };
if (typeof module !== 'undefined' && module.exports) module.exports = PodSim;
else if (typeof self !== 'undefined' && typeof window === 'undefined') {
  self.onmessage = e => {
    const m = e.data || {};
    if (m.cmd != 'run') return;
    try { const r = run(m, (d, t) => self.postMessage({ type: 'progress', done: d, total: t, id: m.id })); self.postMessage({ type: 'done', result: r, id: m.id }); }
    catch (err) { self.postMessage({ type: 'error', message: String(err && err.stack || err), id: m.id }); }
  };
} else if (typeof window !== 'undefined') window.PodSim = PodSim;
})();

// Deckforge relay for EDHREC Recs (a Cloudflare Worker).
//
// EDHREC's Recs endpoint doesn't allow browser requests from other sites, so Deckforge can't call it directly from
// GitHub Pages. This Worker takes Deckforge's request, sends it on to EDHREC from Cloudflare's servers, and hands
// EDHREC's answer back with the headers a browser needs to accept it.
//
// It is deliberately narrow: it only answers pages from the sites in ALLOWED, only relays POSTs to EDHREC Recs,
// and only accepts a small JSON body of commander and card names. Anything else gets an error.
// Set-up steps are in README.md next to this file.

const UPSTREAM = 'https://edhrec.com/api/recs/';

// Sites allowed to use the relay. Local addresses on any port are allowed so the app can be tested on your own computer.
const ALLOWED = ['https://paulmarsey.github.io'];
const LOCAL = /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/;

const MAX_BODY = 64 * 1024; // a 100-card list is about 3 KB
const TIMEOUT_MS = 10000;

export default {
  async fetch(request) {
    const origin = request.headers.get('Origin') || '';
    const allowed = ALLOWED.includes(origin) || LOCAL.test(origin);
    const cors = allowed
      ? {
          'Access-Control-Allow-Origin': origin,
          'Access-Control-Allow-Methods': 'POST, OPTIONS',
          'Access-Control-Allow-Headers': 'Content-Type, Accept',
          'Access-Control-Max-Age': '86400',
          Vary: 'Origin',
        }
      : { Vary: 'Origin' };
    const reply = (status, body, extra = {}) =>
      new Response(typeof body === 'string' ? body : JSON.stringify(body), {
        status,
        headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...cors, ...extra },
      });

    // Opening the relay's address in a browser tab shows this, so you can check it's deployed.
    if (request.method === 'GET' && !origin) {
      return new Response("Deckforge's EDHREC Recs relay is running.\n", { headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
    }
    if (!allowed) return reply(403, { error: 'This relay only answers Deckforge.' });
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (request.method !== 'POST') return reply(405, { error: 'POST only.' }, { Allow: 'POST, OPTIONS' });

    const text = await request.text();
    if (text.length > MAX_BODY) return reply(413, { error: 'Decklist too large.' });
    let data;
    try {
      data = JSON.parse(text);
    } catch {
      return reply(400, { error: 'The request must be JSON.' });
    }
    const names = (list, max) =>
      Array.isArray(list) && list.length > 0 && list.length <= max && list.every((n) => typeof n === 'string' && n.length > 0 && n.length <= 200);
    if (!names(data?.commanders, 2) || !names(data?.cards, 250)) {
      return reply(400, { error: 'Expected {"commanders": [...], "cards": [...]}.' });
    }

    let upstream;
    try {
      upstream = await fetch(UPSTREAM, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Accept: 'application/json',
          'User-Agent': 'Deckforge relay (+https://github.com/PaulMarsey/Deck-Forge)',
        },
        body: JSON.stringify({ commanders: data.commanders, cards: data.cards, name: '' }),
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
    } catch {
      return reply(504, { error: "EDHREC didn't answer in time." });
    }
    // EDHREC's own errors come back as 502 with its status inside, so a 403 from the relay always means "site not allowed".
    if (!upstream.ok) return reply(502, { error: 'EDHREC refused the request.', edhrecStatus: upstream.status });
    return reply(200, await upstream.text());
  },
};

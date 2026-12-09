# EDHREC Recs relay

EDHREC doesn't let other websites call its Recs suggestions from a browser, so Deckforge on GitHub Pages can't ask it directly. This folder holds a small Cloudflare Worker that passes Deckforge's request on to EDHREC from Cloudflare's servers and sends the answer back.

Without the relay, the Upgrade tab still works: it uses Deckforge's own scoring straight away and says "EDHREC Recs isn't connected". With the relay, it adds EDHREC's suggestions for your exact list and its ratings of which cards to cut.

## What it does and doesn't do

- Answers only pages from `https://paulmarsey.github.io` (and `localhost` for testing on your own computer). Other websites get an error.
- Relays only POST requests to EDHREC Recs, with a small JSON body of commander and card names. Nothing else is forwarded.
- Stores nothing. Deckforge already keeps each list's answer for a day on your device.
- Runs on Cloudflare's free Workers plan, which allows 100,000 requests a day. Deckforge makes one request per Upgrade run.

Recs isn't an official public API, so EDHREC could change or block it. If that happens, the Upgrade tab goes back to its own scoring; nothing breaks.

## Set it up (about 15 minutes, once)

1. Make a free account at [dash.cloudflare.com](https://dash.cloudflare.com/sign-up) if you don't have one.
2. In the dashboard, go to **Workers & Pages** and select **Create application**.
3. Choose the **Hello World** starter, name the Worker `deckforge-recs`, and select **Deploy**.
4. Select **Edit code**. Delete everything in the editor, paste in the whole of `edhrec-recs-worker.js` from this folder, and select **Deploy**.
5. Copy the Worker's address. It looks like `https://deckforge-recs.yourname.workers.dev`. Open it in a browser tab: you should see "Deckforge's EDHREC Recs relay is running."
6. Put that address into `index.html`, in the line `const RECS_RELAY='';`, so it reads `const RECS_RELAY='https://deckforge-recs.yourname.workers.dev';`. Commit and push.

Then open Deckforge's Upgrade tab, paste a list and press **Suggest upgrades**. The status line under the button should end with "EDHREC Recs: N cards to add, M rated for cutting."

## If it doesn't work

- **"EDHREC Recs didn't answer (error 403)":** the request came from a site that isn't in `ALLOWED` at the top of the Worker. If Deckforge moves to another address, add it there and deploy again.
- **"EDHREC Recs didn't answer (error 502)":** EDHREC refused the relay's request. Try again later. If it keeps happening, EDHREC may be blocking requests from Cloudflare, and the Upgrade tab will carry on with its own scoring.
- **"EDHREC Recs didn't answer (error 504)":** EDHREC took longer than 10 seconds. Try again.
- **"EDHREC Recs didn't answer" with no error number:** the app couldn't reach the relay at all. Check the address in `RECS_RELAY` matches step 5 exactly.
- To see what the relay is doing, open the Worker in the Cloudflare dashboard and look at its **Logs**.

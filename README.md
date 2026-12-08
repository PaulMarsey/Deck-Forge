# Deckforge

Builds a Magic: The Gathering Commander deck from your ManaBox collection using only copies that aren't already in another deck, so nothing needs proxying.

The app has six sections on a nav bar (along the bottom on a phone, across the top on a computer):

- **Upload:** import your ManaBox CSV, check each deck's commander, choose how cards in decks are treated, card data lookup, backup and restore
- **Collection:** your cards sorted into categories, Commander support, and the wishlist
- **Finder:** the Deck finder's ranked list of decks your collection can make, and build sheets
- **Build:** the deck builder, EDHREC data, and pulling a pasted list from your collection
- **Upgrade:** paste a deck that's already being played and get swaps from your collection or someone else's
- **Life:** the life counter

Each time the app opens, a flask brews over a burner and explodes into the Deckforge title (about 3 seconds; tap to skip, tap the title in the header to see it again; a short calm version if your phone has reduced motion turned on).

Links between sections take you to the right tab (Build this, Build sheet, Open in builder, Rank my commanders). The back button or gesture steps back through tabs, each tab keeps its scroll position, and the app reopens on the last tab you used. Each tab has its own address (`#/upload`, `#/collection`, `#/finder`, `#/build`) to bookmark.

- One ManaBox CSV (whole-collection export) drives everything: binder cards become your collection with their binder recorded, cards in ManaBox decks are kept out of new builds, cards on ManaBox lists go to the wishlist, and card data is looked up straight after. Your decks come only from the export: change them in ManaBox and import again
- Each deck's commander is detected (including partner pairs) and can be changed by hand
- Choose how cards in your decks are treated: never use them (the default, so builds only use your free collection); never, except deck commanders when they're worth it; or use every card you own. Cards that would come out of a deck are always labelled with its name. When deck cards are off-limits, the builder, build sheet, EDHREC panel and Deck finder count them simply as cards to get, without listing which deck they're in
- Live card data, images, prices and rulings from the Scryfall API
- Zoomed cards turn over: double-faced cards (modal and transform) flip to their back face, Kamigawa flip cards turn upside down, and split and aftermath cards rotate so they can be read. Use the button under the card or tap the card itself
- Paste a Moxfield or Archidekt text export to see what to pull, what's locked in another deck, and what to buy
- The builder fetches EDHREC's lists for the commander (and chosen archetype) before building, and favours cards that share the commander's themes or related ones. Creature types only count when the commander's text names them (Caesar makes Soldier tokens, so Soldiers count, but being a Human doesn't make every Human a fit). A type written as "non-X" counts against X instead: Kinnan's ability finds non-Human creatures, so Humans are kept out unless EDHREC's Kinnan players run them. Commanders that reward tapping nonland permanents for mana, like Kinnan, treat mana rocks and mana creatures as synergy. Creatures that do nothing for the commander are used only as a last resort, and a creature-type archetype like Soldiers keeps other creature types out unless EDHREC's players of that theme run them
- Every card in a built deck has a short reason under it: how many EDHREC decks for the commander (or chosen archetype) run it and its synergy, the archetype or creature type it serves, the themes it shares with the commander or backs up, and its job when that isn't already its heading. Cards with no reason are marked as filler, the first places to upgrade, and stand-ins say which card they're covering for. **Hide reasons** tucks them away
- **Secret commander:** pick a second legendary creature from your free cards, inside the main commander's colours. It goes in the 99, and the build favours cards that work for both (shared themes, creature types and EDHREC's lists for each). Reasons say "suits both", the summary counts them, and the deck check confirms it made the 99. Remembered per commander
- **What should the deck do?** describe the plan in plain words ("make Faerie tokens, steal creatures, win in the air"). Deckforge picks out themes (tokens, sacrifice, graveyard, flying…), roles (ramp, draw, removal), actions (stealing, counterspells, goad, copying, burn, extra combats) and creature types, shows what it understood, and boosts matching cards. It reads keywords, not sentences, so anything it doesn't recognise is ignored. Remembered per commander
- **How it plays:** each build opens with a short summary: what the commander wants to do (from its text), what the build leans on, the ramp/draw/removal counts, the opening plan and when to cast the commander, its key cards and top end, and anything to watch out for
- **Deck check:** 100 cards, singleton, colour identity, banned cards, and bracket rules (Game Changers: none in brackets 1–2, up to three in bracket 3; no mass land denial or chained extra turns in brackets 1–3, per Wizards' October 2025 update), plus land count for the curve, colour sources, cheap plays, top-heavy hands and light roles
- **Combos:** two-card combos (a commander plus one card counts) from [Commander Spellbook](https://commanderspellbook.com), checked against the bracket the way Spellbook's own bracket estimate reads Wizards' rules: brackets 1–2 allow none; bracket 3 allows none that can be assembled for 4 mana or less (it expects no combo wins before turn six or so) and none that chain extra turns, but allows slower late-game ones; brackets 4–5 allow anything and the deck check just lists them. Combos that only matter in the right board state are flagged to look at. The builder leaves out the weaker piece of any combo the bracket doesn't allow (never the commander or a secret commander) and says which; the Upgrade tab makes such pieces a rule-breaking cut, never suggests a card that would complete one, and at brackets 4–5 says when a suggestion completes a combo
- **Combo list updates:** `combos.json` is built from Spellbook's bulk export (as their docs ask, rather than querying their API) by `scripts/build_combos.py`, run weekly by the **Update combos** GitHub Action (Mondays, or by hand from the Actions tab). It keeps combos of up to two cards, or three where one piece can be the commander, that don't need a generic piece like "any sacrifice outlet"
- **Upgrade budget:** on a build sheet, set an amount in pounds and Deckforge takes the best upgrades in order that still fit, with the total spent and a copyable list. Unpriced cards are left out, and the budget is remembered
- EDHREC integration: inclusion % and synergy steer the builder, theme filters, missing staples to buy, and a ranking of which of your commanders you are best set up for
- Commander art from Scryfall (an extended-art printing when there is one) in a framed banner on each Deck finder result, Commander support card and build sheet, with the artist credited
- Deck finder: checks every commander-legal card in your collection (optionally plus up to 80 popular ones you don't own) against EDHREC's average deck for it, and ranks them from the fewest cards to buy to the most. Only free copies count as owned, so cards in your other decks count as ones to buy. Commanders whose only copies are in your decks aren't suggested (they come back if you let Deckforge use deck cards), and each build sheet has a **Copy proxy list** of the cards a trial deck is short of
- Upgrade a deck: paste a list from Moxfield, Archidekt, ManaBox, MTGA or plain text (the commander comes from a Commander heading, *CMDR*, an Archidekt [Commander] tag or an MTGO-style sideboard; maybeboard and sideboard cards are left out). Pick a partner if there is one, describe the plan if you like, and choose the bracket. Every card is scored for the commander with the builder's own scoring, and swaps are suggested in order: cards that break a rule (banned, off-colour, over the bracket's Game Changer limit, mass land denial), then cards for any job the deck is short of (ramp, draw, removal, a board wipe), then like-for-like upgrades with a clear gain, plus dual lands for basics. Each swap says why the card going out is weak and why the new one is better, and where to find it. Untick any you don't want, then copy the updated list, a pull list grouped by binder, or the cuts. Also shows How it plays, the deck check, and cards worth buying or proxying
- EDHREC Recs on the Upgrade tab: the pasted list is sent to EDHREC's Recs (the same request its Recs page makes), which rates every card in it for cutting and suggests up to 100 to add. Those scores are blended into the swaps ("EDHREC Recs rates it 95/100 to cut", "EDHREC Recs 80/100") and its top picks you don't have become the buy list. Each list's answer is kept for a day. If EDHREC doesn't answer, the tab says so and uses Deckforge's own scoring
- Suggest from someone else's collection: import their ManaBox CSV on the Upgrade tab. It's kept on the device separately from yours (with its own card data), never mixed into your collection, decks or wishlist, and cards in their ManaBox decks are left out
- Deck finder speed: it checks four commanders at a time and shows results while it works. EDHREC's average decks are saved on your device for a week (two days when EDHREC has none), so a rescan only downloads new or stale ones; with a 300-commander collection that took a rescan from about 3 minutes to a few seconds in testing. Card lookups stay at Scryfall's limit of 2 requests a second
- Search the Deck finder by name, colour or archetype, with every word having to match ("golgari tokens"). Colours: "green" finds any commander with green, "mono red" only red, guild, shard and wedge names or letter codes ("Golgari", "Esper", "bg") exactly those colours, plus "colourless" and "three colour". Archetypes match EDHREC's themes and the words Deckforge links to them ("sacrifice" finds Aristocrats), and creature types ("elf"). Colour pips and your most common archetypes sit under the box as one-tap filters, results keep their overall rank, matching archetype chips are highlighted, and the box stays on screen while you scroll
- Build sheet for any commander: a build from your free cards, a pull list grouped by ManaBox binder, role gaps with the best fixes, how close you are to EDHREC's average deck (and what's left to buy), and ranked upgrades by price tier (under £2, £2–10, over £10), each paired with a weaker card to swap out
- Archetypes: each commander shows EDHREC's archetypes for it (Sacrifice, Reanimator, Elves…) with how many of your free cards suit each, the best fit starred. Choose one in the Deck finder, the build sheet or under the commander picker, and builds take your cards for it first (marked ✦ and listed first), with a "Your cards for…" list on the sheet
- Stand-ins until you upgrade: for every card you're short of in EDHREC's average deck, the free card you own that best does the same job (role, themes, creature type, cost, EDHREC's view), with a copyable stand-in decklist you can open in the builder
- Collection sorted into categories once it's uploaded: tiles for Commanders, Ramp, Card draw, Removal, Board wipes, Tutors, Creatures, Other spells, Lands and Game Changers, plus theme and tribe chips, each with counts and how many are free; tap any to filter
- Collection browser grouped by category, theme, colour, type, binder, rarity or mana value (or ungrouped), with search, type, free/held and colour filters, and values and a Commander support view scoring every commander you own on playables, ramp, draw, removal, wipes, synergy and EDHREC coverage
- Wishlist with Cardmarket links and a copy-to-Wants export
- All prices shown in pounds: Scryfall's Cardmarket trend (€), or TCGplayer ($) when there's no euro price, converted at the European Central Bank daily rate from Frankfurter

Everything is stored in your browser. Use **Copy backup** to move it between devices.

## Life counter

Press **Life counter** in the header (or long-press the installed app's icon on Android) for a Commander life counter, in `life.html`.

- 2 to 6 players, starting on 40, 30, 25, 20 or any total, with two seating plans for each player count. Lay the phone flat in portrait and each total faces the side its player sits on; any panel can be turned to face another way
- Tap the right side of a total to gain life and the left side to lose it; hold to change it by 10 at a time. A running +/− shows the change as you tap
- Commander damage from every opponent's commander (partners counted separately), taken off life as you go, with 21 from one commander marked as lethal
- Poison, commander tax (and partner tax), energy, experience and rad counters, plus the monarch and the initiative
- Each player's background is their commander's art from Scryfall (search any card, pick any printing's art, and add a partner or background for a split picture) or one of 12 colours, or any colour. The commanders of your ManaBox decks in Deckforge are one tap away, along with recently used ones
- Who goes first (random pick), a d20 roll for each player, a d6, d20 and coin flip, a history of every change, undo, and new game
- The screen is locked during a game so it doesn't flip when the phone moves: on Android the phone is asked to hold its upright position, and on any phone, if the screen turns anyway, the counter turns itself back so it stays fixed to the phone. Switch it off in the menu (**Screen locked** / **Screen turns with phone**). Editing a player isn't locked, so the keyboard comes up the right way
- Keeps the screen awake during a game, saves the game as you play so closing the app doesn't lose it, and works offline (commander art shows offline once it's been seen)

## Install as an app

Deckforge is an installable web app: it opens in its own window, starts offline (card lookups and EDHREC still need a connection), and updates itself whenever a new version is pushed here.

- **Windows or Mac (Chrome or Edge):** open the site and press **Install Deckforge** in the header, or the install icon at the right of the address bar.
- **Android (Chrome):** press **Install Deckforge**, or use the menu → **Add to Home screen**.
- **iPhone or iPad (Safari):** tap **Share** → **Add to Home Screen**.

On a computer the installed app shares its data with the website. On iPhone and iPad the home-screen app keeps its own storage, so import your ManaBox CSV in the app (or use Copy backup / Restore).

Live at https://paulmarsey.github.io/Deck-Forge/

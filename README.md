# Deckforge

Builds a Magic: The Gathering Commander deck from your ManaBox collection using only copies that aren't already in another deck, so nothing needs proxying.

- One ManaBox CSV (whole-collection export) drives everything: binder cards become your collection with their binder recorded, cards in ManaBox decks are kept out of new builds, cards on ManaBox lists go to the wishlist, and card data is looked up straight after. Your decks come only from the export: change them in ManaBox and import again
- Each deck's commander is detected (including partner pairs) and can be changed by hand; with the option on, deck commanders can lead or join new decks when they're worth it, and are labelled wherever they're used
- Live card data, images, prices and rulings from the Scryfall API
- Paste a Moxfield or Archidekt text export to see what to pull, what's locked in another deck, and what to buy
- EDHREC integration: inclusion % and synergy steer the builder, theme filters, missing staples to buy, and a ranking of which of your commanders you are best set up for
- Deck finder: checks every commander-legal card in your collection (optionally plus up to 80 popular ones you don't own) against EDHREC's average deck for it, and ranks them from the fewest cards to buy to the most. Only free copies count as owned, so cards in your other decks count as ones to buy
- Build sheet for any commander: a build from your free cards, a pull list grouped by ManaBox binder, role gaps with the best fixes, how close you are to EDHREC's average deck (and what's left to buy), and ranked upgrades by price tier (under £2, £2–10, over £10), each paired with a weaker card to swap out
- Collection browser (search, colour, type, free/held filters, value) and a Commander support view scoring every commander you own on playables, ramp, draw, removal, wipes, synergy and EDHREC coverage
- Wishlist with Cardmarket links and a copy-to-Wants export
- All prices shown in pounds: Scryfall's Cardmarket trend (€), or TCGplayer ($) when there's no euro price, converted at the European Central Bank daily rate from Frankfurter

Everything is stored in your browser. Use **Copy backup** to move it between devices.

Live at https://paulmarsey.github.io/Deck-Forge/

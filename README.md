# Supply Chain

A World of Warcraft addon for **WoW: Forever** that works out the cheapest way to
craft N of anything, and then walks you through doing it.

Working out the cheapest way to craft something is normally manual: run between
vendors, search the Auction House item by item, and do the arithmetic yourself to
decide, at every level of the reagent tree, whether to buy or craft. Supply
Chain removes that friction in three steps:

1. **The answer** — the cheapest full crafting chain for N of a recipe, with its cost.
2. **The shopping** — one Auction House price search (Get Latest Prices) for real listing prices, a shopping
   list of what to buy where, and assisted buying.
3. **The doing** — a task list (buy → mail to alt → alt crafts → mail back → craft)
   that resumes on whichever character logs in.

## Status

It runs in game (since 0.2): it records your characters, professions, recipes, vendors,
bags/bank, mail and crafts; prices through TSM, Auctionator, Auctioneer or its own data;
and shows the Supply Chain window (Chain, Task List and Shopping List tabs), Options,
a minimap button and this changelog on update.

Since 0.4 it also works the Auction House: **Get Latest Prices** for real listing prices
(the plans are then worked out again so the cheapest choice wins at every level, the
finished item included), capture of your own AH searches, **Buy next** with the price guard,
and the vendor **Buy all from this vendor** button with the same guard.

## Install

From a release package: copy the `SupplyChain` folder into
`World of Warcraft/<flavour>/Interface/AddOns/`. Release packages include the Ace3 libraries.

Optional: with **[ForeverDB](https://www.curseforge.com/wow/addons/forever-db)** installed,
Supply Chain also knows vendors you haven't visited yet: every WoW: Forever vendor, what they
sell and the base price. It is not a dependency, because it is large (about 100 MB of memory once
loaded). Supply Chain loads it the first time it needs prices, or uses it as it is if another
addon has loaded it already. Without it, only vendors you have visited are known. A vendor you
visit always replaces ForeverDB's price with what they charge you.

From a checkout of this repository (needs `git`):

```sh
make libs                                                     # Ace3 into ./Libs
make install WOW_ADDONS="/path/to/World of Warcraft/<flavour>/Interface/AddOns"
```

`make install` replaces `<WOW_ADDONS>/SupplyChain` with the addon files only.

## Usage

- Open a profession, then click the **Supply Chain** tab along its bottom, after its own tabs (or `/sc chain`): the **Supply Chain** window opens beside it on the Chain tab for
  the selected recipe (picking another recipe brings it back to the Chain tab). Opening or closing the profession window
  never opens or closes the Supply Chain window; if it is already open, it moves beside the profession window and keeps its tab. Click a Buy or Craft cost to choose it; hover a price to see where it comes from (which vendor, Get Latest Prices or your price addon) and how old it is; **Add Work Order** adds
  the chain as a work order, whose tasks are fixed from then on (only their progress changes).
  Drag the window anywhere; Options has "Reset window position".
- Task List: each line states its total ("Obtain 9 Wool Cloth", "Craft 3 …") with columns
  Character (who does it), Alts (your other characters' bags + bank; hover for each), In Bank (green when there is some to fetch), On Hand and Required.
  Click the Character of an Obtain or Craft line to choose someone else: any of your characters for an Obtain line
  (it moves to their Shopping List), and for a Craft line your characters who know the recipe (profession ticked in
  Options) or guildies set up for it (a craft given to a guildie can't be changed back from the Task List); the work
  order is worked out again around them (its Chain-tab Buy/Craft choices are kept). It can't be changed (hover it to
  see why) on another character's work order, once the line has started (for an Obtain line: some of its items
  mailed on or crafted with; items just sitting in the bags don't count), or when some of the work order's items are
  already on another character; the work order's own character always makes its final item.
  Under an open Obtain line, small lines say where the rest comes from: withdraw from the bank, then buy from which
  vendor or at the Auction House.
  Steps tick from your bags (not the bank), mail and crafts, and stay ticked once met; at a mailbox,
  **Mail** sends a mail step's items; at a merchant, the Shopping List's **Buy** buttons buy
  what is missing. Adding more combines into the same list. A plan leaves the list once its
  final item is made. **View Chain** beside a recipe under "Work Orders" opens it on the Chain tab
  at that quantity; **Craft N** crafts what is left of it in one click, once the profession
  window is open and your bags hold the reagents. A red line under a work order says what is short when materials its
  remaining crafts need have left the crafter's bags.
- The Shopping List covers only the character you are on (an empty one says who else has things to buy). At the Auction House, click an item's name or icon there to search it in the Auction House (in TSM's Auction House window too, on its Browse tab); **Get Latest Prices** at its top
  searches everything your plans use (and what other characters' work orders have this one buy); your plans switch between buying and
  crafting where the prices say so, and a note says what changed. **Buy next** buys the
  next item's missing count, one click per item; when the live price is more than the
  price guard (Options, default 5%) above the earlier price it asks: Buy anyway / Skip /
  Check again. Auction House prices that aren't exact prices from a price search in the last 15
  minutes show a `~` in front. What you buy at the Auction House (with Buy next or the game's own buy panel)
  is mailed to you: the list counts it as bought and marks it **In mailbox** until you take it from the mail
  (the Task List says to), then **Have**.
- At a merchant: **Buy all from this vendor** buys the next item they sell per click, and
  asks first if their price went up by more than the price guard.
- `/sc` — Task List · `/sc list` — Shopping List · `/sc chain` — Chain ·
  `/sc options` — Options · `/sc changelog` — changelog ·
  `/sc welcome` — the first-run Welcome window (shown at login until you have opened each of your professions; also a button in Options) ·
  `/sc clearah` — (debug) clear all saved Auction House data ·
  `/sc wipeall` — (debug) delete all saved data and reload (asks you to type `/sc wipeall confirm`).
  `/supplychain` and the old `/cc` work too.
- Minimap button: left-click opens/closes the window, right-click opens/closes Options, drag to move.
- Task alert: Supply Chain never opens its window by itself. Instead a pulsing Supply Chain icon appears just
  off the minimap's bottom-left corner when you log in with tasks waiting, or open a window where the Task List has
  something to do: a merchant or the Auction House selling what your Shopping List needs, a mailbox with mail to send
  or purchases to pick up, a bank holding items to take out, or a profession window with crafts ready. Hover it to see
  why; click it to open Supply Chain on the Task List (the Shopping List at the Auction House). Drag it anywhere you
  like; right-click puts it back by the minimap. It goes away once clicked, when the Supply Chain window opens, or when
  the window that raised it closes.
- Options opens in its own window beside the Supply Chain window (also the gear by its close button),
  so changes show there as you make them. Drag it elsewhere and it opens there from then on.
  The same options are under the game's AddOns settings as **Supply Chain**.

## Development

Requires `python3`, `curl` and a C compiler. Everything installs locally into `.lua/`
(no sudo).

```sh
make setup      # Lua 5.1 + LuaRocks + busted into ./.lua
make test       # compile-check every addon Lua file, then run the test suite (busted)
make check      # compile check only
make libs       # Ace3 into ./Libs (from GitHub)
make install WOW_ADDONS=/path/to/Interface/AddOns
make changelog  # regenerate Changelog.lua from CHANGELOG.md
```

- `Core/` is pure Lua 5.1 with no WoW API calls, so it can be tested out of game (a test
  enforces it). `Game/` (event capture), `UI/` (windows built from the game's own
  templates) and `Main.lua` (the AceAddon) need the game; `spec/ingame_spec.lua` drives
  them through a small fake client (`spec/wowmock.lua`) to catch errors and missing
  content before testing in game.
- `CHANGELOG.md` is the source of truth for the in-game changelog and the release notes;
  after editing it, run `make changelog`, which writes `Changelog.lua` and
  `RELEASE_NOTES.md` (the newest entry alone). A test fails if they disagree.
- Libraries (Ace3) are pulled in by the packager from `.pkgmeta` and are not committed.

## Releasing

Bump `## Version` in the TOC, add the CHANGELOG entry, commit, then push a tag. The tag
sets the release type: `v0.6.0-alpha1` → alpha, `v0.6.0-beta1` → beta, `v0.6.0` → release.

Local builds, exactly as a release ships them, are kept side by side in `.release/`. Each
holds `SupplyChain/` (a drop-in folder for `Interface/AddOns/`) and its zip. Both kinds
need `make libs` and a clean, committed tree, and a folder that exists is never rebuilt:

- **Test build**, whenever the addon is ready to test: bump the patch or minor version
  (TOC `## Version`, a CHANGELOG entry, `make changelog`), commit, then `make package` →
  `.release/<version>/`. Each test build gets a new version.
- **Release**: `make release TAG=v0.6.0-alpha1` checks the tag matches the TOC version,
  creates and pushes the tag, then mirrors what went to GitHub in `.release/<tag>/`.

- **CurseForge** packages the tag itself: the repository's webhook tells CurseForge about
  the push, and CurseForge builds the file from `.pkgmeta` (Ace3 externals,
  `RELEASE_NOTES.md` as the changelog). Nothing in this repository uploads to CurseForge.
- **GitHub**: `.github/workflows/release.yml` builds the same zip with the BigWigs packager
  and creates a GitHub release with it attached (alpha and beta tags as pre-releases).

## API probe (developers)

`debug/SupplyChain_Debug/` is a throwaway addon that records which WoW APIs
exist on WoW: Forever and what they return. It is never packaged. Copy the folder to
`Interface/AddOns/`, follow the steps at the top of `Probe.lua` (`/ccdebug all`,
`/ccdebug prof`, `/ccdebug merchant`, `/ccdebug ah 2589`, `/ccdebug bags`, then
`/reload`) and send back `WTF/Account/<ACCOUNT>/SavedVariables/SupplyChain_Debug.lua`.
If it shows as out of date, tick **Load out of date AddOns** in the AddOns list.

## Future TODO

- Other game versions: Retail, Classic Era, Mists/Cata Classic.
- Counting alts' inventories when planning (today only the current character's bags
  and bank count).

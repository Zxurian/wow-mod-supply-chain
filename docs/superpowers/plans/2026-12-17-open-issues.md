# Open Issues (#4–#15) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix or build every open GitHub issue (#4–#15), one task per issue in issue order, released together as 0.8.0.

**Architecture:** Same layering as before: pure logic in `Core/` (tested with busted, no WoW API), game glue in `Game/`, drawing in `UI/` (tested through the fake client in `spec/ingame_spec.lua` + `spec/wowmock.lua`). Each task adds its own bullet to the 0.8.0 CHANGELOG entry.

**Tech Stack:** Lua 5.1 (WoW: Forever, Mainline APIs, interface 16001), Ace3, busted.

**Spec:** the GitHub issues themselves (`gh issue view <n>`), plus the **Decisions** section below. Read the issue and that task's decisions before you start a task. Background: `docs/superpowers/specs/2026-12-11-cheapest-crafting-design.md`, `docs/superpowers/specs/2026-12-12-auction-house-design.md`.

## Global Constraints

- Core stays WoW-API-free (`spec/purity_spec.lua`); nothing periodic, only one-off `C_Timer.After` (`spec/schedule_spec.lua`).
- Blizzard frames are never changed (HookScript to watch, anchors only). Calling the AH search bar's own methods (Task 12) is the one exception, and that task says how.
- Money is integer copper; an unknown price is `nil`, never 0.
- Tooltips use `GameTooltip:SetOwner/SetText/AddLine/Show/Hide` only.
- Every task adds one bullet to the `## [0.8.0]` entry of `CHANGELOG.md`, then runs `make changelog` (`spec/versioning_spec.lua` checks `Changelog.lua` and `RELEASE_NOTES.md` match it).
- Every task ends with `make test` all green, and the README updated where it describes the changed behaviour.
- Commit messages follow the repo style: `feat(area): …` / `fix(area): …`, with `(#N)` for the issue and the `Co-Authored-By` trailer.

## Decisions

These are calls this plan makes where an issue leaves room. They are flagged for the reviewer: change one here before its task starts, not during it.

- **D1 (#5): bundled vendor data reverses an earlier decision.** The 2026-12-11 spec says "Vendor prices: learned only, nothing bundled (user decision)". Issue #5 asks for a database. Task 2 starts with a research step, and the bundle ships only if a source with clear redistribution terms is found. Seed data is a fallback: a vendor seen in game always wins over it.
- **D2 (#6):** the welcome window shows once per character, at login, while some crafting profession of that character hasn't been opened. "Don't show again" stops it for that character; `/sc welcome` and a button in Options open it whenever.
- **D3 (#7):** the source tooltip goes on the Chain tab's Buy and Craft cells and on the Cheapest Build List's Each/Total cells. "Stale" means older than one hour, the same as on the Shopping List.
- **D4 (#8):** the root cause found is that work orders are frozen when added and are re-solved only after an Auction House scan. A vendor visit that teaches a new or changed price for an item of this character's work orders now re-solves them too, the same way a scan does.
- **D5 (#10):** under each open Obtain line, small lines say where the rest comes from: "Withdraw N from the bank", then "Buy N from <vendor> (<zone>)" or "Buy N at the Auction House" (or "Buy N (no price yet)"). In Bank shows in green when it is above 0 on an open line. Alts are left to the Alts column.
- **D6 (#12, #11):** the panel heading "Profit" becomes "Cost"; its lines are **First level cost**, **Full chain cost**, **Saved by crafting**. The sell price leaves `Session.chain` and `Profit.compute` too, not just the screen.
- **D7 (#13):** the Shopping List (tab, auto-open at the AH and at merchants, Buy next, Buy all from this vendor) covers only the buy steps of the character you are logged in as. When that is nothing but another character has buys, the empty list says who.
- **D8 (#14):** the Character column is a click-to-choose link for Obtain and Craft lines; Mail and Waiting lines show their character as plain text. Craft candidates are your characters who know the recipe (and whose profession is ticked in Options), plus guildies set up for that profession in Options. Buy candidates are your own characters only (a guildie's bags can't be seen). Changing who does a line re-solves its work orders like a price change does, and is refused (with the reason as the tooltip) when the work order belongs to another character, when that line has already started, or when some of the work order's items are already on another character. Step text drops "(char)" / "on <char>" since the column shows it. The window gets 100 px wider (720 → 820) to fit the column.
- **D9 (#15):** with the AH open, clicking a Shopping List item's name or icon searches it in the Auction House's own search bar (exact name, in quotes). Without the AH open, the name is plain text as now.
- **D10 (#4):** the button reads **Get Latest Prices** (while running: "Getting prices 3/10…"). The user-facing word "scrape" goes everywhere it is shown: the no-price hints, chat lines and the guard's "Rescrape" button ("Check again"). `/sc clearah` and code names stay.

## Review Focus

- **A character with no saved snapshot** (an alt that hasn't logged in since install) must count as 0 in every new column and list, never error (Tasks 7 and 11 tests).
- **Renaming a character** (`DB.renameChar`) must carry the new `plan.buyers` values and `chars[k].opened` along with it (Task 11 and Task 3 tests).
- **A vendor visit while the AH-scan note is showing** must not repeat "X's plans were not re-priced — scrape on X" lines at the vendor (Task 5 test).
- **Opening professions while the window is on the Task List, then picking a different recipe by hand** must still switch to Chain (Task 6 test; the 0.5.1 behaviour stays).
- **Buying by hand in Blizzard's AH after a Shopping List search** must still work (no `ADDON_ACTION_BLOCKED`): checked in game, Task 12 step.

---

### Task 0: Branch, test environment and the 0.8.0 entry

**Files:**
- Modify: `SupplyChain.toc` (Version), `CHANGELOG.md`, `Changelog.lua`, `RELEASE_NOTES.md` (generated)

- [ ] **Step 1: Branch** from the current `plan-3-auction-house` head (it is ahead of `origin/master`): `git switch -c plan-4-open-issues`.
- [ ] **Step 2: Repair the local Lua tree.** `.lua/bin/busted` still points at the old checkout path (`/home/zxurian/wow-mod-cheapest-crafting`), so `make test` fails with "lua: not found". Run `rm -rf .lua && make setup`. Expected after: `make test` → `372 successes / 0 failures`.
- [ ] **Step 3:** Set `## Version: 0.8.0` in the TOC and add at the top of `CHANGELOG.md` an entry `## [0.8.0] - 2026-12-17` with no bullets yet; `make changelog`; `make test` → green (toc_spec checks the versions match).
- [ ] **Step 4: Commit** `chore: start 0.8.0`.

### Task 1 (#4): "Get Latest Prices" with a tooltip

**Files:**
- Modify: `UI/Kit.lua` (`Canvas:Button`), `UI/ShoppingList.lua` (`auctionBar`, `ahNote`), `UI/CraftChain.lua` (`MARKERS.noprice`), `Game/AuctionHouse.lua` (chat lines in `ScrapeList`), `README.md`
- Test: `spec/ingame_spec.lua` (the AH `scrape(w)` helper and every test that finds "Scrape Auction House" / "Rescrape")

**Interfaces:**
- Produces: `Canvas:Button(x, y, width, height, text, onClick, tooltip)`: `tooltip` (string|nil) is shown on hover, also while the button is disabled (`SetMotionScriptsWhileDisabled(true)`). Used again by Tasks 3 and 11.

Exact copy:
- Button `Get Latest Prices`; running `Getting prices <done>/<total>…`.
- Tooltip (one string, `\n` between lines): `Get Latest Prices` / `Searches the Auction House for every item in this character's work orders and saves what is listed, at what price.` / `Your work orders are then re-priced: anything now cheaper to buy than to craft (or the other way round) switches.` / `This is Supply Chain's own search. It does not run or read a TSM, Auctionator or Auctioneer scan.`
- No-price hint (Chain marker and Shopping List note): `no price — Get Latest Prices at the AH`.
- Chat: `Got the latest prices for <n> items.`; `Nothing to price: add a work order first.`
- Guard prompt: `<item>: <total> is <n>% above the earlier price of <baseline>`; its buttons `Buy anyway` / `Skip` / `Check again`.

- [ ] **Step 1: Failing tests:** rename the helper to click `Get Latest Prices`; new test `"Get Latest Prices says what it does on hover"`: run the button's `OnEnter` script, assert the mock tooltip text contains `Supply Chain's own search`. Existing guard test asserts the `Check again` button exists.
- [ ] **Step 2:** `make test` → those fail (button not found).
- [ ] **Step 3:** Implement the copy above. Extend `wowmock` GameTooltip to record text if it doesn't already (`world.tooltip`).
- [ ] **Step 4:** `make test` → green. `grep -rn -i '"[^"]*scrap' UI/ Game/` finds no user-facing string with "scrape" left.
- [ ] **Step 5:** CHANGELOG bullet: `**Scrape Auction House** is now **Get Latest Prices**, with a tooltip saying what it does (and that it is not a TSM/Auctionator scan).` `make changelog`. Commit `feat(ah): Get Latest Prices, with a tooltip (#4)`.

### Task 2 (#5): Vendor items known before the first visit

**Files:**
- Create: `Core/VendorSeed.lua` (generated data), `tools/gen_vendor_seed.lua`, `tools/vendor_items.txt` (curated item IDs, one per line with a `-- name` comment)
- Modify: `Core/Session.lua` (`Session.prices`), `Core/VendorDB.lua`, `SupplyChain.toc` (add `Core\VendorSeed.lua` before `Core\VendorDB.lua`), `Makefile` (`vendorseed` target), `UI/ShoppingList.lua` (`vendorNote`)
- Test: `spec/vendordb_spec.lua`, `spec/shoppinglist_spec.lua`, `spec/toc_spec.lua` (file list)

**Interfaces:**
- Produces: `ns.VendorSeed = { [itemID] = { price = copper, lot = n } }` (generated; no vendor, zone or faction).
- Produces: `VendorDB.withSeed(flat, seed) -> { [itemID] = vendorRecord }`: every flattened learned record kept as is; for items with none, `{ price, lot, vendor = nil, zone = nil, seed = true }`.
- `Session.prices` passes `VendorDB.withSeed(VendorDB.flatten(global.vendors, faction), ns.VendorSeed or {})`.

- [ ] **Step 1: Research (decision gate, D1).** Find a source for (a) which items vendors sell and (b) their price and lot size on this client. Candidates: the client's `ItemSparse` table (`BuyPrice`, `VendorStackCount`) from wago.tools for the Forever build in the spec (1.60.1.71346), for the prices; a hand-curated list of trade-supply reagents (threads, flux, vials, dyes, spices, salt, parchment, …) for the item IDs. Record source, licence/terms and the build in a comment at the top of `tools/vendor_items.txt`. **If no source with clear redistribution terms is found, stop and report back to the user instead of continuing this task**, and do Task 5's fix only.
- [ ] **Step 2: Failing tests** (vendordb_spec): `withSeed` keeps a learned record over a seed record for the same item; adds `{ price = 10, lot = 1, seed = true }` for an item only in the seed; empty seed returns the flat table unchanged. shoppinglist_spec: a seed-only item lands in the Vendor section with `row.vendor == nil`.
- [ ] **Step 3:** `make test` → fail.
- [ ] **Step 4:** Implement `withSeed`; `tools/gen_vendor_seed.lua <items.txt> <ItemSparse.csv> > Core/VendorSeed.lua` writes a sorted Lua table with a `-- GENERATED … Do not edit.` header; `make vendorseed` runs it. `vendorNote` shows `Any trade supplies vendor` when `row.vendor` is nil.
- [ ] **Step 5:** `make test` → green; `make check` → the generated file compiles.
- [ ] **Step 6:** CHANGELOG bullet: `Common vendor reagents (thread, flux, vials, …) are known as vendor items before you ever visit a vendor; a vendor you visit always replaces that with what they actually charge.` Commit `feat(vendor): bundled prices for common vendor reagents (#5)`.

### Task 3 (#6): Welcome window on first run

**Files:**
- Create: `Core/Welcome.lua`, `UI/Welcome.lua`
- Modify: `Core/Capture.lua` (`storeProfession`), `Game/Professions.lua` (pass the profession), `Core/DB.lua` (header comment: document `chars[k].opened` and `chars[k].welcomeDone`; `renameChar` already moves them, since they live inside `chars[k]`), `Core/OptionsTable.lua` (button), `UI/Options.lua` (pass `showWelcome`), `SupplyChain.toc`, `README.md`
- Test: `spec/welcome_spec.lua` (new), `spec/capture_spec.lua`, `spec/ingame_spec.lua`, `spec/optionstable_spec.lua`

**Interfaces:**
- `Capture.storeProfession(global, charKey, entries, linked, profession)`: when not linked and `profession` is given, sets `chars[charKey].opened[profession] = true` (creating `opened`).
- Produces: `Welcome.checklist(global, charKey) -> { { profession = name, opened = bool }, ... }` sorted by name: every profession in `chars[charKey].professions` that is in `Capture.CRAFTING`. `opened` is true when `chars[charKey].opened[name]`, or when any recipe with `recipes[id].profession == name` has `known[id][charKey]` (data recorded before 0.8.0).
- Produces: `Welcome.shouldShow(global, charKey) -> bool`: not `chars[charKey].welcomeDone` and some checklist entry is not opened.
- UI: `App:ShowWelcome()`; command `app.commands.welcome`; registered with `App:RegisterWindow` so ticks update as professions are opened; when it renders with every entry opened it sets `welcomeDone = true` and shows the "all set" line.

Exact copy: title `Welcome to Supply Chain`; body lines `Supply Chain works out the cheapest way to craft anything, then walks you through doing it.` / `1. Open each of your professions once, so Supply Chain can learn its recipes:` / (checklist: profession name, ticked when opened) / `2. Pick a recipe in a profession window: the Chain tab shows the cheapest way to make it.` / `3. Click Add Work Order, then follow the Task List (/sc). At the Auction House, Get Latest Prices gets exact prices.`; all-set line `All set: every profession on this character is recorded.`; no-profession line `This character has no crafting profession. Log in on your crafters and open their professions.`; buttons `Close`, `Don't show again`. Options button `Show welcome window`.

- [ ] **Step 1: Failing tests** (welcome_spec): Tailoring + Herbalism on the char → checklist is `{ { profession = "Tailoring", opened = false } }`; after `storeProfession(..., false, "Tailoring")` → opened; with only a `known` recipe of Tailoring for the char (pre-0.8.0 data) → opened; a linked window doesn't mark it; `shouldShow` false when `welcomeDone`, false when all opened, true otherwise; a char with no snapshot → `{}` and false. ingame_spec: fresh login with Tailoring learned shows the welcome frame after the 5 s login timer with `Tailoring` unticked; opening Tailoring ticks it and the all-set line appears; `/sc welcome` reopens it; "Don't show again" → not shown on the next login.
- [ ] **Step 2:** `make test` → fail.
- [ ] **Step 3:** Implement. The frame is a `Kit.Window` (`SupplyChainWelcome`, ~420×300, Escape closes); ticks drawn with `Canvas:Check` set disabled (not clickable). Show it from the existing 5 s login timer in `UI/TaskList.lua`'s enabler, or one of its own, when `Welcome.shouldShow`.
- [ ] **Step 4:** `make test` → green.
- [ ] **Step 5:** CHANGELOG bullet: `First run: a **Welcome** window says how to start and ticks off each of your professions as you open it (again with /sc welcome or from Options).` Commit `feat: welcome window with a profession checklist (#6)`.

### Task 4 (#7): Where a price comes from, on hover

**Files:**
- Modify: `Core/PriceService.lua`, `Core/ChainView.lua`, `UI/CraftChain.lua` (`costCell`, `drawBuildList`)
- Test: `spec/priceservice_spec.lua`, `spec/chainview_spec.lua`, `spec/ingame_spec.lua`

**Interfaces:**
- Produces: `PriceService:buySource(itemID, qty) -> { where = "vendor"|"ah"|nil, via = "vendor"|"seed"|"scrape"|"adapter"|nil, vendor, zone, ageSeconds, exact }`. `where` is `buyCost`'s; for a vendor `ageSeconds = now - seenAt` (nil for seed); for the AH `via = "adapter"` when `ahCost` would use the adapter, else `"scrape"` with `ageSeconds = now - scannedAt`; `exact = self:exactAH(itemID, qty)`.
- Produces: `ChainView.priceTip(info, adapterName, age) -> string`, where `age(seconds) -> string` is passed in (Kit.Age) and adapterName is `PriceSources.resolve(...)`. Lines:
  - vendor: `Vendor: <vendor>, <zone>` / `Price seen <age> ago`
  - seed: `Vendor: any trade supplies vendor` / `Price from Supply Chain's list (not seen in game yet)`
  - scrape: `Auction House: Get Latest Prices <age> ago` / exact → `Exact: from the listings`, else `Estimate: more than 15 minutes old, or fewer listed than needed`
  - adapter: `Auction House: <adapterName> market value` / `Estimate (no Get Latest Prices in the last 15 minutes)`
  - nil: `No price yet: Get Latest Prices at the AH, or visit a vendor who sells it`
  - a vendor or scrape age over 3600 s adds the line `Stale: over an hour old` (plain text: Core has no colours; the UI may colour it orange).
- Craft cell tip: `Craft: the cheapest way to make it, buying or crafting each reagent`.
- Choosable cells keep their action as the last line: `Click to buy this` / `Click to craft this`. Non-choosable cells become `c:Link(..., nil, tip, "RIGHT")`.

- [ ] **Step 1: Failing tests:** priceservice_spec: one test per `via` value with the fields above (seed via a `VendorDB.withSeed` record); chainview_spec: `priceTip` text for each case, including the stale line at 3601 s and not at 3600 s; ingame_spec `"hovering a Buy cost says where the price is from"`: hover the wool Buy cell with TSM loaded → tooltip contains `TradeSkillMaster market value` (or whatever `resolve` names it in the mock) and `Click to buy this`.
- [ ] **Step 2:** `make test` → fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `make test` → green.
- [ ] **Step 5:** CHANGELOG bullet: `Chain tab: hover a Buy or Craft cost (or a Cheapest Build List price) to see where it comes from — which vendor, Get Latest Prices or your price addon — and how old it is.` Commit `feat(chain): price source and age on hover (#7)`.

### Task 5 (#8): A vendor visit re-prices work orders

**Files:**
- Modify: `Core/VendorDB.lua` (`record`), `Game/Merchant.lua` (`capture`), `Game/AuctionHouse.lua` (`App:Replan`)
- Test: `spec/vendordb_spec.lua`, `spec/ingame_spec.lua`

**Interfaces:**
- `VendorDB.record(vendors, itemID, rec) -> changed (bool)`: true when this vendor had no record for the item, or its `price` or `lot` differ.
- `App:Replan(opts)`: `opts.atVendor = true` leaves out the "was not re-priced" and "<owner>'s plans were not re-priced" lines and doesn't set `ah.note`; the "Prices changed: …" line is said as now.
- `capture()` collects the changed item IDs; if any is in `App:ReachableItems()` and some plan is owned by `App.charKey`, it calls `App:Replan({ atVendor = true })` after recording.

- [ ] **Step 1: Reproduce first (systematic-debugging).** Failing ingame test `"a vendor selling bolts cheaper than crafting them switches the work order to buying them"`: chainWorld, add the shoulders work order (bolts are crafted: 3 wool × 50 < TSM 400), open a merchant selling Bolt of Woolen Cloth at 100 → Task List has an `Obtain 9 Bolt of Woolen Cloth` line and no `Craft … Bolt` line; the Shopping List's Vendor section lists the bolts; chat says `Prices changed: Bolt of Woolen Cloth is now cheaper to buy`. Also a regression guard that already passes: an AH-bought item a vendor sells for less moves to the Vendor section. Another for Review Focus: with a work order owned by another character also saved, the vendor visit's chat has no `were not re-priced` line. vendordb_spec: `record` returns true, then false for the same record, then true when the price changes.
- [ ] **Step 2:** `make test` → the switching test fails (plan stays frozen). If it passes, the bug is elsewhere: stop, check `debug/WTF/.../CheapestCrafting.lua` vendors against the issue, and report.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `make test` → green; a second visit to the same vendor says nothing (test).
- [ ] **Step 5:** CHANGELOG bullet: `Visiting a vendor who sells something your work orders use re-prices them: an item now cheaper from that vendor than crafted (or from the AH) switches, and the Shopping List says where to buy it.` Commit `fix(vendor): re-price work orders after a vendor visit (#8)`.

### Task 6 (#9): Opening professions keeps the open tab

**Files:**
- Modify: `UI/Window.lua` (`showWithProfessions`), `UI/CraftChain.lua` (the `CC_RECIPE_SELECTED` handler), `spec/wowmock.lua` (`GetTime`)
- Test: `spec/ingame_spec.lua`

**Interfaces:**
- `showWithProfessions`: switches to the Chain tab only when the window was hidden. When it was shown, it sets `Window.keepTabUntil = GetTime() + 1`.
- The `CC_RECIPE_SELECTED` handler switches to Chain only when `GetTime() >= (Window.keepTabUntil or 0)`: the recipe the profession window selects as it opens doesn't switch tabs; one you pick afterwards does.
- wowmock: `GetTime()` returns the world clock in seconds; `runTimers` advances it to each timer it fires (add the clock if the mock has none).

- [ ] **Step 1: Failing tests:** `"opening professions with the window open on the Task List keeps the Task List"`: login, `/sc` (Task List shown), open Tailoring with a different recipe selected, `runTimers` → tab is 2, frame shown. `"…then picking another recipe still switches to Chain"`: same, advance the clock 2 s, `selectRecipe(2964)` → tab 1. The existing 0.5.1 test and "opens beside the profession window" tests stay green.
- [ ] **Step 2:** `make test` → the first fails.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `make test` → green.
- [ ] **Step 5:** CHANGELOG bullet: `Opening a profession while the Supply Chain window is already open no longer switches it to the Chain tab (picking a recipe still does).` Commit `fix(window): keep the open tab when a profession window opens (#9)`.

### Task 7 (#10): Where each Obtain line's items come from

**Files:**
- Modify: `Core/Tasks.lua`, `UI/TaskList.lua`
- Test: `spec/tasks_spec.lua`, `spec/ingame_spec.lua`

**Interfaces:**
- Produces: `Tasks.sources(step, obs, where) -> { { kind = "bank", n }, { kind = "buy", n, source = "vendor"|"ah"|nil, vendor, zone } }` for an open buy step (empty for other kinds or when done). `bank.n = min(Tasks.inBank, quantity − progress)` (omitted when 0); `buy.n = Tasks.toBuy(step, obs)` (omitted when 0). `where = { source, vendor, zone }` comes from the UI: `s.ps:buyCost(itemID, buy.n)` and `s.ps:vendorUnit(itemID)`'s record.
- UI copy (GameFontHighlightSmall, grey, x = 54, 14 px per line, under the step's row): `Withdraw <n> from the bank`; `Buy <n> from <vendor> (<zone>)`; seed vendor → `Buy <n> from a trade supplies vendor`; AH → `Buy <n> at the Auction House`; none → `Buy <n> (no price yet)`.
- In Bank cell: `Kit.GREEN .. n .. "|r"` when n > 0 and the step is not done.

- [ ] **Step 1: Failing tests:** tasks_spec: Obtain 30, bags 5, bank 12, vendor where → `{ { kind = "bank", n = 12 }, { kind = "buy", n = 13, source = "vendor", vendor = "Bob", zone = "Elwynn" } }`; bank 40 → only `{ kind = "bank", n = 25 }`; done → `{}`; craft step → `{}`; empty obs (no snapshot) → only buy with n = 30. ingame_spec: an open Obtain line with 3 in the bank shows `Withdraw 3 from the bank` beneath it, and the In Bank text is green.
- [ ] **Step 2:** `make test` → fail.
- [ ] **Step 3:** Implement; the row height grows by 14 px per source line.
- [ ] **Step 4:** `make test` → green.
- [ ] **Step 5:** CHANGELOG bullet: `Task List: under each Obtain line, small lines say where the rest comes from (withdraw from the bank, buy from which vendor or at the AH); In Bank is green when there is some to fetch.` Commit `feat(tasks): say where each Obtain line's items come from (#10)`.

### Task 8 (#11): Clearer cost lines

**Files:**
- Modify: `UI/CraftChain.lua` (`pair`, `drawProfit`)
- Test: `spec/ingame_spec.lua`

**Interfaces:**
- `pair(c, label, value, opts)` gains `opts.tip`: the label is drawn with `c:Link(24, c.y, 300, label, nil, opts.tip)` when given.

Exact copy:
- `Base crafting cost` → `First level cost`, tip: `What it costs to craft this if you buy every reagent the recipe itself needs, crafting none of them.`
- `Full chain cost`, tip: `Walks the whole craft chain and, for every reagent at every level, takes the cheaper of buying it or crafting it, everything considered.`

- [ ] **Step 1: Failing test:** `"the cost lines explain themselves on hover"`: Chain tab text has `First level cost` and not `Base crafting cost`; hovering each label's link puts its tip in the tooltip.
- [ ] **Step 2:** `make test` → fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `make test` → green.
- [ ] **Step 5:** CHANGELOG bullet: `Chain tab: "Base crafting cost" is now **First level cost**; it and **Full chain cost** explain themselves on hover.` Commit `feat(chain): First level cost, and tooltips on the cost lines (#11)`.

### Task 9 (#12): No AH sell price or profit

**Files:**
- Modify: `Core/Profit.lua`, `Core/Session.lua` (`Session.chain`), `UI/CraftChain.lua` (`drawProfit`, header comment), `README.md` ("with cost and profit" → "with its cost")
- Test: `spec/profit_spec.lua`, `spec/session_spec.lua`, `spec/ingame_spec.lua`

**Interfaces:**
- `Profit.compute(marketRoot, recipe) -> { baseCost, fullChainCost, saved, quantityMade }` (no sell arguments or fields; keep the file and module name).
- `Session.chain` returns `{ result, profit, build, inventory, approx }` (no `sell`, no `ahUnit` call).
- The panel heading is `Cost` (D6).

- [ ] **Step 1: Failing tests:** profit_spec expects only the four fields (drop the sell/profit cases); ingame_spec: Chain tab text has no `AH sell price`, `AH sell total`, `Profit`, `after 5% AH cut`, and has the `Cost` heading.
- [ ] **Step 2:** `make test` → fail.
- [ ] **Step 3:** Implement; delete `AH_CUT_KEEP`.
- [ ] **Step 4:** `make test` → green; `grep -rn "sellTotal\|sellUnit\|\.sell\b" Core UI Game spec` → nothing.
- [ ] **Step 5:** CHANGELOG bullet: `Chain tab: the AH sell price, sell total and profit lines are gone; Supply Chain is about the supply chain and what a batch costs to make.` Commit `feat(chain): drop AH sell price and profit (#12)`.

### Task 10 (#13): The Shopping List belongs to the character you're on

**Files:**
- Modify: `Core/Session.lua` (`shopping`, `Session.compute`), `UI/ShoppingList.lua` (empty state)
- Test: `spec/session_spec.lua`, `spec/ingame_spec.lua`

**Interfaces:**
- `shopping(steps, obs, ps, now, charKey)` uses only buy steps with `s.char == charKey`.
- `Session.compute` result: `list` as now (this character's) plus `list.others = { { char, items } }`, sorted by char: other characters with open buy steps and how many distinct items they still need.
- Empty state, when `#list.others > 0`: `Nothing to buy on <you>. ` followed by `<char> has <n> items to buy.` per entry.
- Auto-open at the AH (`AUCTION_HOUSE_SHOW`) and at merchants (`sellsNeeded`) already read `list`, so they follow.

- [ ] **Step 1: Failing tests:** session_spec: two plans, owners Main and Alt, each buying wool → compute as Alt lists only Alt's wool row, `others = { { char = "Main", items = n } }`. ingame_spec `"opening the AH on an alt with no work orders doesn't open the Shopping List"`: add the work order on Main, log in as Alt, open the AH → frame not shown; `/sc list` shows `Main has`.
- [ ] **Step 2:** `make test` → fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `make test` → green (fix any older test that relied on another character's rows, keeping its intent).
- [ ] **Step 5:** CHANGELOG bullet: `The Shopping List shows only what the character you're on has to buy, so it no longer opens at the Auction House on an alt with nothing to buy there.` Commit `fix(shopping): only the current character's buys (#13)`.

### Task 11 (#14): Choose which character does a task

**Files:**
- Modify: `Core/Tasks.lua` (`generate`), `Core/Session.lua` (new `candidates`, `reassign`; replan's body split), `Core/DB.lua` (`renameChar`), `UI/TaskList.lua`, `UI/Window.lua` (`WIDTH` 820), `UI/Kit.lua` (new `Kit.Choose`), `spec/wowmock.lua` (`MenuUtil`), `README.md`
- Test: `spec/tasks_spec.lua`, `spec/session_spec.lua`, `spec/db_spec.lua`, `spec/ingame_spec.lua`

**Interfaces:**
- Plans may carry `plan.buyers = { [itemID] = charKey }`. `Tasks.generate` buys an item as `plan.buyers[item] or owner`: the step is `buy:<buyer>:<item>`, its delivery mails from the buyer, and `uses` is set only when the parent's crafter is the buyer.
- Produces: `Session.candidates(global, step, charKey) -> { charKey, ... }` sorted: buy → every key of `global.chars`; craft → `RecipeDB.ownedCrafters(global, step.recipeID, ctx, nil)` plus `RecipeDB.guildieCrafters(...)`; mail/await → `{}`.
- Produces: `Session.reassign(global, step, to, a) -> ok, reason`. For each plan in `step.plans`: refused with `"Log in as <owner> to change this"` if `plan.owner ~= a.charKey`; `"Already started"` if the step's progress > 0 or it is done; `"Some of this work order's items are already with other characters"` if `workElsewhere`. Otherwise: buy → `plan.buyers[step.itemID] = to`; craft → solve the plan's tree and set `plan.crafterChoices[node.path] = to` for every node with `recipeID == step.recipeID` and `crafter == step.char`; then rebuild and adopt the plan (below).
- Refactor inside Session: `rebuild(global, plan, a) -> scratch|nil` (today's replan body from `made` to the `rootBuy` re-freeze, copying `buyers` and `crafterChoices` into the scratch) and `adopt(global, plan, scratch)` (consume old obs, clear overrides/latched/stocked of changed steps, copy fields, `dropStaleOverrides`). `Session.replan` uses both, adopting only on a switch, with its report unchanged.
- `DB.renameChar` also renames values in `plan.buyers`.
- Produces: `Kit.Choose(anchor, title, options, current, onPick)`: with `MenuUtil.CreateContextMenu` present, a context menu with a title and one radio per option; otherwise `onPick` of the option after `current` (cycling, like the Chain tab's crafter cell).
- UI: column `Character` (heading grey like the others) at `c.width - 450`, 105 px wide; Obtain/Craft cells are links (`Kit.YELLOW` when you can change it) whose tip is `Click to choose who does this` or the refusal reason; Mail/Await cells plain text. Step text: `Obtain <n> <item>`, `Craft <n> <item>` (no character).

- [ ] **Step 1: Failing tests:** tasks_spec: a plan with `buyers = { [WOOL] = "Alt" }` → step `buy:Alt:<WOOL>` and a mail step `Alt>Main` for the wool. session_spec: candidates for the bolt craft step list only characters who know Bolt of Woolen Cloth (a char with Tailoring that doesn't know it is left out; a Mining char is left out); a guildie with Tailoring is listed; reassign of the craft step to Alt → the step becomes `craft:Alt:2964` with mail steps to and from Alt; reassign refused with each reason; replan reports unchanged (existing tests). db_spec: `renameChar` moves `buyers` values. ingame_spec: Task List shows a `Character` column; clicking the bolt craft cell with the mock `MenuUtil` lists the candidates; picking Alt updates the list.
- [ ] **Step 2:** `make test` → fail.
- [ ] **Step 3:** Implement, in this order: generate + buyers → candidates → rebuild/adopt refactor (replan tests green before going on) → reassign → renameChar → Kit.Choose → TaskList column and text → window width.
- [ ] **Step 4:** `make test` → green.
- [ ] **Step 5:** In game check (note the result in the PR): the context menu opens and picking works on WoW: Forever (`MenuUtil` exists there; if it doesn't, the cycling fallback is what runs).
- [ ] **Step 6:** CHANGELOG bullet: `Task List: a **Character** column says who does each line. Click it on an Obtain or Craft line to choose someone else: only characters who can do it are offered (for crafts, those who know the recipe), and the work order is worked out again around them.` Commit `feat(tasks): choose which character does a task (#14)`.

### Task 12 (#15): Search the AH from the Shopping List

**Files:**
- Modify: `Game/AuctionHouse.lua` (new `App:SearchAH`), `UI/ShoppingList.lua` (`itemRow`), `UI/Kit.lua` (`Canvas:Icon` optional `onClick`), `spec/wowmock.lua` (`AuctionHouseFrame.SearchBar` stub)
- Test: `spec/ingame_spec.lua`

**Interfaces:**
- Produces: `App:SearchAH(itemID)`: returns false unless `App.ah.open`. Name from `App:NameOf`; not loaded → says `<Item #id> isn't loaded yet: click again in a moment.` and returns false. If `AuctionHouseFrame.SearchBar` has `SetSearchText` and `StartSearch`: if `AuctionHouseFrame.SetDisplayMode` and `AuctionHouseFrameDisplayMode.Buy` exist, switch to Buy; then `SetSearchText('"' .. name .. '"')`, `StartSearch()`, all inside `pcall`; returns true. Otherwise says `Search the Auction House for <name>.` and returns false.
- `Canvas:Icon(x, y, size, itemID, onClick)`: optional click handler; hover still shows the item tooltip.
- `itemRow`, while `App.ah.open`: the name is `c:Link(40, y + 2, 230, title, fn, "Click to search the Auction House for this")` and the icon gets the same `fn`.

- [ ] **Step 1: Failing tests:** `"clicking an item on the Shopping List at the AH searches it there"`: AH world, click the Wool Cloth name link → mock search bar got `"Wool Cloth"` (with quotes) and `StartSearch` was called once; with the AH closed the name is not a link; an item without a loaded name says so in chat.
- [ ] **Step 2:** `make test` → fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `make test` → green.
- [ ] **Step 5: In game check:** at the AH, click a Shopping List item: the AH shows that item's results; then buy something by hand with Blizzard's own buttons: no "blocked" error. Note the result in the PR.
- [ ] **Step 6:** CHANGELOG bullet: `At the Auction House, click an item on the Shopping List to search for it there.` Commit `feat(shopping): click an item to search the Auction House for it (#15)`.

### Task 13: Release 0.8.0

- [ ] **Step 1:** Re-read the whole 0.8.0 CHANGELOG entry as a player would; README "Status" and "Usage" match the new wording (Get Latest Prices, Cost panel, Character column, welcome window).
- [ ] **Step 2:** `make changelog && make test` → green.
- [ ] **Step 3:** Commit `release: 0.8.0`; push the branch and open a PR to `master` whose description lists `Closes #4` … `Closes #15` (each issue the PR really closes; #5 only if Task 2 shipped).

# Changelog

All notable changes to Supply Chain (named Cheapest Crafting before 0.6.0). Newest first. Edit this file, then run
`make changelog` to regenerate `Changelog.lua` (the in-game changelog).

## [0.13.2] - 2026-12-30
### Install
- Loads in game again on WoW: Forever 1.60.1, the live version: the last release asked for 1.60.2 only, which is still on the PTR, so the game listed it as incompatible. Supply Chain now declares both 1.60.1 and 1.60.2, so it keeps loading when 1.60.2 goes live, and the CurseForge app installs it on either.

## [0.13.1] - 2026-12-30
### Install
- Marked for WoW: Forever 1.60.2 (interface 16002), so the CurseForge app installs it again. The last two releases were marked for 1.60.1, and the app refused them with "Mod is not supported by the application".

## [0.13.0] - 2026-12-26
### Craft Chain
- New **Purchase All** box beside "How many to make". Tick it before Add Work Order to buy every supply at the Auction House: items already in your bags or bank are not used, and crafted reagents you own are crafted again. Vendor items are bought from vendors as usual. The Chain tab's Cheapest Build List shows the work order as it would be with the box ticked.
### Task List
- A Purchase All work order says so in **Work Orders**, and its lines read "Buy" rather than "Obtain". Only what you buy counts toward them: items you already had in your bags, and anything in the bank, never tick them. The Shopping List lists the full amount to buy.

## [0.12.5] - 2026-12-24
### Vendors
- ForeverDB is now optional: Supply Chain no longer installs it, because it uses a lot of memory (about 100 MB once loaded). If you have it installed, Supply Chain still knows vendors you have never visited, from ForeverDB. Without it, Supply Chain knows only the vendors you have visited, and no longer mentions ForeverDB in chat.
- If another addon has already loaded ForeverDB, Supply Chain uses it as it is.

## [0.12.4] - 2026-12-24
### Craft Chain
- "How many to make" is now in the bottom bar, left of the Add Work Order button.

## [0.12.3] - 2026-12-24
### Task List
- The note under a work order is shorter: just "Cheaper to buy than to craft (by …)".

## [0.12.2] - 2026-12-24
### Task List
- The "Cheaper to buy than to craft" note is now under the work order itself in **Work Orders**, not under its Craft task line. Work orders of the same recipe add their savings together.

## [0.12.1] - 2026-12-24
### Task List
- When buying a work order's finished item would cost less than crafting it, a grey line under its Craft line says so and by how much ("Cheaper to buy than to craft (by …)"). The work order still crafts it. The note is worked out when you add the work order and again at every Get Latest Prices.

## [0.12.0] - 2026-12-24
### Vendors
- Supply Chain now knows every WoW: Forever vendor and what they sell, even ones you have never visited, from **ForeverDB** (installed with Supply Chain by the CurseForge app). An item a vendor sells is priced at the vendor's base price and listed under Vendor on the Shopping List, with the vendor's name and zone.
- When several vendors sell an item for the same price, the Shopping List names one in the zone you are in.
- A vendor you visit always replaces ForeverDB's price with what they actually charge you, reputation discount included.
- Hover a price from ForeverDB to see the vendor and their zone, and that you haven't visited them yet.
- Without ForeverDB, Supply Chain says so once in chat and knows only the vendors you have visited, as before.

## [0.11.7] - 2026-12-24
### Prices
- Get Latest Prices no longer turns a work order into buying the finished item when that is cheaper. The work order keeps crafting it, and the chat and the Shopping List note say how much less buying it would cost. Supply Chain finds the cheapest way to craft something, not the cheapest way to get it.
- Work orders that were switched to buying their finished item go back to crafting it at the next Get Latest Prices.
- On the Chain tab the product's Buy cost is still shown in green when it is cheaper, but Craft stays chosen. You can still click Buy there yourself.

## [0.11.6] - 2026-12-24
### Supply Chain window
- The Supply Chain tab on the profession window is back along its bottom, right after the profession window's own tabs, drawn like them, with Supply Chain's icon and the name **Supply Chain**. Click it to open or close the Supply Chain window. The side tab on the right edge is gone.

## [0.11.5] - 2026-12-21
### Task alert
- Drag the alert icon to put it wherever you like; it stays there. Right-click it to put it back by the minimap.

## [0.11.4] - 2026-12-21
### Task alert
- At the Auction House, clicking the alert icon opens Supply Chain on the Shopping List instead of the Task List.

## [0.11.3] - 2026-12-21
### Task alert
- The glow around the alert icon is bigger and brighter.

## [0.11.2] - 2026-12-21
### Task alert
- The alert icon is twice the size: just the Supply Chain icon in a circle, without the gold border, with a soft glow around it that pulses.

## [0.11.1] - 2026-12-21
### Shopping List
- Fixed an error on opening the mailbox ("bad argument #1 to 'min'") with Auction House purchases recorded by an earlier test build.

## [0.11.0] - 2026-12-21
### Task alert
- Supply Chain no longer opens its window by itself at a merchant, the Auction House or a mailbox. Instead a pulsing Supply Chain icon appears just off the minimap's bottom-left corner; click it to open Supply Chain on the Task List.
- The icon shows whenever you open a window where the Task List has something to do: a merchant or the Auction House selling what your Shopping List needs, a mailbox with mail to send or purchases to pick up, a bank holding items to take out, or a profession window with crafts ready. Hover it to see why.
- Logging in with tasks waiting shows the icon too (instead of the chat reminder).
- The icon goes away once clicked, when the Supply Chain window opens, or when the window that raised it closes.

## [0.10.7] - 2026-12-20
### Supply Chain window
- Fixed an error at login or reload ("Cannot assign script handler for 'onclick'") when making the side tab on the profession window.

## [0.10.6] - 2026-12-20
### Supply Chain window
- Fixed an error on opening the profession window alongside other addons that add their own side tab there (such as Craftonomics). Supply Chain's tab now sits under the profession window's side tabs without swapping places with theirs.
- The side tab uses the game's own side-tab look where the client has it.

## [0.10.5] - 2026-12-20
### Supply Chain window
- The Supply Chain side tab on the profession window is the same size as the profession window's own side tabs, spaced like them.

## [0.10.4] - 2026-12-20
### Supply Chain window
- The Supply Chain tab on the profession window is now a side tab on its right edge, under the profession window's own side tabs and drawn like them. It shows as picked while the Supply Chain window is open.
### Icon
- Supply Chain has a new icon (Chains of Woe), used everywhere: the profession window tab, the minimap button and the addon list.

## [0.10.3] - 2026-12-20
### Supply Chain window
- The **Supply Chain** button under the profession window is now a tab at the profession window's bottom right, like its own tabs, with Supply Chain's icon. It opens and closes the Supply Chain window on the Chain tab.
- The **Shopping List** button under the profession window is gone: use the window's Shopping List tab or `/sc list`.

## [0.10.2] - 2026-12-20
### Supply Chain window
- Opening or closing a profession no longer opens or closes the Supply Chain window. Open it with the new **Supply Chain** button under the profession window (beside **Shopping List**), the minimap button or `/sc chain`; it still sits beside an open profession window.

## [0.10.1] - 2026-12-20
### Shopping and the Auction House
- A purchase leaves **In mailbox** as soon as it's taken from the mail, even right after buying it.

## [0.10.0] - 2026-12-20
### Shopping and the Auction House
- What you buy at the Auction House (with **Buy next** or the game's own buy panel) counts as bought on the Shopping List right away, so it isn't bought twice — even after closing and reopening the Auction House. It shows **In mailbox** until you take it from the mail, then **Have**; the Task List says to take it from the mailbox.

## [0.9.9] - 2026-12-20
### Addon list
- Supply Chain is listed under **Professions** in the addon list (was **Crafting**).

## [0.9.8] - 2026-12-20
### Shopping and the Auction House
- Clicking an item on the Shopping List searches it in **TSM's** Auction House window too, when that's the one open (on its Browse tab; otherwise chat says to open it).

## [0.9.7] - 2026-12-20
### Debug
- `/sc wipeall` deletes all of Supply Chain's saved data — every character, plan, price and setting — and reloads the UI, as on a fresh install. It asks first: type `/sc wipeall confirm` to do it.

## [0.9.6] - 2026-12-20
### Options
- The Options window is a standard game window: close it with the **X** in its top-right corner (or Esc), like every other window. The Close button at the bottom is gone.

## [0.9.5] - 2026-12-20
### Options
- The Price source and TSM price dropdowns are wider, so their choices aren't cut off.

## [0.9.4] - 2026-12-20
### Supply Chain window
- The Options gear sits on a red square matching the close button of current clients (and still of older ones).

## [0.9.3] - 2026-12-20
### Supply Chain window
- The Options gear is the same size as the close button beside it.

## [0.9.2] - 2026-12-20
### Supply Chain window
- The Options gear's red square shows: it is now made from the close button's own image.

## [0.9.1] - 2026-12-20
### Supply Chain window
- The Options gear matches the close button: a yellow gear on the same red square.

## [0.9.0] - 2026-12-20
### Options
- Options opens in its **own window beside the Supply Chain window**, so you can see each change there as you make it. The gear, right-click on the minimap button and `/sc options` open and close it. Drag it elsewhere and it opens there from then on.
- The same options are still in the game's Options > AddOns > **Supply Chain**.

## [0.8.9] - 2026-12-20
### Supply Chain window
- The Options gear beside the close button really is visible now: it was drawn underneath the window's title bar.

## [0.8.8] - 2026-12-20
### Supply Chain window
- The Options gear beside the close button is now visible.

## [0.8.7] - 2026-12-20
### Supply Chain window
- A **gear** beside the close button (top right) opens the addon's Options.

## [0.8.6] - 2026-12-20
### Prices
- Hovering a price says where it comes from as **Price from: source (detail)**, e.g. *Price from: TSM (dbmarket)*, *Price from: Direct AH scan (2 minutes ago, exact from the listings)* or *Price from: Vendor (name, zone)*.

### Options
- **TSM price**: when TSM is your price source, choose which TSM value prices items that have no direct AH scan from the last 15 minutes (market value, lowest buyout, recent, historical or a region value). Default: market value (dbmarket).

## [0.8.5] - 2026-12-20
### Welcome window
- Closes by itself once every profession has been opened. It has only a **Close** button: closed early, it comes back at the next login until it's done.

## [0.8.4] - 2026-12-20
### Welcome window
- Lists **every** profession your character knows, gathering ones like Fishing and Skinning included. A profession is ticked once you open its window, even if it has no recipes.
- Ticks are green.

### Options
- **Skinning** and **Fishing** count as crafting professions: their recipes are recorded and can be used in a chain.

## [0.8.3] - 2026-12-20
### Welcome window
- The Welcome window only asks you to open each of your professions; the how-to steps are gone.

## [0.8.2] - 2026-12-20
### Welcome window
- The Welcome window stays on top of the Supply Chain window that opens with a profession.

## [0.8.1] - 2026-12-19
### Changelog
- This window is easier to read: changes are grouped by where they show up, with **highlighted** names and coloured bullets.

### Task List
- Changing who does a line keeps the Buy or Craft choices you made on the Chain tab.
- Hovering a craft line that offers guildies warns that a craft given to a guildie can't be changed back there.

### Shopping and the Auction House
- **Get Latest Prices** includes items another character's work order has handed to you to buy.
- If the Auction House search bar can't be filled in, chat says what to search for.

### Chain tab
- The tree and Cheapest Build List line up with the cost values on the right.

## [0.8.0] - 2026-12-17
### New
- A **Welcome** window on first run says how to start and ticks off each of your professions as you open it (open it again with `/sc welcome` or from Options).

### Chain tab
- Hover a Buy or Craft cost (or a Cheapest Build List price) to see where it comes from (which vendor, Get Latest Prices or your price addon) and how old it is.
- "Base crafting cost" is now **First level cost**; it and **Full chain cost** explain themselves on hover.
- The AH sell price, sell total and profit lines are gone; Supply Chain is about the supply chain and what a batch costs to make.
- Opening a profession while the Supply Chain window is already open no longer switches it to the Chain tab (picking a recipe still does).

### Task List
- A **Character** column says who does each line. Click it on an Obtain or Craft line to choose someone else: only characters who can do it are offered (for crafts, those who know the recipe), and the work order is worked out again around them.
- Under each Obtain line, small lines say where the rest comes from (withdraw from the bank, buy from which vendor or at the Auction House); In Bank is green when there is some to fetch.

### Shopping and the Auction House
- **Scrape Auction House** is now **Get Latest Prices**, with a tooltip saying what it does (and that it is not a TSM/Auctionator scan).
- Visiting a vendor who sells something your work orders use re-prices them: an item now cheaper from that vendor than crafted (or from the Auction House) switches, and the Shopping List says where to buy it.
- The Shopping List shows only what the character you're on has to buy, so it no longer opens at the Auction House on an alt with nothing to buy there.
- At the Auction House, click an item on the Shopping List to search for it there.

## [0.7.2] - 2026-12-13
- The in-game changelog (on login after an update, and the Changelog button in Settings) shows only the newest version's changes.

## [0.7.1] - 2026-12-13
- Release notes on GitHub and CurseForge list only what that release changed, not the whole changelog.

## [0.7.0] - 2026-12-13
- GitHub release downloads hold only the addon: the "Source code" zip no longer carries the developer files (tests, tools, docs).

## [0.6.0] - 2026-12-12
- Cheapest Crafting is now **Supply Chain**: it does more than find the cheapest craft. The slash command is `/sc` (or `/supplychain`); `/cc` still works.
- The addon list shows it under **Crafting**.
- Your saved data comes with you: copy `WTF/Account/<ACCOUNT>/SavedVariables/CheapestCrafting.lua` to `SupplyChain.lua` in the same folder before logging in, and Supply Chain takes it over.

## [0.5.2] - 2026-12-12
- Task List: a **Craft N** button beside each work order you craft yourself crafts what is left of it in one click. It is greyed (hover says why) until the profession window is open and your bags hold the reagents for every craft left.

## [0.5.1] - 2026-12-12
- Picking another recipe in the profession window switches the Cheapest Crafting window back to the Chain tab.

## [0.5.0] - 2026-12-12
- Task List: every line states its task's total: **Obtain N item** (was "Buy …" / "Take … from the bank", which counted down) or **Craft N item**; Mail and Waiting lines are unchanged.
- Task List: new columns **Alts**, **In Bank**, **On Hand**, **Required**. Alts adds up your other characters' bags and banks; hover it for each one.
- Task List: a line stays ticked once met, so crafting that uses up its items no longer unticks it.
- Task List: "Making" is now **Work Orders**. When a work order's crafter once had everything for its remaining crafts in the bags and some has since left, a red line under it says what is short.
- Chain tab: "Add to Task List" is now **Add Work Order**.

## [0.4.5] - 2026-12-12
- Task List: each recipe under "Making" has a **View Chain** button that opens the Chain tab on that recipe, at that quantity, with the Buy/Craft choices of that work order.

## [0.4.4] - 2026-12-12
- Chain: a line you already have in full, and the lines under it, no longer highlight Buy or Craft (no gold box, no green): you are doing neither. Both costs stay visible in grey and can still be clicked.

## [0.4.3] - 2026-12-12
- After a scrape, "Prices changed" is said once for all your plans (with the savings added up), not once per plan: adding the same recipe twice no longer repeats the note.

## [0.4.2] - 2026-12-12
- Debug: `/cc clearah` clears all saved Auction House data — every scraped or captured price, which items aren't commodities, and whether buying needs a confirm click.

## [0.4.1] - 2026-12-12
- Fixed an error when opening the window at the Auction House (and from the minimap while it was open): commodities are now told apart from gear by whether they stack, and by how the Auction House answers a search.
- Auction House buy prices show a `~` in front whenever they aren't exact prices from a scrape in the last 15 minutes (the Chain tab's Buy costs and Cheapest Build List, the Shopping List and its AH total). A scrape now counts as current for 15 minutes (it was an hour): for "Actual Prices", for beating the 3rd-party price source, and for Buy next.
- Nothing is added to the Auction House window any more: the Shopping List opens itself at the Auction House when there is something to buy there, and **Scrape Auction House** is at the top of the Shopping List.

## [0.4.0] - 2026-12-12
- Auction House: **Scrape Shopping List** (beside the Shopping List button on the Auction House, and at the top of the Shopping List there) searches every item of your plans — materials, crafted reagents and the products — one at a time, and the Shopping List shows "Actual Prices". Your own auctions are left out.
- After a scrape, your plans are worked out again with the new prices: wherever buying is now cheaper than crafting (or the other way round), the Task List switches, and a chat line and a note on the Shopping List say what changed and what it saves. Work already done is kept. Plans with items already on another character, and other characters' plans, are left as they are (the note says so).
- The finished item can be bought too: when buying it outright is cheaper than crafting it, the plan becomes "Buy N …" (the Chain tab offers Buy on the product line; profit still shows the full crafting chain).
- Searches you run yourself at the Auction House are kept as prices for items your recipes use.
- A recent scrape beats the 3rd-party price source (TSM, …) for an hour: real listings win. A scrape that found none listed means no Auction House price.
- **Buy next** on the Shopping List at the Auction House: each click buys the next item's missing count from the cheapest listings. If the price is more than the price guard above what was scraped, it asks first: Buy anyway / Skip / Rescrape. Items not listed at all are skipped; items that aren't commodities are listed as "Buy by hand". If the game won't let the addon confirm a purchase by itself, the button asks for a second click to confirm.
- Price guard default is now 5%.
- At a merchant: **Buy all from this vendor** buys the next list item they sell with each click; it and the per-item Buy buttons ask first when the vendor's price went up by more than the price guard since your last visit.

## [0.3.2] - 2026-12-12
- Chain: bought lines show what you already have ("4 (have 4)"), and reagents of items you already own read "not needed" instead of "(have)".

## [0.3.1] - 2026-12-12
- Adding a recipe again, or another recipe that uses the same materials, combines into one Task List; "Making" shows the total of each recipe, and steps that now need more are un-ticked.
- Buy steps say how many are still missing ("Buy 103 Fine Thread" when you have 49 of 152), and "Take N … from the bank" when it's all in the bank. They update however the items arrive (buying, trade, mail).
- At a merchant who sells something you still need, the window opens on the Shopping List with a "Buy N" button for each of those items.
- Chain: lines under a bought line read "not needed" instead of "(have)".

## [0.3.0] - 2026-12-12
- One Cheapest Crafting window with three tabs: Chain, Task List and Shopping List. It opens beside the profession window clear of its side tabs, and can be dragged anywhere (Options: "Reset window position").
- Minimap button: left-click opens/closes the window, right-click opens Options.
- Chain tab: the Use column is gone; click the Buy or Craft cost to choose it (a gold box marks the choice). "Raw materials" is now the Cheapest Build List table (need, have, to buy, where, each, total). "Add to Shopping List" is now "Add to Task List".
- Money shows g in gold, s in silver and c in copper everywhere.
- Task List no longer changes under you: a plan's tasks are fixed when you add it, so steps no longer disappear, change size or lose their ticks when you craft, mail, open a profession or log into another character.
- Steps wait for the steps before them (dimmed until ready), mail back always follows the craft, and craft steps read "Craft 24 Copper Bar on …" (no ×).
- Only items in your bags tick a step; items in the bank are shown as "N in bank".
- At a mailbox, a "Mail" button on your mail steps attaches the items from your bags and sends them.
- When the final item of a plan is made, the plan and all its steps leave the Task List.
- The Shopping List follows from the Task List's buy steps.

## [0.2.3] - 2026-12-12
- Characters are now known by their full First Last name, as WoW: Forever names them (realms are only rulesets there). Data saved under "Name-" or "Name-Realm" by earlier versions moves to the full name automatically at login.
- Adding a crafter in Options asks for "First Last"; mail typed to an alt's first name is matched when only one known character has it.

## [0.2.2] - 2026-12-12
- Fixed characters showing as "Name-" (no realm) in Options and elsewhere; data saved under the broken name is moved to the full Name-Realm automatically at login.

## [0.2.1] - 2026-12-12
- All windows now use the game's own window style (title bar, close button, scroll bar, tabs) instead of plain grey frames.
- Craft Chain: item icons, arrow buttons to expand and collapse, a table with Need / Buy / Craft / Use / Crafter columns, raw materials with icons, and a cleaner profit panel.
- "How many to make" updates as you type and has up/down arrows (mouse wheel works too).
- Shopping List and Task List rebuilt with icons; fixed the Shopping List opening empty.
- Minimap button sits on the minimap's edge; shift-click it for Options. Options open in the game's Settings panel.
- Mining is now a profession you can include, so smelting ore is compared with buying bars.

## [0.2.0] - 2026-12-11
- Craft Chain window beside the profession window: reagent tree with buy and craft costs (cheaper in green), per-line Buy/Craft and crafter choice, "How many to make", raw materials, leftovers and a profit panel; "Add to Shopping List".
- Shopping List window (Auction House, Vendor, Done; vendor lots and vendor name/zone; Estimated/Actual prices) with buttons on the profession window and the Auction House.
- Task List window and Craft Chain tab: buy, mail, craft and waiting steps across characters with automatic and manual ticking; remove plans; login reminder.
- Data capture: professions and every recipe of an opened profession, vendors (learned at merchants, faction-aware), bags and bank, mail sent and received, crafts.
- Price sources: TSM, Auctionator, Auctioneer or built-in, chosen in Options.
- Options (professions to include, non-owned crafters, price source, price guard, minimap button, changelog), minimap button, and this changelog on update.

## [0.1.0] - 2026-12-11
- Core calculations: AH listing costs, price service, reagent tree solver (buy vs craft, rounding to whole crafts, leftovers, loops, 12-level depth limit, inventory), profit after the 5% AH cut.
- Plans, combined planning across plans with shared inventory, shopping list sections and totals, task list generation and progress.
- Addon TOC, changelog pipeline and README.

local H = require("spec.helper")
local F = require("spec.fixtures")

local MODULES = { "Listings", "PriceService", "RecipeDB", "ChainSolver", "Profit", "Plans", "Planner",
                  "ShoppingList", "Tasks", "Obs", "DB", "VendorDB", "Session" }

describe("Session", function()
  local ns, g
  local function now() return 100 end

  before_each(function()
    ns = H.load(unpack(MODULES))
    local w = F.world()
    g = ns.DB.ensure({ recipes = w.db.recipes, known = w.db.known, chars = w.db.chars, items = w.db.items,
                       includedProfessions = w.ctx.includedProfessions, scrapes = w.scrapes })
    for id, rec in pairs(w.vendor) do ns.VendorDB.record(g.vendors, id, rec) end
  end)

  local function args(t)
    local a = { global = g, charKey = "Main-R", faction = "Alliance", inventory = {}, now = now }
    for k, v in pairs(t or {}) do a[k] = v end
    return a
  end

  it("context", function()
    g.guildies["Bob-R"] = { Tailoring = true }
    local ctx = ns.Session.context(g, "Main-R")
    assert.equal("Main-R", ctx.current)
    assert.equal(g.includedProfessions, ctx.includedProfessions); assert.equal(g.guildies, ctx.guildies)
  end)

  it("prices honours faction", function()
    assert.equal(10, (ns.Session.prices(g, "Alliance", nil, now):vendorUnit(2320)))
    assert.is_nil((ns.Session.prices(g, "Horde", nil, now):vendorUnit(2320)))
  end)

  it("prices adds ForeverDB's vendors, and a vendor seen in game still wins", function()
    local seed = { [4306] = { Ivy = { price = 40, lot = 1, vendor = "Ivy", zone = "Z", foreverDB = true } },
                   [2320] = { Cheap = { price = 1, lot = 1, vendor = "Cheap", faction = "Horde", foreverDB = true } } }
    local ps = ns.Session.prices(g, "Alliance", nil, now, seed)
    assert.equal(40, (ps:vendorUnit(4306)))
    assert.equal(10, (ps:vendorUnit(2320)))                   -- the Horde seed vendor doesn't serve Alliance
    assert.is_nil(g.vendors[4306])                            -- nothing is saved
  end)

  it("compute prices with the seed it is given", function()
    local seed = { [4306] = { Ivy = { price = 40, lot = 1, vendor = "Ivy", zone = "Z", foreverDB = true } } }
    assert.equal(40, (ns.Session.compute(args({ seed = seed })).ps:vendorUnit(4306)))
  end)

  it("prices uses the adapter", function()
    local ps = ns.Session.prices(g, "Alliance", function() return 7 end, now)
    assert.same({ 7, "adapter" }, { ps:ahUnit(2320) })
  end)

  it("compute builds the list, steps and pending counts", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    local s = ns.Session.compute(args())
    assert.equal(40, s.list.ahTotal); assert.equal(10, s.list.vendorSubtotal)
    assert.equal(4, #s.steps); assert.equal(4, s.pending)
    assert.is_table(s.obs.counts); assert.equal("Main-R", s.ctx.current); assert.is_table(s.byId)
    assert.equal(0, ns.Session.compute(args{ charKey = "Alt-R" }).pending)
  end)

  it("the list holds only the current character's buys, and says who else has some", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Alt-R", 0, args())
    local mine = ns.Session.compute(args{ charKey = "Alt-R" }).list
    local main = ns.Session.compute(args()).list
    assert.equal(#main.ah, #mine.ah); assert.equal(#main.vendor, #mine.vendor)
    assert.equal(main.ahTotal, mine.ahTotal)
    assert.equal(1, #mine.others); assert.equal("Main-R", mine.others[1].char)
    assert.is_true(mine.others[1].items > 0)
    local none = ns.Session.compute(args{ charKey = "Third-R" }).list
    assert.equal(0, #none.ah + #none.vendor)
    assert.same({ "Alt-R", "Main-R" }, { none.others[1].char, none.others[2].char })
  end)

  it("a step met once stays ticked after its items are used or moved", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Main-R"] = g.chars["Main-R"] or {}
    g.chars["Main-R"].counts = { [2320] = 1 }
    local s = ns.Session.compute(args())
    assert.is_true(ns.Tasks.isDone(s.byId["buy:Main-R:2320"], s.obs, g.overrides, s.latched))
    g.chars["Main-R"].counts = {}
    s = ns.Session.compute(args())
    assert.is_true(ns.Tasks.isDone(s.byId["buy:Main-R:2320"], s.obs, g.overrides, s.latched))
    assert.equal(3, s.pending)
  end)

  it("a new work order that adds to a met step un-ticks it", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Main-R"] = g.chars["Main-R"] or {}
    g.chars["Main-R"].counts = { [2320] = 1 }
    ns.Session.compute(args())
    g.chars["Main-R"].counts = {}
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    local s = ns.Session.compute(args())
    assert.is_false(ns.Tasks.isDone(s.byId["buy:Main-R:2320"], s.obs, g.overrides, s.latched))
  end)

  it("removing the last work order clears the latch", function()
    local plan = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Main-R"] = g.chars["Main-R"] or {}
    g.chars["Main-R"].counts = { [2320] = 1 }
    ns.Session.compute(args())
    ns.Session.removePlan(g, plan.id)
    assert.same({}, g.latched)
  end)

  it("compute lists shortages for open crafts whose materials went missing", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Main-R"] = g.chars["Main-R"] or {}
    g.chars["Main-R"].counts = { [2589] = 3, [2320] = 1 }
    local s = ns.Session.compute(args())
    assert.same({}, s.shortages)
    g.chars["Main-R"].counts = { [2589] = 1, [2320] = 1 }
    s = ns.Session.compute(args())
    assert.same({}, s.shortages)                          -- the bolts' linen was never all in the bags
    g.chars["Main-R"].counts = { [2589] = 4, [2320] = 1 }
    ns.Session.compute(args())
    g.chars["Main-R"].counts = { [2589] = 1, [2320] = 1 }
    s = ns.Session.compute(args())
    assert.equal(1, #s.shortages)
    assert.same({ 2589, 2, 1, 4 }, { s.shortages[1].itemID, s.shortages[1].remaining, s.shortages[1].have,
                                     s.shortages[1].need })
  end)

  it("compute with no plans is empty", function()
    local s = ns.Session.compute(args())
    assert.equal(0, #s.steps); assert.equal(0, s.pending); assert.equal(0, s.list.ahTotal)
  end)

  it("a plan's tasks are frozen when added: later inventory or another character can't change them", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    local before = ns.Session.compute(args())
    -- Bolts now in the bags (crafted for this plan) and logged in on an alt.
    local after = ns.Session.compute(args{ charKey = "Alt-R", inventory = { [2996] = 2 } })
    assert.equal(#before.steps, #after.steps)
    assert.equal(2, after.byId["craft:Main-R:2963"].crafts)
  end)

  it("freezing uses the owner's inventory, less what older plans set aside", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args{ inventory = { [2996] = 2 } })
    local first = ns.Session.compute(args())
    assert.is_nil(first.byId["craft:Main-R:2963"])          -- owned bolts used
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args{ inventory = { [2996] = 2 } })
    local both = ns.Session.compute(args())
    assert.equal(2, both.byId["craft:Main-R:2963"].crafts)   -- the bolts are spoken for
  end)

  it("a finished plan is removed with its tasks and uses up its observations", function()
    local a = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    local b = ns.Session.addPlan(g, 3840, 2, {}, {}, "Main-R", 0, args())
    ns.Obs.addCrafted(g.obs, "Main-R", 2963, 2)
    ns.Obs.addCrafted(g.obs, "Main-R", 3840, 1)
    local done = ns.Session.finishPlans(g)
    assert.equal(1, #done); assert.equal(a, done[1])
    assert.is_nil(g.store.plans[a.id]); assert.equal(b, g.store.plans[b.id])
    assert.is_nil(g.obs.crafted["Main-R"][3840]); assert.is_nil(g.obs.crafted["Main-R"][2963])
    assert.equal(0, #ns.Session.finishPlans(g))
    ns.Obs.addCrafted(g.obs, "Main-R", 3840, 2)
    assert.equal(1, #ns.Session.finishPlans(g))
    assert.is_nil(next(g.store.plans))
  end)

  it("chain marks AH buy prices that aren't from a scrape in the last 15 minutes", function()
    local fresh = ns.Session.chain(args{ recipeID = 3840, quantity = 1 })
    local function row(chain, id) for _, r in ipairs(chain.build.rows) do if r.itemID == id then return r end end end
    assert.is_false(row(fresh, 2589).approx); assert.is_false(row(fresh, 2320).approx)   -- scraped; vendor
    assert.is_false(fresh.build.approx); assert.is_false(fresh.approx(2996, 2))
    local old = ns.Session.chain(args{ recipeID = 3840, quantity = 1, now = function() return 901 end })
    assert.is_true(row(old, 2589).approx); assert.is_true(old.build.approx); assert.is_true(old.approx(2996, 2))
  end)

  it("a plan that buys its product finishes when bought", function()
    g.scrapes[4307] = { scannedAt = 0, listings = { { unitPrice = 40, quantity = 1000 } } }
    local p = ns.Session.addPlan(g, 3840, 3, { ["4307"] = "buy" }, {}, "Main-R", 0, args())
    assert.is_true(p.rootBuy); assert.equal("buy:Main-R:4307", p.rootStep)
    assert.equal(1, #p.steps); assert.equal("buy:Main-R:4307", p.steps[1].id)
    assert.equal(0, #ns.Session.finishPlans(g))
    g.chars["Main-R"].counts = { [4307] = 3 }
    local done = ns.Session.finishPlans(g)
    assert.equal(1, #done); assert.equal(p, done[1])
  end)

  it("adding to the list combines with what is there and un-ticks steps that now need more", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.overrides["buy:Main-R:2589"] = true
    g.overrides["other"] = true
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    assert.is_nil(g.overrides["buy:Main-R:2589"]); assert.is_true(g.overrides.other)
    local s = ns.Session.compute(args())
    assert.equal(8, s.byId["buy:Main-R:2589"].quantity); assert.equal(2, s.byId["craft:Main-R:3840"].crafts)
    assert.equal(4, #s.steps)
  end)

  it("a buy step's toBuy is what is missing (bags and bank count)", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Main-R"].counts = { [2589] = 1 }
    g.chars["Main-R"].bank = { [2589] = 2 }
    local s = ns.Session.compute(args())
    assert.equal(1, ns.Tasks.toBuy(s.byId["buy:Main-R:2589"], s.obs))
  end)

  it("removing a plan drops ticks of steps no plan has any more", function()
    local a = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.overrides["craft:Main-R:3840"] = true
    g.overrides["gone"] = true
    ns.Session.removePlan(g, a.id)
    assert.is_true(g.overrides["craft:Main-R:3840"]); assert.is_nil(g.overrides.gone)
  end)

  it("the shopping list is what the buy steps still need (bank counts as had)", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Main-R"].counts = { [2589] = 1 }
    g.chars["Main-R"].bank = { [2589] = 1 }
    local list = ns.Session.compute(args()).list
    local linen
    for _, row in ipairs(list.ah) do if row.itemID == 2589 then linen = row end end
    assert.equal(4, linen.need); assert.equal(2, linen.have); assert.equal(2, linen.toBuy)
  end)

  it("the shopping list counts Auction House purchases waiting in the mailbox as bought", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Main-R"].counts = { [2589] = 1 }
    g.chars["Main-R"].mailbox = { [2589] = 2 }
    local function linen(list)
      for _, section in ipairs({ list.ah, list.done }) do
        for _, row in ipairs(section) do if row.itemID == 2589 then return row, section end end
      end
    end
    local row, section = linen(ns.Session.compute(args()).list)
    assert.equal(4, row.need); assert.equal(1, row.have); assert.equal(2, row.bought); assert.equal(1, row.toBuy)
    g.chars["Main-R"].mailbox[2589] = 9
    local list = ns.Session.compute(args()).list
    row, section = linen(list)
    assert.equal(list.done, section); assert.equal(3, row.bought); assert.equal(0, row.toBuy)
  end)

  it("plans saved without tasks get them on the next compute", function()
    ns.Plans.add(g.store, 3840, 1, {}, {}, "Main-R", 0)
    assert.equal(4, #ns.Session.compute(args()).steps)
    assert.is_table(g.store.plans[1].steps)
  end)

  it("chain prices the cost panel", function()
    local c = ns.Session.chain(args{ recipeID = 3840, quantity = 1 })
    assert.equal(50, c.profit.fullChainCost)
    assert.is_nil(c.profit.profit)
    assert.is_table(c.result.market)
  end)

  it("chain profit uses the full chain (leftover reuse)", function()
    local c = ns.Session.chain(args{ recipeID = 9005, quantity = 1 })
    assert.equal(20, c.result.market.craftCost)
    assert.equal(10, c.profit.fullChainCost)
  end)

  it("chain lists what to buy with prices (the Cheapest Build List)", function()
    local c = ns.Session.chain(args{ recipeID = 3840, quantity = 1, inventory = { [2589] = 1 } })
    local rows = {}
    for _, r in ipairs(c.build.rows) do rows[r.itemID] = r end
    assert.equal(4, rows[2589].quantity); assert.equal(1, rows[2589].have); assert.equal(3, rows[2589].toBuy)
    assert.equal("vendor", rows[2320].source)
    assert.equal(rows[2589].cost + rows[2320].cost, c.build.total)
  end)

  it("chain profit ignores inventory", function()
    local c = ns.Session.chain(args{ recipeID = 3840, quantity = 1, inventory = { [2996] = 2 } })
    assert.equal(50, c.profit.fullChainCost); assert.equal(0, c.result.actual.children[1].crafts)
  end)

  it("adding the first plan clears observations made before it", function()
    ns.Obs.addCrafted(g.obs, "Main-R", 2963, 20)
    g.overrides["craft:Main-R:2963"] = true
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0)
    assert.same(ns.Obs.new(), g.obs); assert.same({}, g.overrides)
    assert.equal(1, g.store.plans[1].quantity)
    ns.Obs.addCrafted(g.obs, "Main-R", 2963, 2)
    ns.Session.addPlan(g, 3841, 1, {}, {}, "Main-R", 0)
    assert.equal(2, g.obs.crafted["Main-R"][2963])
  end)
end)


describe("Session.replan", function()
  local ns, g
  local function now() return 100 end
  local function scrape(unit) return { scannedAt = 0, listings = { { unitPrice = unit, quantity = 1000 } } } end

  before_each(function()
    ns = H.load(unpack(MODULES))
    local w = F.world()
    g = ns.DB.ensure({ recipes = w.db.recipes, known = w.db.known, chars = w.db.chars, items = w.db.items,
                       includedProfessions = w.ctx.includedProfessions, scrapes = w.scrapes })
    for id, rec in pairs(w.vendor) do ns.VendorDB.record(g.vendors, id, rec) end
  end)

  local function args(t)
    local a = { global = g, charKey = "Main-R", faction = "Alliance", inventory = {}, now = now }
    for k, v in pairs(t or {}) do a[k] = v end
    return a
  end
  local function ids(plan)
    local out = {}
    for _, s in ipairs(plan.steps) do out[s.id] = s end
    return out
  end

  it("switches a craft line to buy when that is now cheaper", function()
    local plan = ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    assert.is_table(ids(plan)["craft:Main-R:2963"])
    g.scrapes[2996] = scrape(15)
    local r = ns.Session.replan(g, args())
    assert.equal(1, #r.changed); assert.equal(plan, r.changed[1].plan)
    assert.same({ { itemID = 2996, to = "buy" } }, r.changed[1].switched)
    assert.equal(4 * 2 * (20 - 15), r.changed[1].saves)
    local s = ids(plan)
    assert.equal(8, s["buy:Main-R:2996"].quantity)
    assert.is_nil(s["craft:Main-R:2963"]); assert.is_nil(s["buy:Main-R:2589"])
  end)

  it("never switches the product to buy: notes it instead", function()
    local plan = ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    local steps = plan.steps
    g.scrapes[4307] = scrape(40)
    local r = ns.Session.replan(g, args())
    assert.same({}, r.changed); assert.equal(steps, plan.steps)
    assert.is_nil(plan.rootBuy); assert.equal("craft:Main-R:3840", plan.rootStep)
    assert.equal(1, #r.cheaperToBuy)
    assert.equal(plan, r.cheaperToBuy[1].plan); assert.equal(4307, r.cheaperToBuy[1].itemID)
    assert.equal(4 * 50 - 4 * 40, r.cheaperToBuy[1].saves)
    assert.equal(4 * 50 - 4 * 40, plan.buySaves)
    g.scrapes[4307] = scrape(60)                        -- crafting is cheaper again: the note goes
    ns.Session.replan(g, args())
    assert.is_nil(plan.buySaves)
  end)

  it("works out the buy saving when a work order is added", function()
    g.scrapes[4307] = scrape(40)
    local a = ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    assert.equal(40, a.buySaves); assert.is_nil(a.rootBuy)
    local b = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    assert.equal(10, b.buySaves)
  end)

  it("notes nothing when crafting the product is cheaper", function()
    ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    assert.same({}, ns.Session.replan(g, args()).cheaperToBuy)
  end)

  it("puts a plan that was buying its product back to crafting it", function()
    g.scrapes[4307] = scrape(40)
    local plan = ns.Session.addPlan(g, 3840, 4, { ["4307"] = "buy" }, {}, "Main-R", 0, args())
    assert.is_true(plan.rootBuy)
    local r = ns.Session.replan(g, args())
    assert.equal(1, #r.changed); assert.same({}, r.changed[1].switched)
    assert.is_nil(plan.rootBuy); assert.equal("craft:Main-R:3840", plan.rootStep)
    assert.equal(1, #r.cheaperToBuy)
  end)

  it("leaves a plan alone when nothing switches", function()
    local plan = ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    local steps = plan.steps
    g.scrapes[2589] = scrape(11)
    local r = ns.Session.replan(g, args())
    assert.same({}, r.changed); assert.equal(steps, plan.steps)
  end)

  it("ignores earlier per-line choices: cheapest wins", function()
    local plan = ns.Session.addPlan(g, 3840, 1, { ["4307/2996"] = "buy" }, {}, "Main-R", 0, args())
    assert.is_table(ids(plan)["buy:Main-R:2996"])
    local r = ns.Session.replan(g, args())
    assert.same({ { itemID = 2996, to = "craft" } }, r.changed[1].switched)
    assert.same({}, plan.choices)
  end)

  it("keeps crafted products out of the remaining quantity", function()
    local plan = ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    ns.Obs.addCrafted(g.obs, "Main-R", 3840, 1)
    g.scrapes[2996] = scrape(15)
    ns.Session.replan(g, args())
    assert.equal(3, plan.quantity); assert.equal(3, plan.rootCrafts)
    assert.equal(3, ids(plan)["craft:Main-R:3840"].crafts)
    assert.equal(6, ids(plan)["buy:Main-R:2996"].quantity)
    assert.is_nil(g.obs.crafted["Main-R"][3840])
  end)

  it("does not count old crafts toward new steps", function()
    local plan = ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    ns.Obs.addCrafted(g.obs, "Main-R", 2963, 2)          -- 2 bolts made, in the bags
    g.chars["Main-R"].counts = { [2996] = 2 }
    g.scrapes[2996] = scrape(15)
    ns.Session.replan(g, args{ inventory = { [2996] = 2 } })
    assert.is_nil(g.obs.crafted["Main-R"][2963])
    local step = ids(plan)["buy:Main-R:2996"]
    assert.equal(2, (ns.Tasks.progress(step, ns.Obs.forTasks(g))))
    assert.equal(6, ns.Tasks.toBuy(step, ns.Obs.forTasks(g)))
  end)

  it("skips plans with work on other characters", function()
    local plan = ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    table.insert(plan.steps, { id = "mail:Main-R>Alt-R:2996", kind = "mail", char = "Main-R", from = "Main-R",
                               to = "Alt-R", itemID = 2996, quantity = 2, depth = 1, phase = 1, plans = {}, after = {} })
    ns.Obs.addSent(g.obs, "Main-R", "Alt-R", 2996, 1)
    local steps = plan.steps
    g.scrapes[2996] = scrape(15)
    local r = ns.Session.replan(g, args())
    assert.same({}, r.changed); assert.equal(plan, r.elsewhere[1]); assert.equal(steps, plan.steps)
  end)

  it("names other characters' plans and leaves them alone", function()
    local plan = ns.Session.addPlan(g, 3840, 4, {}, {}, "Alt-R", 0, args{ charKey = "Alt-R" })
    local steps = plan.steps
    g.scrapes[2996] = scrape(15)
    local r = ns.Session.replan(g, args())
    assert.same({}, r.changed); assert.same({ "Alt-R" }, r.others); assert.equal(steps, plan.steps)
  end)

  it("keeps manual ticks on unchanged steps only", function()
    ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    g.overrides["buy:Main-R:2320"] = true
    g.overrides["buy:Main-R:2589"] = true
    g.overrides["craft:Main-R:3840"] = true
    ns.Obs.addCrafted(g.obs, "Main-R", 3840, 1)            -- gloves step now needs 3, not 4
    g.scrapes[2996] = scrape(15)
    ns.Session.replan(g, args())
    assert.is_nil(g.overrides["buy:Main-R:2589"]); assert.is_nil(g.overrides["craft:Main-R:3840"])
    assert.is_nil(g.overrides["buy:Main-R:2320"])           -- 3 thread now, not 4
  end)

  it("keeps a manual tick whose step is unchanged", function()
    ns.Session.addPlan(g, 3840, 4, {}, {}, "Main-R", 0, args())
    g.overrides["buy:Main-R:2320"] = true
    g.scrapes[2996] = scrape(15)
    ns.Session.replan(g, args())
    assert.is_true(g.overrides["buy:Main-R:2320"])
  end)
end)

describe("Session.candidates and reassign", function()
  local ns, g
  local function now() return 100 end
  local function scrape(unit) return { scannedAt = 0, listings = { { unitPrice = unit, quantity = 1000 } } } end

  before_each(function()
    ns = H.load(unpack(MODULES))
    local w = F.world()
    g = ns.DB.ensure({ recipes = w.db.recipes, known = w.db.known, chars = w.db.chars, items = w.db.items,
                       includedProfessions = w.ctx.includedProfessions, scrapes = w.scrapes })
    for id, rec in pairs(w.vendor) do ns.VendorDB.record(g.vendors, id, rec) end
    g.chars["Miner-R"] = { professions = { Mining = { skill = 100 } } }
  end)

  local function args(t)
    local a = { charKey = "Main-R", faction = "Alliance", inventory = {}, now = now }
    for k, v in pairs(t or {}) do a[k] = v end
    return a
  end
  local function step(id)
    local a = args(); a.global = g
    return ns.Session.compute(a).byId[id]
  end
  local function ids(plan)
    local out = {}
    for _, s in ipairs(plan.steps) do out[s.id] = s end
    return out
  end

  it("buy candidates are every one of your characters", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.guildies["Bob-R"] = { Tailoring = true }
    assert.same({ "Alt-R", "Main-R", "Miner-R" }, ns.Session.candidates(g, step("buy:Main-R:2589"), "Main-R"))
  end)

  it("craft candidates are characters who know the recipe, then guildies with the profession", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    local craft = step("craft:Main-R:2963")
    assert.same({ "Main-R" }, ns.Session.candidates(g, craft, "Main-R"))   -- Alt has Tailoring but not the recipe
    g.known[2963]["Alt-R"] = true
    g.guildies["Bob-R"] = { Tailoring = true }
    g.guildies["Dig-R"] = { Mining = true }
    assert.same({ "Alt-R", "Main-R", "Bob-R" }, ns.Session.candidates(g, craft, "Main-R"))
  end)

  it("mail and await lines have no candidates", function()
    g.known[2963] = { ["Alt-R"] = true }
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    assert.same({}, ns.Session.candidates(g, step("mail:Main-R>Alt-R:2589"), "Main-R"))
  end)

  it("reassigning a craft routes it through the new crafter", function()
    g.known[2963]["Alt-R"] = true
    local plan = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    assert.is_table(ids(plan)["craft:Main-R:2963"])
    assert.is_true(ns.Session.reassign(g, step("craft:Main-R:2963"), "Alt-R", args()))
    local s = ids(plan)
    assert.is_nil(s["craft:Main-R:2963"])
    assert.equal(2, s["craft:Alt-R:2963"].crafts)
    assert.equal(4, s["mail:Main-R>Alt-R:2589"].quantity)
    assert.equal(2, s["mail:Alt-R>Main-R:2996"].quantity)
    assert.equal("Alt-R", plan.crafterChoices["4307/2996"])
    assert.is_table(step("craft:Alt-R:2963"))
  end)

  it("keeps the work order's Chain choices when a line is reassigned", function()
    local plan = ns.Session.addPlan(g, 3840, 1, { ["4307/2996"] = "buy" }, {}, "Main-R", 0, args())
    assert.is_table(ids(plan)["buy:Main-R:2996"])
    assert.is_true(ns.Session.reassign(g, step("buy:Main-R:2320"), "Alt-R", args()))
    local s = ids(plan)
    assert.is_table(s["buy:Alt-R:2320"])
    assert.equal(2, s["buy:Main-R:2996"].quantity)   -- still bought, though crafting is cheaper
    assert.is_nil(s["craft:Main-R:2963"])
    assert.same({ ["4307/2996"] = "buy" }, plan.choices)
  end)

  it("reassigns a craft line that is there because of a Chain choice", function()
    g.known[2963]["Alt-R"] = true
    g.scrapes[2996] = scrape(5)                         -- buying the bolts is cheaper
    local plan = ns.Session.addPlan(g, 3840, 1, { ["4307/2996"] = "craft" }, {}, "Main-R", 0, args())
    assert.is_table(ids(plan)["craft:Main-R:2963"])
    assert.is_true(ns.Session.reassign(g, step("craft:Main-R:2963"), "Alt-R", args()))
    local s = ids(plan)
    assert.is_nil(s["craft:Main-R:2963"])
    assert.equal(2, s["craft:Alt-R:2963"].crafts)
    assert.equal("Alt-R", plan.crafterChoices["4307/2996"])
    assert.same({ ["4307/2996"] = "craft" }, plan.choices)
  end)

  it("reassigning a buy moves it to the new buyer's Shopping List", function()
    local plan = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    assert.is_true(ns.Session.reassign(g, step("buy:Main-R:2589"), "Alt-R", args()))
    assert.same({ [2589] = "Alt-R" }, plan.buyers)
    local s = ids(plan)
    assert.is_nil(s["buy:Main-R:2589"]); assert.equal(4, s["buy:Alt-R:2589"].quantity)
    assert.equal(4, s["mail:Alt-R>Main-R:2589"].quantity)
    local a = args{ charKey = "Alt-R" }; a.global = g
    local list = ns.Session.compute(a).list
    assert.equal(1, #list.ah); assert.equal(2589, list.ah[1].itemID)
    -- A later re-pricing keeps the buyer.
    g.scrapes[2589] = scrape(11)
    ns.Session.replan(g, args())
    assert.is_table(ids(plan)["buy:Alt-R:2589"])
  end)

  it("drops manual ticks of the steps that changed", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.overrides["buy:Main-R:2320"] = false
    ns.Session.reassign(g, step("buy:Main-R:2320"), "Alt-R", args())
    assert.is_nil(g.overrides["buy:Main-R:2320"])
  end)

  it("is refused on another character's work order", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    local ok, why = ns.Session.reassign(g, step("buy:Main-R:2589"), "Alt-R", args{ charKey = "Alt-R" })
    assert.is_false(ok); assert.equal("Log in as Main-R to change this", why)
    assert.same({ false, "Log in as Main-R to change this" },
                { ns.Session.canReassign(g, step("buy:Main-R:2589"), "Alt-R") })
  end)

  it("an Obtain line whose items are only in the bags can still be reassigned", function()
    local plan = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Main-R"].counts = { [2589] = 1 }
    assert.is_true(ns.Session.reassign(g, step("buy:Main-R:2589"), "Alt-R", args()))
    assert.is_table(ids(plan)["buy:Alt-R:2589"])
  end)

  it("moving a buy to an alt who holds some leaves the work order changeable and re-priceable", function()
    local plan = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.chars["Alt-R"].counts = { [2589] = 2 }
    assert.is_true(ns.Session.reassign(g, step("buy:Main-R:2589"), "Alt-R", args()))
    assert.is_true(ns.Session.canReassign(g, step("buy:Main-R:2320"), "Main-R"))
    g.scrapes[2996] = scrape(15)
    local r = ns.Session.replan(g, args())
    assert.same({}, r.elsewhere); assert.equal(1, #r.changed)
    g.scrapes[2996] = scrape(30)
    ns.Session.replan(g, args())
    assert.is_table(ids(plan)["buy:Alt-R:2589"])
    assert.is_true(ns.Session.reassign(g, step("buy:Alt-R:2589"), "Main-R", args()))
    assert.is_table(ids(plan)["buy:Main-R:2589"]); assert.is_nil(ids(plan)["buy:Alt-R:2589"])
  end)

  it("is refused when the line's items were already mailed on", function()
    g.known[2963] = { ["Alt-R"] = true }
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    ns.Obs.addSent(g.obs, "Main-R", "Alt-R", 2589, 1)
    assert.same({ false, "Already started" }, { ns.Session.reassign(g, step("buy:Main-R:2589"), "Third-R", args()) })
  end)

  it("leaves no new choice behind when nothing is left to work out", function()
    local plan = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    g.known[2963]["Alt-R"] = true
    local craft = step("craft:Main-R:2963")
    local buy = step("buy:Main-R:2320")
    ns.Obs.addCrafted(g.obs, "Main-R", 3840, 1)               -- the product is made
    assert.is_true(ns.Session.reassign(g, craft, "Alt-R", args()))
    assert.is_nil(plan.crafterChoices["4307/2996"])
    ns.Session.reassign(g, buy, "Alt-R", args())
    assert.is_nil(plan.buyers)
  end)

  it("is refused once the line has started or is ticked", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    ns.Obs.addCrafted(g.obs, "Main-R", 2963, 1)              -- linen used in a bolt
    local ok, why = ns.Session.reassign(g, step("buy:Main-R:2589"), "Alt-R", args())
    assert.is_false(ok); assert.equal("Already started", why)
    g.overrides["buy:Main-R:2320"] = true
    assert.same({ false, "Already started" }, { ns.Session.reassign(g, step("buy:Main-R:2320"), "Alt-R", args()) })
    ns.Obs.addCrafted(g.obs, "Main-R", 2963, 1)
    assert.same({ false, "Already started" }, { ns.Session.reassign(g, step("craft:Main-R:2963"), "Alt-R", args()) })
  end)

  it("is refused on the work order's final craft", function()
    g.known[3840]["Alt-R"] = true
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    assert.same({ false, "The work order's own character makes the final item" },
                { ns.Session.reassign(g, step("craft:Main-R:3840"), "Alt-R", args()) })
  end)

  it("a product bought by another character is done once mailed to the owner", function()
    g.scrapes[4307] = scrape(40)
    local plan = ns.Session.addPlan(g, 3840, 2, { ["4307"] = "buy" }, {}, "Main-R", 0, args())
    assert.is_true(plan.rootBuy)
    assert.is_true(ns.Session.reassign(g, step("buy:Main-R:4307"), "Alt-R", args()))
    assert.equal("mail:Alt-R>Main-R:4307", plan.rootStep)
    g.chars["Alt-R"].counts = { [4307] = 2 }
    assert.equal(0, #ns.Session.finishPlans(g))
    ns.Obs.addSent(g.obs, "Alt-R", "Main-R", 4307, 2)
    assert.equal(1, #ns.Session.finishPlans(g))
  end)

  it("is refused when some of the work order's items are on another character", function()
    g.known[2963] = { ["Alt-R"] = true }
    local plan = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    ns.Obs.addSent(g.obs, "Main-R", "Alt-R", 2589, 1)
    local ok, why = ns.Session.reassign(g, step("buy:Main-R:2320"), "Alt-R", args())
    assert.is_false(ok); assert.equal("Some of this work order's items are already with other characters", why)
    assert.is_nil(plan.buyers)
  end)
end)

describe("Purchase All work orders", function()
  local ns, g
  local function now() return 100 end

  before_each(function()
    ns = H.load(unpack(MODULES))
    local w = F.world()
    g = ns.DB.ensure({ recipes = w.db.recipes, known = w.db.known, chars = w.db.chars, items = w.db.items,
                       includedProfessions = w.ctx.includedProfessions, scrapes = w.scrapes })
    for id, rec in pairs(w.vendor) do ns.VendorDB.record(g.vendors, id, rec) end
  end)

  local function args(t)
    local a = { global = g, charKey = "Main-R", faction = "Alliance", inventory = {}, now = now }
    for k, v in pairs(t or {}) do a[k] = v end
    return a
  end
  local function bags(t) return function(itemID) return t[itemID] or 0 end end
  local function row(list, itemID)
    for _, section in ipairs({ list.ah, list.vendor, list.done }) do
      for _, r in ipairs(section) do if r.itemID == itemID then return r, section end end
    end
  end

  it("crafts what is owned again and buys every Auction House supply; vendor items stay as usual", function()
    local inv = { [2996] = 2, [2589] = 4, [2320] = 1 }
    local p = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args{ inventory = inv, bags = bags(inv) }, true)
    assert.is_true(p.purchaseAll)
    local s = ns.Session.compute(args())
    assert.equal(2, s.byId["craft:Main-R:2963"].crafts)             -- owned bolts not used
    local linen = s.byId["buy:Main-R:2589:all"]
    assert.is_true(linen.purchaseAll); assert.equal(4, linen.baseline); assert.equal(4, linen.quantity)
    assert.is_nil(s.byId["buy:Main-R:2589"])
    assert.is_nil(s.byId["buy:Main-R:2320:all"]); assert.is_table(s.byId["buy:Main-R:2320"])
  end)

  it("bags and bank don't count toward its buys: only what is bought does", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args{ bags = bags({ [2589] = 3 }) }, true)
    g.chars["Main-R"].counts = { [2589] = 3 }
    g.chars["Main-R"].bank = { [2589] = 9 }
    local s = ns.Session.compute(args())
    local step = s.byId["buy:Main-R:2589:all"]
    assert.equal(0, (ns.Tasks.progress(step, s.obs))); assert.equal(4, ns.Tasks.toBuy(step, s.obs))
    assert.same({ { kind = "buy", n = 4 } }, ns.Tasks.sources(step, s.obs))
    local r = row(s.list, 2589)
    assert.equal(4, r.need); assert.equal(0, r.have); assert.equal(4, r.toBuy)
    g.chars["Main-R"].mailbox = { [2589] = 1 }                       -- one bought, still in the mail
    s = ns.Session.compute(args())
    assert.equal(3, row(s.list, 2589).toBuy)
    g.chars["Main-R"].mailbox = {}
    g.chars["Main-R"].counts = { [2589] = 7 }                        -- all four bought
    s = ns.Session.compute(args())
    assert.is_true(ns.Tasks.isDone(s.byId["buy:Main-R:2589:all"], s.obs, g.overrides, s.latched))
    assert.equal(0, row(s.list, 2589).toBuy)
  end)

  it("crafting with the bought items keeps the buy met", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args{ bags = bags({ [2589] = 3 }) }, true)
    -- One bought (4 in the bags), then both bolts made from them: the bags are empty.
    g.chars["Main-R"].counts = {}
    ns.Obs.addCrafted(g.obs, "Main-R", 2963, 2)
    local s = ns.Session.compute(args())
    assert.equal(1, (ns.Tasks.progress(s.byId["buy:Main-R:2589:all"], s.obs)))
  end)

  it("an ordinary work order beside it keeps its own buy line", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args(), true)
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args())
    local s = ns.Session.compute(args())
    assert.equal(4, s.byId["buy:Main-R:2589:all"].quantity); assert.equal(4, s.byId["buy:Main-R:2589"].quantity)
    assert.equal(8, row(s.list, 2589).need)
  end)

  it("two of them merge, counting from the lower baseline", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args{ bags = bags({ [2589] = 2 }) }, true)
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args{ bags = bags({ [2589] = 6 }) }, true)
    g.chars["Main-R"].counts = { [2589] = 6 }
    local s = ns.Session.compute(args())
    local step = s.byId["buy:Main-R:2589:all"]
    assert.equal(8, step.quantity); assert.equal(2, step.baseline)
    assert.equal(4, (ns.Tasks.progress(step, s.obs)))
  end)

  it("a price change keeps the baselines and Purchase All", function()
    local p = ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args{ bags = bags({ [2589] = 3 }) }, true)
    g.scrapes[2996] = { scannedAt = 0, listings = { { unitPrice = 50, quantity = 1000 } } }
    g.scrapes[2589] = { scannedAt = 0, listings = { { unitPrice = 1, quantity = 1000 } } }
    ns.Session.replan(g, args{ bags = bags({ [2589] = 10 }) })
    assert.is_true(p.purchaseAll)
    for _, st in ipairs(p.steps) do
      if st.id == "buy:Main-R:2589:all" then assert.equal(3, st.baseline) end
    end
  end)

  it("a bought product finishes on what is bought, not what was owned", function()
    g.scrapes[4307] = { scannedAt = 0, listings = { { unitPrice = 40, quantity = 1000 } } }
    local p = ns.Session.addPlan(g, 3840, 2, { ["4307"] = "buy" }, {}, "Main-R", 0,
                                 args{ bags = bags({ [4307] = 2 }) }, true)
    assert.equal("buy:Main-R:4307:all", p.rootStep)
    g.chars["Main-R"].counts = { [4307] = 2 }
    assert.equal(0, #ns.Session.finishPlans(g))
    g.chars["Main-R"].counts = { [4307] = 4 }
    assert.equal(1, #ns.Session.finishPlans(g))
  end)

  it("the Chain tab counts only vendor items as owned", function()
    local inv = { [2996] = 2, [2320] = 1 }
    local c = ns.Session.chain(args{ recipeID = 3840, quantity = 1, inventory = inv, purchaseAll = true })
    assert.same({ [2320] = 1 }, c.inventory)
    assert.equal(2, c.result.actual.children[1].crafts)
  end)

  it("the Work Orders keep Purchase All orders apart", function()
    ns.Session.addPlan(g, 3840, 1, {}, {}, "Main-R", 0, args(), true)
    ns.Session.addPlan(g, 3840, 2, {}, {}, "Main-R", 0, args())
    local sum = ns.Plans.summary(g.store)
    assert.equal(2, #sum); assert.is_true(sum[1].purchaseAll); assert.is_nil(sum[2].purchaseAll)
  end)
end)

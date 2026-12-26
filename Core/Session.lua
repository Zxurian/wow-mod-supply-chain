-- Everything a window needs, in one call. Pure Lua: no WoW API calls; Main.lua passes
-- in the saved data, the current character, inventory, price adapter and clock.
-- global serves as RecipeDB's db (it has recipes, known, chars, items).
local _, ns = ...

local Session = {}
ns.Session = Session

function Session.context(global, charKey)
  return { current = charKey, includedProfessions = global.includedProfessions, guildies = global.guildies }
end

-- seed: ForeverDB's vendors (ForeverVendors.build), or nil; a vendor seen in game wins.
-- zone: the zone you are in: of vendors with the same price, one there is chosen.
function Session.prices(global, faction, adapter, now, seed, zone)
  local vendors = seed and ns.VendorDB.merge(global.vendors, seed) or global.vendors
  return ns.PriceService.new{ vendor = ns.VendorDB.flatten(vendors, faction, zone), scrapes = global.scrapes,
                              adapter = adapter, now = now }
end

local function sumOwned(node, out)
  if (node.owned or 0) > 0 then out[node.itemID] = (out[node.itemID] or 0) + node.owned end
  for _, c in ipairs(node.children or {}) do sumOwned(c, out) end
  return out
end

-- Works out a plan's tasks once, from its owner's inventory (a.inventory: bags +
-- bank) less what the other plans have already set aside, and stores them in the
-- plan. a = { charKey, faction, inventory, adapter, now, seed, zone (see Session.prices) }.
--   plan.reserved: items this plan counts on (owned, bought or crafted), so a later
--   plan doesn't count them as spare.
--   plan.buySaves: copper less that buying the product would cost than crafting it, or
--   nil (the plan still crafts it; the Task List's Work Orders note it).
-- A Purchase All plan (plan.purchaseAll) counts none of the inventory but vendor items:
-- everything else is bought at the Auction House. Its buy steps get a baseline, the
-- buyer's bags then (a.bags(itemID) for this character, else its last snapshot), kept
-- in plan.baselines by step id so working the plan out again keeps them.
function Session.freeze(global, plan, a)
  local ctx = Session.context(global, plan.owner or a.charKey)
  local ps = Session.prices(global, a.faction, a.adapter, a.now, a.seed, a.zone)
  local function isVendor(itemID, qty)
    local _, where = ps:buyCost(itemID, qty or 1)
    return where == "vendor"
  end
  if plan.purchaseAll then ctx.isVendor = isVendor end
  local pool = {}
  for id, n in pairs(a.inventory or {}) do
    if not plan.purchaseAll or isVendor(id) then pool[id] = n end
  end
  for _, other in pairs(global.store.plans) do
    if other.id ~= plan.id then
      for id, n in pairs(other.reserved or {}) do
        if pool[id] then pool[id] = math.max(0, pool[id] - n) end
      end
    end
  end
  local id = plan.id or plan.recipeID
  local planned = ns.Planner.solveAll({ plans = { [id] = plan } }, global, ctx, ps, pool)
  plan.steps = ns.Tasks.generate(planned, ctx)
  if plan.purchaseAll then
    local old, baselines = plan.baselines or {}, {}
    for _, s in ipairs(plan.steps) do
      if s.purchaseAll then
        local n = old[s.id]
        if n == nil and s.char == a.charKey and a.bags then n = a.bags(s.itemID) end
        if n == nil then
          local c = global.chars and global.chars[s.char]
          n = (c and c.counts and c.counts[s.itemID]) or 0
        end
        s.baseline, baselines[s.id] = n, n
      end
    end
    plan.baselines = baselines
  end
  local actual = planned.solved[1].result.actual
  local reserved = sumOwned(actual, {})
  for _, s in ipairs(plan.steps) do
    if s.kind == "buy" or s.kind == "craft" then
      reserved[s.itemID] = (reserved[s.itemID] or 0) + s.quantity
    end
  end
  plan.reserved = reserved
  -- A product cheaper to buy than to make is one buy step; the plan is done when bought.
  plan.rootBuy = actual.choice ~= "craft" or nil
  if plan.rootBuy then
    -- Bought by another character: done once it is mailed to the owner.
    local buyer = (plan.buyers and plan.buyers[actual.itemID]) or ctx.current
    if buyer ~= ctx.current then
      plan.rootStep = "mail:" .. buyer .. ">" .. ctx.current .. ":" .. actual.itemID
    else
      local all = plan.purchaseAll and not isVendor(actual.itemID, actual.needed)
      plan.rootStep = ns.Tasks.buyID(ctx.current, actual.itemID, all)
    end
  else
    plan.rootStep = "craft:" .. ctx.current .. ":" .. plan.recipeID
  end
  plan.rootCrafts = actual.crafts
  -- Crafting the product while buying it would cost less: how much less (only noted).
  local market = planned.solved[1].result.market
  plan.buySaves = nil
  if not plan.rootBuy and market.buyCost ~= nil and market.craftCost ~= nil and market.buyCost < market.craftCost then
    plan.buySaves = market.craftCost - market.buyCost
  end
  return plan
end

-- Manual ticks of steps no plan has any more.
local function dropStaleOverrides(global)
  local live = {}
  for _, plan in pairs(global.store.plans) do
    for _, s in ipairs(plan.steps or {}) do live[s.id] = true end
  end
  for _, t in ipairs({ global.overrides, global.latched or {}, global.stocked or {} }) do
    for id in pairs(t) do
      if not live[id] then t[id] = nil end
    end
  end
end

-- Removes a plan and the observations its steps used.
function Session.removePlan(global, id)
  local plan = global.store.plans[id]
  if not plan then return false end
  ns.Obs.consume(global.obs, plan.steps)
  ns.Plans.cancel(global.store, id)
  dropStaleOverrides(global)
  ns.Obs.resetIfIdle(global)
  return true
end

-- Plans whose final craft is done are removed with all their tasks, oldest first.
-- Returns the finished plans.
function Session.finishPlans(global)
  local finished = {}
  local obs
  for _, plan in ipairs(ns.Plans.ordered(global.store)) do
    if plan.steps and plan.rootBuy then
      obs = obs or ns.Obs.forTasks(global)
      for _, s in ipairs(plan.steps) do
        if s.id == plan.rootStep and select(2, ns.Tasks.progress(s, obs)) then
          Session.removePlan(global, plan.id)
          finished[#finished + 1] = plan
          break
        end
      end
    elseif plan.steps and plan.rootCrafts then
      local byChar = global.obs.crafted[plan.owner]
      local crafted = byChar and byChar[plan.recipeID] or 0
      if crafted >= plan.rootCrafts then
        Session.removePlan(global, plan.id)
        finished[#finished + 1] = plan
      end
    end
  end
  return finished
end

-- Shopping list from the open buy steps: what the tasks still need bought.
-- Only the buy steps of charKey count; other characters' buys are summed up in list.others
-- ({ char, items } sorted by char: how many distinct items each still has to buy).
local function shopping(steps, obs, ps, now, charKey)
  local raw, remaining, others, seen = {}, {}, {}, {}
  for _, s in ipairs(steps) do
    if s.kind == "buy" and s.char ~= charKey then
      local have = ns.Tasks.progress(s, obs) + ns.Tasks.inBank(s, obs)
      if have < s.quantity then
        local o = others[s.char]
        if not o then o = { char = s.char, items = 0 }; others[s.char] = o end
        seen[s.char] = seen[s.char] or {}
        if not seen[s.char][s.itemID] then seen[s.char][s.itemID] = true; o.items = o.items + 1 end
      end
    elseif s.kind == "buy" then
      local have = math.min(ns.Tasks.progress(s, obs) + ns.Tasks.inBank(s, obs), s.quantity)
      raw[s.itemID] = (raw[s.itemID] or 0) + s.quantity
      remaining[s.itemID] = (remaining[s.itemID] or 0) + have
    end
  end
  -- Bought at the Auction House, still in the mail: counted once per item, up to what
  -- is not had already.
  local bought = {}
  local box = (obs.mailbox and obs.mailbox[charKey]) or {}
  for itemID, need in pairs(raw) do
    local n = math.min(box[itemID] or 0, need - (remaining[itemID] or 0))
    if n > 0 then bought[itemID] = n end
  end
  local list = ns.ShoppingList.build({ raw = raw, remaining = remaining, bought = bought }, ps, { now = now })
  list.others = {}
  for _, o in pairs(others) do list.others[#list.others + 1] = o end
  table.sort(list.others, function(x, y) return x.char < y.char end)
  return list
end

-- a = { global, charKey, faction, inventory, adapter, now, seed, zone }
-- Plans saved by older versions get their tasks worked out here, once.
-- Returns { ctx, ps, list, steps, byId, obs, pending, latched, shortages }.
function Session.compute(a)
  local global = a.global
  local ctx = Session.context(global, a.charKey)
  local ps = Session.prices(global, a.faction, a.adapter, a.now, a.seed, a.zone)
  local plans = ns.Plans.ordered(global.store)
  for _, plan in ipairs(plans) do
    if plan.steps == nil then Session.freeze(global, plan, a) end
  end
  local steps = ns.Tasks.merge(plans)
  local obs = ns.Obs.forTasks(global)
  global.latched = global.latched or {}
  global.stocked = global.stocked or {}
  ns.Tasks.latch(steps, obs, global.overrides, global.latched)
  ns.Tasks.stock(steps, obs, global.overrides, global.latched, global.stocked)
  local list = shopping(steps, obs, ps, a.now(), a.charKey)
  local pending = ns.Tasks.pendingFor(steps, obs, global.overrides, a.charKey, global.latched)
  local byId = ns.Tasks.index(steps)
  return { ctx = ctx, ps = ps, list = list, steps = steps, byId = byId, obs = obs,
           pending = pending, latched = global.latched,
           shortages = ns.Tasks.shortages(steps, byId, obs, global.overrides, global.latched, global.stocked) }
end

-- The Cheapest Build List: every bought item with what is owned, what is left to buy
-- and its price. Returns { rows = { { itemID, quantity, have, toBuy, unit, cost, source } },
-- total, unpriced }.
local function buildList(result, ps, inventory)
  local out = { rows = {}, total = 0, unpriced = 0, approx = false }
  for itemID, qty in pairs(result.raw or {}) do
    local have = math.min(qty, inventory[itemID] or 0)
    local toBuy = qty - have
    local cost, source = ps:buyCost(itemID, toBuy > 0 and toBuy or qty)
    local unit = ps:buyUnit(itemID)
    if toBuy == 0 then cost = 0 end
    -- An AH price not from a scrape in the last 15 minutes is an estimate ("~").
    local approx = ps:approxBuy(itemID, toBuy > 0 and toBuy or qty)
    if approx and toBuy > 0 then out.approx = true end
    out.rows[#out.rows + 1] = { itemID = itemID, quantity = qty, have = have, toBuy = toBuy,
                                unit = unit, cost = cost, source = source, approx = approx }
    if cost == nil then out.unpriced = out.unpriced + 1 else out.total = out.total + cost end
  end
  table.sort(out.rows, function(x, y) return x.itemID < y.itemID end)
  return out
end

-- a = { global, charKey, faction, inventory, adapter, now, seed, zone, recipeID, quantity, choices, crafterChoices,
--       purchaseAll (count only vendor items of the inventory, as a Purchase All work order does) }
-- Returns { result, profit, build, inventory,
-- approx(itemID, qty) -> whether buying that is an AH estimate (shown with "~"),
-- source(itemID, qty) -> PriceService:buySource }. Profit always uses
-- the full chain (market decisions, no inventory).
function Session.chain(a)
  local global = a.global
  local ctx = Session.context(global, a.charKey)
  local ps = Session.prices(global, a.faction, a.adapter, a.now, a.seed, a.zone)
  local recipe = global.recipes[a.recipeID]
  local inventory = a.inventory or {}
  if a.purchaseAll then
    inventory = {}
    for id, n in pairs(a.inventory or {}) do
      local _, where = ps:buyCost(id, 1)
      if where == "vendor" then inventory[id] = n end
    end
  end
  local result = ns.ChainSolver.solve{
    recipeID = a.recipeID, quantity = a.quantity, db = global, ctx = ctx, prices = ps,
    inventory = inventory, choices = a.choices, crafterChoices = a.crafterChoices,
  }
  return { result = result, profit = ns.Profit.compute(result.full, recipe),
           build = buildList(result, ps, inventory), inventory = inventory,
           approx = function(itemID, qty) return ps:approxBuy(itemID, qty) end,
           source = function(itemID, qty) return ps:buySource(itemID, qty) end }
end

-- Adds a plan and, given a (see freeze), works out its tasks now. Observations and
-- manual ticks made while no plan was active are cleared first, so earlier crafts
-- and mail don't pre-tick new steps.
-- purchaseAll: buy everything but vendor items, whatever is owned (see freeze).
function Session.addPlan(global, recipeID, quantity, choices, crafterChoices, owner, now, a, purchaseAll)
  ns.Obs.resetIfIdle(global)
  local plan = ns.Plans.add(global.store, recipeID, quantity, choices, crafterChoices, owner, now)
  plan.purchaseAll = purchaseAll or nil
  if a then
    Session.freeze(global, plan, a)
    -- Steps this plan adds to now need more: hand ticks on them no longer hold.
    for _, s in ipairs(plan.steps) do
      global.overrides[s.id] = nil
      if global.latched then global.latched[s.id] = nil end
      if global.stocked then global.stocked[s.id] = nil end
    end
  end
  return plan
end

-- What each item's steps do: { [itemID] = "buy"|"craft" } (items fully owned have none).
local function decisions(steps)
  local out = {}
  for _, st in ipairs(steps or {}) do
    if st.kind == "craft" then out[st.itemID] = "craft" elseif st.kind == "buy" then out[st.itemID] = "buy" end
  end
  return out
end

-- Whether some of the plan's work has already happened away from its owner (items
-- mailed, or made by another character): those items can't be seen from here.
local function workElsewhere(plan, obs)
  for _, st in ipairs(plan.steps or {}) do
    local away = st.kind == "mail" or st.kind == "await" or st.char ~= plan.owner
    if away and ns.Tasks.started(st, obs) > 0 then return true end
  end
  return false
end

-- Market cost of a plan's chain, with choices = old decisions (by item) or none.
local function chainCost(global, plan, ps, old)
  local ctx = Session.context(global, plan.owner)
  local function solve(choices)
    return ns.ChainSolver.solve{ recipeID = plan.recipeID, quantity = plan.quantity, db = global, ctx = ctx,
                                 prices = ps, choices = choices, crafterChoices = plan.crafterChoices }
  end
  local free = solve({}).market
  if old == nil then return free.cost end
  local choices = {}
  local function walk(node)
    if old[node.itemID] then choices[node.path] = old[node.itemID] end
    for _, c in ipairs(node.children or {}) do walk(c) end
  end
  walk(free)
  return solve(choices).market.cost
end

-- Works out a plan's tasks again from what is left to make: products already crafted
-- are taken off the quantity, with bags and bank (a.inventory) counted as owned. Per-line
-- Buy/Craft choices are dropped (cheapest wins) unless keepChoices; chosen crafters and
-- buyers are kept. Returns the worked-out copy (the plan itself is not changed), or nil
-- when nothing is left.
local function rebuild(global, plan, a, keepChoices)
  local recipe = global.recipes[plan.recipeID]
  local made = 0
  if not plan.rootBuy then
    local byChar = global.obs.crafted[plan.owner]
    made = math.min(plan.quantity, ((byChar and byChar[plan.recipeID]) or 0) * (recipe.output.min or 1))
  end
  local scratch = { id = plan.id, recipeID = plan.recipeID, quantity = plan.quantity - made,
                    choices = keepChoices and (plan.choices or {}) or {},
                    crafterChoices = plan.crafterChoices, buyers = plan.buyers, owner = plan.owner,
                    order = plan.order, purchaseAll = plan.purchaseAll, baselines = plan.baselines }
  if scratch.quantity <= 0 then return nil end
  Session.freeze(global, scratch, a)
  if scratch.rootBuy and made > 0 then
    -- Buying the product: the ones already crafted are in the bags and count
    -- toward the buy step, so the step is for the plan's whole quantity.
    scratch.quantity = plan.quantity
    Session.freeze(global, scratch, a)
  end
  return scratch
end

-- Puts a rebuilt copy's tasks (and the choices it was solved with) into the plan: the
-- old steps' observations are used up, and ticks of steps that changed no longer hold.
local function adopt(global, plan, scratch)
  local oldQty = {}
  for _, st in ipairs(plan.steps or {}) do oldQty[st.id] = st.quantity end
  ns.Obs.consume(global.obs, plan.steps or {})
  for _, st in ipairs(scratch.steps) do
    if oldQty[st.id] ~= st.quantity then
      global.overrides[st.id] = nil
      if global.latched then global.latched[st.id] = nil end
      if global.stocked then global.stocked[st.id] = nil end
    end
  end
  for _, k in ipairs({ "steps", "reserved", "rootStep", "rootCrafts", "rootBuy", "buySaves", "baselines" }) do
    plan[k] = scratch[k]
  end
  plan.quantity, plan.choices = scratch.quantity, scratch.choices
  dropStaleOverrides(global)
end

-- After a scrape: solve this character's plans again with the new prices, cheapest
-- winning at every level (earlier per-line choices no longer hold). Only what is left
-- to make is solved (see rebuild); the old steps' observations are used up.
-- A plan is changed only when an item switches between buying and crafting. The work
-- order's product is always crafted: when buying it would be cheaper, that is only
-- noted (cheaperToBuy), never switched to.
-- a: as for freeze. Returns { changed = { { plan, switched = { { itemID, to } }, saves } },
--   cheaperToBuy = { { plan, itemID, saves } } (product cheaper to buy than to craft),
--   elsewhere = { plan, ... } (work already on other characters: left alone),
--   others = { ownerKey, ... } (plans of other characters: left alone) }.
function Session.replan(global, a)
  local report = { changed = {}, cheaperToBuy = {}, elsewhere = {}, others = {} }
  local obs = ns.Obs.forTasks(global)
  local seen = {}
  local ps = Session.prices(global, a.faction, a.adapter, a.now, a.seed, a.zone)
  for _, plan in ipairs(ns.Plans.ordered(global.store)) do
    if plan.owner ~= a.charKey then
      if plan.owner and not seen[plan.owner] then
        seen[plan.owner] = true
        report.others[#report.others + 1] = plan.owner
      end
    elseif plan.steps then
      if workElsewhere(plan, obs) then
        report.elsewhere[#report.elsewhere + 1] = plan
      else
        local scratch = rebuild(global, plan, a)
        if scratch then
          local old, new = decisions(plan.steps), decisions(scratch.steps)
          local product = global.recipes[plan.recipeID].output.itemID
          local switched = {}
          for itemID, to in pairs(new) do
            if itemID ~= product and old[itemID] and old[itemID] ~= to then
              switched[#switched + 1] = { itemID = itemID, to = to }
            end
          end
          table.sort(switched, function(x, y) return x.itemID < y.itemID end)
          -- A plan saved when the product could be bought goes back to crafting it.
          local backToCraft = plan.rootBuy and not scratch.rootBuy
          if #switched > 0 or backToCraft then
            local before, after = chainCost(global, scratch, ps, old), chainCost(global, scratch, ps, nil)
            adopt(global, plan, scratch)
            local saves
            if before ~= nil and after ~= nil then saves = before - after end
            report.changed[#report.changed + 1] = { plan = plan, switched = switched, saves = saves }
          end
          plan.buySaves = scratch.buySaves   -- the note follows the new prices either way
          if scratch.buySaves then
            report.cheaperToBuy[#report.cheaperToBuy + 1] = { plan = plan, itemID = product, saves = scratch.buySaves }
          end
        end
      end
    end
  end
  table.sort(report.others)
  return report
end

-- Who could do a Task List line instead, sorted: a buy line, any of your characters
-- (a guildie's bags can't be seen); a craft line, your characters who may craft the
-- recipe (RecipeDB.ownedCrafters), then guildies set up for its profession. Other lines: {}.
function Session.candidates(global, step, charKey)
  local out = {}
  if step.kind == "buy" then
    for char in pairs(global.chars or {}) do out[#out + 1] = char end
    table.sort(out)
  elseif step.kind == "craft" then
    local ctx = Session.context(global, charKey)
    local owned = ns.RecipeDB.ownedCrafters(global, step.recipeID, ctx, nil)
    table.sort(owned)
    for _, char in ipairs(owned) do out[#out + 1] = char end
    local recipe = global.recipes[step.recipeID]
    local item = recipe and global.items and global.items[recipe.output.itemID]
    if not (item and item.bop) then                       -- a bind-on-pickup item can't come back by mail
      for _, char in ipairs(ns.RecipeDB.guildieCrafters(global, step.recipeID, ctx)) do out[#out + 1] = char end
    end
  end
  return out
end

local function copy(t)
  local out = {}
  for k, v in pairs(t) do out[k] = v end
  return out
end

local function plansOf(global, step)
  local out = {}
  for _, id in ipairs(step.plans or {}) do
    local plan = global.store.plans[id]
    if plan then out[#out + 1] = plan end
  end
  return out
end

-- Whether charKey may choose someone else for a Task List line. Returns ok, reason.
-- obs: Obs.forTasks(global), when the caller has it.
function Session.canReassign(global, step, charKey, obs)
  if step.kind ~= "buy" and step.kind ~= "craft" then return false, nil end
  local plans = plansOf(global, step)
  for _, plan in ipairs(plans) do
    if plan.owner and plan.owner ~= charKey then return false, "Log in as " .. plan.owner .. " to change this" end
  end
  for _, plan in ipairs(plans) do
    if step.id == plan.rootStep and step.kind == "craft" then
      return false, "The work order's own character makes the final item"
    end
  end
  obs = obs or ns.Obs.forTasks(global)
  if ns.Tasks.started(step, obs) > 0 or ns.Tasks.isDone(step, obs, global.overrides, global.latched) then
    return false, "Already started"
  end
  for _, plan in ipairs(plans) do
    if workElsewhere(plan, obs) then return false, "Some of this work order's items are already with other characters" end
  end
  return true
end

-- Has `to` do a buy or craft line instead, and works its work orders out again around
-- them (as a price change does, but keeping the work order's Chain-tab Buy/Craft
-- choices). a: as for freeze. Returns ok, reason (see canReassign).
function Session.reassign(global, step, to, a)
  local ok, why = Session.canReassign(global, step, a.charKey)
  if not ok then return false, why end
  if to == step.char then return true end
  for _, plan in ipairs(plansOf(global, step)) do
    local oldBuyers, oldChoices = plan.buyers, plan.crafterChoices
    plan.buyers = oldBuyers and copy(oldBuyers)
    plan.crafterChoices = oldChoices and copy(oldChoices)
    if step.kind == "buy" then
      plan.buyers = plan.buyers or {}
      plan.buyers[step.itemID] = to ~= plan.owner and to or nil
    else
      -- Every line of this recipe the step's crafter makes, as the work order is solved now.
      local ps = Session.prices(global, a.faction, a.adapter, a.now, a.seed, a.zone)
      local tree = ns.ChainSolver.solve{ recipeID = plan.recipeID, quantity = plan.quantity, db = global,
                                         ctx = Session.context(global, plan.owner), prices = ps,
                                         choices = plan.choices or {}, crafterChoices = plan.crafterChoices }.market
      plan.crafterChoices = plan.crafterChoices or {}
      local function walk(node)
        if node.depth > 0 and node.recipeID == step.recipeID and node.crafter == step.char then
          plan.crafterChoices[node.path] = to
        end
        for _, c in ipairs(node.children or {}) do walk(c) end
      end
      walk(tree)
    end
    local scratch = rebuild(global, plan, a, true)
    if scratch then
      adopt(global, plan, scratch)
    else
      plan.buyers, plan.crafterChoices = oldBuyers, oldChoices   -- nothing left to make: no change
    end
  end
  return true
end

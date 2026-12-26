-- Task List tab of the Supply Chain window (the login reminder is the task alert, UI/Alert.lua).
-- Each line states its task's total; the Character column says who does it (click it on
-- an Obtain or Craft line to choose someone else), the other columns where the items are
-- (Alts = other characters' bags + bank). Steps are ticked from what happened (bags, mail,
-- crafts) or by hand, and stay ticked once met. A step whose items aren't there yet
-- is dimmed; a ready step for the character you're on is yellow. At a mailbox, "Mail"
-- sends a mail step's items. Under each work order: materials its remaining crafts
-- are short of in the crafter's bags, and a note when buying the item would cost less
-- than crafting it (it is still crafted).
local _, ns = ...
local App = ns.App
local Kit = ns.Kit
local Window = ns.Window

local ROW = 24
local DIM = "|cffa0a0a0"

local TaskListView = {}
ns.TaskListView = TaskListView

local function recipeName(recipeID)
  local r = App.global.recipes[recipeID]
  return (r and r.name) or ("Recipe #" .. recipeID)
end

-- Who does the line is in the Character column, not in the text.
local function stepText(step)
  local item = step.itemID and Kit.ItemName(step.itemID)
  if step.kind == "buy" then
    -- Purchase All: bought, whatever is in the bags or bank.
    return (step.purchaseAll and "Buy " or "Obtain ") .. step.quantity .. " " .. item
  elseif step.kind == "mail" then
    return "Mail " .. step.quantity .. " " .. item .. " to " .. step.to
  elseif step.kind == "craft" then
    return "Craft " .. step.quantity .. " " .. (item or recipeName(step.recipeID))
  elseif step.kind == "await" then
    return "Waiting on " .. step.quantity .. " " .. item .. " from " .. step.from
  end
  return step.id
end

local function refreshSoon()
  App:Later(function() App:Refresh() end)
end

-- Column x offsets from the right edge: Alts, In Bank, On Hand, Required.
local COLS = { { "alts", "Alts", 330 }, { "bank", "In Bank", 275 }, { "onHand", "On Hand", 220 },
               { "required", "Required", 165 } }
local COL_W = 52
-- Character column (who does the line), left of the others.
local CHAR_X, CHAR_W = 450, 105
-- Width of a line's text: up to the Character column.
local TEXT_X = 54
local function textWidth(c) return c.width - TEXT_X - CHAR_X - 4 end

function App:ReassignStep(step, to)
  local ok, why = ns.Session.reassign(self.global, step, to, self:FreezeArgs())
  if not ok and why then self:Say(why) end
  self:Refresh()
end

-- The Character cell: who does the line. On an Obtain or Craft line it is a link to
-- choose someone else (yellow when that can be done; else the tip says why not).
local function charCell(c, y, step, s)
  if step.kind ~= "buy" and step.kind ~= "craft" then
    return c:Text(c.width - CHAR_X, y, CHAR_W, step.char)
  end
  local ok, why = ns.Session.canReassign(App.global, step, App.charKey, s.obs)
  if not ok then return c:Link(c.width - CHAR_X, y, CHAR_W, step.char, nil, why) end
  local name = step.itemID and Kit.ItemName(step.itemID) or recipeName(step.recipeID)
  local title = (step.kind == "buy" and "Who obtains " or "Who crafts ") .. name .. "?"
  local tip = "Click to choose who does this"
  if step.kind == "craft" then
    -- A guildie's craft becomes Mail and Waiting on lines, which can't be changed.
    for _, char in ipairs(ns.Session.candidates(App.global, step, App.charKey)) do
      if not (App.global.chars and App.global.chars[char]) then
        tip = tip .. "\nA craft given to a guildie can't be changed back here."
        break
      end
    end
  end
  return c:Link(c.width - CHAR_X, y, CHAR_W, Kit.YELLOW .. step.char .. "|r", function(btn)
    local options = ns.Session.candidates(App.global, step, App.charKey)
    Kit.Choose(btn, title, options, step.char, function(to)
      if to ~= step.char then App:Later(function() App:ReassignStep(step, to) end) end
    end)
  end, tip)
end

local function altsTip(altsBy)
  local lines = {}
  for _, a in ipairs(altsBy) do lines[#lines + 1] = a.char .. ": " .. a.bags .. " bags, " .. a.bank .. " bank" end
  return #lines > 0 and table.concat(lines, "\n") or nil
end

-- The small grey lines under an open Obtain line: where the rest comes from.
local SOURCE_LINE = 14

local function sourceLines(step, s, done)
  if done then return {} end
  local where
  local sources = ns.Tasks.sources(step, s.obs, nil)
  for _, src in ipairs(sources) do
    if src.kind == "buy" then
      local _, w = s.ps:buyCost(step.itemID, src.n)
      where = { source = w }
      if w == "vendor" then
        local _, rec = s.ps:vendorUnit(step.itemID)
        where.vendor, where.zone = rec and rec.vendor, rec and rec.zone
      end
    end
  end
  local lines = {}
  for _, src in ipairs(ns.Tasks.sources(step, s.obs, where)) do
    if src.kind == "bank" then
      lines[#lines + 1] = "Withdraw " .. src.n .. " from the bank"
    elseif src.kind == "mailbox" then
      lines[#lines + 1] = "Take " .. src.n .. " from the mailbox (bought)"
    elseif src.source == "vendor" and src.vendor then
      lines[#lines + 1] = "Buy " .. src.n .. " from " .. src.vendor .. (src.zone and (" (" .. src.zone .. ")") or "")
    elseif src.source == "vendor" or src.source == "ah" then
      lines[#lines + 1] = "Buy " .. src.n .. " at the Auction House"
    else
      lines[#lines + 1] = "Buy " .. src.n .. " (no price yet)"
    end
  end
  return lines
end

function TaskListView:render(c, win)
  win:SetHeader(nil, "Task List")
  local s = App:Compute()
  local global = App.global
  self.cells = {}
  c.y = c.y + 4

  if #s.steps > 0 then
    c:Text(c.width - CHAR_X, c.y, CHAR_W, Kit.GREY .. "Character|r")
    for _, col in ipairs(COLS) do
      c:Text(c.width - col[3], c.y, COL_W, Kit.GREY .. col[2] .. "|r", { justify = "RIGHT" })
    end
    c.y = c.y + 16
  end

  if #s.steps == 0 then
    c:Text(8, c.y, c.width - 16, "No tasks. Add a recipe from the Chain tab.", { font = GameFontHighlight })
    c.y = c.y + 22
  end

  for i, step in ipairs(s.steps) do
    local done = ns.Tasks.isDone(step, s.obs, global.overrides, s.latched)
    local lines = sourceLines(step, s, done)
    local rowH = ROW + SOURCE_LINE * #lines
    if i % 2 == 0 then c:Stripe(c.y, rowH) end
    local ready = done or ns.Tasks.ready(step, s.byId, s.obs, global.overrides, s.latched)
    c:Check(4, c.y + 1, done, function()
      global.overrides[step.id] = not done
      refreshSoon()
    end)
    if step.itemID then c:Icon(30, c.y + 3, 18, step.itemID) end
    local text = stepText(step)
    if done then
      text = Kit.GREY .. text .. "|r"
    elseif not ready then
      text = DIM .. text .. "|r" .. Kit.GREY .. "  (waiting)|r"
    elseif step.char == App.charKey then
      text = Kit.YELLOW .. text .. "|r"
    end
    c:Text(TEXT_X, c.y + 4, textWidth(c), text, { font = GameFontHighlight })
    local cols = ns.Tasks.columns(step, s.obs)
    local cells = { char = charCell(c, c.y + 4, step, s) }
    for _, col in ipairs(COLS) do
      local value = tostring(cols[col[1]])
      if col[1] == "bank" and cols.bank > 0 and not done and not step.purchaseAll then value = Kit.GREEN .. value .. "|r" end
      if col[1] == "alts" then
        cells.alts = c:Link(c.width - col[3], c.y + 4, COL_W, value, nil, altsTip(cols.altsBy), "RIGHT")
      else
        cells[col[1]] = c:Text(c.width - col[3], c.y + 4, COL_W, value, { justify = "RIGHT" })
      end
    end
    self.cells[step.id] = cells

    local mailable = not done and App:MailableCount(step, s.obs)
    if mailable then
      local b = c:Button(c.width - 110, c.y + 1, 64, 22, "Mail", function()
        App:MailStep(step, mailable)
      end)
      b.ccMailStep = step.id
    end
    if global.overrides[step.id] ~= nil then
      c:Link(c.width - 42, c.y + 4, 40, Kit.GREY .. "auto|r", function()
        global.overrides[step.id] = nil
        refreshSoon()
      end, "Ticked by hand. Click to tick automatically again.")
    end
    for k, line in ipairs(lines) do
      c:Text(TEXT_X, c.y + ROW - 2 + (k - 1) * SOURCE_LINE, textWidth(c), Kit.GREY .. line .. "|r")
    end
    c.y = c.y + rowH
  end

  -- What the list is for: every plan of a recipe added together.
  c:Header("Work Orders")
  local making = ns.Plans.summary(global.store)
  if #making == 0 then
    c:Text(8, c.y, c.width - 16, Kit.GREY .. "Nothing yet.|r")
    c.y = c.y + 18
  end
  for _, entry in ipairs(making) do
    local recipe = global.recipes[entry.recipeID]
    if recipe then c:Icon(8, c.y + 2, 20, recipe.output.itemID) end
    local label = entry.quantity .. " " .. recipeName(entry.recipeID)
    if entry.owner and entry.owner ~= App.charKey then label = label .. Kit.GREY .. " (" .. entry.owner .. ")|r" end
    if entry.purchaseAll then label = label .. Kit.GREY .. " (Purchase All)|r" end
    c:Text(34, c.y + 4, c.width - 340, label, { font = GameFontHighlight })
    local craft = App:WorkOrderCraft(entry.ids)
    if craft then
      local b = c:Button(c.width - 300, c.y + 2, 96, 22, "Craft " .. craft.remaining, function()
        App:CraftWorkOrder(craft.step, craft.remaining)
      end)
      if not craft.ready then b:Disable() end
      b:SetMotionScriptsWhileDisabled(true)
      b:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        GameTooltip:SetText(craft.reason or ("Craft " .. craft.remaining .. " " .. recipeName(entry.recipeID)))
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    c:Button(c.width - 200, c.y + 2, 100, 22, "View Chain", function()
      local plan = global.store.plans[entry.ids[1]] or {}
      App:ViewChain(entry.recipeID, entry.quantity, plan.choices, plan.crafterChoices, plan.purchaseAll)
    end)
    c:Button(c.width - 96, c.y + 2, 90, 22, "Remove", function()
      for _, id in ipairs(entry.ids) do App:RemovePlan(id) end
      App:Later(function() App:SnapshotCounts() end)
    end)
    c.y = c.y + 28
    -- Buying the item would cost less: noted only, the work order still crafts it.
    local buySaves = 0
    for _, id in ipairs(entry.ids) do
      local plan = global.store.plans[id]
      buySaves = buySaves + ((plan and plan.buySaves) or 0)
    end
    if buySaves > 0 then
      c:Text(34, c.y, c.width - 40, Kit.GREY .. "Cheaper to buy than to craft (by " .. ns.Money.format(buySaves) .. ")|r")
      c.y = c.y + 18
    end
    for _, short in ipairs(s.shortages or {}) do
      if self:belongs(short.step, entry.ids) then
        local st = short.step
        local per = st.perCraft or (((st.crafts or 0) > 0) and st.quantity / st.crafts) or 1
        local made = st.itemID and Kit.ItemName(st.itemID) or recipeName(st.recipeID)
        c:Text(34, c.y, c.width - 40, Kit.RED .. "short " .. (short.need - short.have) .. " "
               .. Kit.ItemName(short.itemID) .. " for the last " .. math.floor(short.remaining * per) .. " " .. made
               .. " (have " .. short.have .. ", need " .. short.need .. ")|r")
        c.y = c.y + 18
      end
    end
  end
end

-- Whether a step is part of one of these plans.
function TaskListView:belongs(step, planIDs)
  for _, p in ipairs(step.plans or {}) do
    for _, id in ipairs(planIDs) do if p == id then return true end end
  end
  return false
end

Window.views[Window.TAB_TASKS] = TaskListView


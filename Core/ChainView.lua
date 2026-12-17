-- Craft Chain window rows and helpers. Pure Lua: no WoW API calls.
--   row = { node, actual, path, indent, name, expandable, expanded, cheaper, marker, unneeded }
--   unneeded: a line above it is bought, so this line isn't needed at all.
--   actual == nil (and not unneeded): owned items cover it.
local _, ns = ...

local ChainView = {}
ns.ChainView = ChainView

local function indexByPath(node, out)
  if node == nil then return out end
  out[node.path] = node
  for _, c in ipairs(node.children or {}) do indexByPath(c, out) end
  return out
end

local function cheaperOf(node)
  local b, c = node.buyCost, node.craftCost
  if b ~= nil and c ~= nil then
    if c < b then return "craft" end
    return "buy"
  end
  if c ~= nil then return "craft" end
  if b ~= nil then return "buy" end
  return nil
end

local function contains(list, value)
  for _, v in ipairs(list or {}) do
    if v == value then return true end
  end
  return false
end

local function markerOf(node)
  if node.flag == "loop" or node.flag == "depth" or node.flag == "noprice" then return node.flag end
  if #(node.guildies or {}) > 0 and not contains(node.guildies, node.crafter) then return "guildie" end
  return nil
end

-- result: ChainSolver.solve result; expanded = { [path] = bool } (user toggles);
-- nameOf(itemID) -> string|nil (nil while the item isn't cached).
function ChainView.rows(result, expanded, nameOf)
  expanded = expanded or {}
  local actualByPath = indexByPath(result.actual, {})
  local rows = {}
  local function walk(node, isRoot, unneeded)
    local kids = node.children or {}
    local row = { node = node, actual = actualByPath[node.path], path = node.path, indent = node.depth or 0,
                  name = nameOf(node.itemID) or ("Item #" .. node.itemID), expandable = #kids > 0,
                  cheaper = cheaperOf(node), marker = markerOf(node), unneeded = unneeded }
    if expanded[node.path] ~= nil then
      row.expanded = expanded[node.path]
    elseif isRoot then
      row.expanded = true
    else
      row.expanded = node.defaultChoice == "craft"
    end
    rows[#rows + 1] = row
    if row.expandable and row.expanded then
      local below = unneeded or node.choice ~= "craft"
      for _, c in ipairs(kids) do walk(c, false, below) end
    end
  end
  walk(result.market, true, false)
  return rows
end

-- Raw materials to buy/gather, sorted by itemID: { { itemID, quantity }, ... }.
function ChainView.summary(result)
  local out = {}
  for itemID, qty in pairs(result.raw or {}) do out[#out + 1] = { itemID = itemID, quantity = qty } end
  table.sort(out, function(a, b) return a.itemID < b.itemID end)
  return out
end

function ChainView.toggleChoice(choices, row)
  choices[row.path] = (row.node.choice == "craft") and "buy" or "craft"
end

-- Next crafter after current in candidates; nil after the last (back to the default).
-- shown: the crafter on screen while there is no choice yet (the default pick), so
-- the first click moves past it.
function ChainView.nextCrafter(candidates, current, shown)
  if current == nil then
    for i, c in ipairs(candidates) do
      if c == shown then return candidates[i + 1] end
    end
    return candidates[1]
  end
  for i, c in ipairs(candidates) do
    if c == current then return candidates[i + 1] end
  end
  return candidates[1]
end

-- The hover text for a price: where it comes from and how old it is. info is
-- PriceService:buySource; adapterName the price addon in use; age(seconds) -> "5 minutes".
function ChainView.priceTip(info, adapterName, age)
  local lines
  if info.via == "vendor" then
    lines = { "Vendor: " .. tostring(info.vendor) .. ", " .. tostring(info.zone) }
    if info.ageSeconds then lines[#lines + 1] = "Price seen " .. age(info.ageSeconds) .. " ago" end
  elseif info.via == "scrape" then
    lines = { "Auction House: Get Latest Prices" .. (info.ageSeconds and (" " .. age(info.ageSeconds) .. " ago") or "") }
    lines[#lines + 1] = info.exact and "Exact: from the listings"
      or "Estimate: more than 15 minutes old, or fewer listed than needed"
  elseif info.via == "adapter" then
    lines = { "Auction House: " .. tostring(adapterName) .. " market value",
              "Estimate (no Get Latest Prices in the last 15 minutes)" }
  else
    lines = { "No price yet: Get Latest Prices at the AH, or visit a vendor who sells it" }
  end
  if info.ageSeconds and info.ageSeconds > 3600 then lines[#lines + 1] = "Stale: over an hour old" end
  return table.concat(lines, "\n")
end

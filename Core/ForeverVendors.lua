-- Vendor offers from ForeverDB (the shared WoW: Forever database addon), in VendorDB's
-- shape, so vendors are known before any character has visited them.
-- Pure Lua: no WoW API calls. Game/ForeverDB.lua loads the addon and passes in its
-- tables (the global ForeverDB) and a uiMap -> zone name function.
--
-- ForeverDB tables used (layout from its README, schema 1):
--   npc[npc]          = { name, ... }
--   nfac[npc]         = "A" | "H" | "AH"   (whom the NPC is friendly to)
--   spm["c" .. npc]   = { [uiMap] = { x, y, x, y, ... } }   (map spots)
--   spw["c" .. npc]   = { { continent, x, y, ... }, ... }    (world spawns)
--   umap[uiMap]       = { name, parent, type }   (type 3: a zone or city)
--   umaa[i]           = { uiMap, continent, area, _, _, _, _, minX, minY, minZ, maxX, maxY, maxZ }
--   vend[item]        = { npc, ... }       (vendors of an item, at most 30)
--   vp[npc][item]     = { price, lot }     (prices players saw in game, after their discount)
--   vendx[npc][item]  = { p = price, s = lot, ... }   (full rows players recorded)
--   vlim[npc][item]   = { count, restockSeconds }     (limited stock)
--   iprice[item]      = { buy, sell }      (the item's vendor price, per purchase)
local _, ns = ...

local ForeverVendors = {}
ns.ForeverVendors = ForeverVendors

local SIDES = { A = "Alliance", H = "Horde" }

local ZONE = 3

-- The smallest zone or city whose world bounds hold the point, or nil.
local function zoneAt(index, umap, continent, x, y)
  local best, area
  for _, r in ipairs(index[continent] or {}) do
    if x >= r[8] and x <= r[11] and y >= r[9] and y <= r[12] then
      local m = umap[r[1]]
      local a = (r[11] - r[8]) * (r[12] - r[9])
      if type(m) == "table" and m[3] == ZONE and (area == nil or a < area) then best, area = r[1], a end
    end
  end
  return best
end

-- umaa rows by continent.
local function boundsIndex(umaa)
  local index = {}
  for _, r in pairs(umaa or {}) do
    if type(r) == "table" and #r >= 12 then
      index[r[2]] = index[r[2]] or {}
      table.insert(index[r[2]], r)
    end
  end
  return index
end

-- The map with the most spots for an NPC (ties: the lowest map id), or nil.
local function mainMap(spm, npc)
  local spots = spm and spm["c" .. npc]
  local best, most
  for uiMap, pts in pairs(spots or {}) do
    local n = type(pts) == "table" and #pts or 0
    if most == nil or n > most or (n == most and uiMap < best) then best, most = uiMap, n end
  end
  return best
end

-- { [itemID] = { [vendorName] = vendorRecord } } with
-- vendorRecord = { price, lot, vendor, zone, faction, stock, npcID, foreverDB = true }.
-- Price: the item's base vendor price (iprice, per purchase), else what players paid at
-- that vendor (that includes their reputation discount). Lot: what players saw at that
-- vendor, else at any vendor, else 1.
function ForeverVendors.build(D, zoneName)
  local out = {}
  if type(D) ~= "table" then return out end
  local npc, vend, vp, vendx, vlim, iprice =
    D.npc or {}, D.vend or {}, D.vp or {}, D.vendx or {}, D.vlim or {}, D.iprice or {}

  local lots = {}
  for _, items in pairs(vp) do
    for item, r in pairs(items) do lots[item] = lots[item] or r[2] end
  end
  for _, items in pairs(vendx) do
    for item, r in pairs(items) do lots[item] = lots[item] or r.s end
  end

  local umap, index = D.umap or {}, nil
  local zones = {}
  -- The NPC's map: the one with most spots, else the zone around its first world spawn.
  local function uiMapOf(id)
    local uiMap = mainMap(D.spm, id)
    if uiMap then return uiMap end
    local w = D.spw and D.spw["c" .. id]
    local p = type(w) == "table" and w[1]
    if type(p) ~= "table" or type(p[2]) ~= "number" or type(p[3]) ~= "number" then return nil end
    index = index or boundsIndex(D.umaa)
    return zoneAt(index, umap, p[1], p[2], p[3])
  end
  local function zoneOf(id)
    if zones[id] == nil then
      local uiMap = uiMapOf(id)
      local name = uiMap and ((zoneName and zoneName(uiMap)) or (type(umap[uiMap]) == "table" and umap[uiMap][1]))
      zones[id] = name or false
    end
    return zones[id] or nil
  end

  local function add(item, id)
    local row = npc[id]
    local name = type(row) == "table" and row[1] or nil
    if type(name) ~= "string" or name == "" then return end
    if out[item] and out[item][name] then return end
    local seen = vp[id] and vp[id][item]
    local rec = vendx[id] and vendx[id][item]
    local price = iprice[item] and iprice[item][1]
    if price == nil then price = (seen and seen[1]) or (rec and rec.p) end
    local lot = (seen and seen[2]) or (rec and rec.s) or lots[item]
    if type(price) ~= "number" or price <= 0 then return end
    local lim = vlim[id] and vlim[id][item]
    out[item] = out[item] or {}
    out[item][name] = { price = price, lot = math.max(1, lot or 1), vendor = name, zone = zoneOf(id),
                        faction = SIDES[D.nfac and D.nfac[id]], stock = lim and lim[1] or nil,
                        npcID = id, foreverDB = true }
  end

  for item, ids in pairs(vend) do
    for _, id in ipairs(ids) do add(item, id) end
  end
  for id, items in pairs(vp) do
    for item in pairs(items) do add(item, id) end
  end
  return out
end

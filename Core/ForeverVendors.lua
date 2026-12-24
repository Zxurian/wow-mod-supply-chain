-- Vendor offers from ForeverDB (the shared WoW: Forever database addon), in VendorDB's
-- shape, so vendors are known before any character has visited them. ForeverDB is
-- optional: Game/ForeverDB.lua uses it only when it is installed.
-- Pure Lua: no WoW API calls. Game/ForeverDB.lua passes in ForeverDBAPI, the raw
-- ForeverDB tables and a uiMap -> zone name function.
--
-- From ForeverDBAPI (API.md, version 1):
--   GetSources(item).vendors = { npc, ... }        (at most 30 per item)
--   GetNPC(npc)              = { name, friendTo = "A" | "H" | "AH", ... }
--   Spots("c" .. npc)        = { map = { [uiMap] = { x, y, ... } }, world = { { continent, x, y, ... } } }
-- The API has no prices or map bounds, so these come from ForeverDB's tables (README,
-- schema 1; within a schema tables only gain fields):
--   iprice[item]      = { buy, sell }      (the item's vendor price, per purchase)
--   vp[npc][item]     = { price, lot }     (prices players saw in game, after their discount)
--   vendx[npc][item]  = { p = price, s = lot, ... }   (full rows players recorded)
--   vlim[npc][item]   = { count, restockSeconds }     (limited stock)
--   umap[uiMap]       = { name, parent, type }   (type 3: a zone or city)
--   umaa[i]           = { uiMap, continent, area, _, _, _, _, minX, minY, minZ, maxX, maxY, maxZ }
local _, ns = ...

local ForeverVendors = {}
ForeverVendors.__index = ForeverVendors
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

-- The map with the most spots (ties: the lowest map id), or nil.
local function mainMap(spots)
  local best, most
  for uiMap, pts in pairs(spots or {}) do
    local n = type(pts) == "table" and #pts or 0
    if most == nil or n > most or (n == most and uiMap < best) then best, most = uiMap, n end
  end
  return best
end

-- api: ForeverDBAPI; D: the ForeverDB global (for prices and map bounds); zoneName(uiMap).
-- With no api, every item has no ForeverDB vendors.
function ForeverVendors.new(api, D, zoneName)
  return setmetatable({ api = api, D = type(D) == "table" and D or {}, zoneName = zoneName,
                        cache = {}, zones = {} }, ForeverVendors)
end

-- Lot sizes players saw, by item (any vendor), and the vendors players saw selling each
-- item: built once, on the first lookup.
function ForeverVendors:index()
  if self.lots then return end
  local D = self.D
  self.lots, self.seenAt = {}, {}
  for npc, items in pairs(D.vp or {}) do
    for item, r in pairs(items) do
      self.lots[item] = self.lots[item] or r[2]
      self.seenAt[item] = self.seenAt[item] or {}
      table.insert(self.seenAt[item], npc)
    end
  end
  for _, items in pairs(D.vendx or {}) do
    for item, r in pairs(items) do self.lots[item] = self.lots[item] or r.s end
  end
  for _, ids in pairs(self.seenAt) do table.sort(ids) end
end

-- The NPC's zone: its map with most spots, else the zone around its first world spawn.
function ForeverVendors:zoneOf(id)
  if self.zones[id] == nil then
    local D, umap = self.D, self.D.umap or {}
    local spots = self.api.Spots and self.api.Spots("c" .. id)
    local uiMap = spots and mainMap(spots.map)
    local p = spots and type(spots.world) == "table" and spots.world[1]
    if not uiMap and type(p) == "table" and type(p[2]) == "number" and type(p[3]) == "number" then
      if not self.bounds then
        self.bounds = {}
        for _, r in pairs(D.umaa or {}) do
          if type(r) == "table" and #r >= 12 then
            self.bounds[r[2]] = self.bounds[r[2]] or {}
            table.insert(self.bounds[r[2]], r)
          end
        end
      end
      uiMap = zoneAt(self.bounds, umap, p[1], p[2], p[3])
    end
    local name = uiMap and ((self.zoneName and self.zoneName(uiMap))
                            or (type(umap[uiMap]) == "table" and umap[uiMap][1]))
    self.zones[id] = name or false
  end
  return self.zones[id] or nil
end

-- { [vendorName] = vendorRecord } for one item, or nil; looked up once per item.
-- vendorRecord = { price, lot, vendor, zone, faction, stock, npcID, foreverDB = true }.
-- Price: the item's base vendor price, else what players paid at that vendor (that
-- includes their reputation discount). Lot: what players saw at that vendor, else at
-- any vendor, else 1.
function ForeverVendors:item(item)
  if self.cache[item] ~= nil then return self.cache[item] or nil end
  local out
  if self.api and self.api.GetSources and self.api.GetNPC then
    self:index()
    local D = self.D
    local src = self.api.GetSources(item)
    local ids = {}
    for _, id in ipairs(src and src.vendors or {}) do ids[#ids + 1] = id end
    for _, id in ipairs(self.seenAt[item] or {}) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
      local npc = self.api.GetNPC(id)
      local name = npc and npc.name
      if type(name) == "string" and name ~= "" and not (out and out[name]) then
        local seen = D.vp and D.vp[id] and D.vp[id][item]
        local rec = D.vendx and D.vendx[id] and D.vendx[id][item]
        local price = D.iprice and D.iprice[item] and D.iprice[item][1]
        if price == nil then price = (seen and seen[1]) or (rec and rec.p) end
        if type(price) == "number" and price > 0 then
          local lot = (seen and seen[2]) or (rec and rec.s) or self.lots[item]
          local lim = D.vlim and D.vlim[id] and D.vlim[id][item]
          out = out or {}
          out[name] = { price = price, lot = math.max(1, lot or 1), vendor = name, zone = self:zoneOf(id),
                        faction = SIDES[npc.friendTo], stock = lim and lim[1] or nil,
                        npcID = id, foreverDB = true }
        end
      end
    end
  end
  self.cache[item] = out or false
  return out
end

-- { [itemID] = { [vendorName] = vendorRecord } } for the items of a set { [itemID] = true }.
function ForeverVendors:items(set)
  local out = {}
  for itemID in pairs(set or {}) do out[itemID] = self:item(itemID) end
  return out
end

-- Learned vendor offers, per vendor, and the best offer per item for a faction.
-- Pure Lua: no WoW API calls.
--   vendorRecord = { price, lot, vendor, zone, faction, stock, seenAt }
--   price: copper per purchase; lot: items per purchase (>= 1); stock: nil = unlimited.
--   vendors = { [itemID] = { [vendorName] = vendorRecord } }
--   A record from ForeverDB (ForeverVendors.build) also has foreverDB = true and npcID.
local _, ns = ...

local VendorDB = {}
ns.VendorDB = VendorDB

-- Stores the record; returns true when this vendor had none for the item, or its
-- price or lot differ.
function VendorDB.record(vendors, itemID, rec)
  vendors[itemID] = vendors[itemID] or {}
  local old = vendors[itemID][rec.vendor]
  vendors[itemID][rec.vendor] = rec
  return old == nil or old.price ~= rec.price or (old.lot or 1) ~= (rec.lot or 1)
end

local function serves(rec, faction)
  return rec.faction == nil or rec.faction == "Neutral" or rec.faction == faction
end

local function perUnit(rec)
  return rec.price / math.max(1, rec.lot or 1)
end

-- Learned vendors (seen in game) with ForeverDB's (seed) added: for the same vendor and
-- item the learned record wins. Returns a new table; neither argument is changed.
function VendorDB.merge(learned, seed)
  local out = {}
  for itemID, byVendor in pairs(seed or {}) do
    out[itemID] = {}
    for name, rec in pairs(byVendor) do out[itemID][name] = rec end
  end
  for itemID, byVendor in pairs(learned or {}) do
    out[itemID] = out[itemID] or {}
    for name, rec in pairs(byVendor) do out[itemID][name] = rec end
  end
  return out
end

-- Whether a beats b as the vendor to buy from: cheaper per unit, then one in the zone
-- you are in (here), then one seen in game over one only ForeverDB knows, then the
-- vendor name that sorts first.
local function better(a, b, here)
  if perUnit(a) ~= perUnit(b) then return perUnit(a) < perUnit(b) end
  if here ~= nil and (a.zone == here) ~= (b.zone == here) then return a.zone == here end
  if (a.foreverDB or false) ~= (b.foreverDB or false) then return not a.foreverDB end
  return a.vendor < b.vendor
end

-- { [itemID] = vendorRecord }: the lowest price per unit among vendors of this
-- faction or neutral; ties: see better (here: the zone you are in, or nil).
function VendorDB.flatten(vendors, faction, here)
  local out = {}
  for itemID, byVendor in pairs(vendors or {}) do
    local best
    for _, rec in pairs(byVendor) do
      if rec.price ~= nil and serves(rec, faction) then
        if best == nil or better(rec, best, here) then best = rec end
      end
    end
    out[itemID] = best
  end
  return out
end

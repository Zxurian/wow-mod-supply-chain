-- Loads Core/<name>.lua files into a fresh fake addon namespace, the way
-- WoW does: each file is called with (addonName, ns).
local H = {}

function H.load(...)
  local ns = {}
  for i = 1, select("#", ...) do
    local name = select(i, ...)
    local chunk = assert(loadfile("Core/" .. name .. ".lua"))
    chunk("SupplyChain", ns)
  end
  return ns
end

-- A stand-in for ForeverDBAPI (ForeverDB's ForeverDB_API.lua) over ForeverDB-shaped
-- tables: GetSources, GetNPC and Spots, as API.md describes them. calls counts each call.
function H.foreverAPI(D, calls)
  calls = calls or {}
  local function count(name) calls[name] = (calls[name] or 0) + 1 end
  return {
    VERSION = 1,
    GetSources = function(item)
      count("GetSources")
      local v = D.vend and D.vend[item]
      if not v and not (D.item and D.item[item]) then return nil end
      local out = {}
      for i, id in ipairs(v or {}) do out[i] = id end
      return { drops = {}, vendors = out, quests = {}, recipes = {} }
    end,
    GetNPC = function(id)
      count("GetNPC")
      local r = D.npc and D.npc[id]
      return r and { id = id, name = r[1], friendTo = D.nfac and D.nfac[id] } or nil
    end,
    Spots = function(key)
      count("Spots")
      local m, w = D.spm and D.spm[key], D.spw and D.spw[key]
      if not m and not w then return nil end
      return { map = m or {}, world = w or {} }
    end,
  }, calls
end

return H

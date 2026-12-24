-- Vendors from ForeverDB, the shared WoW: Forever database addon. ForeverDB is
-- optional and not a dependency: when it is installed and turned on, it is loaded the
-- first time prices are worked out (or used as it is, when another addon already loaded
-- it) and read through ForeverDBAPI (Core/ForeverVendors.lua), for the items the work
-- orders and the Chain tab use. Without it, only vendors seen in game are known.
-- A vendor seen in game always wins; ForeverDB's prices are base prices (a reputation
-- discount shows once you visit the vendor).
local _, ns = ...
local App = ns.App

App.forever = nil   -- ForeverVendors source, or false when ForeverDB isn't there

local function zoneName(uiMap)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(uiMap)
  return info and info.name or nil
end

-- The ForeverDB source, or nil when ForeverDB isn't installed or turned on.
function App:ForeverSource()
  if self.forever == nil then
    self.forever = false
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ForeverDB")
    if not loaded and C_AddOns and C_AddOns.LoadAddOn then
      loaded = pcall(C_AddOns.LoadAddOn, "ForeverDB") and type(ForeverDBAPI) == "table"
    end
    if type(ForeverDBAPI) == "table" and type(ForeverDB) == "table" then
      self.forever = ns.ForeverVendors.new(ForeverDBAPI, ForeverDB, zoneName)
    end
  end
  return self.forever or nil
end

-- ForeverDB's vendors for the items that matter now, or nil without ForeverDB.
function App:VendorSeed()
  local src = self:ForeverSource()
  if not src then return nil end
  local ok, seed = pcall(src.items, src, self:ReachableItems())
  return ok and seed or nil
end

-- Of vendors with the same price, the Shopping List names one in the zone you are in.
local watcher = {}
LibStub("AceEvent-3.0"):Embed(watcher)
App:OnEnableDo(function(app)
  app:SafeRegister(watcher, "ZONE_CHANGED_NEW_AREA", function()
    app:Throttle("zone", 0.5, function() app:Refresh() end)
  end)
end)

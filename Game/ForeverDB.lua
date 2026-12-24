-- Vendors from ForeverDB, the shared WoW: Forever database addon (a required dependency
-- on CurseForge). ForeverDB is LoadOnDemand: it is loaded the first time prices are
-- worked out, not with Supply Chain, and its vendor tables are turned into vendor
-- records once per session (Core/ForeverVendors.lua). A vendor seen in game always wins.
-- Prices are the base price: a reputation discount shows once you visit the vendor.
local _, ns = ...
local App = ns.App

App.vendorSeed = nil   -- { [itemID] = { [vendorName] = vendorRecord } } once built

local function zoneName(uiMap)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(uiMap)
  return info and info.name or nil
end

-- ForeverDB's vendors ({} when it is missing or turned off; said once in chat).
function App:VendorSeed()
  if self.vendorSeed then return self.vendorSeed end
  self.vendorSeed = {}
  local load = C_AddOns and C_AddOns.LoadAddOn
  local ok, reason = false, "MISSING"
  if load then ok, reason = load("ForeverDB") end
  if ok and type(ForeverDB) == "table" then
    self.vendorSeed = ns.ForeverVendors.build(ForeverDB, zoneName)
  else
    self:Say("ForeverDB is " .. ((reason == "DISABLED") and "turned off" or "not installed")
             .. ", so only vendors you have visited are known. Install or enable ForeverDB "
             .. "to know every vendor's prices.")
  end
  return self.vendorSeed
end

-- Of vendors with the same price, the Shopping List names one in the zone you are in.
local watcher = {}
LibStub("AceEvent-3.0"):Embed(watcher)
App:OnEnableDo(function(app)
  app:SafeRegister(watcher, "ZONE_CHANGED_NEW_AREA", function()
    app:Throttle("zone", 0.5, function() app:Refresh() end)
  end)
end)

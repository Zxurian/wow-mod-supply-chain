-- Options: the AceConfig table from Core/OptionsTable.lua, shown in the game's own
-- Settings panel (AddOns tab) and opened there by /sc options or shift-click on the
-- minimap button.
local _, ns = ...
local App = ns.App

App:OnEnableDo(function(app)
  local AceConfig = LibStub("AceConfig-3.0")
  local AceConfigDialog = LibStub("AceConfigDialog-3.0")
  AceConfig:RegisterOptionsTable("SupplyChain", function()
    return ns.OptionsTable.build(app.global, app.profile, {
      env = _G,
      realm = app.realm,
      regional = app.regional,
      showChangelog = function() app.commands.changelog() end,
      showWelcome = function() app.commands.welcome() end,
      resetWindow = function() if app.PlaceMain then app:PlaceMain() end end,
      onChange = function()
        app:UpdateMinimapButton()
        app:Refresh()
      end,
    })
  end)
  local _, categoryID = AceConfigDialog:AddToBlizOptions("SupplyChain", "Supply Chain")
  app.commands.options = function()
    local ok = categoryID and Settings and Settings.OpenToCategory
      and pcall(Settings.OpenToCategory, categoryID)
    if not ok then AceConfigDialog:Open("SupplyChain") end
  end
end)

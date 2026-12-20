-- Options: the AceConfig table from Core/OptionsTable.lua, shown both in the game's own
-- Settings panel (AddOns tab) and in a standalone Options window. /sc options, the gear on
-- the Supply Chain window and right-click on the minimap button open and close the
-- window: it sits beside the Supply Chain window, so a change can be seen there at once.
local _, ns = ...
local App = ns.App

local WIDTH, HEIGHT, GAP = 520, 600, 4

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
  AceConfigDialog:AddToBlizOptions("SupplyChain", "Supply Chain")
  AceConfigDialog:SetDefaultSize("SupplyChain", WIDTH, HEIGHT)

  -- Beside the Supply Chain window when it is open, tops level, on the side with room.
  -- Written into AceGUI's status (top/left), which it re-applies on every redraw (each
  -- change redraws the window): a plain anchor would snap back to the centre. Once the
  -- Options window has been dragged (status no longer what we put there), it stays put.
  local placed = {}
  local function placeBeside()
    local main = _G.SupplyChainFrame
    local status = AceConfigDialog:GetStatusTable("SupplyChain")
    local moved = status.top ~= nil and (status.top ~= placed.top or status.left ~= placed.left)
    if moved or not (main and main:IsShown()) then return end
    local top, left, right = main:GetTop(), main:GetLeft(), main:GetRight()
    if not (top and left and right) then return end
    local width, screen = status.width or WIDTH, UIParent:GetWidth()
    if screen and right + GAP + width > screen then
      status.left = left - GAP - width
    else
      status.left = right + GAP
    end
    status.top = top
    placed.top, placed.left = status.top, status.left
  end

  app.commands.options = function()
    if AceConfigDialog.OpenFrames.SupplyChain then
      AceConfigDialog:Close("SupplyChain")
      return
    end
    placeBeside()
    AceConfigDialog:Open("SupplyChain")
  end
end)

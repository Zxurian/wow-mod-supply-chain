-- Options: the AceConfig table from Core/OptionsTable.lua, shown both in the game's own
-- Settings panel (AddOns tab) and in a standalone Options window. /sc options, the gear on
-- the Supply Chain window and right-click on the minimap button open and close the
-- window: it sits beside the Supply Chain window, so a change can be seen there at once.
-- The window is a standard game window (title bar, X in the corner, Esc closes it), with
-- the options drawn into it by AceConfigDialog, not AceGUI's own frame (which closes
-- with a button at the bottom).
local _, ns = ...
local App = ns.App
local Kit = ns.Kit

local WIDTH, HEIGHT, GAP = 520, 600, 4
local APP = "SupplyChain"
local HOST = "SupplyChainOptionsHost"

-- The AceGUI container the options are drawn into: a bare frame filling the window's
-- inset (AceConfigDialog adds its own scroll frame inside it).
local function registerHost(AceGUI)
  if (AceGUI.GetWidgetVersion and AceGUI:GetWidgetVersion(HOST) or 0) >= 1 then return end
  AceGUI:RegisterWidgetType(HOST, function()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT")
    content:SetPoint("BOTTOMRIGHT")
    local widget = {
      type = HOST, frame = frame, content = content,
      OnAcquire = function() end,
      OnRelease = function() end,
      OnWidthSet = function(self, width) self.content.width = width end,
      OnHeightSet = function(self, height) self.content.height = height end,
    }
    return AceGUI:RegisterAsContainer(widget)
  end, 1)
end

App:OnEnableDo(function(app)
  local AceConfig = LibStub("AceConfig-3.0")
  local AceConfigDialog = LibStub("AceConfigDialog-3.0")
  local AceConfigRegistry = LibStub("AceConfigRegistry-3.0")
  local AceGUI = LibStub("AceGUI-3.0")
  AceConfig:RegisterOptionsTable(APP, function()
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
  AceConfigDialog:AddToBlizOptions(APP, "Supply Chain")
  registerHost(AceGUI)

  local win, host
  local moved = false
  local function draw() AceConfigDialog:Open(APP, host) end

  local function create()
    if win then return end
    win = Kit.Window("SupplyChainOptionsFrame", "Supply Chain Options", WIDTH, HEIGHT,
                     { movable = true, escape = true })
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); moved = true end)
    local inset = Kit.PlaceInset(win, 30, 8)
    host = AceGUI:Create(HOST)
    host.frame:SetParent(inset)
    host.frame:ClearAllPoints()
    host.frame:SetPoint("TOPLEFT", inset, "TOPLEFT", 6, -6)
    host.frame:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -6, 6)
    host.frame:Show()
    win:SetScript("OnShow", draw)
    win:SetScript("OnHide", function() host:ReleaseChildren() end)
    -- Each change redraws the options (another choice may now show or hide). Not at once:
    -- the change comes from a control that the redraw would release under it.
    local pending = false
    AceConfigRegistry.RegisterCallback(win, "ConfigTableChange", function(_, name)
      if name ~= APP or pending or not win:IsShown() then return end
      pending = true
      C_Timer.After(0, function()
        pending = false
        if win:IsShown() then draw() end
      end)
    end)
  end

  -- Beside the Supply Chain window when it is open, tops level, on the side with room.
  -- Once the Options window has been dragged, it stays where it was put.
  local function place()
    local main = _G.SupplyChainFrame
    if moved or not (main and main:IsShown()) then return end
    local top, left, right = main:GetTop(), main:GetLeft(), main:GetRight()
    if not (top and left and right) then return end
    local width, screen = win:GetWidth(), UIParent:GetWidth()
    local x = right + GAP
    if screen and x + width > screen then x = left - GAP - width end
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
  end

  app.commands.options = function()
    create()
    if win:IsShown() then win:Hide(); return end
    place()
    win:Show()
  end
end)

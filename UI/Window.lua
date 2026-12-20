-- The Supply Chain window: one game-style window with three tabs (Chain, Task
-- List, Shopping List). It is opened and closed only by the player (minimap button,
-- slash commands, our icon tab on the profession window), never by the profession
-- window itself (#19). While the profession window is open it sits beside it (clear of
-- any tabs on that window's right edge); it can be dragged anywhere, and a dragged
-- position is kept until "Reset window position" in Options. Blizzard frames are only
-- anchors and are observed with HookScript, never changed.
--
-- Views (UI/CraftChain.lua, UI/TaskList.lua, UI/ShoppingList.lua) register with
-- Window.views[tab] = { render = function(view, canvas, win) }.
local _, ns = ...
local App = ns.App
local Kit = ns.Kit

local WIDTH, HEIGHT = 820, 600
local CONTENT_WIDTH = WIDTH - 50
local MIN_SIDE_ROOM = 62   -- room for tabs on the profession window's right edge
local TABS = { "Chain", "Task List", "Shopping List" }

local Window = { tab = 1, views = {} }
ns.Window = Window
Window.TAB_CHAIN, Window.TAB_TASKS, Window.TAB_SHOPPING = 1, 2, 3
Window.CONTENT_WIDTH = CONTENT_WIDTH

-- Header: icon (item ID or nil) and title.
function Window:SetHeader(itemID, text)
  if itemID then
    self.icon:SetTexture(Kit.ItemIcon(itemID))
    self.icon:Show()
  else
    self.icon:Hide()
  end
  self.title:SetText(text or "")
end

-- Footer: text on the left of the action button; action = { label, onClick } or nil.
function Window:SetFooter(text, action)
  self.footer:SetText(text or "")
  if action then
    self.action:SetText(action.label)
    self.action:SetScript("OnClick", action.onClick)
    self.action:Show()
  else
    self.action:Hide()
  end
end

function Window:ShowQuantity(shown)
  self.quantityLabel:SetShown(shown)
  self.quantity:SetShown(shown)
  self.quantityUp:SetShown(shown)
  self.quantityDown:SetShown(shown)
end

function Window:render()
  if not (self.frame and self.frame:IsShown()) then return end
  local c = self.canvas
  c:Reset()
  self:ShowQuantity(false)
  self:SetFooter(nil, nil)
  local view = self.views[self.tab]
  if view then view:render(c, self) end
  c:Finish()
end

function Window:refresh()
  self:render()
end

function Window:redraw()
  App:Later(function() self:render() end)
end

function Window:SelectTab(id)
  self.tab = id
  if self.frame then PanelTemplates_SetTab(self.frame, id) end
  self:render()
end

-- How far right of the profession window our window starts: past any of its child
-- frames that stick out on the right (side tabs), and never less than MIN_SIDE_ROOM.
local function sideRoom()
  local pf = ProfessionsFrame
  local right = pf.GetRight and pf:GetRight()
  local room = 0
  if right then
    for _, child in ipairs({ pf:GetChildren() }) do
      local r = child.GetRight and child:IsShown() and child:GetRight()
      if r and r - right > room then room = r - right end
    end
  end
  return math.max(MIN_SIDE_ROOM, room + 4)
end

-- Puts the window where it belongs: a dragged position, else beside the profession
-- window (as tall as it) when that is open, else the middle of the screen.
function App:PlaceMain()
  local f = Window.frame
  if not f then return end
  local pos = App.profile.window or { attached = true }
  f:ClearAllPoints()
  if not pos.attached and pos.point then
    f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
  elseif ProfessionsFrame and ProfessionsFrame:IsShown() then
    f:SetHeight(math.max(400, ProfessionsFrame:GetHeight() or HEIGHT))
    f:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT", sideRoom(), 0)
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end

function Window:create()
  if self.frame then return end
  local f = Kit.Window("SupplyChainFrame", "Supply Chain", WIDTH, HEIGHT, { escape = true })
  self.frame = f
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(frame) frame:StartMoving() end)
  f:SetScript("OnDragStop", function(frame)
    frame:StopMovingOrSizing()
    local point, _, relPoint, x, y = frame:GetPoint(1)
    App.profile.window = { attached = false, point = point, relPoint = relPoint, x = x, y = y }
  end)

  -- A gear beside the close button: opens Options. Drawn as a pair to the close button:
  -- a red square like its own with the game's yellow gear on it. No empty red square
  -- ships, so the square is a red button image whose glyph sits in its lower rows, with
  -- those rows covered by one clean row stretched over them (top band as is, that row
  -- stretched, bottom band as is). Which image matches depends on how the client draws
  -- its close button: current clients use the RedButton-Exit atlas (the square fills the
  -- button; RedButton-MiniCondense has its bar low down), older ones the 32-pixel
  -- UI-Panel-MinimizeButton file (the square is its middle 18 pixels; its own X is low
  -- enough to cover the same way).
  -- A state: { file, left, right, top, bottom (tex coords), rows, end of top band,
  -- clean row, start of bottom band }.
  local close = f.CloseButton
  local function atlasLook(name, topEnd, row, bottomStart)
    local a = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
    if not (a and (a.file or a.filename)) then return nil end
    return { a.file or a.filename, a.leftTexCoord, a.rightTexCoord, a.topTexCoord, a.bottomTexCoord,
             19, topEnd, row, bottomStart }
  end
  local function chooseStyle()
    local normal = close and close.GetNormalTexture and close:GetNormalTexture()
    local atlas = normal and normal.GetAtlas and normal:GetAtlas()
    if atlas and atlas:lower():find("^redbutton") then
      local up = atlasLook("RedButton-MiniCondense", 10, 9, 14)
      local down = atlasLook("RedButton-MiniCondense-pressed", 11, 10, 14)
      -- the square fills the button: a small gap between the two
      if up and down then return { up = up, down = down, icon = 11 / 18, offset = -2 / 18, highlight = "RedButton-Highlight" } end
    end
    -- the square is the middle of a wide transparent margin: overlap the two buttons so
    -- the squares sit 2 pixels apart
    return { up = { "Interface\\Buttons\\UI-Panel-MinimizeButton-Up", 0, 1, 0, 1, 32, 11, 10, 21 },
             down = { "Interface\\Buttons\\UI-Panel-MinimizeButton-Down", 0, 1, 0, 1, 32, 14, 13, 22 },
             icon = 14 / 32, offset = 11 / 32 }
  end
  local style = chooseStyle()

  local gear = CreateFrame("Button", "SupplyChainFrameOptionsButton", f)
  -- Above the template's title-bar art, which sits at a fixed high level and would
  -- hide the gear (while still letting the mouse through): one above the close button.
  local closeLevel = close and close:GetFrameLevel() or f:GetFrameLevel()
  gear:SetFrameLevel(math.max(closeLevel, f:GetFrameLevel() + 10) + 1)
  gear.bg = {}
  for _, part in ipairs({ "top", "mid", "bottom" }) do gear.bg[part] = gear:CreateTexture(nil, "BACKGROUND") end
  gear.icon = gear:CreateTexture(nil, "ARTWORK")
  gear.icon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
  local size, pressed = 32, false
  local function look()
    local file, l, r, t, b, rows, topEnd, row, bottomStart = unpack(pressed and style.down or style.up)
    local unit = size / rows
    local function v(n) return t + (b - t) * n / rows end
    local top, mid, bottom = gear.bg.top, gear.bg.mid, gear.bg.bottom
    for _, tex in ipairs({ top, mid, bottom }) do tex:SetTexture(file); tex:ClearAllPoints() end
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(topEnd * unit)
    top:SetTexCoord(l, r, t, v(topEnd))
    bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT"); bottom:SetHeight((rows - bottomStart) * unit)
    bottom:SetTexCoord(l, r, v(bottomStart), b)
    mid:SetPoint("TOPLEFT", top, "BOTTOMLEFT"); mid:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT")
    mid:SetTexCoord(l, r, v(row + 0.5), v(row + 0.5))   -- the middle of the clean row only
    gear.icon:SetSize(size * style.icon, size * style.icon)
    gear.icon:ClearAllPoints()
    gear.icon:SetPoint("CENTER", gear, "CENTER", pressed and unit or 0, pressed and -unit or 0)
  end
  -- The close button's size on screen (the game may resize or scale it after we are
  -- made): kept in step whenever the window shows or the close button changes size.
  local function fit()
    size = 32
    if close then
      local h = close:GetHeight()
      if h and h > 0 then size = h * close:GetEffectiveScale() / f:GetEffectiveScale() end
    end
    gear:SetSize(size, size)
    gear:ClearAllPoints()
    if close then
      gear:SetPoint("RIGHT", close, "LEFT", size * style.offset, 0)
    else
      gear:SetPoint("TOPRIGHT", f, "TOPRIGHT", -24, 0)
    end
    look()
  end
  fit()
  self.fitGear = fit   -- also on every OnShow (set below)
  if close then close:HookScript("OnSizeChanged", fit) end
  gear:SetScript("OnMouseDown", function() pressed = true; look() end)
  gear:SetScript("OnMouseUp", function() pressed = false; look() end)
  if style.highlight and gear.SetHighlightAtlas then
    gear:SetHighlightAtlas(style.highlight, "ADD")
  else
    gear:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
  end
  gear:SetScript("OnClick", function() App.commands.options() end)
  gear:SetScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
    GameTooltip:SetText("Options")
    GameTooltip:Show()
  end)
  gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
  self.optionsButton = gear

  self.icon = f:CreateTexture(nil, "ARTWORK")
  self.icon:SetSize(28, 28)
  self.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -28)
  self.title = f:CreateFontString(nil, "OVERLAY")
  self.title:SetFontObject(GameFontNormalLarge)
  self.title:SetJustifyH("LEFT")
  self.title:SetPoint("TOPLEFT", f, "TOPLEFT", 48, -34)
  self.title:SetWidth(WIDTH - 300)

  self.quantity = Kit.Spinner(f, "SupplyChainQuantity", 1, function(n)
    if self.onQuantity then self.onQuantity(n) end
  end)
  self.quantity:SetPoint("TOPRIGHT", f, "TOPRIGHT", -36, -32)
  self.quantityUp = _G.SupplyChainQuantityUp
  self.quantityDown = _G.SupplyChainQuantityDown
  self.quantityLabel = f:CreateFontString(nil, "OVERLAY")
  self.quantityLabel:SetFontObject(GameFontNormal)
  self.quantityLabel:SetPoint("RIGHT", self.quantity, "LEFT", -10, 0)
  self.quantityLabel:SetText("How many to make")

  local inset = Kit.PlaceInset(f, 64, 28)
  local _, content = Kit.Scroll(inset, CONTENT_WIDTH)
  self.canvas = Kit.Canvas(content, CONTENT_WIDTH)

  self.action = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  self.action:SetSize(170, 22)
  self.action:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 4)
  self.footer = f:CreateFontString(nil, "OVERLAY")
  self.footer:SetFontObject(GameFontHighlight)
  self.footer:SetJustifyH("RIGHT")
  self.footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -190, 9)

  Kit.Tabs(f, TABS, function(id)
    self.tab = id
    self:render()
  end)
  PanelTemplates_SetTab(f, self.tab)
  f:SetScript("OnShow", function()
    self.fitGear()
    App:Invalidate()
    self:render()
  end)
end

-- Opens on a tab (keeps the current one when tab is nil).
function App:ShowMain(tab)
  Window:create()
  if tab then
    Window.tab = tab
    PanelTemplates_SetTab(Window.frame, tab)
  end
  if Window.frame:IsShown() then
    Window:render()
  else
    App:PlaceMain()
    Window.frame:Show()
  end
end

-- Toggles the window; on a tab other than the shown one it switches instead.
function App:ToggleMain(tab)
  local f = Window.frame
  if f and f:IsShown() and (tab == nil or tab == Window.tab) then
    f:Hide()
  else
    self:ShowMain(tab)
  end
end

function App:ShowTaskList()
  self:ShowMain(Window.TAB_TASKS)
end

-- The profession window opening never opens our window (#19). If ours is already
-- open it moves beside it and keeps its tab: the recipe the profession window selects
-- as it opens mustn't switch it. Closing the profession window leaves ours as it is.
local function besideProfessions()
  local f = Window.frame
  if not (f and f:IsShown()) then return end
  Window.keepTabUntil = GetTime() + 1
  App:PlaceMain()
  Window:render()
end

-- Our own tab at the bottom right of the profession window: the game's tab art with
-- Supply Chain's icon instead of a label. It opens and closes the window on the Chain
-- tab. It is a separate frame of ours, not one of that window's tabs: its own click
-- handler replaces the template's, so the profession window's tabs are never touched.
local TAB_WIDTH, ICON_SIZE = 56, 20
local function makeProfessionTab()
  local tab = CreateFrame("Button", "SupplyChainProfessionTab", ProfessionsFrame, "PanelTabButtonTemplate")
  tab:SetText("")
  tab:SetPoint("TOPRIGHT", ProfessionsFrame, "BOTTOMRIGHT", -12, 2)
  local function look()
    if PanelTemplates_TabResize then PanelTemplates_TabResize(tab, 0, TAB_WIDTH) end
    if PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end   -- an unpicked tab's look
  end
  look()
  tab:HookScript("OnShow", look)   -- after the template's own OnShow resizes it to its (empty) label
  local icon = tab:CreateTexture(nil, "OVERLAY")
  icon:SetSize(ICON_SIZE, ICON_SIZE)
  icon:SetTexture(Kit.ICON)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- without the icon's own border
  icon:SetPoint("CENTER", tab.Text or tab, "CENTER", 0, 0)
  tab.icon = icon
  tab:SetScript("OnClick", function()
    if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
    App:ToggleMain(Window.TAB_CHAIN)
  end)
  tab:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Supply Chain")
    GameTooltip:AddLine("Open / close the Supply Chain window", 1, 1, 1)
    GameTooltip:Show()
  end)
  tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return tab
end

local hooked = false
local function hookProfessions()
  if hooked or not ProfessionsFrame then return end
  hooked = true
  ProfessionsFrame:HookScript("OnShow", besideProfessions)
  Window.professionTab = makeProfessionTab()
  if ProfessionsFrame:IsShown() then besideProfessions() end
end

App:OnEnableDo(function(app)
  local events = {}
  LibStub("AceEvent-3.0"):Embed(events)
  hookProfessions()
  if not hooked then
    app:SafeRegister(events, "ADDON_LOADED", function(_, name)
      if name == "Blizzard_Professions" then
        hookProfessions()
        events:UnregisterEvent("ADDON_LOADED")
      end
    end)
  end
  app.commands.chain = function() app:ToggleMain(Window.TAB_CHAIN) end
  app.commands.tasks = function() app:ToggleMain(Window.TAB_TASKS) end
  app.commands.list = function() app:ToggleMain(Window.TAB_SHOPPING) end
  app:RegisterWindow(Window)
end)

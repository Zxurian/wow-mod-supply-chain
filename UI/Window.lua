-- The Supply Chain window: one game-style window with three tabs (Chain, Task
-- List, Shopping List). It is opened and closed only by the player (minimap button,
-- slash commands, our tab under the profession window), never by the profession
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

-- The "Purchase All" box left of the quantity: shown with checked, onChange(checked)
-- called on a click; hidden when shown is false.
function Window:ShowPurchaseAll(shown, checked, onChange)
  self.purchaseAll:SetShown(shown)
  self.purchaseAllLabel:SetShown(shown)
  self.purchaseAll:SetChecked(checked and true or false)
  self.onPurchaseAll = onChange
end

function Window:render()
  if not (self.frame and self.frame:IsShown()) then return end
  local c = self.canvas
  c:Reset()
  self:ShowQuantity(false)
  self:ShowPurchaseAll(false)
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
-- Our own tab (along the bottom) is left out.
local function sideRoom()
  local pf = ProfessionsFrame
  local right = pf.GetRight and pf:GetRight()
  local room = 0
  if right then
    for _, child in ipairs({ pf:GetChildren() }) do
      local r = child ~= Window.professionTab and child.GetRight and child:IsShown() and child:GetRight()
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

  local inset = Kit.PlaceInset(f, 64, 28)
  local _, content = Kit.Scroll(inset, CONTENT_WIDTH)
  self.canvas = Kit.Canvas(content, CONTENT_WIDTH)

  self.action = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  self.action:SetSize(170, 22)
  self.action:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 4)

  -- In the bottom bar, left of the action button (its arrows sit right of the box).
  self.quantity = Kit.Spinner(f, "SupplyChainQuantity", 1, function(n)
    if self.onQuantity then self.onQuantity(n) end
  end)
  self.quantity:SetPoint("RIGHT", self.action, "LEFT", -30, 0)
  self.quantityUp = _G.SupplyChainQuantityUp
  self.quantityDown = _G.SupplyChainQuantityDown
  self.quantityLabel = f:CreateFontString(nil, "OVERLAY")
  self.quantityLabel:SetFontObject(GameFontNormal)
  self.quantityLabel:SetPoint("RIGHT", self.quantity, "LEFT", -10, 0)
  self.quantityLabel:SetText("How many to make")
  -- Left of "How many to make": the Purchase All box, its label right of it (clicking
  -- the label clicks the box).
  self.purchaseAllLabel = f:CreateFontString(nil, "OVERLAY")
  self.purchaseAllLabel:SetFontObject(GameFontNormal)
  self.purchaseAllLabel:SetPoint("RIGHT", self.quantityLabel, "LEFT", -24, 0)
  self.purchaseAllLabel:SetText("Purchase All")
  self.purchaseAll = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  self.purchaseAll:SetSize(22, 22)
  self.purchaseAll:SetPoint("RIGHT", self.purchaseAllLabel, "LEFT", -2, 0)
  self.purchaseAll:SetHitRectInsets(0, -(self.purchaseAllLabel:GetStringWidth() + 4), 0, 0)
  self.purchaseAll:SetScript("OnClick", function(btn)
    if self.onPurchaseAll then self.onPurchaseAll(btn:GetChecked() and true or false) end
  end)
  self.purchaseAll:SetScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_TOP")
    GameTooltip:SetText("Purchase All")
    GameTooltip:AddLine("Add the work order so that all supplies (except vendor items) are bought "
                        .. "from the Auction House: items in your bags and bank are not used.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  self.purchaseAll:SetScript("OnLeave", function() GameTooltip:Hide() end)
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
    App:ClearAlerts()   -- the window is open: the task alert has done its job
    self:syncProfessionTab()
    self.fitGear()
    App:Invalidate()
    self:render()
  end)
  f:SetScript("OnHide", function() self:syncProfessionTab() end)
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

-- Our own tab along the profession window's bottom, right after its tabs (Recipes,
-- Specializations, ...) and drawn like them: the game's panel-tab template, with Supply
-- Chain's icon before the label "Supply Chain". It opens and closes the window on the
-- Chain tab and shows as picked while the window is open. It is a frame of ours, not
-- one of that window's tabs: its own click handler replaces the template's, so the
-- profession window's tabs are never touched.
--
-- Other addons add bottom tabs too, and may hang theirs right of the last tab, which
-- can be ours. So ours is only ever anchored to the profession window itself, at the
-- place worked out from the tabs left of it, and tabs that hang (however indirectly)
-- from ours are not counted: no anchor loop is possible, and it doesn't leapfrog them.
local TAB_TEMPLATE = "PanelTabButtonTemplate"
local ICON_SIZE, ICON_GAP = 16, 4
local TAB_GAP = 3                    -- right of the last tab
local TAB_LEFT, TAB_DOWN = 22, 2     -- where the profession window's own tab row starts
local TAB_PAD, TAB_MIN, TAB_MAX = 15, 36, 220

-- Whether frame is anchored, directly or through other frames, to target.
local function hangsFrom(frame, target, depth)
  depth = depth or 0
  if depth > 20 or not (frame and frame.GetNumPoints) then return false end
  for i = 1, frame:GetNumPoints() do
    local _, rel = frame:GetPoint(i)
    if rel == target or (rel and rel ~= frame and hangsFrom(rel, target, depth + 1)) then return true end
  end
  return false
end

-- The profession window's bottom tabs (its own tab row and other addons' tabs): its
-- shown children lying wholly below it, other than ours and those hanging from ours.
local function bottomTabs(pf, own)
  local bottom, tabs = pf:GetBottom(), {}
  if not bottom then return tabs end
  for _, child in ipairs({ pf:GetChildren() }) do
    local top = child ~= own and child:IsShown() and child.GetTop and child:GetTop()
    if top and top <= bottom + 6 and not hangsFrom(child, own) then tabs[#tabs + 1] = child end
  end
  return tabs
end

-- Right of the rightmost bottom tab, level with it; where the window's own tab row
-- starts when there is none.
local function placeProfessionTab()
  local tab, pf = Window.professionTab, ProfessionsFrame
  if not (tab and pf) then return end
  local edge, top
  for _, t in ipairs(bottomTabs(pf, tab)) do
    local r = t:GetRight()
    if r and (not edge or r > edge) then edge, top = r, t:GetTop() end
  end
  tab:ClearAllPoints()
  local pfLeft, pfBottom = pf:GetLeft(), pf:GetBottom()
  if edge and top and pfLeft and pfBottom then
    tab:SetPoint("TOPLEFT", pf, "BOTTOMLEFT", edge - pfLeft + TAB_GAP, top - pfBottom)
  else
    tab:SetPoint("TOPLEFT", pf, "BOTTOMLEFT", TAB_LEFT, TAB_DOWN)
  end
end

-- The label sits right of centre, leaving room for the icon on its left. Picking and
-- unpicking a tab moves its label up and down: keep that height, set our own x.
local function nudgeLabel(tab)
  local label = tab.label
  if not (label and label.GetPoint) then return end
  local point, rel, relPoint, _, y = label:GetPoint(1)
  label:SetPoint(point or "CENTER", rel or tab, relPoint or "CENTER", (ICON_SIZE + ICON_GAP) / 2, y or 0)
end

function Window:syncProfessionTab()
  local tab = self.professionTab
  if not tab then return end
  local picked = self.frame and self.frame:IsShown() or false
  tab.picked = picked
  if picked and PanelTemplates_SelectTab then
    PanelTemplates_SelectTab(tab)
    tab:Enable()   -- a picked tab is disabled; ours must still close the window
  elseif not picked and PanelTemplates_DeselectTab then
    PanelTemplates_DeselectTab(tab)
  end
  nudgeLabel(tab)
end

local function makeProfessionTab()
  local tab = CreateFrame("Button", "SupplyChainProfessionTab", ProfessionsFrame, TAB_TEMPLATE)
  tab:SetText("Supply Chain")
  local shift = (ICON_SIZE + ICON_GAP) / 2
  tab.selectedTextX, tab.deselectedTextX = shift, shift
  tab.label = tab.Text or tab:GetFontString()
  local icon = tab:CreateTexture(nil, "OVERLAY")
  icon:SetSize(ICON_SIZE, ICON_SIZE)
  icon:SetTexture(Kit.ICON)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- without the icon's own border
  icon:SetPoint("RIGHT", tab.label or tab, tab.label and "LEFT" or "CENTER", -ICON_GAP, 0)
  tab.icon = icon
  -- Wide enough for icon and label, after the template's own OnShow sizes it to its label
  -- alone (and caps it narrower than ours needs).
  local function look()
    if PanelTemplates_TabResize then
      PanelTemplates_TabResize(tab, TAB_PAD + ICON_SIZE + ICON_GAP, nil, TAB_MIN, TAB_MAX)
    end
    Window:syncProfessionTab()
  end
  look()
  tab:HookScript("OnShow", look)
  tab:SetScript("OnClick", function()
    if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
    App:ToggleMain(Window.TAB_CHAIN)
    Window:syncProfessionTab()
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

-- The profession window lays out its tabs as it shows, and again when it shows another
-- profession (some have no Specializations tab): place ours then, and on the next frame.
local function onProfessionsShown()
  placeProfessionTab()
  App:Later(placeProfessionTab)
  Window:syncProfessionTab()
  besideProfessions()
end

local hooked = false
local function hookProfessions()
  if hooked or not ProfessionsFrame then return end
  hooked = true
  Window.professionTab = makeProfessionTab()
  ProfessionsFrame:HookScript("OnShow", onProfessionsShown)
  if type(ProfessionsFrame.UpdateTabs) == "function" then
    hooksecurefunc(ProfessionsFrame, "UpdateTabs", function()
      placeProfessionTab()
      App:Later(placeProfessionTab)
    end)
  end
  if ProfessionsFrame:IsShown() then onProfessionsShown() end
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

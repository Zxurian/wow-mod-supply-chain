-- The task alert: a pulsing Supply Chain icon just off the minimap's bottom-left corner.
-- It shows when a window opens that has something on the Task List to do there (a
-- merchant or the Auction House selling what the list still needs, a mailbox with mail
-- to send or purchases to pick up, a bank holding items to fetch, a profession window
-- with crafts ready) and when a character logs in with tasks waiting. Supply Chain's
-- window never opens by itself for these. Clicking the icon opens the window on the
-- Task List, or on the Shopping List at the Auction House; the icon goes when it is
-- clicked, when the window opens, or when the window that raised it closes (and nothing
-- else still asks for it).
local _, ns = ...
local App = ns.App
local Tasks = ns.Tasks

local Alert = {}
LibStub("AceEvent-3.0"):Embed(Alert)
ns.Alert = Alert

local SIZE = 68
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"   -- a white disc: crops to a circle
local GLOW = "Interface\\GLUES\\Models\\UI_Draenei\\GenericGlow64"  -- a soft round glow
local button
local reasons = {}   -- [key] = text for the tooltip
local order = { "login", "merchant", "ah", "mail", "bank", "profession" }

-- Where the player left it (App.profile.alertPos, on UIParent), else just off the
-- minimap's bottom-left corner.
local function place()
  local pos = App.profile.alertPos
  button:ClearAllPoints()
  if pos and pos.point then
    button:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
  else
    button:SetPoint("TOPRIGHT", Minimap, "BOTTOMLEFT", 0, 0)
  end
end

local function create()
  button = CreateFrame("Button", "SupplyChainAlertButton", UIParent)
  button:SetSize(SIZE, SIZE)
  button:SetFrameStrata("HIGH")
  button:SetMovable(true)
  button:SetClampedToScreen(true)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  place()

  -- A glow behind the circle; only its rim shows past the icon, as a halo. Two layers
  -- added together make it brighter than one.
  local function glowLayer(sub)
    local t = button:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetSize(SIZE * 2.2, SIZE * 2.2)
    t:SetPoint("CENTER")
    t:SetTexture(GLOW)
    t:SetBlendMode("ADD")
    t:SetVertexColor(1, 0.85, 0.35, 1)
    return t
  end
  local glow1, glow2 = glowLayer(0), glowLayer(1)
  button.glow = glow1

  -- The icon, cropped to a circle; no border.
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexture(ns.Kit.ICON)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local mask = button:CreateMaskTexture()
  mask:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mask:SetAllPoints(icon)
  icon:AddMaskTexture(mask)
  button.icon = icon

  -- Mouse-over: the circle lightens.
  local hl = button:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetTexture(ROUND)
  hl:SetBlendMode("ADD")
  hl:SetAlpha(0.2)

  -- The pulse: the glow swells and dims, round and round; the icon stays put.
  local pulse = button:CreateAnimationGroup()
  pulse:SetLooping("BOUNCE")
  for _, glow in ipairs({ glow1, glow2 }) do
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetTarget(glow)
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.45)
    fade:SetDuration(0.8)
    fade:SetSmoothing("IN_OUT")
    local swell = pulse:CreateAnimation("Scale")
    swell:SetTarget(glow)
    swell:SetScaleFrom(1, 1)
    swell:SetScaleTo(0.8, 0.8)
    swell:SetDuration(0.8)
    swell:SetSmoothing("IN_OUT")
  end
  button.pulse = pulse

  button:SetScript("OnDragStart", function(self) self:StartMoving() end)
  button:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint(1)
    App.profile.alertPos = { point = point, relPoint = relPoint, x = x, y = y }
  end)

  button:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then   -- back to its place by the minimap
      App.profile.alertPos = nil
      place()
      return
    end
    local atAH = reasons.ah ~= nil
    App:ClearAlerts()
    if atAH then App:ShowShoppingList() else App:ShowTaskList() end
  end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Supply Chain")
    for _, key in ipairs(order) do
      if reasons[key] then GameTooltip:AddLine(reasons[key], 1, 1, 1, true) end
    end
    GameTooltip:AddLine(reasons.ah and "Click: open the Shopping List" or "Click: open the Task List",
      0.6, 0.6, 0.6)
    GameTooltip:AddLine("Drag: move    Right-click: back by the minimap", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  button:Hide()
end

local function update()
  if not button then create() end
  if next(reasons) then
    button:Show()
    if not button.pulse:IsPlaying() then button.pulse:Play() end
  else
    button.pulse:Stop()
    button:Hide()
  end
end

-- Shows the alert for key (one of `order`) with a line for its tooltip.
function App:RaiseAlert(key, text)
  reasons[key] = text
  update()
end

-- Drops key's reason; the icon goes once no reason is left.
function App:ClearAlert(key)
  if reasons[key] == nil then return end
  reasons[key] = nil
  update()
end

function App:ClearAlerts()
  wipe(reasons)
  if button then update() end
end

function App:AlertShown()
  return button ~= nil and button:IsShown()
end

--------------------------------------------------------------------------------
-- What each window has to do on the Task List (this character's open steps)
--------------------------------------------------------------------------------

-- This character's open steps that are ready (nothing they wait on is left), with the
-- session view-model.
local function readySteps(app)
  local s = app:Compute()
  local out = {}
  for _, step in ipairs(s.steps) do
    if step.char == app.charKey and not Tasks.isDone(step, s.obs, app.global.overrides, s.latched)
      and Tasks.ready(step, s.byId, s.obs, app.global.overrides, s.latched) then
      out[#out + 1] = step
    end
  end
  return out, s
end

-- Mail to send from here, or purchases waiting in the mailbox.
function Alert.mailWork(app)
  local steps, s = readySteps(app)
  for _, step in ipairs(steps) do
    if step.kind == "mail" then return true end
    if step.kind == "buy" and Tasks.inMailbox(step, s.obs) > 0 then return true end
  end
  return false
end

-- Items to obtain that are already in this character's bank.
function Alert.bankWork(app)
  local steps, s = readySteps(app)
  for _, step in ipairs(steps) do
    if step.kind == "buy" and Tasks.inBank(step, s.obs) > 0 then return true end
  end
  return false
end

-- Crafts ready for this profession (any profession when it isn't known).
function Alert.craftWork(app, profession)
  local steps = readySteps(app)
  for _, step in ipairs(steps) do
    if step.kind == "craft" then
      local r = app.global.recipes[step.recipeID]
      if not profession or not (r and r.profession) or r.profession == profession then return true end
    end
  end
  return false
end

local function openProfession()
  local T = C_TradeSkillUI
  local base = T and T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  local name = ns.Capture.professionName(base and base.professionName)
  if name == "" then return nil end
  return name
end

App:OnEnableDo(function(app)
  app:SafeRegister(Alert, "MAIL_SHOW", function()
    app:Later(function()
      if Alert.mailWork(app) then app:RaiseAlert("mail", "Mailbox: mail to send or purchases to pick up") end
    end)
  end)
  app:SafeRegister(Alert, "MAIL_CLOSED", function() app:ClearAlert("mail") end)
  app:SafeRegister(Alert, "BANKFRAME_OPENED", function()
    -- The bank's contents are counted a moment after it opens (Game/Inventory.lua).
    app:Throttle("alertBank", 1, function()
      if Alert.bankWork(app) then app:RaiseAlert("bank", "Bank: items on the Task List to take out") end
    end)
  end)
  app:SafeRegister(Alert, "BANKFRAME_CLOSED", function() app:ClearAlert("bank") end)
  app:SafeRegister(Alert, "TRADE_SKILL_SHOW", function()
    app:Throttle("alertProfession", 1, function()
      local profession = openProfession()
      if Alert.craftWork(app, profession) then
        app:RaiseAlert("profession", (profession or "Profession") .. ": crafts on the Task List are ready")
      end
    end)
  end)
  app:SafeRegister(Alert, "TRADE_SKILL_CLOSE", function() app:ClearAlert("profession") end)
  -- OnEnable runs at PLAYER_LOGIN; tasks are worked out once the bags are counted.
  C_Timer.After(5, function()
    local n = app:Compute().pending
    if n > 0 then
      app:RaiseAlert("login", n .. (n == 1 and " task" or " tasks") .. " waiting on this character")
    end
  end)
end)

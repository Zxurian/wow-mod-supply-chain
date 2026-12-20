-- First-run Welcome window: how to start, and a checklist of this character's crafting
-- professions, ticked as each is opened. Shown at login while one is still unopened,
-- and any time by /sc welcome or the Options button.
local _, ns = ...
local App = ns.App
local Kit = ns.Kit

local WIDTH, HEIGHT = 420, 330
local CONTENT_WIDTH = WIDTH - 50

local WelcomeWindow = {}

local function line(c, text)
  local fs = c:Text(8, c.y, CONTENT_WIDTH - 16, text, { wrap = true, font = GameFontHighlight })
  c.y = c.y + math.max(14, fs:GetStringHeight()) + 6
end

function WelcomeWindow:render()
  local c, char = self.canvas, App.global.chars[App.charKey]
  c:Reset()
  line(c, "Supply Chain works out the cheapest way to craft anything, then walks you through doing it.")
  local list = ns.Welcome.checklist(App.global, App.charKey)
  if #list == 0 then
    line(c, "This character has no crafting profession. Log in on your crafters and open their professions.")
  else
    line(c, "1. Open each of your professions once, so Supply Chain can learn its recipes:")
    local allOpened = true
    for _, e in ipairs(list) do
      local check = c:Check(24, c.y, e.opened)
      check:Disable()
      c:Text(50, c.y + 3, CONTENT_WIDTH - 60, e.profession)
      c.y = c.y + 22
      if not e.opened then allOpened = false end
    end
    c.y = c.y + 4
    if allOpened then
      if char then char.welcomeDone = true end
      line(c, "All set: every profession on this character is recorded.")
    end
  end
  line(c, "2. Pick a recipe in a profession window: the Chain tab shows the cheapest way to make it.")
  line(c, "3. Click Add Work Order, then follow the Task List (/sc). At the Auction House, Get Latest Prices gets exact prices.")
  c.y = c.y + 6
  c:Button(8, c.y, 100, 24, "Close", function() self.frame:Hide() end)
  c:Button(116, c.y, 140, 24, "Don't show again", function()
    local ch = App.global.chars[App.charKey]
    if ch then ch.welcomeDone = true end
    self.frame:Hide()
  end)
  c.y = c.y + 30
  c:Finish()
end

function WelcomeWindow:Show()
  if not self.frame then
    local f = Kit.Window("SupplyChainWelcome", "Welcome to Supply Chain", WIDTH, HEIGHT,
                         { movable = true, escape = true, strata = "DIALOG" })
    self.frame = f
    local inset = Kit.PlaceInset(f, 30, 28)
    local _, content = Kit.Scroll(inset, CONTENT_WIDTH)
    self.canvas = Kit.Canvas(content, CONTENT_WIDTH)
  end
  self:render()
  self.frame:Show()
end

function WelcomeWindow:refresh()
  if self.frame and self.frame:IsShown() then self:render() end
end

App:OnEnableDo(function(app)
  app:RegisterWindow(WelcomeWindow)
  app.commands.welcome = function() WelcomeWindow:Show() end
  -- OnEnable runs at PLAYER_LOGIN.
  C_Timer.After(5, function()
    if ns.Welcome.shouldShow(app.global, app.charKey) then WelcomeWindow:Show() end
  end)
end)

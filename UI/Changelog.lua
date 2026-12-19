-- In-game changelog window (from the generated Changelog.lua): the newest entry only,
-- shown on login when the addon version changed since this account last saw it.
local _, ns = ...
local App = ns.App
local Kit = ns.Kit

local WIDTH, HEIGHT = 520, 440
local CONTENT_WIDTH = WIDTH - 50
local SECTION_COLOR = "|cff66ccff"   -- group headings, apart from the gold version header

local ChangelogWindow = {}

function ChangelogWindow:Show(entries)
  if not self.frame then
    local f = Kit.Window("SupplyChainChangelog", "Supply Chain — Changelog", WIDTH, HEIGHT,
                         { movable = true, escape = true })
    self.frame = f
    local inset = Kit.PlaceInset(f, 30, 28)
    local _, content = Kit.Scroll(inset, CONTENT_WIDTH)
    self.canvas = Kit.Canvas(content, CONTENT_WIDTH)
  end
  local c = self.canvas
  c:Reset()
  for _, entry in ipairs(entries) do
    c:Header("Version " .. entry.version .. "   " .. Kit.GREY .. entry.date .. "|r")
    for i, section in ipairs(entry.sections) do
      if section.title then
        c.y = c.y + (i > 1 and 10 or 4)
        c:Text(8, c.y, CONTENT_WIDTH - 16, SECTION_COLOR .. section.title .. "|r", { font = GameFontNormal })
        c.y = c.y + 18
      end
      for _, line in ipairs(section.lines) do
        c:Text(16, c.y, 12, Kit.YELLOW .. "•|r", { font = GameFontHighlight })
        local fs = c:Text(30, c.y, CONTENT_WIDTH - 40, ns.Versioning.markup(line),
                          { wrap = true, font = GameFontHighlight })
        c.y = c.y + math.max(14, fs:GetStringHeight()) + 7
      end
    end
  end
  c:Finish()
  self.frame:Show()
end

local function addonVersion()
  if C_AddOns and C_AddOns.GetAddOnMetadata then
    return C_AddOns.GetAddOnMetadata("SupplyChain", "Version")
  end
  return nil
end

App:OnEnableDo(function(app)
  app.commands.changelog = function() ChangelogWindow:Show(ns.Versioning.latest(ns.Changelog)) end
  -- OnEnable runs at PLAYER_LOGIN.
  C_Timer.After(3, function()
    local current = addonVersion()
    if not current then return end
    local global = app.global
    if ns.Versioning.shouldShow(global.lastSeenVersion, current, app.profile.showChangelog) then
      local entries = ns.Versioning.latest(ns.Changelog)
      if #entries > 0 then ChangelogWindow:Show(entries) end
    end
    global.lastSeenVersion = current
  end)
end)

-- First-run Welcome checklist: which crafting professions of a character have been
-- opened. Pure Lua: no WoW API calls.
local _, ns = ...

local Welcome = {}
ns.Welcome = Welcome

-- { { profession = name, opened = bool }, ... } sorted by name. A profession counts as
-- opened when its window was opened since 0.8.0, or when a recipe of it is already
-- known to this character (data recorded earlier).
function Welcome.checklist(global, charKey)
  local char = global.chars[charKey]
  if not char then return {} end
  local fromKnown = {}
  for id, who in pairs(global.known) do
    local r = global.recipes[id]
    if who[charKey] and r and r.profession then fromKnown[r.profession] = true end
  end
  local list = {}
  for name in pairs(char.professions or {}) do
    if ns.Capture.CRAFTING[name] then
      local opened = (char.opened and char.opened[name]) or fromKnown[name] or false
      list[#list + 1] = { profession = name, opened = opened and true or false }
    end
  end
  table.sort(list, function(a, b) return a.profession < b.profession end)
  return list
end

function Welcome.shouldShow(global, charKey)
  local char = global.chars[charKey]
  if not char or char.welcomeDone then return false end
  for _, e in ipairs(Welcome.checklist(global, charKey)) do
    if not e.opened then return true end
  end
  return false
end

-- Changelog-on-update decisions. Pure Lua: no WoW API calls.
local _, ns = ...

local Versioning = {}
ns.Versioning = Versioning

-- Show the changelog when enabled and the version differs from the last one seen
-- on this account (first install: lastSeen == nil -> show).
function Versioning.shouldShow(lastSeen, current, enabled)
  return (enabled and lastSeen ~= current) and true or false
end

-- The newest entry alone (changelog is newest first), as a list: the changelog
-- window shows only what the current version changed.
function Versioning.latest(changelog)
  local newest = changelog and changelog[1]
  return newest and { newest } or {}
end

-- CHANGELOG.md inline markup as WoW colour codes: **bold** in gold, `code` in pale green.
function Versioning.markup(text)
  text = text:gsub("%*%*(.-)%*%*", "|cffffd100%1|r")
  text = text:gsub("`(.-)`", "|cff9fdf9f%1|r")
  return text
end

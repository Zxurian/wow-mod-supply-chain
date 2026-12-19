-- Generates Changelog.lua and RELEASE_NOTES.md from CHANGELOG.md (the source of truth).
-- RELEASE_NOTES.md is the newest entry alone: .pkgmeta names it as the packager's
-- changelog, so a release's notes (GitHub and CurseForge) say only what it changed.
--   Script:  lua tools/gen_changelog.lua CHANGELOG.md Changelog.lua [RELEASE_NOTES.md]
--   Module:  require("tools.gen_changelog").generate(markdownString) -> luaSourceString
--            require("tools.gen_changelog").releaseNotes(markdownString) -> markdownString
-- CHANGELOG.md format: newest first, "## [x.y.z] - YYYY-MM-DD" headings, "- " bullet lines,
-- optionally grouped under "### Group" headings (lines before the first one form an untitled group).
local M = {}

local HEADER = "-- GENERATED from CHANGELOG.md by tools/gen_changelog.lua. Do not edit.\n"

function M.parse(md)
  local entries, current, section = {}, nil, nil
  for line in (md .. "\n"):gmatch("([^\n]*)\n") do
    line = line:gsub("\r$", "")
    local version, date = line:match("^##%s*%[([^%]]+)%]%s*%-%s*(%S+)")
    local title = line:match("^###%s+(.-)%s*$")
    if version then
      current, section = { version = version, date = date, sections = {} }, nil
      entries[#entries + 1] = current
    elseif current and title then
      section = { title = title, lines = {} }
      current.sections[#current.sections + 1] = section
    elseif current then
      local bullet = line:match("^%-%s+(.*)$")
      if bullet then
        if not section then
          section = { lines = {} }
          current.sections[#current.sections + 1] = section
        end
        section.lines[#section.lines + 1] = bullet
      end
    end
  end
  return entries
end

function M.generate(md)
  local out = { HEADER, "local _, ns = ...\n\nns.Changelog = {\n" }
  for _, e in ipairs(M.parse(md)) do
    out[#out + 1] = string.format("  {\n    version = %q,\n    date = %q,\n    sections = {\n", e.version, e.date)
    for _, sec in ipairs(e.sections) do
      out[#out + 1] = "      {\n"
      if sec.title then out[#out + 1] = string.format("        title = %q,\n", sec.title) end
      out[#out + 1] = "        lines = {\n"
      for _, l in ipairs(sec.lines) do
        out[#out + 1] = string.format("          %q,\n", l)
      end
      out[#out + 1] = "        },\n      },\n"
    end
    out[#out + 1] = "    },\n  },\n"
  end
  out[#out + 1] = "}\n"
  return table.concat(out)
end

-- The first "## [x.y.z]" section, heading included, up to the next one.
function M.releaseNotes(md)
  local out, inside = {}, false
  for line in (md .. "\n"):gmatch("([^\n]*)\n") do
    line = line:gsub("\r$", "")
    if line:match("^##%s*%[") then
      if inside then break end
      inside = true
    end
    if inside then out[#out + 1] = line end
  end
  while #out > 0 and out[#out]:match("^%s*$") do out[#out] = nil end
  return #out > 0 and table.concat(out, "\n") .. "\n" or ""
end

local function write(path, content)
  local o = assert(io.open(path, "wb"))
  o:write(content)
  o:close()
  print("wrote " .. path)
end

local function runAsScript()
  local input, output, notes = arg[1], arg[2], arg[3]
  assert(input and output, "usage: lua tools/gen_changelog.lua CHANGELOG.md Changelog.lua [RELEASE_NOTES.md]")
  local f = assert(io.open(input, "rb"))
  local md = f:read("*a")
  f:close()
  write(output, M.generate(md))
  if notes then write(notes, M.releaseNotes(md)) end
end

if arg and arg[0] and arg[0]:match("gen_changelog%.lua$") then
  runAsScript()
end

return M

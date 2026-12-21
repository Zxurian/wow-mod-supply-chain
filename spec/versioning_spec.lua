local H = require("spec.helper")

local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

describe("changelog pipeline", function()
  local gen = require("tools.gen_changelog")

  it("Changelog.lua matches CHANGELOG.md (run `make changelog` after editing it)", function()
    assert.equal(gen.generate(read("CHANGELOG.md")), read("Changelog.lua"))
  end)

  it("RELEASE_NOTES.md is the newest CHANGELOG.md entry (run `make changelog` after editing it)", function()
    assert.equal(gen.releaseNotes(read("CHANGELOG.md")), read("RELEASE_NOTES.md"))
  end)

  it("release notes hold only the newest entry", function()
    local md = "# Changelog\n\nIntro.\n\n## [0.2.0] - 2027-01-02\n- Two\n- Three\n\n## [0.1.0] - 2026-12-11\n- One\n"
    assert.equal("## [0.2.0] - 2027-01-02\n- Two\n- Three\n", gen.releaseNotes(md))
  end)

  it("generates newest-first entries with their lines", function()
    local src = gen.generate("# Changelog\n\n## [0.2.0] - 2027-01-02\n- Two \"quoted\"\n- Three\n\n## [0.1.0] - 2026-12-11\n- One\n")
    assert.truthy(src:find("^%-%- GENERATED from CHANGELOG.md by tools/gen_changelog.lua. Do not edit."))
    local ns = {}
    assert(loadstring(src))("SupplyChain", ns)
    assert.same({
      { version = "0.2.0", date = "2027-01-02", sections = { { lines = { "Two \"quoted\"", "Three" } } } },
      { version = "0.1.0", date = "2026-12-11", sections = { { lines = { "One" } } } },
    }, ns.Changelog)
  end)

  it("groups lines under ### headings", function()
    local src = gen.generate("## [0.2.0] - 2027-01-02\n- Loose\n\n### Chain tab\n- A\n- B\n### Task List\n- C\n")
    local ns = {}
    assert(loadstring(src))("SupplyChain", ns)
    assert.same({ { version = "0.2.0", date = "2027-01-02", sections = {
      { lines = { "Loose" } },
      { title = "Chain tab", lines = { "A", "B" } },
      { title = "Task List", lines = { "C" } },
    } } }, ns.Changelog)
  end)

  it("Changelog.lua loads into ns", function()
    local ns = {}
    assert(loadfile("Changelog.lua"))("SupplyChain", ns)
    assert.is_table(ns.Changelog[1]); assert.is_string(ns.Changelog[1].version)
  end)
end)

describe("Versioning", function()
  local ns = H.load("Versioning")

  it("shouldShow", function()
    assert.is_true(ns.Versioning.shouldShow(nil, "0.1.0", true))
    assert.is_false(ns.Versioning.shouldShow("0.1.0", "0.1.0", true))
    assert.is_false(ns.Versioning.shouldShow("0.1.0", "0.2.0", false))
    assert.is_true(ns.Versioning.shouldShow("0.1.0", "0.2.0", true))
  end)

  it("markup colours **bold** and `code` and leaves other text alone", function()
    local m = ns.Versioning.markup
    assert.equal("a |cffffd100Bold|r b |cff9fdf9f/sc|r c", m("a **Bold** b `/sc` c"))
    assert.equal("plain * text", m("plain * text"))
  end)

  it("latest returns only the newest entry", function()
    local cl = { { version = "0.3.0" }, { version = "0.2.0" }, { version = "0.1.0" } }
    assert.same({ { version = "0.3.0" } }, ns.Versioning.latest(cl))
    assert.same({}, ns.Versioning.latest({}))
    assert.same({}, ns.Versioning.latest(nil))
  end)
end)

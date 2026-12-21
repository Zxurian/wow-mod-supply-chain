local H = require("spec.helper")

describe("Welcome", function()
  local ns, g
  before_each(function()
    ns = H.load("Plans", "Obs", "DB", "VendorDB", "Capture", "Welcome")
    g = ns.DB.ensure({})
  end)

  local function learn()
    ns.Capture.storeProfessions(g, "Main-R", { { name = "Tailoring", skill = 150 }, { name = "Herbalism", skill = 75 } })
  end

  it("lists every profession of the character, sorted, none opened", function()
    learn()
    assert.same({ { profession = "Herbalism", opened = false }, { profession = "Tailoring", opened = false } },
                ns.Welcome.checklist(g, "Main-R"))
    ns.Capture.storeProfessions(g, "Main-R", { { name = "Fishing", skill = 1 }, { name = "Skinning", skill = 1 } })
    assert.same({ { profession = "Fishing", opened = false }, { profession = "Skinning", opened = false } },
                ns.Welcome.checklist(g, "Main-R"))
    ns.Capture.storeProfessions(g, "Main-R", { { name = "Tailoring", skill = 1 }, { name = "Alchemy", skill = 1 } })
    local list = ns.Welcome.checklist(g, "Main-R")
    assert.equal("Alchemy", list[1].profession); assert.equal("Tailoring", list[2].profession)
  end)

  it("ticks a profession once it is opened", function()
    learn()
    ns.Capture.storeProfession(g, "Main-R", {}, false, "Tailoring")
    assert.same({ { profession = "Herbalism", opened = false }, { profession = "Tailoring", opened = true } },
                ns.Welcome.checklist(g, "Main-R"))
  end)

  it("ticks a profession with recipes recorded before 0.8.0", function()
    learn()
    g.recipes[5] = { recipeID = 5, profession = "Tailoring" }
    g.known[5] = { ["Main-R"] = true }
    assert.is_true(ns.Welcome.checklist(g, "Main-R")[2].opened)
    g.known[5] = { ["Other-R"] = true }
    assert.is_false(ns.Welcome.checklist(g, "Main-R")[2].opened)
  end)

  it("a linked window does not tick it", function()
    learn()
    ns.Capture.storeProfession(g, "Main-R", {}, true, "Tailoring")
    assert.is_false(ns.Welcome.checklist(g, "Main-R")[2].opened)
  end)

  it("shouldShow: not done and something unopened", function()
    learn()
    assert.is_true(ns.Welcome.shouldShow(g, "Main-R"))
    g.chars["Main-R"].welcomeDone = true
    assert.is_false(ns.Welcome.shouldShow(g, "Main-R"))
    g.chars["Main-R"].welcomeDone = nil
    ns.Capture.storeProfession(g, "Main-R", {}, false, "Tailoring")
    assert.is_true(ns.Welcome.shouldShow(g, "Main-R"))
    ns.Capture.storeProfession(g, "Main-R", {}, false, "Herbalism")
    assert.is_false(ns.Welcome.shouldShow(g, "Main-R"))
  end)

  it("a character with no snapshot has nothing", function()
    assert.same({}, ns.Welcome.checklist(g, "Nobody-R"))
    assert.is_false(ns.Welcome.shouldShow(g, "Nobody-R"))
  end)
end)

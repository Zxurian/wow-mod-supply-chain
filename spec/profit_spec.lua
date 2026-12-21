local H = require("spec.helper")
local F = require("spec.fixtures")

local ns = H.load("RecipeDB", "ChainSolver", "Profit")

describe("Profit.compute", function()
  local w, market, recipe
  before_each(function()
    w = F.world()
    market = ns.ChainSolver.solve{ recipeID = 3840, quantity = 1, db = w.db, ctx = w.ctx, prices = w.ps }.market
    recipe = w.db.recipes[3840]
  end)

  it("gives the anchor numbers for gloves x1", function()
    local p = ns.Profit.compute(market, recipe)
    assert.same({ baseCost = 70, fullChainCost = 50, saved = 20, quantityMade = 1 }, p)
  end)

  it("has no base cost when a first-level reagent has no buy price", function()
    w.scrapes[2996] = nil
    local m = ns.ChainSolver.solve{ recipeID = 3840, quantity = 1, db = w.db, ctx = w.ctx, prices = w.ps }.market
    local p = ns.Profit.compute(m, recipe)
    assert.is_nil(p.baseCost); assert.is_nil(p.saved)
    assert.equal(50, p.fullChainCost)
  end)

  it("counts everything the crafts make", function()
    local m = ns.ChainSolver.solve{ recipeID = 9001, quantity = 10, db = w.db, ctx = w.ctx, prices = w.ps }.market
    local p = ns.Profit.compute(m, w.db.recipes[9001])
    assert.equal(12, p.quantityMade); assert.equal(40, p.fullChainCost)
  end)
end)

describe("Profit full chain (review fix)", function()
  it("counts leftovers reused within the chain", function()
    local w = F.world()
    local r = ns.ChainSolver.solve{ recipeID = 9005, quantity = 1, db = w.db, ctx = w.ctx, prices = w.ps }
    local p = ns.Profit.compute(r.full, w.db.recipes[9005])
    assert.equal(10, p.fullChainCost)
  end)
end)

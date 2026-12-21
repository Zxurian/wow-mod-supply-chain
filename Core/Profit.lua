-- Cost panel numbers. Pure Lua: no WoW API calls.
-- Always uses the market tree (full market cost), never the inventory pass:
-- owning materials must not change what a batch costs.
local _, ns = ...

local Profit = {}
ns.Profit = Profit

-- marketRoot: result.market from ChainSolver.solve; recipe: db.recipes[id].
function Profit.compute(marketRoot, recipe)
  local baseCost = 0
  for _, c in ipairs(marketRoot.children or {}) do
    if baseCost == nil or c.buyCost == nil then baseCost = nil else baseCost = baseCost + c.buyCost end
  end
  local full = marketRoot.craftCost
  local quantityMade = marketRoot.crafts * recipe.output.min
  local saved
  if baseCost ~= nil and full ~= nil then saved = baseCost - full end
  return { baseCost = baseCost, fullChainCost = full, saved = saved, quantityMade = quantityMade }
end

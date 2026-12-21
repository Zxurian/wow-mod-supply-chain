-- Third-party AH price sources behind one adapter shape: fn(itemID) -> copper|nil.
-- Pure Lua: the game's global table is passed in as env (a fake table in tests).
local _, ns = ...

local PriceSources = {}
ns.PriceSources = PriceSources

PriceSources.ORDER = { "TSM", "Auctionator", "Auctioneer" }

local function path(env, ...)
  local t = env
  for i = 1, select("#", ...) do
    if type(t) ~= "table" then return nil end
    t = t[select(i, ...)]
  end
  return t
end

local FUNCTIONS = {
  TSM = function(env) return path(env, "TSM_API", "GetCustomPriceValue") end,
  Auctionator = function(env) return path(env, "Auctionator", "API", "v1", "GetAuctionPriceByItemID") end,
  Auctioneer = function(env) return path(env, "AucAdvanced", "API", "GetMarketValue") end,
}

-- TSM price strings the Options let you pick, in menu order, with their labels.
PriceSources.TSM_PRICES = {
  { "dbmarket", "Market value" },
  { "dbminbuyout", "Lowest buyout" },
  { "dbrecent", "Recent value" },
  { "dbhistorical", "Historical value" },
  { "dbregionmarketavg", "Region market value" },
  { "dbregionsaleavg", "Region sale average" },
  { "dbregionhistorical", "Region historical value" },
}
PriceSources.TSM_DEFAULT = "dbmarket"

local function tsmPrice(opts)
  return opts and opts.tsmPrice or PriceSources.TSM_DEFAULT
end

-- opts = { tsmPrice = a TSM price string } | nil
local CALLS = {
  TSM = function(fn, itemID, opts) return fn(tsmPrice(opts), "i:" .. itemID) end,
  Auctionator = function(fn, itemID) return fn("SupplyChain", itemID) end,
  Auctioneer = function(fn, itemID) return fn("item:" .. itemID) end,
}

local DETAILS = {
  TSM = tsmPrice,
  Auctionator = function() return "last scan price" end,
  Auctioneer = function() return "market value" end,
}

local function available(name, env)
  return type(FUNCTIONS[name](env)) == "function"
end

-- Available source names in ORDER, then "Builtin" (always available).
function PriceSources.detect(env)
  local out = {}
  for _, name in ipairs(PriceSources.ORDER) do
    if available(name, env) then out[#out + 1] = name end
  end
  out[#out + 1] = "Builtin"
  return out
end

-- "auto" or a source that isn't installed -> the first detected one.
function PriceSources.resolve(setting, env)
  if setting == "Builtin" then return "Builtin" end
  if FUNCTIONS[setting] and available(setting, env) then return setting end
  return PriceSources.detect(env)[1]
end

-- Returns fn(itemID) -> copper|nil, or nil for "Builtin" / an unknown name.
function PriceSources.adapter(name, env, opts)
  if not FUNCTIONS[name] then return nil end
  return function(itemID)
    local fn = FUNCTIONS[name](env)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(CALLS[name], fn, itemID, opts)
    if not ok or type(v) ~= "number" then return nil end
    return math.floor(v)
  end
end

-- For the price tooltip: { name, detail|nil }, e.g. { name = "TSM", detail = "dbmarket" }.
function PriceSources.describe(name, opts)
  local detail = DETAILS[name]
  return { name = name, detail = detail and detail(opts) or nil }
end

local H = require("spec.helper")

-- A tiny ForeverDB in its own table layout (see Core/ForeverVendors.lua).
local function fdb()
  return {
    meta = { build = "2026-12-24", schema = 1 },
    npc = { [66] = { "Tharynn Bouden" }, [151] = { "Brog Hamfist" }, [200] = { "Grunt Vendor" },
            [300] = { "Kept Vendor" }, [400] = { "City Vendor" } },
    nfac = { [66] = "A", [151] = "AH", [200] = "H" },
    spm = { c66 = { [1429] = { 250, 930, 260, 940 }, [1453] = { 10, 10 } }, c151 = { [1437] = { 1, 1 } } },
    -- world spawns { { continent, x, y, ... } }, for NPCs with no map spots
    spw = { c200 = { { 1, 1600, -4400 } }, c400 = { { 0, -8800, 600 } } },
    -- UI maps { name, parent, type } and their world bounds
    -- { uiMap, continent, area, _, _, _, _, minX, minY, minZ, maxX, maxY, maxZ }
    umap = { [1411] = { "Durotar", 1414, 3, 2 }, [1429] = { "Elwynn Forest", 1415, 3, 2 },
             [1453] = { "Stormwind City", 1415, 3, 0 }, [1415] = { "Eastern Kingdoms", 947, 2, 0 } },
    umaa = { [1] = { 1411, 1, 14, 0, 0, 1, 1, -1716, -7250, -1e6, 1808, -1962, 1e6 },
             [2] = { 1415, 0, 0, 0, 0, 1, 1, -16000, -19199, -1e6, 7466, 16000, 1e6 },
             [3] = { 1429, 0, 12, 0, 0, 1, 1, -10000, -1500, -1e6, -8000, 1500, 1e6 },
             [4] = { 1453, 0, 1519, 0, 0, 1, 1, -9000, 200, -1e6, -8300, 1100, 1e6 } },
    -- item -> vendors
    vend = { [2320] = { 66, 151 }, [2678] = { 66, 200 }, [4289] = { 200, 400 }, [9999] = { 404 } },
    -- vendor -> item -> { price, lot } seen in game
    vp = { [66] = { [2678] = { 10, 5 } }, [300] = { [2321] = { 100, 1 } } },
    -- vendor -> item -> recorded row
    vendx = { [151] = { [2320] = { p = 9, s = 1 } } },
    vlim = { [66] = { [2320] = { 3, 7200 } } },
    -- item -> { buy, sell }: per purchase
    iprice = { [2320] = { 10, 2 }, [2678] = { 10, 1 }, [4289] = { 50, 12 } },
  }
end

-- The client's (localised) map names; 1411 is left to ForeverDB's own name.
local function zoneName(uiMap)
  return ({ [1429] = "Elwynn Forest", [1437] = "Wetlands", [1453] = "Stormwind City" })[uiMap]
end

local ALL = { [2320] = true, [2321] = true, [2678] = true, [4289] = true, [9999] = true }

describe("ForeverVendors", function()
  local ns, v
  before_each(function()
    ns = H.load("ForeverVendors")
    local D = fdb()
    v = ns.ForeverVendors.new(H.foreverAPI(D), D, zoneName):items(ALL)
  end)

  it("names each vendor, its zone and the side it serves", function()
    local r = v[2320]["Tharynn Bouden"]
    assert.equal("Elwynn Forest", r.zone)       -- the map with the most spots
    assert.equal("Alliance", r.faction)
    assert.equal(66, r.npcID)
    assert.is_true(r.foreverDB)
    assert.equal("Horde", v[4289]["Grunt Vendor"].faction)
    assert.is_nil(v[2320]["Brog Hamfist"].faction)  -- friendly to both: serves anyone
  end)

  it("finds the zone from world spawns when an NPC has no map spots: the smallest zone around it", function()
    assert.equal("Durotar", v[4289]["Grunt Vendor"].zone)          -- ForeverDB's name: the client has none
    assert.equal("Stormwind City", v[4289]["City Vendor"].zone)    -- inside Elwynn's bounds too
  end)

  it("prices from the item's base price; what players paid (after their discount) only when it has none", function()
    assert.same({ 10, 5 }, { v[2678]["Tharynn Bouden"].price, v[2678]["Tharynn Bouden"].lot })
    assert.equal(10, v[2320]["Brog Hamfist"].price)       -- recorded at 9: a reputation discount
    assert.equal(10, v[2320]["Tharynn Bouden"].price)
    assert.equal(50, v[4289]["Grunt Vendor"].price)
    assert.equal(100, v[2321]["Kept Vendor"].price)       -- no base price: what was seen
  end)

  it("uses the lot size players saw at any vendor for vendors only the servers list", function()
    local r = v[2678]["Grunt Vendor"]
    assert.equal(10, r.price); assert.equal(5, r.lot)
    assert.equal(1, v[4289]["Grunt Vendor"].lot)
  end)

  it("includes items players saw at a vendor the item's vendor list leaves out", function()
    assert.equal(100, v[2321]["Kept Vendor"].price)
    assert.is_nil(v[2321]["Kept Vendor"].zone)
  end)

  it("carries limited stock", function()
    assert.equal(3, v[2320]["Tharynn Bouden"].stock)
    assert.is_nil(v[2320]["Brog Hamfist"].stock)
  end)

  it("leaves out vendors with no name and items with no price", function()
    assert.is_nil(v[9999])
  end)

  it("knows nothing without ForeverDB", function()
    assert.same({}, ns.ForeverVendors.new(nil, nil, zoneName):items(ALL))
  end)

  it("looks up only the items asked for, each once", function()
    local D = fdb()
    local api, calls = H.foreverAPI(D)
    local fv = ns.ForeverVendors.new(api, D, zoneName)
    local got = fv:items({ [2320] = true })
    assert.is_table(got[2320]); assert.is_nil(got[4289])
    fv:items({ [2320] = true })
    assert.equal(1, calls.GetSources)
  end)
end)

describe("VendorDB.merge", function()
  local ns
  before_each(function() ns = H.load("VendorDB") end)

  it("keeps a vendor seen in game over ForeverDB's record for the same vendor", function()
    local learned = { [1] = { Ann = { price = 7, lot = 1, vendor = "Ann", seenAt = 5 } } }
    local seed = { [1] = { Ann = { price = 9, lot = 1, vendor = "Ann", foreverDB = true },
                           Bob = { price = 8, lot = 1, vendor = "Bob", foreverDB = true } },
                   [2] = { Cy = { price = 3, lot = 1, vendor = "Cy", foreverDB = true } } }
    local m = ns.VendorDB.merge(learned, seed)
    assert.equal(7, m[1].Ann.price); assert.is_nil(m[1].Ann.foreverDB)
    assert.equal(8, m[1].Bob.price)
    assert.equal(3, m[2].Cy.price)
    assert.is_nil(learned[2]); assert.is_nil(learned[1].Bob)   -- the saved data is untouched
  end)

  it("with no seed is the learned data", function()
    local learned = { [1] = { Ann = { price = 7, vendor = "Ann" } } }
    assert.equal(7, ns.VendorDB.merge(learned, nil)[1].Ann.price)
  end)

  it("flatten prefers a vendor in the zone you are in when the price is the same", function()
    local m = { [1] = { Amy = { price = 5, lot = 1, vendor = "Amy", zone = "Far", foreverDB = true },
                        Zed = { price = 5, lot = 1, vendor = "Zed", zone = "Here", foreverDB = true },
                        Cut = { price = 4, lot = 1, vendor = "Cut", zone = "Far", foreverDB = true } } }
    assert.equal("Cut", ns.VendorDB.flatten(m, "Alliance", "Here")[1].vendor)   -- cheaper still wins
    m[1].Cut = nil
    assert.equal("Zed", ns.VendorDB.flatten(m, "Alliance", "Here")[1].vendor)
    assert.equal("Amy", ns.VendorDB.flatten(m, "Alliance")[1].vendor)
  end)

  it("flatten prefers a vendor seen in game when the price is the same", function()
    local m = ns.VendorDB.merge({ [1] = { Zed = { price = 5, lot = 1, vendor = "Zed" } } },
                                { [1] = { Amy = { price = 5, lot = 1, vendor = "Amy", foreverDB = true } } })
    assert.equal("Zed", ns.VendorDB.flatten(m, "Alliance")[1].vendor)
  end)
end)

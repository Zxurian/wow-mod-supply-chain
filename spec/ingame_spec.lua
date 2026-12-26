-- Drives the real Main.lua, Game/ and UI/ files through a fake client (spec/wowmock.lua).
local Mock = require("spec.wowmock")
local H = require("spec.helper")

local SHOULDERS, BOLT, WOOL, THREAD = 4314, 2997, 2592, 2321

local function slot(q, ids)
  local reagents = {}
  for i, id in ipairs(ids) do reagents[i] = { itemID = id } end
  return { required = true, reagentType = 1, quantityRequired = q, reagents = reagents }
end

local function tailoring()
  return { name = "Tailoring", recipes = {
    [3848] = { name = "Double-stitched Woolen Shoulders", learned = true,
               schematic = { outputItemID = SHOULDERS, quantityMin = 1, quantityMax = 1,
                             reagentSlotSchematics = { slot(3, { BOLT }), slot(2, { THREAD }) } } },
    [2964] = { name = "Bolt of Woolen Cloth", learned = true,
               schematic = { outputItemID = BOLT, quantityMin = 1, quantityMax = 1,
                             reagentSlotSchematics = { slot(3, { WOOL }) } } },
  } }
end

local function newWorld(opts)
  opts = opts or {}
  return Mock.new{
    items = opts.items or { [SHOULDERS] = { name = "Double-stitched Woolen Shoulders" },
                            [BOLT] = { name = "Bolt of Woolen Cloth" }, [WOOL] = { name = "Wool Cloth" },
                            [THREAD] = { name = "Fine Thread" } },
    tsm = opts.tsm or { [WOOL] = 50, [BOLT] = 400, [THREAD] = 100, [SHOULDERS] = 3000 },
    professionList = opts.professionList,
    realm = opts.realm, displayRealm = opts.displayRealm,
    regional = opts.regional, surname = opts.surname,
    professionIndices = opts.professionIndices,
    legacyClose = opts.legacyClose,
    foreverDB = opts.foreverDB, foreverAPI = opts.foreverDB and H.foreverAPI(opts.foreverDB),
    foreverLoaded = opts.foreverLoaded, maps = opts.maps,
  }
end

local function chainWorld(opts)
  local w = newWorld(opts):login()
  w:openProfession(tailoring())
  w:selectRecipe(3848)
  w:slashCmd("sc", "chain")
  return w
end

local function text(w, name) return Mock.joined(w.env[name]) end
local function has(haystack, needle) return haystack:find(needle, 1, true) ~= nil end

describe("in game (fake client)", function()
  it("loads and logs in without errors", function()
    local w = newWorld():login()
    assert.is_table(w.ns.App)
    assert.equal("Main Smith", w.ns.App.charKey)
  end)

  describe("minimap button", function()
    it("sits on the minimap edge", function()
      local w = newWorld():login()
      local b = w.env.SupplyChainMinimapButton
      local _, _, _, x, y = b:GetPoint(1)
      local r = math.sqrt(x * x + y * y)
      assert.is_true(r > 99 and r < 115, "radius " .. r)
    end)

    it("left-click opens and closes the window, right-click opens Options", function()
      local w = newWorld():login()
      local b = w.env.SupplyChainMinimapButton
      b:Click("LeftButton"); w:runTimers()
      assert.is_true(w.env.SupplyChainFrame:IsShown())
      b:Click("LeftButton"); w:runTimers()
      assert.is_false(w.env.SupplyChainFrame:IsShown())
      b:Click("RightButton"); w:runTimers()
      assert.equal("dialog:SupplyChain", w.opened[#w.opened])
    end)
  end)

  describe("Supply Chain window", function()
    it("has a gear beside the close button that opens Options", function()
      local w = newWorld():login()
      w.env.SupplyChainMinimapButton:Click("LeftButton"); w:runTimers()
      local gear = w.env.SupplyChainFrameOptionsButton
      assert.is_table(gear)
      local point, rel, relPoint = gear:GetPoint(1)
      assert.equal("RIGHT", point); assert.equal(w.env.SupplyChainFrame.CloseButton, rel); assert.equal("LEFT", relPoint)
      -- the close button's red square (RedButton-MiniCondense, whose bar is only in its
      -- lower rows: those covered by a clean row stretched over them) with the game's
      -- yellow gear on it, so the two look like a pair
      for _, part in ipairs({ "top", "mid", "bottom" }) do assert.equal(5262907, gear.bg[part]:GetTexture()) end
      local _, _, top, bottom = gear.bg.top:GetTexCoord()
      assert.equal(1 / 64, top); assert.near(1 / 64 + 19 / 64 * 10 / 19, bottom, 1e-9)
      local _, _, mtop, mbottom = gear.bg.mid:GetTexCoord()
      assert.near(1 / 64 + 19 / 64 * 9.5 / 19, mtop, 1e-9); assert.equal(mtop, mbottom)
      assert.equal("Interface\\Buttons\\UI-OptionsButton", gear.icon:GetTexture())
      assert.equal(w.env.SupplyChainFrame.CloseButton:GetWidth(), gear:GetWidth())
      gear:GetScript("OnMouseDown")(gear)
      local _, _, ptop = gear.bg.top:GetTexCoord()
      assert.equal(43 / 64, ptop)                                 -- the pressed one
      gear:GetScript("OnMouseUp")(gear)
      assert.equal(1 / 64, (select(3, gear.bg.top:GetTexCoord())))
      -- above the template's title-bar art (which sits as high as the close button), or it can't be seen
      assert.is_true(gear:GetFrameLevel() > w.env.SupplyChainFrame.CloseButton:GetFrameLevel())
      gear:GetScript("OnEnter")(gear)
      assert.truthy((w.tooltip or ""):find("Options", 1, true), tostring(w.tooltip))
      local before = #w.opened
      gear:Click(); w:runTimers()
      assert.equal(before + 1, #w.opened)
      assert.equal("dialog:SupplyChain", w.opened[#w.opened])
      assert.is_true(w.env.SupplyChainOptionsFrame:IsShown())
      gear:Click(); w:runTimers()                               -- clicked again: closes it
      assert.is_false(w.env.SupplyChainOptionsFrame:IsShown())
    end)

    it("the gear is the close button's size on screen, even when that changes", function()
      local w = newWorld():login()
      w.env.SupplyChainMinimapButton:Click("LeftButton"); w:runTimers()
      local main, close, gear = w.env.SupplyChainFrame, w.env.SupplyChainFrame.CloseButton, w.env.SupplyChainFrameOptionsButton
      assert.equal(32, gear:GetWidth()); assert.equal(32, gear:GetHeight())
      close:SetSize(40, 40); close:SetScale(1.25)                -- e.g. the game resizes or scales it
      main:Hide(); main:Show(); w:runTimers()
      assert.equal(50, gear:GetWidth()); assert.equal(50, gear:GetHeight())
      assert.equal(50 * 11 / 18, gear.icon:GetWidth())
      local _, _, _, x = gear:GetPoint(1)
      assert.equal(-2 * 50 / 18, x)                              -- a small gap, in the gear's own units
      close:SetSize(32, 32); close:__run("OnSizeChanged", 32, 32)
      assert.equal(40, gear:GetWidth())
    end)

    it("on an older client (file-drawn close button) the gear uses that close button's image", function()
      local w = newWorld({ legacyClose = true }):login()
      w.env.SupplyChainMinimapButton:Click("LeftButton"); w:runTimers()
      local gear = w.env.SupplyChainFrameOptionsButton
      for _, part in ipairs({ "top", "mid", "bottom" }) do
        assert.equal("Interface\\Buttons\\UI-Panel-MinimizeButton-Up", gear.bg[part]:GetTexture())
      end
      assert.equal(32 * 14 / 32, gear.icon:GetWidth())
      local _, _, _, x = gear:GetPoint(1)
      assert.equal(11, x)                                         -- overlaps the images' wide margins
    end)

    it("opens Options beside the window, not over it, and keeps it there once it is moved", function()
      local w = newWorld():login()
      w.env.SupplyChainMinimapButton:Click("LeftButton"); w:runTimers()
      local main = w.env.SupplyChainFrame
      main.__left, main.__right, main.__top = 300, 1000, 700
      w.env.UIParent:SetSize(2000, 1200)
      local gear = w.env.SupplyChainFrameOptionsButton
      gear:Click(); w:runTimers()
      local opts = w.env.SupplyChainOptionsFrame
      local point, rel, relPoint, x, y = opts:GetPoint(1)
      assert.equal("TOPLEFT", point); assert.equal(w.env.UIParent, rel); assert.equal("BOTTOMLEFT", relPoint)
      assert.equal(1004, x); assert.equal(700, y)                         -- to the right, tops level
      gear:Click(); w:runTimers()

      -- no room on the right: to the left
      main.__left, main.__right = 1400, 1900
      gear:Click(); w:runTimers()
      assert.equal(1400 - 4 - opts:GetWidth(), select(4, opts:GetPoint(1)))
      gear:Click(); w:runTimers()

      -- dragged somewhere else: it opens there from then on
      opts:ClearAllPoints(); opts:SetPoint("CENTER", w.env.UIParent, "CENTER", 5, 6)
      opts:__run("OnDragStop")
      gear:Click(); w:runTimers()
      assert.equal("CENTER", (opts:GetPoint(1)))
    end)
  end)

  describe("Options window", function()
    it("is a standard window: X in the corner and Esc close it, no Close button of AceGUI's", function()
      local w = newWorld():login()
      w:slashCmd("sc", "options"); w:runTimers()
      local opts = w.env.SupplyChainOptionsFrame
      assert.is_true(opts:IsShown())
      assert.is_table(opts.CloseButton)
      local found = false
      for _, n in ipairs(w.env.UISpecialFrames) do if n == "SupplyChainOptionsFrame" then found = true end end
      assert.is_true(found)
      -- the options are drawn into the window, not into AceGUI's own frame
      local dialog = w.libs["AceConfigDialog-3.0"]
      assert.is_table(dialog.drawnInto.SupplyChain)
      assert.equal("SupplyChainOptionsHost", dialog.drawnInto.SupplyChain.type)
      opts.CloseButton:Click(); w:runTimers()
      assert.is_false(opts:IsShown())
      w:slashCmd("sc", "options"); w:runTimers()
      assert.is_true(opts:IsShown())                           -- and opens again
    end)

    it("redraws after each change while it is open, once per frame", function()
      local w = newWorld():login()
      w:slashCmd("sc", "options"); w:runTimers()
      local host = w.libs["AceConfigDialog-3.0"].drawnInto.SupplyChain
      local drawn = host.drawn
      local reg = w.libs["AceConfigRegistry-3.0"]
      reg:NotifyChange("SupplyChain"); reg:NotifyChange("SupplyChain")
      assert.equal(drawn, host.drawn)                           -- not under the control that changed
      w:runTimers()
      assert.equal(drawn + 1, host.drawn)
      reg:NotifyChange("SomeOtherAddon"); w:runTimers()
      assert.equal(drawn + 1, host.drawn)
      w.env.SupplyChainOptionsFrame:Hide()
      reg:NotifyChange("SupplyChain"); w:runTimers()
      assert.equal(drawn + 1, host.drawn)                       -- closed: nothing to redraw
    end)
  end)

  local function frameText(w) return text(w, "SupplyChainFrame") end
  local function frame(w) return w.env.SupplyChainFrame end
  local function addToTasks(w)
    Mock.findButton(frame(w), "Add Work Order"):Click(); w:runTimers()
  end
  local function tab(w, i) w.env["SupplyChainFrameTab" .. i]:Click(); w:runTimers() end
  local function alert(w) return w.env.SupplyChainAlertButton end
  local function alertShown(w) return alert(w) ~= nil and alert(w):IsShown() end
  -- Windows that raise the task alert don't open ours: go to the Shopping List by hand.
  local function toList(w)
    assert.is_true(alertShown(w))
    w.ns.App:ShowMain(w.ns.Window.TAB_SHOPPING); w:runTimers()
  end
  local function choiceCell(w, path, kind)
    return Mock.findAll(frame(w), function(o) return o.ccChoicePath == path and o.ccChoice == kind end)[1]
  end

  describe("Chain tab", function()
    it("the tree and Cheapest Build List columns reach the right edge, like the cost values", function()
      local w = chainWorld()
      local function edge(label)
        local fs = Mock.findAll(frame(w), function(o) return o.__text == label end)[1]
        assert.is_table(fs, label)
        local _, rel, _, x = fs:GetPoint(fs:GetNumPoints())
        return x + fs:GetWidth(), rel
      end
      local crafter, content = edge("Crafter")
      local width, total = content:GetWidth(), edge("Total")
      assert.is_number(width)
      assert.is_true(crafter >= width - 4 and crafter <= width, "Crafter ends at " .. crafter .. " of " .. width)
      assert.is_true(total >= width - 4 and total <= width, "Total ends at " .. total .. " of " .. width)
    end)

    it("opens beside the profession window, clear of its side tabs", function()
      local w = chainWorld()
      local f = frame(w)
      assert.is_true(f:IsShown())
      local _, rel, _, x = f:GetPoint(1)
      assert.equal(w.env.ProfessionsFrame, rel)
      assert.is_true(x >= 62, "x " .. tostring(x))
      local t = frameText(w)
      for _, s in ipairs({ "Double-stitched Woolen Shoulders", "Bolt of Woolen Cloth", "Wool Cloth", "Fine Thread",
                           "Item", "Buy", "Craft", "First level cost", "Full chain cost", "Saved by crafting", "Cost",
                           "Cheapest Build List", "To buy", "Total to buy", "Add Work Order" }) do
        assert.is_true(has(t, s), "missing " .. s)
      end
      assert.is_false(has(t, "Use\n")); assert.is_false(has(t, "Raw materials"))
      for _, s in ipairs({ "AH sell price", "AH sell total", "Profit", "after 5% AH cut" }) do
        assert.is_false(has(t, s), "should be gone: " .. s)
      end
    end)

    it("opening and closing the profession window neither opens nor closes it (#19)", function()
      local w = newWorld():login()
      w:openProfession(tailoring())
      assert.is_falsy(w.ns.Window.frame and w.ns.Window.frame:IsShown())
      w:slashCmd("sc", "chain")
      local f = frame(w)
      assert.is_true(f:IsShown())
      w:closeProfession()
      assert.is_true(f:IsShown())
      f:Hide()
      w:openProfession(tailoring())
      assert.is_false(f:IsShown())
    end)

    it("a tab with Supply Chain's icon and name under the profession window opens and closes the Chain tab", function()
      local w = newWorld():login()
      w:slashCmd("sc")                                   -- open on the Task List, then closed
      frame(w):Hide()
      w:openProfession(tailoring())
      local pf = w.env.ProfessionsFrame
      local b = w.env.SupplyChainProfessionTab
      assert.is_table(b)
      assert.equal(pf, b:GetParent())
      assert.equal("Supply Chain", b:GetText())
      assert.equal("Interface\\Icons\\Creatureportrait_blackrock_chainsofwoe", w.ns.Kit.ICON)
      assert.equal(w.ns.Kit.ICON, b.icon:GetTexture())
      assert.equal(b.Text, select(2, b.icon:GetPoint(1)))            -- the icon sits before the label
      local point, rel, relPoint = b:GetPoint(1)                     -- no tabs of its own: where its tab row starts
      assert.same({ "TOPLEFT", pf, "BOTTOMLEFT" }, { point, rel, relPoint })
      assert.is_nil(Mock.findButton(pf, "Shopping List"))
      assert.is_false(b.picked)
      b:Click(); w:runTimers()
      assert.is_true(frame(w):IsShown()); assert.equal(1, w.ns.Window.tab)
      assert.is_true(b.picked); assert.is_true(b.__selected)         -- picked while the window is open
      assert.is_true(b:IsEnabled())                                   -- and still clickable
      local _, wrel = frame(w):GetPoint(1)
      assert.equal(pf, wrel)
      b:Click(); w:runTimers()
      assert.is_false(frame(w):IsShown())
      assert.is_false(b.picked); assert.is_false(b.__selected)
      w:slashCmd("sc", "chain")
      assert.is_true(b.picked)
    end)

    -- A profession window at left 100, bottom 200, with its tab row (top 202) ending at 400.
    local function withBottomTabs()
      local w = newWorld():login()
      w:openProfession(tailoring()); w:closeProfession()
      local pf = w.env.ProfessionsFrame
      pf.__left, pf.__right, pf.__top, pf.__bottom = 100, 1000, 790, 200
      local function bottomTab(left, right)
        local t = w.env.CreateFrame("Frame", nil, pf)
        t.__left, t.__right, t.__top = left, right, 202
        return t
      end
      local row = bottomTab(122, 400)                                  -- the window's own tab row
      local inside = w.env.CreateFrame("Frame", nil, pf)             -- not a tab: inside the window
      inside.__left, inside.__right, inside.__top = 500, 900, 600
      return w, pf, bottomTab, row
    end

    it("sits right after the profession window's bottom tabs, anchored to that window only", function()
      local w, pf = withBottomTabs()
      w:openProfession(tailoring())
      local b = w.env.SupplyChainProfessionTab
      assert.equal(1, b:GetNumPoints())
      assert.same({ "TOPLEFT", pf, "BOTTOMLEFT", 303, 2 }, { b:GetPoint(1) })   -- 400 - 100 + 3
    end)

    it("another addon's tab hung right of ours doesn't push ours along (no anchor loop)", function()
      local w, pf, bottomTab = withBottomTabs()
      w:openProfession(tailoring())
      local b = w.env.SupplyChainProfessionTab
      local theirs = bottomTab(520, 620)
      theirs:SetPoint("TOPLEFT", b, "TOPRIGHT", 3, 0)
      w:closeProfession(); w:openProfession(tailoring())
      assert.same({ "TOPLEFT", pf, "BOTTOMLEFT", 303, 2 }, { b:GetPoint(1) })
    end)

    it("goes after another addon's bottom tab that doesn't hang from ours", function()
      local w, pf, bottomTab = withBottomTabs()
      bottomTab(403, 500)                                              -- placed before ours
      w:openProfession(tailoring())
      assert.same({ "TOPLEFT", pf, "BOTTOMLEFT", 403, 2 }, { w.env.SupplyChainProfessionTab:GetPoint(1) })
    end)

    it("moves when the profession window redoes its tabs (another profession)", function()
      local w, pf, _, row = withBottomTabs()
      w:openProfession(tailoring())
      local b = w.env.SupplyChainProfessionTab
      row.__right = 300                                                -- e.g. no Specializations tab
      pf:UpdateTabs(); w:runTimers()
      assert.equal(203, select(4, b:GetPoint(1)))
    end)

    it("clears side tabs that stick out further", function()
      local w = newWorld():login()
      w:slashCmd("sc", "chain"); frame(w):Hide()
      w:openProfession(tailoring()); w:closeProfession()
      local pf = w.env.ProfessionsFrame
      pf.__right = 1000
      local tabs = w.env.CreateFrame("Frame", nil, pf)
      tabs.__right = 1090
      w:openProfession(tailoring())
      w:slashCmd("sc", "chain")
      local _, _, _, x = frame(w):GetPoint(1)
      assert.equal(94, x)
    end)

    it("can be dragged, keeps that place, and Options puts it back", function()
      local w = chainWorld()
      local f = frame(w)
      f:ClearAllPoints(); f:SetPoint("CENTER", w.env.UIParent, "CENTER", 40, 50)
      f.__scripts.OnDragStop(f)
      local pos = w.ns.App.profile.window
      assert.is_false(pos.attached); assert.equal(40, pos.x)
      w:closeProfession(); w:openProfession(tailoring())
      local _, rel, _, x = f:GetPoint(1)
      assert.equal(w.env.UIParent, rel); assert.equal(40, x)
      w.options.SupplyChain().args.resetWindow.func()
      local _, rel2 = f:GetPoint(1)
      assert.equal(w.env.ProfessionsFrame, rel2)
    end)

    it("shows item icons in the tree and the build list", function()
      local w = chainWorld()
      local icons = Mock.findAll(frame(w), function(o) return o.__texture == 134400 + WOOL end)
      assert.is_true(#icons >= 2, "wool icons: " .. #icons)
    end)

    it("expands and collapses with arrow buttons", function()
      local w = chainWorld()
      local arrows = Mock.findAll(frame(w), function(o) return o.ccPath == "4314/2997" end)
      assert.equal(1, #arrows)
      assert.is_true((arrows[1].art.__atlas or arrows[1].art.__texture) ~= nil)
      local function woolIcons()
        return #Mock.findAll(frame(w), function(o) return o.__texture == 134400 + WOOL end)
      end
      assert.equal(2, woolIcons())  -- tree row + build list
      arrows[1]:Click(); w:runTimers()
      assert.equal(1, woolIcons())  -- build list only
    end)

    it("updates as the quantity is typed, and with the arrows", function()
      local w = chainWorld()
      local box = w.env.SupplyChainQuantity
      box:SetText("3")
      box.__scripts.OnTextChanged(box, true)
      w:runTimers()
      assert.equal(3, w.ns.CraftChain.state.quantity)
      assert.is_true(has(frameText(w), "27"))  -- 27 wool cloth
      w.env.SupplyChainQuantityUp:Click(); w:runTimers()
      assert.equal(4, w.ns.CraftChain.state.quantity); assert.equal("4", box:GetText())
      w.env.SupplyChainQuantityDown:Click(); w:runTimers()
      w.env.SupplyChainQuantityDown:Click(); w:runTimers()
      assert.equal(2, w.ns.CraftChain.state.quantity)
      box:SetText(""); box.__scripts.OnTextChanged(box, true); w:runTimers()
      assert.equal(1, w.ns.CraftChain.state.quantity)
    end)

    it("uses a placeholder for uncached items, then the name when it arrives", function()
      local w = newWorld{ items = { [SHOULDERS] = { name = "Double-stitched Woolen Shoulders" },
                                    [BOLT] = { name = "Bolt of Woolen Cloth" }, [WOOL] = { name = "Wool Cloth" } } }
      w:login(); w:openProfession(tailoring()); w:selectRecipe(3848); w:slashCmd("sc", "chain")
      assert.is_true(has(frameText(w), "Item #2321"))
      w.items[THREAD] = { name = "Fine Thread" }
      w:fire("GET_ITEM_INFO_RECEIVED", THREAD, true); w:runTimers()
      assert.is_true(has(frameText(w), "Fine Thread"))
    end)

    it("lines under a bought line say not needed, not (have)", function()
      local w = chainWorld()
      choiceCell(w, "4314/2997", "buy"):Click(); w:runTimers()
      w.ns.CraftChain.state.expanded["4314/2997"] = true
      w.ns.Window:render()
      local t = frameText(w)
      assert.is_true(has(t, "not needed"), t); assert.is_false(has(t, "(have)"), t)
    end)

    it("shows what you have on bought lines, and owned crafts' reagents as not needed", function()
      local w = newWorld():login()
      w.bags[THREAD] = 49; w.bags[BOLT] = 3
      w:openProfession(tailoring()); w:selectRecipe(3848); w:slashCmd("sc", "chain")
      local t = frameText(w)
      assert.is_true(has(t, "2|cff888888 (have 2)|r"), t)   -- Fine Thread
      assert.is_true(has(t, "3|cff888888 (have 3)|r"), t)   -- Bolts
      assert.is_true(has(t, "not needed"), t)                -- their Wool Cloth
      assert.is_false(has(t, "(have)|r"), t)
    end)

    it("lines you already have in full, and lines under them, highlight neither Buy nor Craft", function()
      local w = newWorld():login()
      w.bags[BOLT] = 3; w.bags[THREAD] = 2           -- everything one pair of shoulders needs
      w:openProfession(tailoring()); w:selectRecipe(3848); w:slashCmd("sc", "chain")
      for _, path in ipairs({ "4314/2997", "4314/2997/2592", "4314/2321" }) do
        for _, kind in ipairs({ "buy", "craft" }) do
          local cell = choiceCell(w, path, kind)
          if cell then
            assert.is_false(cell.ccSelected, path .. " " .. kind .. " has the gold box")
            assert.is_false(cell.ccCheaper, path .. " " .. kind .. " is green")
          end
        end
      end
      assert.is_true(choiceCell(w, "4314", "craft").ccSelected)   -- the product is still made
    end)

    it("a line you have only part of keeps its highlight", function()
      local w = newWorld():login()
      w.bags[BOLT] = 2
      w:openProfession(tailoring()); w:selectRecipe(3848); w:slashCmd("sc", "chain")
      assert.is_true(choiceCell(w, "4314/2997", "craft").ccSelected)
    end)

    it("clicking a Buy or Craft cost chooses it", function()
      local w = chainWorld()
      choiceCell(w, "4314/2997", "buy"):Click(); w:runTimers()
      assert.equal("buy", w.ns.CraftChain.state.choices["4314/2997"])
      choiceCell(w, "4314/2997", "craft"):Click(); w:runTimers()
      assert.equal("craft", w.ns.CraftChain.state.choices["4314/2997"])
    end)

    it("marks Buy on the product line green when cheaper, but still crafts it", function()
      local w = chainWorld{ tsm = { [WOOL] = 50, [BOLT] = 400, [THREAD] = 100, [SHOULDERS] = 100 } }
      local buy, craft = choiceCell(w, "4314", "buy"), choiceCell(w, "4314", "craft")
      assert.is_true(buy.ccCheaper); assert.is_false(buy.ccSelected)
      assert.is_true(craft.ccSelected)
      assert.is_false(has(frameText(w), "not needed"))
      addToTasks(w)
      tab(w, 2)
      assert.is_false(has(frameText(w), "Obtain 1 Double-stitched Woolen Shoulders"), frameText(w))
      tab(w, 1)
      choiceCell(w, "4314", "buy"):Click(); w:runTimers()   -- buying it is still yours to choose
      assert.equal("buy", w.ns.CraftChain.state.choices["4314"])
      assert.is_true(has(frameText(w), "not needed"))
    end)

    it("shows ~ on AH buy prices that are estimates", function()
      local w = chainWorld()
      local cell = choiceCell(w, "4314/2997", "buy")        -- Bolts: the TSM estimate
      assert.equal("~", cell:GetText():sub(1, 1), cell:GetText())
      local craft = choiceCell(w, "4314/2997", "craft")      -- a craft cost is not an AH buy price
      assert.are_not.equal("~", craft:GetText():sub(1, 1))
    end)

    it("hovering a Buy cost says where the price is from", function()
      local w = chainWorld()
      local cell = choiceCell(w, "4314/2997", "buy")
      cell:GetScript("OnEnter")(cell)
      assert.is_true(has(w.tooltip or "", "Price from: TSM (dbmarket)"), tostring(w.tooltip))
      assert.is_true(has(w.tooltip, "Click to buy this"), tostring(w.tooltip))
    end)

    it("hovering a Craft cost says what it is", function()
      local w = chainWorld()
      local cell = choiceCell(w, "4314/2997", "craft")
      cell:GetScript("OnEnter")(cell)
      assert.is_true(has(w.tooltip or "", "the cheapest way to make it"), tostring(w.tooltip))
      assert.is_true(has(w.tooltip, "Click to craft this"), tostring(w.tooltip))
    end)

    it("the cost lines explain themselves on hover", function()
      local w = chainWorld()
      assert.is_true(has(frameText(w), "First level cost"), frameText(w))
      assert.is_false(has(frameText(w), "Base crafting cost"))
      local function hover(label)
        local link = Mock.findAll(frame(w), function(o)
          return o.GetText and o.tip and o:GetText() == label
        end)[1]
        assert.is_not_nil(link, label)
        link:GetScript("OnEnter")(link)
        return w.tooltip or ""
      end
      local function fontOf(label)
        local o = Mock.findAll(frame(w), function(o) return o.GetText and o:GetText() == label end)[1]
        return (o.label or o).__font
      end
      assert.is_not_nil(fontOf("Saved by crafting"))
      assert.equal(fontOf("Saved by crafting"), fontOf("First level cost"))
      assert.equal(fontOf("Saved by crafting"), fontOf("Full chain cost"))
      assert.is_true(has(hover("First level cost"), "crafting none of them"))
      assert.is_true(has(hover("Full chain cost"), "the cheaper of buying it or crafting it"))
    end)

    it("colours g, s and c in money", function()
      local w = chainWorld()
      assert.is_true(has(frameText(w), "|cffeda55fc|r"))
    end)

    it("adds the chain to the Task List; the Shopping List tab lists what to buy", function()
      local w = chainWorld()
      local box = w.env.SupplyChainQuantity
      box:SetText("3"); box.__scripts.OnTextChanged(box, true); w:runTimers()
      addToTasks(w)
      assert.is_true(has(w.chat[#w.chat], "Added 3 Double-stitched Woolen Shoulders to the Task List"), w.chat[#w.chat])
      tab(w, 3)
      local t = frameText(w)
      for _, s in ipairs({ "Estimated Prices", "Auction House", "Wool Cloth", "Fine Thread", "27", "AH total" }) do
        assert.is_true(has(t, s), "missing " .. s .. " in:\n" .. t)
      end
      tab(w, 2)
      assert.is_true(has(frameText(w), "Craft 3 Double-stitched Woolen Shoulders"))
      tab(w, 1)
      assert.is_true(has(frameText(w), "Full chain cost"))
    end)
  end)

  describe("Shopping List tab", function()
    it("says when it is empty", function()
      local w = newWorld():login()
      w:slashCmd("cc", "list")
      assert.is_true(has(frameText(w), "Nothing to buy"))
    end)

    it("says who else has things to buy when this character has none", function()
      local w = chainWorld()
      addToTasks(w)
      w.ns.App.charKey = "Alt Smith"; w.ns.App:Invalidate()
      w:slashCmd("cc", "list")
      local t = frameText(w)
      assert.is_true(has(t, "Nothing to buy on Alt Smith"), t)
      assert.is_true(has(t, "Main Smith has"), t)
    end)

    it("shows learned vendors in the Vendor section", function()
      local w = chainWorld()
      w.merchant = { name = "Vendor Bob", faction = "Alliance", items = {
        { itemID = THREAD, info = { name = "Fine Thread", price = 100, stackCount = 1, numAvailable = -1,
                                    hasExtendedCost = false, isPurchasable = true } } } }
      w:fire("MERCHANT_SHOW"); w:runTimers()
      assert.is_table(w.ns.App.global.vendors[THREAD]["Vendor Bob"])
      addToTasks(w)
      w:slashCmd("cc", "list")
      local t = frameText(w)
      assert.is_true(has(t, "Vendor Bob"), t); assert.is_true(has(t, "Stormwind City"))
    end)
  end)

  describe("ForeverDB", function()
    local function db()
      return { meta = { build = "2026-12-24", schema = 1 }, npc = { [66] = { "Tharynn Bouden" } },
               nfac = { [66] = "A" }, spm = { c66 = { [1429] = { 250, 930 } } },
               vend = { [THREAD] = { 66 } }, iprice = { [THREAD] = { 90, 22 } } }
    end

    it("knows a vendor no character has visited: the Shopping List and the price tooltip say so", function()
      local w = chainWorld{ foreverDB = db(), maps = { [1429] = "Elwynn Forest" } }
      addToTasks(w)
      w:slashCmd("cc", "list")
      local t = frameText(w)
      assert.is_true(has(t, "Tharynn Bouden"), t); assert.is_true(has(t, "Elwynn Forest"), t)
      assert.is_nil(w.ns.App.global.vendors[THREAD])           -- not saved: ForeverDB is read each session
      local ps = w.ns.App:Compute().ps
      assert.equal("foreverdb", ps:buySource(THREAD, 2).via)
    end)

    it("of vendors with the same price, names the one in the zone you are in", function()
      local d = db()
      d.npc[67] = { "Aaron Far" }; d.nfac[67] = "A"; d.spm.c67 = { [1433] = { 1, 1 } }
      d.npc[68] = { "Zoe Near" }; d.nfac[68] = "A"; d.spm.c68 = { [1453] = { 1, 1 } }
      d.vend[THREAD] = { 66, 67, 68 }
      local w = chainWorld{ foreverDB = d, maps = { [1429] = "Elwynn Forest", [1433] = "Redridge Mountains",
                                                    [1453] = "Stormwind City" } }    -- you are in Stormwind City
      addToTasks(w)
      assert.equal("Zoe Near", w.ns.App:Compute().ps:buySource(THREAD, 2).vendor)
    end)

    it("is loaded once, when prices are first needed", function()
      local w = chainWorld{ foreverDB = db(), maps = { [1429] = "Elwynn Forest" } }
      addToTasks(w)
      w:slashCmd("cc", "list")
      local n = 0
      for _, name in ipairs(w.loadedAddOns or {}) do if name == "ForeverDB" then n = n + 1 end end
      assert.equal(1, n)
    end)

    it("a vendor visited in game replaces ForeverDB's price", function()
      local w = chainWorld{ foreverDB = db(), maps = { [1429] = "Elwynn Forest" } }
      w.merchant = { name = "Tharynn Bouden", faction = "Alliance", items = {
        { itemID = THREAD, info = { name = "Fine Thread", price = 80, stackCount = 1, numAvailable = -1,
                                    hasExtendedCost = false, isPurchasable = true } } } }
      w:fire("MERCHANT_SHOW"); w:runTimers()
      addToTasks(w)
      local ps = w.ns.App:Compute().ps
      assert.equal(80, (ps:vendorUnit(THREAD)))
      assert.equal("vendor", ps:buySource(THREAD, 2).via)
    end)

    it("not installed: nothing said, and the vendors you visited still work", function()
      local w = chainWorld()
      w.merchant = { name = "Vendor Bob", faction = "Alliance", items = {
        { itemID = THREAD, info = { name = "Fine Thread", price = 100, stackCount = 1, numAvailable = -1,
                                    hasExtendedCost = false, isPurchasable = true } } } }
      w:fire("MERCHANT_SHOW"); w:runTimers()
      addToTasks(w)
      w:slashCmd("cc", "list")
      for _, line in ipairs(w.chat) do assert.is_nil(line:find("ForeverDB", 1, true), line) end
      assert.equal("vendor", w.ns.App:Compute().ps:buySource(THREAD, 2).via)
    end)

    it("already loaded by another addon: used as it is, not loaded again", function()
      local w = chainWorld{ foreverDB = db(), foreverLoaded = true, maps = { [1429] = "Elwynn Forest" } }
      addToTasks(w)
      assert.equal("foreverdb", w.ns.App:Compute().ps:buySource(THREAD, 2).via)
      for _, name in ipairs(w.loadedAddOns or {}) do assert.not_equal("ForeverDB", name) end
    end)
  end)

  describe("at a merchant", function()
    local function bob(w, lot)
      w.merchant = { name = "Vendor Bob", faction = "Alliance", items = {
        { itemID = THREAD, info = { name = "Fine Thread", price = 100, stackCount = lot or 1, numAvailable = -1,
                                    hasExtendedCost = false, isPurchasable = true } } } }
    end

    it("raises the task alert (not the window); the Shopping List has a Buy button for what is missing", function()
      local w = chainWorld()
      bob(w); w:fire("MERCHANT_SHOW"); w:runTimers()   -- learn the vendor
      w:fire("MERCHANT_CLOSED"); w:runTimers()
      w.bags[THREAD] = 1
      addToTasks(w)
      frame(w):Hide()
      w:fire("MERCHANT_SHOW"); w:runTimers()
      assert.is_false(frame(w):IsShown())
      assert.is_true(alertShown(w))
      alert(w):Click(); w:runTimers()                  -- the alert opens the Task List
      assert.is_true(frame(w):IsShown()); assert.equal(2, w.ns.Window.tab)
      assert.is_false(alertShown(w))
      tab(w, 3)
      local b = Mock.findAll(frame(w), function(o) return o.ccBuyItem == THREAD end)[1]
      assert.is_table(b); assert.equal("Buy 1", b:GetText())
      b:Click(); w:runTimers()
      assert.same({ { itemID = THREAD, count = 1 } }, w.bought)
      w:fire("MERCHANT_CLOSED"); w:runTimers()
      assert.is_nil(Mock.findAll(frame(w), function(o) return o.ccBuyItem ~= nil end)[1])
    end)

    it("buys whole lots, in chunks the merchant allows", function()
      local w = newWorld():login()
      bob(w, 5); w:fire("MERCHANT_SHOW"); w:runTimers()
      w.ns.App:BuyFromMerchant(THREAD, 43)
      assert.same({ { itemID = THREAD, count = 20 }, { itemID = THREAD, count = 20 },
                    { itemID = THREAD, count = 5 } }, w.bought)
    end)

    local function said(w, needle)
      for _, line in ipairs(w.chat) do if has(line, needle) then return true end end
      return false
    end
    local function boltVendor(w, price)
      w.merchant = { name = "Vendor Bob", faction = "Alliance", items = {
        { itemID = BOLT, info = { name = "Bolt of Woolen Cloth", price = price, stackCount = 1, numAvailable = -1,
                                  hasExtendedCost = false, isPurchasable = true } } } }
    end

    it("a vendor selling bolts cheaper than crafting them switches the work order to buying them", function()
      local w = chainWorld()
      addToTasks(w)
      boltVendor(w, 100)
      w:fire("MERCHANT_SHOW"); w:runTimers()
      assert.is_true(said(w, "Prices changed: Bolt of Woolen Cloth is now cheaper to buy"))
      assert.is_false(said(w, "were not re-priced"))
      tab(w, 2)
      local t = frameText(w)
      assert.is_true(has(t, "Obtain 3 Bolt of Woolen Cloth"), t)
      assert.is_false(has(t, "Craft 3 Bolt"), t)
      tab(w, 3)
      assert.is_true(has(frameText(w), "Vendor Bob"), frameText(w))
    end)

    it("an item bought at the AH moves to the Vendor section when a vendor sells it for less", function()
      local w = chainWorld()
      addToTasks(w)
      tab(w, 3)
      local before = frameText(w)
      local ahAt = before:find("\nAuction House\n", 1, true)
      assert.is_truthy(ahAt, before)
      assert.is_truthy(before:find("Fine Thread", ahAt, true), before)
      local vBefore = before:find("\nVendor\n", 1, true)
      assert.is_nil(vBefore and before:find("Fine Thread", vBefore, true), before)
      w.merchant = { name = "Vendor Bob", faction = "Alliance", items = {
        { itemID = THREAD, info = { name = "Fine Thread", price = 50, stackCount = 1, numAvailable = -1,
                                    hasExtendedCost = false, isPurchasable = true } } } }
      w:fire("MERCHANT_SHOW"); w:runTimers()
      toList(w)
      local t = frameText(w)
      local vendorAt = t:find("\nVendor\n", 1, true)
      assert.is_truthy(vendorAt, t)
      local threadAt = t:find("Fine Thread", vendorAt, true)
      assert.is_truthy(threadAt, t)
      assert.is_true(t:find("Fine Thread", 1, true) > vendorAt, t)
      assert.is_truthy(t:find("Vendor Bob", threadAt, true), t)
    end)

    it("says nothing at a second visit to the same vendor", function()
      local w = chainWorld()
      addToTasks(w)
      boltVendor(w, 100)
      w:fire("MERCHANT_SHOW"); w:runTimers()
      w:fire("MERCHANT_CLOSED"); w:runTimers()
      local n = #w.chat
      w:fire("MERCHANT_SHOW"); w:runTimers()
      assert.equal(n, #w.chat)
    end)

    it("does not say other characters' plans were not re-priced at a vendor", function()
      local w = chainWorld()
      addToTasks(w)
      for _, plan in pairs(w.ns.App.global.store.plans) do plan.owner = "Alt Smith" end
      addToTasks(w)
      boltVendor(w, 100)
      w:fire("MERCHANT_SHOW"); w:runTimers()
      assert.is_false(said(w, "were not re-priced"))
    end)

    local function bobBoth(w, threadPrice)
      w.merchant = { name = "Vendor Bob", faction = "Alliance", items = {
        { itemID = THREAD, info = { name = "Fine Thread", price = threadPrice or 100, stackCount = 1, numAvailable = -1,
                                    hasExtendedCost = false, isPurchasable = true } },
        { itemID = WOOL, info = { name = "Wool Cloth", price = 50, stackCount = 1, numAvailable = -1,
                                  hasExtendedCost = false, isPurchasable = true } } } }
    end
    local function revisit(threadPrice)
      local first = chainWorld()
      bobBoth(first); first:fire("MERCHANT_SHOW"); first:runTimers()
      first:fire("MERCHANT_CLOSED"); first:runTimers()
      addToTasks(first)
      bobBoth(first, threadPrice)
      first:fire("MERCHANT_SHOW"); first:runTimers()
      toList(first)
      return first
    end

    it("each click of Buy all buys the next item the vendor sells", function()
      local w = revisit()
      local b = Mock.findButton(frame(w), "Buy all from this vendor (2)")
      assert.is_table(b, frameText(w))
      b:Click(); w:runTimers()
      assert.same({ { itemID = THREAD, count = 2 } }, w.bought)
      Mock.findButton(frame(w), "Buy all from this vendor (1)"):Click(); w:runTimers()
      assert.same({ { itemID = THREAD, count = 2 }, { itemID = WOOL, count = 9 } }, w.bought)
      local done = Mock.findButton(frame(w), "Bought everything here")
      assert.is_table(done); assert.is_false(done:IsEnabled())
    end)

    it("asks when the vendor's price went up", function()
      local w = revisit(120)
      Mock.findButton(frame(w), "Buy all from this vendor"):Click(); w:runTimers()   -- Wool: price unchanged
      Mock.findButton(frame(w), "Buy all from this vendor"):Click(); w:runTimers()   -- Thread: 100 -> 120
      assert.same({ { itemID = WOOL, count = 9 } }, w.bought)
      assert.is_true(has(frameText(w), "Fine Thread costs 1s 20c here now, 20% above the 1s seen before"), frameText(w))
      Mock.findButton(frame(w), "Buy anyway"):Click(); w:runTimers()
      assert.same({ { itemID = WOOL, count = 9 }, { itemID = THREAD, count = 2 } }, w.bought)
    end)

    it("the per-item Buy button uses the guard too", function()
      local w = revisit(120)
      Mock.findAll(frame(w), function(o) return o.ccBuyItem == THREAD end)[1]:Click(); w:runTimers()
      assert.same({}, w.bought)
      Mock.findButton(frame(w), "Skip"):Click(); w:runTimers()
      assert.same({}, w.bought)
      assert.is_nil(Mock.findAll(frame(w), function(o) return o.ccBuyItem == THREAD end)[1])
    end)

    it("a second buy of the same item this visit does nothing", function()
      local w = revisit()
      w.ns.App:GuardedMerchantBuy(THREAD, 2); w.ns.App:GuardedMerchantBuy(THREAD, 2)
      assert.same({ { itemID = THREAD, count = 2 } }, w.bought)
    end)

    it("does not buy the same item twice on a quick second click", function()
      local w = revisit()
      Mock.findAll(frame(w), function(o) return o.ccBuyItem == THREAD end)[1]:Click(); w:runTimers()
      assert.is_nil(Mock.findAll(frame(w), function(o) return o.ccBuyItem == THREAD end)[1])
      Mock.findButton(frame(w), "Buy all from this vendor (1)"):Click(); w:runTimers()
      assert.same({ { itemID = THREAD, count = 2 }, { itemID = WOOL, count = 9 } }, w.bought)
    end)

    it("does not open for a merchant who sells nothing on the list", function()
      local w = newWorld():login()
      bob(w); w:fire("MERCHANT_SHOW"); w:runTimers()
      assert.is_true(w.env.SupplyChainFrame == nil or not w.env.SupplyChainFrame:IsShown())
      assert.is_false(alertShown(w))
    end)
  end)

  describe("at the Auction House", function()
    local function listing(price, qty) return { { unitPrice = price, quantity = qty or 100 } } end
    local function ahWorld(listings)
      local w = chainWorld()
      addToTasks(w)
      w.ah.listings = listings or { [WOOL] = listing(50), [THREAD] = listing(100), [BOLT] = listing(400, 50),
                                    [SHOULDERS] = listing(3000, 5) }
      w:openAH()
      toList(w)
      return w
    end
    local function scrape(w, advance)
      Mock.findButton(frame(w), "Get Latest Prices"):Click(); w:runTimers(advance)
    end
    local function chatHas(w, needle)
      for _, line in ipairs(w.chat) do if has(line, needle) then return true end end
      return false
    end

    it("opening the AH on an alt with no work orders doesn't open the Shopping List", function()
      local w = chainWorld()
      addToTasks(w)
      w.ns.App.charKey = "Alt Smith"; w.ns.App:Invalidate()
      frame(w):Hide()
      w:openAH()
      assert.is_false(frame(w):IsShown())
      assert.is_false(alertShown(w))
      w:slashCmd("cc", "list")
      assert.is_true(has(frameText(w), "Main Smith has"))
    end)

    it("clicking an item on the Shopping List at the AH searches it there", function()
      local w = ahWorld()
      local link = Mock.findButton(frame(w), "Wool Cloth")
      assert.is_table(link)
      link:Click()
      assert.same({ '"Wool Cloth"' }, w.ah.searches)
      assert.equal(1, w.ah.startSearches)
      assert.same({ "Buy" }, w.ah.modes)
      local icon = Mock.findAll(frame(w), function(o) return o.itemID == WOOL end)[1]
      icon:Click()
      assert.equal(2, w.ah.startSearches)
    end)

    -- TSM's Auction House window replaces Blizzard's: TSM starts a Browse search for an
    -- item link inserted while that tab is open (its ChatEdit_InsertLink hook).
    local function tsmAH(w, handled)
      w.linked = {}
      w.env.TSM_API.IsUIVisible = function(ui) return ui == "AUCTION" end
      w.env.ChatEdit_InsertLink = function(link) table.insert(w.linked, link); return handled end
    end

    it("with TSM's Auction House window, clicking an item searches it in TSM", function()
      local w = ahWorld()
      tsmAH(w, true)
      Mock.findButton(frame(w), "Wool Cloth"):Click()
      assert.equal(1, #w.linked)
      assert.is_truthy(w.linked[1]:find("item:" .. WOOL, 1, true))
      assert.equal(0, w.ah.startSearches)
    end)

    it("with TSM's window on another tab, it says to open TSM's Browse tab", function()
      local w = ahWorld()
      tsmAH(w, false)
      assert.is_false(w.ns.App:SearchAH(WOOL))
      assert.equal(0, w.ah.startSearches)
      assert.is_true(chatHas(w, "Open the Browse tab in TSM's Auction House window, then click Wool Cloth again."))
    end)

    it("with TSM installed but Blizzard's Auction House window in use, it searches there", function()
      local w = ahWorld()
      w.env.TSM_API.IsUIVisible = function() return false end
      assert.is_true(w.ns.App:SearchAH(WOOL))
      assert.equal(1, w.ah.startSearches)
    end)

    it("when the AH's search bar errors, it says what to search for instead", function()
      local w = ahWorld()
      w.env.AuctionHouseFrame.SearchBar.StartSearch = function() error("search bar changed") end
      assert.is_false(w.ns.App:SearchAH(WOOL))
      assert.is_true(chatHas(w, "Search the Auction House for Wool Cloth."))
    end)

    it("an item that isn't loaded yet says so instead of searching", function()
      local w = ahWorld()
      w.items[WOOL] = nil
      assert.is_false(w.ns.App:SearchAH(WOOL))
      assert.equal(0, w.ah.startSearches)
      assert.is_true(chatHas(w, "Item #" .. WOOL .. " isn't loaded yet: click again in a moment."))
    end)

    it("with the AH closed, an item's name is not a link", function()
      local w = ahWorld()
      w:closeAH()
      w.ns.App:Refresh()
      frame(w):Show()
      assert.is_nil(Mock.findButton(frame(w), "Wool Cloth"))
      assert.is_false(w.ns.App:SearchAH(WOOL))
    end)

    it("raises the task alert at the AH (not the window), with nothing added to the AH window", function()
      local w = chainWorld()
      addToTasks(w)
      frame(w):Hide()
      w:openAH()
      assert.is_false(frame(w):IsShown())
      assert.is_true(alertShown(w))
      w:closeAH()
      assert.is_false(alertShown(w))                   -- the AH closed: nothing to do there now
      w:openAH()
      alert(w):GetScript("OnEnter")(alert(w))
      assert.is_true(table.concat(w.tooltipLines or {}, "\n"):find("open the Shopping List", 1, true) ~= nil)
      alert(w):Click(); w:runTimers()                  -- at the AH it opens the Shopping List
      assert.is_true(frame(w):IsShown()); assert.equal(w.ns.Window.TAB_SHOPPING, w.ns.Window.tab)
      assert.is_false(alertShown(w))
      w:closeAH(); frame(w):Hide()
      w:openAH()
      toList(w)
      assert.is_nil(Mock.findButton(w.env.AuctionHouseFrame, "Shopping List"))
      assert.is_nil(Mock.findButton(w.env.AuctionHouseFrame, "Scrape"))
      assert.is_table(Mock.findButton(frame(w), "Get Latest Prices"))
    end)

    it("Get Latest Prices says what it does on hover", function()
      local w = ahWorld()
      local b = Mock.findButton(frame(w), "Get Latest Prices")
      b:GetScript("OnEnter")(b)
      assert.is_true(has(w.tooltip or "", "Supply Chain's own search"), tostring(w.tooltip))
    end)

    it("shows ~ on AH prices until a recent scrape prices them exactly", function()
      local w = ahWorld()
      local t = frameText(w)
      assert.is_true(has(t, "AH total: ~"), t)
      assert.is_true(has(t, "~4|cffc7c7cfs|r 50|cffeda55fc|r"), t)   -- Wool: 9 x 50c, the TSM estimate
      scrape(w)
      t = frameText(w)
      assert.is_false(has(t, "~"), t)
      w:runTimers(901)
      w.ns.App:Refresh(); w:runTimers()        -- nothing redraws on a timer; the next event does
      assert.is_true(has(frameText(w), "AH total: ~"))
    end)

    it("/sc clearah clears all saved Auction House data", function()
      local w = ahWorld()
      scrape(w)
      w.ns.App.profile.confirmNeedsClick = true
      w.ns.App.notCommodity[THREAD] = true
      w:slashCmd("sc", "clearah")
      assert.same({}, w.ns.App.global.scrapes)
      assert.is_false(w.ns.App.profile.confirmNeedsClick)
      assert.same({}, w.ns.App.notCommodity)
      assert.is_true(chatHas(w, "Cleared all saved Auction House data (4 items)."))
      assert.is_true(has(frameText(w), "AH total: ~"))
    end)

    it("scrapes every item of the plans and shows Actual Prices", function()
      local w = ahWorld()
      scrape(w)
      assert.same({ THREAD, WOOL, BOLT, SHOULDERS }, w.ah.queries)
      local sc = w.ns.App.global.scrapes[WOOL]
      assert.is_true(sc.scannedAt > 1000 and sc.scannedAt <= w.now); assert.same({ { unitPrice = 50, quantity = 100 } }, sc.listings)
      assert.is_true(frame(w):IsShown()); assert.equal(3, w.ns.Window.tab)
      assert.is_true(has(frameText(w), "Actual Prices"), frameText(w))
      assert.same({}, w.blocked)
    end)

    it("switches to buying bolts when the scrape says so and tells you", function()
      local w = ahWorld()
      w.ah.listings[BOLT] = listing(100)
      scrape(w)
      assert.is_true(chatHas(w, "Prices changed: Bolt of Woolen Cloth is now cheaper to buy (saves 1s 50c). Task List updated."))
      assert.is_true(has(frameText(w), "Bolt of Woolen Cloth is now cheaper to buy"))   -- note on the list
      tab(w, 2)
      local t = frameText(w)
      assert.is_true(has(t, "Obtain 3 Bolt of Woolen Cloth"), t); assert.is_false(has(t, "Craft 3 Bolt"), t)
    end)

    it("notes a product cheaper to buy than to craft but keeps crafting it", function()
      local w = ahWorld()
      w.ah.listings[SHOULDERS] = listing(1, 5)
      scrape(w)
      assert.is_true(chatHas(w, "Double-stitched Woolen Shoulders would be cheaper to buy than to craft (by "))
      assert.is_true(chatHas(w, "The work order still crafts it."))
      assert.is_false(chatHas(w, "Prices changed"))
      assert.is_true(has(frameText(w), "would be cheaper to buy than to craft"))   -- note on the list
      tab(w, 2)
      local t = frameText(w)
      assert.is_true(has(t, "Craft 1 Double-stitched Woolen Shoulders"), t)
      assert.is_false(has(t, "Obtain 1 Double-stitched Woolen Shoulders"), t)
      -- Once, right under the work order's line in Work Orders (not under a task line).
      local _, n = t:gsub("Cheaper to buy than to craft", "")
      assert.equal(1, n)
      assert.is_truthy(t:find("Cheaper to buy than to craft %(by [^)]*%)|r"), t)   -- nothing after it
      assert.is_false(has(t, "Still crafted"), t)
      local function shown(o) return o.GetText and o:GetText() and (not o.IsShown or o:IsShown()) end
      local function yOf(match)
        local o = Mock.findAll(frame(w), function(o) return shown(o) and match(o:GetText()) end)[1]
        assert.is_not_nil(o)
        return select(5, o:GetPoint(o:GetNumPoints()))
      end
      local noteY = yOf(function(x) return has(x, "Cheaper to buy than to craft") end)
      local orderY = yOf(function(x) return x == "1 Double-stitched Woolen Shoulders" end)
      assert.equal(orderY - 24, noteY)   -- the line under the work order's row
    end)

    it("the Task List has no buy note when crafting the product is cheaper", function()
      local w = ahWorld()
      scrape(w)
      tab(w, 2)
      assert.is_false(has(frameText(w), "Cheaper to buy than to craft"), frameText(w))
    end)

    it("says once what changed across several plans, savings added up", function()
      local w = chainWorld()
      addToTasks(w); addToTasks(w)                      -- the same recipe twice: two plans
      w.ah.listings = { [WOOL] = listing(50), [THREAD] = listing(100), [BOLT] = listing(100),
                        [SHOULDERS] = listing(3000, 5) }
      w:openAH()
      toList(w)
      scrape(w)
      local n = 0
      for _, line in ipairs(w.chat) do if has(line, "Prices changed") then n = n + 1 end end
      assert.equal(1, n)
      assert.is_true(chatHas(w, "Prices changed: Bolt of Woolen Cloth is now cheaper to buy (saves 3s). Task List updated."))
      local _, notes = frameText(w):gsub("Prices changed", "")
      assert.equal(1, notes)
    end)

    it("says nothing changed when the plan stays as it is", function()
      local w = ahWorld()
      scrape(w)
      assert.is_true(chatHas(w, "Got the latest prices for 4 items"))
      assert.is_false(chatHas(w, "Prices changed"))
    end)

    it("waits for the throttle", function()
      local w = ahWorld()
      w.ah.throttled = true
      scrape(w)
      assert.same({}, w.ah.queries)
      assert.is_true(has(frameText(w), "Getting prices 0/4"), frameText(w))
      w.ah.throttled = false
      w:fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY"); w:runTimers()
      assert.equal(4, #w.ah.queries)
    end)

    it("moves on when a search never answers", function()
      local w = ahWorld()
      w.ah.silent[BOLT] = true
      scrape(w, 1)
      assert.same({ THREAD, WOOL, BOLT }, w.ah.queries)
      w:runTimers(6)
      assert.same({ THREAD, WOOL, BOLT, SHOULDERS }, w.ah.queries)
      assert.is_nil(w.ns.App.global.scrapes[BOLT]); assert.is_table(w.ns.App.global.scrapes[SHOULDERS])
    end)

    it("stops when the AH closes", function()
      local w = ahWorld()
      w.ah.throttled = true
      scrape(w)
      w:closeAH()
      w.ah.throttled = false
      w:openAH()
      w:fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY"); w:runTimers()
      assert.same({}, w.ah.queries)
    end)

    it("records your own searches of recipe items, not others", function()
      local w = ahWorld()
      w.ah.listings[99999] = listing(5)
      w:fire("COMMODITY_SEARCH_RESULTS_UPDATED", WOOL)
      w:fire("COMMODITY_SEARCH_RESULTS_UPDATED", 99999)
      assert.is_table(w.ns.App.global.scrapes[WOOL]); assert.is_nil(w.ns.App.global.scrapes[99999])
    end)

    describe("Buy next", function()
      local function scraped(listings)
        local w = ahWorld(listings)
        scrape(w)
        return w
      end
      local function click(w, label) Mock.findButton(frame(w), label):Click() end

      it("buys an item in one click when the price is within the guard", function()
        local w = scraped()
        assert.is_table(Mock.findButton(frame(w), "Buy next: 2 Fine Thread"))
        click(w, "Buy next"); w:runTimers(); w:runTimers()
        assert.same({ { itemID = THREAD, quantity = 2 } }, w.ah.starts)
        assert.same({ { itemID = THREAD, quantity = 2 } }, w.ah.confirms)
        assert.is_true(chatHas(w, "Bought 2 Fine Thread for 2s"))
        assert.is_nil(w.bags[THREAD])                                  -- mailed, not in the bags
        local t = frameText(w)
        assert.is_true(has(t, "Done"), t)
        assert.is_true(has(t, "In mailbox"), t)
        assert.is_true(has(t, "Buy next: 9 Wool Cloth"), t)
        assert.same({}, w.blocked)
      end)

      describe("what was bought", function()
        local function thread(w)
          local S = w.ns.App:Compute()
          return S.byId["buy:Main Smith:" .. THREAD], S
        end
        local function boughtThread()
          local w = scraped()
          click(w, "Buy next"); w:runTimers(); w:runTimers()
          return w
        end

        it("is saved as waiting in the mailbox, and isn't bought again on the next visit", function()
          local w = boughtThread()
          assert.same({ [THREAD] = 2 }, w.ns.App.global.chars["Main Smith"].mailbox)
          w:fire("AUCTION_HOUSE_CLOSED"); w:openAH(); w:runTimers()
          assert.is_table(Mock.findButton(frame(w), "Buy next: 9 Wool Cloth"))
          click(w, "Buy next"); w:runTimers()
          assert.equal(WOOL, w.ah.starts[#w.ah.starts].itemID)
          local step, S = thread(w)
          assert.equal(0, w.ns.Tasks.toBuy(step, S.obs))
          assert.is_false(w.ns.Tasks.isDone(step, S.obs, w.ns.App.global.overrides))   -- not picked up yet
        end)

        it("the Task List says to take it from the mailbox", function()
          local w = boughtThread()
          w:slashCmd("cc", "tasks")
          local t = frameText(w)
          assert.is_true(has(t, "Take 2 from the mailbox (bought)"), t)
        end)

        it("taken from the mailbox: picked up, the task ticks and the record goes", function()
          local w = boughtThread()
          w:fire("AUCTION_HOUSE_CLOSED")
          w:fire("MAIL_SHOW"); w:fire("MAIL_INBOX_UPDATE"); w:runTimers()
          assert.equal(2, w.ns.App.global.chars["Main Smith"].mailbox[THREAD])   -- still in the inbox
          w.env.AutoLootMailItem(1); w:runTimers()
          assert.equal(2, w.bags[THREAD])
          assert.is_nil(w.ns.App.global.chars["Main Smith"].mailbox[THREAD])
          local step, S = thread(w)
          assert.is_true(w.ns.Tasks.isDone(step, S.obs, w.ns.App.global.overrides))
          w.ns.App:ShowMain(w.ns.Window.TAB_SHOPPING); w:runTimers()
          local t = frameText(w)
          assert.is_false(has(t, "In mailbox"), t); assert.is_true(has(t, "Have"), t)
        end)

        it("stays waiting when the bags are full", function()
          local w = boughtThread()
          w.mail.bagsFull = true
          w:fire("MAIL_SHOW"); w.env.AutoLootMailItem(1); w:runTimers()
          assert.equal(2, w.ns.App.global.chars["Main Smith"].mailbox[THREAD])
        end)

        it("an item an alt mailed doesn't stand in for the purchase", function()
          local w = boughtThread()
          w.ns.DB.ensureChar(w.ns.App.global, "Main Alt")
          w.mail.inbox = { { sender = "Main Alt", items = { { itemID = THREAD, count = 5 } } } }
          w:fire("MAIL_SHOW"); w:fire("MAIL_INBOX_UPDATE"); w:runTimers()
          assert.is_nil(w.ns.App.global.chars["Main Smith"].mailbox[THREAD])
        end)

        it("a purchase made in Blizzard's own buy panel is recorded too", function()
          local w = scraped()
          w.hardware = true
          w.env.C_AuctionHouse.StartCommoditiesPurchase(WOOL, 9); w:runTimers()
          w.env.C_AuctionHouse.ConfirmCommoditiesPurchase(WOOL, 9); w:runTimers()
          w.hardware = false
          assert.equal(9, w.ns.App.global.chars["Main Smith"].mailbox[WOOL])
          assert.is_table(Mock.findButton(frame(w), "Buy next: 2 Fine Thread"))
        end)
      end)

      it("asks when the price is over the guard, and Buy anyway buys", function()
        local w = scraped()
        w.ah.markup = 110
        click(w, "Buy next"); w:runTimers()
        assert.same({}, w.ah.confirms)
        assert.is_true(has(frameText(w), "Fine Thread: 2s 20c is 10% above the earlier price of 2s"), frameText(w))
        click(w, "Buy anyway"); w:runTimers()
        assert.same({ { itemID = THREAD, quantity = 2 } }, w.ah.confirms)
        assert.same({}, w.blocked)
      end)

      it("Skip passes over the item this visit", function()
        local w = scraped()
        w.ah.markup = 110
        click(w, "Buy next"); w:runTimers()
        click(w, "Skip"); w:runTimers()
        assert.equal(1, w.ah.cancels)
        assert.is_false(has(frameText(w), "above the earlier price of"))
        click(w, "Buy next"); w:runTimers()
        assert.equal(WOOL, w.ah.starts[2].itemID)
      end)

      it("Check again searches the item again", function()
        local w = scraped()
        w.ah.markup = 110
        click(w, "Buy next"); w:runTimers()
        click(w, "Check again"); w:runTimers()
        assert.equal(THREAD, w.ah.queries[#w.ah.queries]); assert.equal(5, #w.ah.queries)
      end)

      it("falls back to a confirm click when the client blocks it", function()
        local w = scraped()
        w.ah.confirmNeedsHardware = true
        click(w, "Buy next"); w:runTimers()
        assert.same({ "ConfirmCommoditiesPurchase" }, w.blocked)
        assert.is_true(w.ns.App.profile.confirmNeedsClick)
        click(w, "Confirm 2 Fine Thread"); w:runTimers()
        assert.same({ { itemID = THREAD, quantity = 2 } }, w.ah.confirms)
        click(w, "Buy next"); w:runTimers()
        assert.equal(1, #w.blocked)                                    -- not tried again
        assert.is_table(Mock.findButton(frame(w), "Confirm 9 Wool Cloth"))
      end)

      it("skips an item bought this visit", function()
        local w = scraped()
        click(w, "Buy next"); w:runTimers()      -- bought; bag counts not taken yet
        click(w, "Buy next"); w:runTimers()
        assert.equal(WOOL, w.ah.starts[2].itemID)
      end)

      it("buys only what is listed", function()
        local w = scraped{ [WOOL] = listing(50), [THREAD] = listing(100, 1), [BOLT] = listing(400, 50),
                           [SHOULDERS] = listing(3000, 5) }
        click(w, "Buy next"); w:runTimers()
        assert.same({ { itemID = THREAD, quantity = 1 } }, w.ah.starts)
      end)

      it("checks a stale item first", function()
        local w = scraped()
        w:runTimers(4000)
        click(w, "Buy next"); w:runTimers()
        assert.same({}, w.ah.starts); assert.equal(THREAD, w.ah.queries[#w.ah.queries])
        click(w, "Buy next"); w:runTimers()
        assert.same({ { itemID = THREAD, quantity = 2 } }, w.ah.starts)
      end)

      it("ignores a price update it did not ask for", function()
        local w = scraped()
        w:fire("COMMODITY_PRICE_UPDATED", 1, 2); w:runTimers()
        assert.same({}, w.ah.confirms)
      end)

      it("leaves non-commodities to buy by hand", function()
        local w = scraped()
        w.items[THREAD].stack = 1
        w.ns.App:Refresh(); w:runTimers()
        local t = frameText(w)
        assert.is_true(has(t, "Buy next: 9 Wool Cloth"), t)
        assert.is_true(has(t, "Buy by hand: Fine Thread"), t)
      end)

      it("skips an item whose check never answers", function()
        local w = scraped()
        w:runTimers(4000)
        w.ah.silent[THREAD] = true
        click(w, "Buy next"); w:runTimers(); w:runTimers(6)
        assert.is_true(chatHas(w, "No answer for Fine Thread: skipped."))
        assert.is_table(Mock.findButton(frame(w), "Buy next: 9 Wool Cloth"))
      end)

      it("gives up on a price that never comes", function()
        local w = scraped()
        w.ah.dropStart = true
        click(w, "Buy next"); w:runTimers()
        assert.is_true(has(frameText(w), "Getting price"))
        w:runTimers(16)
        assert.is_true(chatHas(w, "No answer from the Auction House for 2 Fine Thread."))
        local b = Mock.findButton(frame(w), "Buy next: 2 Fine Thread")
        assert.is_table(b); assert.is_true(b:IsEnabled())
      end)

      it("asks again when the price expired before Buy anyway", function()
        local w = scraped()
        w.ah.markup = 110
        click(w, "Buy next"); w:runTimers()
        w.ah.quoteLeft = 0
        click(w, "Buy anyway"); w:runTimers()
        assert.same({}, w.ah.confirms)
        assert.is_true(chatHas(w, "The price for 2 Fine Thread expired"))
        assert.is_false(has(frameText(w), "above the earlier price of"))
      end)

      it("waits for the throttle before confirming", function()
        local w = scraped()
        click(w, "Buy next")
        w.ah.throttled = true
        w:runTimers()
        assert.same({}, w.ah.confirms)
        w.ah.throttled = false
        w:fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY"); w:runTimers()
        assert.same({ { itemID = THREAD, quantity = 2 } }, w.ah.confirms)
        assert.is_true(chatHas(w, "Bought 2 Fine Thread"))
      end)

      it("does not ask for a price while the AH is busy", function()
        local w = scraped()
        w.ah.throttled = true
        click(w, "Buy next"); w:runTimers()
        assert.same({}, w.ah.starts); assert.is_true(chatHas(w, "The Auction House is busy"))
      end)

      it("drops its price when another purchase starts meanwhile", function()
        local w = scraped()
        click(w, "Buy next")
        w.hardware = true; w.env.C_AuctionHouse.StartCommoditiesPurchase(WOOL, 1); w.hardware = false
        w:runTimers()
        assert.same({}, w.ah.confirms)
        assert.is_true(chatHas(w, "Another purchase was started"))
        assert.is_table(Mock.findButton(frame(w), "Buy next: 2 Fine Thread"))
      end)

      it("says when gold is short", function()
        local w = scraped()
        w.money = 1
        click(w, "Buy next"); w:runTimers()
        assert.same({}, w.ah.confirms); assert.is_true(chatHas(w, "Not enough gold for 2 Fine Thread (2s)"))
      end)
    end)

    it("leaves your own listings out of the scrape", function()
      local w = ahWorld{ [WOOL] = listing(50), [THREAD] = { { unitPrice = 10, quantity = 50, own = true },
                                                            { unitPrice = 100, quantity = 100 } },
                         [BOLT] = listing(400, 50), [SHOULDERS] = listing(3000, 5) }
      scrape(w)
      assert.same({ { unitPrice = 100, quantity = 100 } }, w.ns.App.global.scrapes[THREAD].listings)
    end)

    it("skips items that don't stack (not commodities)", function()
      local w = ahWorld()
      w.items[THREAD].stack = 1
      scrape(w)
      assert.same({ WOOL, BOLT, SHOULDERS }, w.ah.queries)
    end)

    it("learns from the search when an item is not a commodity", function()
      local w = ahWorld()
      w.ah.notCommodity[THREAD] = true
      scrape(w)
      assert.same({ THREAD, WOOL, BOLT, SHOULDERS }, w.ah.queries)
      assert.is_nil(w.ns.App.global.scrapes[THREAD])
      local t = frameText(w)
      assert.is_true(has(t, "Buy by hand: Fine Thread"), t); assert.is_true(has(t, "Buy next: 9 Wool Cloth"), t)
    end)
  end)

  describe("Task List tab", function()
    it("lists steps and plans, and removing the plan empties it", function()
      local w = chainWorld()
      addToTasks(w)
      w:slashCmd("cc")
      local t = frameText(w)
      assert.is_true(has(t, "Craft 1 Double-stitched Woolen Shoulders"), t)
      assert.is_false(has(t, "on Main Smith"), t); assert.is_false(has(t, "(Main Smith)"), t)
      assert.is_false(has(t, "×"))
      assert.is_true(has(t, "Obtain 9 Wool Cloth"), t)
      for _, head in ipairs({ "Character", "Alts", "In Bank", "On Hand", "Required" }) do assert.is_true(has(t, head), head) end
      assert.is_true(has(t, "Work Orders"), t); assert.is_true(has(t, "1 Double-stitched Woolen Shoulders"), t)
      Mock.findButton(frame(w), "Remove"):Click(); w:runTimers()
      assert.is_true(has(frameText(w), "No tasks"))
    end)

    describe("Character column", function()
      local function withAlt()
        local w = chainWorld()
        local g = w.ns.App.global
        g.chars["Alt-R"] = { professions = { Tailoring = { skill = 100 } } }
        g.known[2964]["Alt-R"] = true
        g.includedProfessions.Tailoring = true
        addToTasks(w)
        w:slashCmd("cc")
        return w
      end
      local function cell(w, id) return w.ns.TaskListView.cells[id].char end

      it("says who does each line; Obtain and Craft lines can be changed", function()
        local w = withAlt()
        local c = cell(w, "craft:Main Smith:2964")
        assert.equal(w.ns.Kit.YELLOW .. "Main Smith|r", c:GetText())
        assert.equal("Click to choose who does this", c.tip)
        assert.equal("Click to choose who does this", cell(w, "buy:Main Smith:" .. WOOL).tip)
      end)

      it("a craft cell offering guildies says a guildie's craft can't be changed back here", function()
        local w = chainWorld()
        w.ns.App.global.guildies["Bob-R"] = { Tailoring = true }
        w.ns.App.global.includedProfessions.Tailoring = true
        addToTasks(w)
        w:slashCmd("cc")
        local tip = cell(w, "craft:Main Smith:2964").tip
        assert.is_true(has(tip, "Click to choose who does this"), tostring(tip))
        assert.is_true(has(tip, "can't be changed back here"), tip)
        assert.equal("Click to choose who does this", cell(w, "buy:Main Smith:" .. WOOL).tip)
      end)

      it("clicking the bolt craft lists who knows it; picking Alt sends the work there", function()
        local w = withAlt()
        cell(w, "craft:Main Smith:2964"):Click(); w:runTimers()
        local menu = w.menu
        assert.is_table(menu); assert.equal("Who crafts Bolt of Woolen Cloth?", menu.title)
        local names = {}
        for i, r in ipairs(menu.radios) do names[i] = r.text end
        assert.same({ "Alt-R", "Main Smith" }, names)
        assert.is_true(menu.radios[2].selected); assert.is_false(menu.radios[1].selected)
        menu.radios[1].pick(); w:runTimers()
        local s = w.ns.App:Compute()
        assert.is_nil(s.byId["craft:Main Smith:2964"]); assert.is_table(s.byId["craft:Alt-R:2964"])
        assert.is_table(s.byId["mail:Main Smith>Alt-R:" .. WOOL])
        assert.is_table(s.byId["mail:Alt-R>Main Smith:" .. BOLT])
        local t = frameText(w)
        assert.is_true(has(t, "Mail 9 Wool Cloth to Alt-R"), t)
        assert.equal("Alt-R", cell(w, "mail:Alt-R>Main Smith:" .. BOLT):GetText())
      end)

      it("picking another buyer moves the Obtain line to them", function()
        local w = withAlt()
        cell(w, "buy:Main Smith:" .. WOOL):Click(); w:runTimers()
        assert.equal("Who obtains Wool Cloth?", w.menu.title)
        w.menu.radios[1].pick(); w:runTimers()
        assert.is_table(w.ns.App:Compute().byId["buy:Alt-R:" .. WOOL])
      end)

      it("without MenuUtil a click moves to the next candidate", function()
        local w = withAlt()
        w.env.MenuUtil = nil
        cell(w, "craft:Main Smith:2964"):Click(); w:runTimers()
        assert.is_table(w.ns.App:Compute().byId["craft:Alt-R:2964"])
      end)

      it("can't be changed once the line has started: the tip says why", function()
        local w = withAlt()
        w:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 2964); w:runTimers()   -- wool used in a bolt
        w:slashCmd("cc")
        local c = cell(w, "buy:Main Smith:" .. WOOL)
        assert.equal("Main Smith", c:GetText()); assert.equal("Already started", c.tip)
        c:Click(); w:runTimers()
        assert.is_nil(w.menu)
      end)
    end)

    it("picking another recipe in the profession window switches back to the Chain tab", function()
      local w = chainWorld()
      tab(w, 2)
      assert.equal(2, w.ns.Window.tab)
      w:selectRecipe(2964); w:runTimers()
      assert.equal(1, w.ns.Window.tab)
      assert.is_true(frame(w):IsShown())
    end)

    it("opening professions with the window open on the Task List keeps the Task List", function()
      local w = newWorld():login()
      w:slashCmd("sc")
      assert.equal(2, w.ns.Window.tab)
      w.selected = 3848                      -- the profession window opens with this recipe selected
      w:openProfession(tailoring())
      assert.equal(2, w.ns.Window.tab)
      assert.is_true(frame(w):IsShown())
    end)

    it("...then picking another recipe still switches to Chain", function()
      local w = newWorld():login()
      w:slashCmd("sc")
      w.selected = 3848
      w:openProfession(tailoring())
      w:runTimers(2)
      w:selectRecipe(2964); w:runTimers()
      assert.equal(1, w.ns.Window.tab)
    end)

    describe("Craft button on a work order", function()
      local function ordered(qty)
        local w = chainWorld()
        local box = w.env.SupplyChainQuantity
        box:SetText(tostring(qty)); box.__scripts.OnTextChanged(box, true); w:runTimers()
        choiceCell(w, "4314/2997", "buy"):Click(); w:runTimers()     -- bolts bought: the shoulders craft is all
        addToTasks(w)
        w:slashCmd("cc")
        return w
      end
      local function craftButton(w) return Mock.findButton(frame(w), "Craft 2") end

      it("is greyed until the bags hold the reagents for every craft left", function()
        local w = ordered(2)
        local b = craftButton(w)
        assert.is_table(b); assert.is_false(b:IsEnabled())
        w.bags[BOLT] = 6; w.bags[THREAD] = 3; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
        assert.is_false(craftButton(w):IsEnabled())                 -- 4 thread needed
        w.bags[THREAD] = 4; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
        assert.is_true(craftButton(w):IsEnabled())
      end)

      it("crafts exactly what is left of the work order, in one click", function()
        local w = ordered(2)
        w.bags[BOLT] = 6; w.bags[THREAD] = 4; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
        craftButton(w):Click(); w:runTimers()
        assert.same({ { 3848, 2 } }, w.craftCalls)
        w:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 3848); w:runTimers()
        w.bags[BOLT] = 3; w.bags[THREAD] = 2; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
        assert.is_true(Mock.findButton(frame(w), "Craft 1"):IsEnabled())
      end)

      it("is greyed while the profession window is closed", function()
        local w = ordered(2)
        w.bags[BOLT] = 6; w.bags[THREAD] = 4; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
        w:closeProfession()                                -- the Task List stays open
        assert.is_true(frame(w):IsShown())
        assert.is_false(craftButton(w):IsEnabled())
      end)

      it("updates when the profession window closes, without reopening the list", function()
        local w = ordered(2)
        w.bags[BOLT] = 6; w.bags[THREAD] = 4; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
        assert.is_true(craftButton(w):IsEnabled())
        w.trade = nil; w:fire("TRADE_SKILL_CLOSE"); w:runTimers()
        assert.is_false(craftButton(w):IsEnabled())
      end)

      it("says so when the game blocks crafting from the addon", function()
        local w = ordered(2)
        w.bags[BOLT] = 6; w.bags[THREAD] = 4; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
        w.ns.App:CraftWorkOrder(w.ns.App:WorkOrderCraft(w.ns.App.global.store.plans[1] and { 1 }).step, 2)
        w:runTimers()
        assert.is_true(has(w.chat[#w.chat], "blocked"), w.chat[#w.chat])
      end)
    end)

    it("View Chain shows that work order on the Chain tab: recipe, quantity and choices", function()
      local w = chainWorld()
      local box = w.env.SupplyChainQuantity
      box:SetText("3"); box.__scripts.OnTextChanged(box, true); w:runTimers()
      choiceCell(w, "4314/2997", "buy"):Click(); w:runTimers()
      addToTasks(w)
      w:selectRecipe(2964)                                   -- look at something else
      w:closeProfession()
      w:slashCmd("cc")
      Mock.findButton(frame(w), "View Chain"):Click(); w:runTimers()
      assert.is_true(frame(w):IsShown()); assert.equal(1, w.ns.Window.tab)
      assert.is_true(has(frameText(w), "Double-stitched Woolen Shoulders"))
      assert.equal("3", box:GetText())
      assert.equal("buy", w.ns.CraftChain.state.choices["4314/2997"])
      assert.is_true(choiceCell(w, "4314/2997", "buy").ccSelected)
    end)

    it("adding again combines into one list, totalled under Work Orders, and un-ticks what now needs more", function()
      local w = chainWorld()
      addToTasks(w)
      w.ns.App.global.overrides["buy:Main Smith:" .. WOOL] = true
      addToTasks(w)
      w:slashCmd("cc")
      local t = frameText(w)
      assert.is_true(has(t, "2 Double-stitched Woolen Shoulders"), t)
      assert.is_false(has(t, "1 Double-stitched Woolen Shoulders"), t)
      assert.is_true(has(t, "Craft 2 Double-stitched Woolen Shoulders"), t)
      assert.is_true(has(t, "Obtain 18 Wool Cloth"), t)
      assert.is_nil(w.ns.App.global.overrides["buy:Main Smith:" .. WOOL])
      Mock.findButton(frame(w), "Remove"):Click(); w:runTimers()
      assert.is_nil(next(w.ns.App.global.store.plans))
    end)

    it("Obtain lines state the total; the columns say where the items are", function()
      local w = chainWorld()
      addToTasks(w)
      w.bags[WOOL] = 4; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      w:slashCmd("cc")
      local t = frameText(w)
      assert.is_true(has(t, "Obtain 9 Wool Cloth"), t); assert.is_false(has(t, "4/9"), t)
      local cells = w.ns.TaskListView.cells["buy:Main Smith:" .. WOOL]
      assert.same({ "0", "0", "4", "9" }, { cells.alts:GetText(), cells.bank:GetText(), cells.onHand:GetText(),
                                            cells.required:GetText() })
    end)

    it("the Alts cell adds up other characters' bags and bank, listed on hover", function()
      local w = chainWorld()
      addToTasks(w)
      local chars = w.ns.App.global.chars
      chars["Alt-R"] = { counts = { [WOOL] = 2 }, bank = { [WOOL] = 3 } }   -- as saved by that alt
      w.ns.App:Refresh()
      w:slashCmd("cc")
      local cell = w.ns.TaskListView.cells["buy:Main Smith:" .. WOOL].alts
      assert.equal("5", cell:GetText())
      assert.equal("Alt-R: 2 bags, 3 bank", cell.tip)
    end)

    it("a met Obtain line stays ticked when its items leave the bags", function()
      local w = chainWorld()
      addToTasks(w)
      w.bags[WOOL] = 9; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      w.bags[WOOL] = 0; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      local s = w.ns.App:Compute()
      assert.is_true(w.ns.Tasks.isDone(s.byId["buy:Main Smith:" .. WOOL], s.obs, {}, s.latched))
    end)

    it("warns under the work order when the bags no longer hold what the remaining crafts need", function()
      local w = chainWorld()
      local box = w.env.SupplyChainQuantity
      box:SetText("3"); box.__scripts.OnTextChanged(box, true); w:runTimers()
      choiceCell(w, "4314/2997", "buy"):Click(); w:runTimers()   -- bolts bought: the last craft is next
      addToTasks(w)
      local s = w.ns.App:Compute()
      local craft
      for _, st in ipairs(s.steps) do if st.kind == "craft" and st.itemID == SHOULDERS then craft = st end end
      for itemID in pairs(craft.inputs) do w.bags[itemID] = 50 end
      w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      w:slashCmd("cc")
      assert.is_false(has(frameText(w), "short "), frameText(w))
      w.bags[BOLT] = 0; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      local t = frameText(w)
      assert.is_true(has(t, "short " .. (3 * craft.inputs[BOLT]) .. " Bolt of Woolen Cloth for the last 3"), t)
    end)

    it("a manual tick sticks", function()
      local w = chainWorld()
      addToTasks(w)
      w:slashCmd("cc")
      local boxes = Mock.findAll(frame(w), function(o) return o.__kind == "CheckButton" end)
      assert.is_true(#boxes >= 4)
      boxes[1]:Click(); w:runTimers()
      local n = 0
      for _ in pairs(w.ns.App.global.overrides) do n = n + 1 end
      assert.equal(1, n)
    end)

    it("keeps its steps and ticks when items are made, recipes change or another character logs in", function()
      local w = chainWorld()
      addToTasks(w)
      local before = #w.ns.App:Compute().steps
      w.bags[BOLT] = 3; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()   -- bolts crafted for the plan
      w:selectRecipe(2964)
      local s = w.ns.App:Compute()
      assert.equal(before, #s.steps)
      assert.is_table(s.byId["craft:Main Smith:2964"])
      w.ns.App.global.overrides["buy:Main Smith:" .. WOOL] = true
      local alt = newWorld{ surname = "Alt" }
      alt.env.SupplyChainDB = w.env.SupplyChainDB
      alt:login()
      local s2 = alt.ns.App:Compute()
      assert.equal(before, #s2.steps)
      assert.is_true(alt.ns.Tasks.isDone(s2.byId["buy:Main Smith:" .. WOOL], s2.obs, alt.ns.App.global.overrides))
    end)

    it("counts only the bags, and says what is in the bank", function()
      local w = chainWorld()
      addToTasks(w)
      w.bank[WOOL] = 9; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      w:slashCmd("cc")
      local s = w.ns.App:Compute()
      assert.is_false(w.ns.Tasks.isDone(s.byId["buy:Main Smith:" .. WOOL], s.obs, {}))
      assert.equal(w.ns.Kit.GREEN .. "9|r", w.ns.TaskListView.cells["buy:Main Smith:" .. WOOL].bank:GetText())
      assert.is_true(has(frameText(w), "Obtain 9 Wool Cloth"), frameText(w))
      w.bank[WOOL] = 0; w.bags[WOOL] = 9; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      s = w.ns.App:Compute()
      assert.is_true(w.ns.Tasks.isDone(s.byId["buy:Main Smith:" .. WOOL], s.obs, {}))
    end)

    it("Purchase All: buys every Auction House supply, whatever is in the bags or bank", function()
      local w = chainWorld()
      w.bags[WOOL] = 4; w.bank[WOOL] = 9; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      local box = w.ns.Window.purchaseAll
      assert.is_true(box:IsShown()); assert.is_false(box:GetChecked())
      box:Click(); w:runTimers()
      assert.is_true(w.ns.CraftChain.state.purchaseAll)
      addToTasks(w)
      local plan = w.ns.App.global.store.plans[1]
      assert.is_true(plan.purchaseAll)
      w:slashCmd("cc")
      local t = frameText(w)
      assert.is_true(has(t, "Buy 9 Wool Cloth"), t); assert.is_true(has(t, "(Purchase All)"), t)
      assert.is_false(has(t, "Withdraw"), t)
      local id = "buy:Main Smith:" .. WOOL .. ":all"
      assert.equal("9", w.ns.TaskListView.cells[id].bank:GetText())          -- not green: not to be used
      w.bags[WOOL] = 13; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()        -- 9 bought
      local s = w.ns.App:Compute()
      assert.is_true(w.ns.Tasks.isDone(s.byId[id], s.obs, {}))
    end)

    it("says under an open Obtain line what to withdraw from the bank, and greens In Bank", function()
      local w = chainWorld()
      addToTasks(w)
      w.bank[WOOL] = 3; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      w:slashCmd("cc")
      assert.is_true(has(frameText(w), "Withdraw 3 from the bank"), frameText(w))
      local bank = w.ns.TaskListView.cells["buy:Main Smith:" .. WOOL].bank:GetText()
      assert.equal(w.ns.Kit.GREEN .. "3|r", bank)
    end)

    it("removes a plan and all its steps once the final item is made", function()
      local w = chainWorld()
      addToTasks(w)
      w:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 3848); w:runTimers()
      assert.is_nil(next(w.ns.App.global.store.plans))
      assert.equal(0, #w.ns.App:Compute().steps)
      local said = false
      for _, line in ipairs(w.chat) do if has(line, "Finished 1 Double-stitched Woolen Shoulders") then said = true end end
      assert.is_true(said)
    end)

    it("at a mailbox, Mail sends a mail step's items from the bags", function()
      local w = chainWorld()
      local g = w.ns.App.global
      w.ns.DB.ensureChar(g, "Main Alt")
      g.known[2964] = { ["Main Alt"] = true }          -- only the alt makes the bolts
      addToTasks(w)
      local id = "mail:Main Smith>Main Alt:" .. WOOL
      assert.is_table(w.ns.App:Compute().byId[id])
      w:slashCmd("cc")
      w:fire("MAIL_SHOW"); w:runTimers()
      assert.is_nil(Mock.findAll(frame(w), function(o) return o.ccMailStep == id end)[1])  -- nothing in the bags
      w.bags[WOOL] = 25; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      local b = Mock.findAll(frame(w), function(o) return o.ccMailStep == id end)[1]
      assert.is_table(b)
      b:Click(); w:runTimers()
      assert.equal("Main Alt", w.mail.sentTo)
      local n = 0
      for _, a in pairs(w.mail.send) do n = n + a.count end
      assert.equal(9, n)
      w:fire("MAIL_SEND_SUCCESS"); w:runTimers()
      assert.equal(9, g.obs.sent["Main Smith"]["Main Alt"][WOOL])
      w:fire("MAIL_CLOSED"); w:runTimers()
      assert.is_nil(Mock.findAll(frame(w), function(o) return o.ccMailStep ~= nil end)[1])
    end)
  end)

  describe("task alert", function()
    local function relog(w)
      local w2 = newWorld()
      w2.env.SupplyChainDB = w.env.SupplyChainDB
      w2.bags, w2.bank = w.bags, w.bank
      return w2:login()
    end
    local function tip(w)
      alert(w):GetScript("OnEnter")(alert(w))
      return table.concat(w.tooltipLines or {}, "\n")
    end

    it("pulses off the minimap's bottom-left when you log in with tasks waiting", function()
      local w = chainWorld()
      addToTasks(w)
      local w2 = relog(w)
      assert.is_true(alertShown(w2))
      local point, rel, relPoint = alert(w2):GetPoint()
      assert.equal("TOPRIGHT", point); assert.equal(w2.env.Minimap, rel); assert.equal("BOTTOMLEFT", relPoint)
      assert.is_true(alert(w2).__anims[1]:IsPlaying())
      assert.equal("BOUNCE", alert(w2).__anims[1].looping)
      assert.is_true(has(tip(w2), "tasks waiting on this character"), tip(w2))
      assert.is_true(w2.env.SupplyChainFrame == nil or not w2.env.SupplyChainFrame:IsShown())
    end)

    it("clicking it opens Supply Chain on the Task List and puts it away", function()
      local w = chainWorld()
      addToTasks(w)
      local w2 = relog(w)
      w2:slashCmd("sc", "list"); w2.env.SupplyChainFrame:Hide()   -- last seen on another tab
      w2.ns.App:RaiseAlert("login", "x")
      alert(w2):Click(); w2:runTimers()
      assert.is_true(w2.env.SupplyChainFrame:IsShown()); assert.equal(2, w2.ns.Window.tab)
      assert.is_false(alertShown(w2))
      assert.is_false(alert(w2).__anims[1]:IsPlaying())
    end)

    it("can be dragged elsewhere, stays there after a relog, and right-click puts it back", function()
      local w = chainWorld()
      addToTasks(w)
      local w2 = relog(w)
      local b = alert(w2)
      b:GetScript("OnDragStart")(b)
      b:ClearAllPoints(); b:SetPoint("CENTER", w2.env.UIParent, "CENTER", 120, -40)   -- where the drag left it
      b:GetScript("OnDragStop")(b)
      local w3 = relog(w2)
      local point, rel, relPoint, x, y = alert(w3):GetPoint()
      assert.equal("CENTER", point); assert.equal(w3.env.UIParent, rel); assert.equal("CENTER", relPoint)
      assert.equal(120, x); assert.equal(-40, y)
      alert(w3):Click("RightButton"); w3:runTimers()
      assert.is_true(alertShown(w3))                   -- right-click only moves it
      assert.is_true(w3.env.SupplyChainFrame == nil or not w3.env.SupplyChainFrame:IsShown())
      point, rel, relPoint = alert(w3):GetPoint()
      assert.equal("TOPRIGHT", point); assert.equal(w3.env.Minimap, rel); assert.equal("BOTTOMLEFT", relPoint)
      assert.equal(1, alert(w3):GetNumPoints())
    end)

    it("goes when Supply Chain is opened some other way", function()
      local w = chainWorld()
      addToTasks(w)
      local w2 = relog(w)
      w2:slashCmd("sc")
      assert.is_false(alertShown(w2))
    end)

    it("doesn't show at login with nothing to do", function()
      local w = newWorld():login()
      assert.is_false(alertShown(w))
    end)

    it("at a mailbox with mail to send; gone when the mailbox closes", function()
      local w = chainWorld()
      local g = w.ns.App.global
      w.ns.DB.ensureChar(g, "Main Alt")
      g.known[2964] = { ["Main Alt"] = true }          -- only the alt makes the bolts
      w.bags[WOOL] = 9
      addToTasks(w)
      frame(w):Hide()
      w:fire("MAIL_SHOW"); w:runTimers()
      assert.is_true(alertShown(w))
      assert.is_false(frame(w):IsShown())
      assert.is_true(has(tip(w), "Mailbox"), tip(w))
      w:fire("MAIL_CLOSED"); w:runTimers()
      assert.is_false(alertShown(w))
    end)

    it("not at a mailbox with nothing to do there", function()
      local w = chainWorld()
      addToTasks(w)
      frame(w):Hide()
      w:fire("MAIL_SHOW"); w:runTimers()
      assert.is_false(alertShown(w))
    end)

    it("at the bank when it holds items to take out", function()
      local w = chainWorld()
      addToTasks(w)
      frame(w):Hide()
      w.bank[WOOL] = 9
      w:fire("BANKFRAME_OPENED"); w:runTimers()
      assert.is_true(alertShown(w))
      assert.is_true(has(tip(w), "Bank"), tip(w))
      w:fire("BANKFRAME_CLOSED"); w:runTimers()
      assert.is_false(alertShown(w))
    end)

    it("at the profession window with crafts ready for it", function()
      local w = chainWorld()
      addToTasks(w)
      w:closeProfession()
      frame(w):Hide()
      w:openProfession(tailoring())
      assert.is_false(alertShown(w))                   -- the wool isn't there yet
      w:closeProfession()
      w.bags[WOOL] = 9; w:fire("BAG_UPDATE_DELAYED"); w:runTimers()
      w:openProfession(tailoring())
      assert.is_true(alertShown(w))
      assert.is_true(has(tip(w), "Tailoring: crafts"), tip(w))
      assert.is_false(frame(w):IsShown())
      w:closeProfession()
      assert.is_false(alertShown(w))
    end)
  end)

  describe("character key", function()
    it("uses the full First Last name on WoW: Forever, whatever the realm says", function()
      local w = newWorld{ realm = "", displayRealm = "Realm 6927" }:login()
      assert.equal("Main Smith", w.ns.App.charKey)
    end)

    it("repairs data saved as Name-, Name-Realm or Name", function()
      local w = newWorld{ realm = "" }
      w.env.SupplyChainDB = { global = { chars = { ["Main-"] = { professions = { Tailoring = { skill = 5 } },
                                                                       counts = {} },
                                                        ["Main-RPPvP"] = { professions = {}, counts = {} } },
                                              known = { [2964] = { ["Main-"] = true } } } }
      w:login()
      local g = w.ns.App.global
      assert.is_nil(g.chars["Main-"]); assert.is_nil(g.chars["Main-RPPvP"])
      assert.is_table(g.chars["Main Smith"].professions.Tailoring)
      assert.is_true(g.known[2964]["Main Smith"])
    end)

    it("takes over data saved as Cheapest Crafting (CheapestCraftingDB) once", function()
      local w = newWorld()
      w.env.CheapestCraftingDB = { global = { chars = { ["Alt Jones"] = { professions = { Tailoring = { skill = 7 } },
                                                                            counts = {} } } } }
      w:login()
      assert.equal(7, w.ns.App.global.chars["Alt Jones"].professions.Tailoring.skill)
      assert.is_nil(w.env.CheapestCraftingDB)
      assert.is_table(w.env.SupplyChainDB)
    end)

    it("keeps Supply Chain data over an old CheapestCraftingDB", function()
      local w = newWorld()
      w.env.SupplyChainDB = { global = { chars = { ["Alt Jones"] = { professions = { Tailoring = { skill = 9 } },
                                                                       counts = {} } } } }
      w.env.CheapestCraftingDB = { global = { chars = { ["Alt Jones"] = { professions = { Tailoring = { skill = 7 } },
                                                                            counts = {} } } } }
      w:login()
      assert.equal(9, w.ns.App.global.chars["Alt Jones"].professions.Tailoring.skill)
      assert.is_nil(w.env.CheapestCraftingDB)
    end)

    it("realm clients: falls back to the display realm and never builds Name-", function()
      local w = newWorld{ regional = false, realm = "", displayRealm = "Some Realm" }:login()
      assert.equal("Main-SomeRealm", w.ns.App.charKey)
      local w2 = newWorld{ regional = false, realm = "R" }
      w2.env.SupplyChainDB = { global = { chars = { ["Main-"] = { professions = {}, counts = {} },
                                                         ["Main-Other"] = { professions = {}, counts = {} } } } }
      w2:login()
      local g = w2.ns.App.global
      assert.is_nil(g.chars["Main-"]); assert.is_table(g.chars["Main-R"]); assert.is_table(g.chars["Main-Other"])
    end)

    it("Options lists characters by their full name and asks for First Last crafters", function()
      local w = newWorld():login()
      local t = w.options.SupplyChain()
      assert.equal("Characters: Main Smith", t.args.professions.args.Tailoring.desc)
      local found = false
      local function walk(n) for _, v in pairs(n.args or {}) do
        if type(v.name) == "string" and v.name:find("First Last", 1, true) then found = true end; walk(v) end end
      walk(t)
      assert.is_true(found)
    end)
  end)

  describe("capture", function()
    it("records Mining and ticks it in Options", function()
      local w = newWorld{ professionList = { { "Mining", 100 } } }:login()
      assert.is_true(w.ns.App.global.includedProfessions.Mining)
    end)

    it("records sent mail to an owned character typed in lower case", function()
      local w = newWorld():login()
      w.ns.DB.ensureChar(w.ns.App.global, "Alt Smith")
      w.mail.send = { { itemID = WOOL, count = 20 } }
      w.env.SendMail("alt", "", "")
      w:fire("MAIL_SEND_SUCCESS")
      assert.equal(20, w.ns.App.global.obs.sent["Main Smith"]["Alt Smith"][WOOL])
    end)
  end)

  describe("options and changelog", function()
    it("/sc options opens the Options window; the game's Settings keeps them too", function()
      local w = newWorld():login()
      w:slashCmd("sc", "options")
      assert.equal("dialog:SupplyChain", w.opened[#w.opened])
      assert.is_table(w.options.SupplyChain())
      assert.equal("Supply Chain", w.blizOptions.SupplyChain)
    end)

    it("/supplychain and the old /cc open the same things as /sc", function()
      local w = newWorld():login()
      w:slashCmd("supplychain", "options")
      assert.equal("dialog:SupplyChain", w.opened[#w.opened])
      w:slashCmd("cc", "options")                              -- the same toggle: closes it
      assert.is_false(w.env.SupplyChainOptionsFrame:IsShown())
    end)

    it("shows the changelog once per version, newest entry only", function()
      local w = newWorld():login()
      assert.is_true(w.env.SupplyChainChangelog:IsShown())
      assert.is_true(has(text(w, "SupplyChainChangelog"), w.ns.Changelog[1].version))
      assert.is_false(has(text(w, "SupplyChainChangelog"), w.ns.Changelog[2].version))
      local sv = w.env.SupplyChainDB
      local w2 = newWorld()
      w2.env.SupplyChainDB = sv
      w2:login()
      assert.is_true(w2.env.SupplyChainChangelog == nil or not w2.env.SupplyChainChangelog:IsShown())
      w2:slashCmd("cc", "changelog")
      assert.is_true(w2.env.SupplyChainChangelog:IsShown())
      assert.is_false(has(text(w2, "SupplyChainChangelog"), w2.ns.Changelog[2].version))
    end)
  end)
  describe("/sc wipeall", function()
    it("only warns until confirmed", function()
      local w = chainWorld()
      w:slashCmd("sc", "wipeall")
      assert.is_nil(w.reloads)
      assert.is_true(next(w.env.SupplyChainDB.global.recipes) ~= nil)
      assert.is_true(has(w.chat[#w.chat], "/sc wipeall confirm"), w.chat[#w.chat])
    end)

    it("confirmed, empties all saved data and reloads into a fresh install", function()
      local w = chainWorld()
      w.env.CheapestCraftingDB = { global = {} }
      local sv = w.env.SupplyChainDB
      w:slashCmd("sc", "wipeall confirm")
      assert.equal(1, w.reloads)
      assert.equal(sv, w.env.SupplyChainDB)          -- emptied in place
      assert.is_nil(next(sv))
      assert.is_nil(w.env.CheapestCraftingDB)
      assert.is_true(has(w.chat[#w.chat], "Deleted all saved data"))
      local w2 = newWorld()
      w2.env.SupplyChainDB = sv
      w2:login()
      assert.is_true(w2.env.SupplyChainWelcome:IsShown())
    end)
  end)

  describe("welcome window", function()
    local function checks(w)
      return Mock.findAll(w.env.SupplyChainWelcome, function(o) return o.__kind == "CheckButton" end)
    end

    it("shows at login with Tailoring unticked, ticks when opened, reopens with /sc welcome", function()
      local w = newWorld():login()
      assert.is_true(w.env.SupplyChainWelcome:IsShown())
      local t = text(w, "SupplyChainWelcome")
      assert.is_true(has(t, "Tailoring"))
      assert.is_false(has(t, "All set"))
      assert.is_true(has(t, "Open each of your professions once, so Supply Chain can learn its recipes:"))
      assert.is_false(has(t, "Add Work Order"))
      assert.is_false(has(t, "Pick a recipe"))
      assert.is_false(checks(w)[1]:GetChecked())
      local buttons = Mock.findAll(w.env.SupplyChainWelcome, function(o) return o.__kind == "Button" and o:IsShown()
                                                                       and o:GetText() and o:GetText() ~= "" end)
      assert.equal(1, #buttons); assert.equal("Close", buttons[1]:GetText())
      -- Opening the last unopened profession closes it: it has done its job.
      w:openProfession(tailoring())
      assert.is_false(w.env.SupplyChainWelcome:IsShown())
      w:slashCmd("sc", "welcome")
      assert.is_true(w.env.SupplyChainWelcome:IsShown())
      assert.is_true(checks(w)[1]:GetChecked())
      assert.is_true(has(text(w, "SupplyChainWelcome"), "All set: every profession on this character is recorded."))
    end)

    it("ticks in green, and lists gathering professions, ticked once their window opens", function()
      local w = newWorld{ professionList = { { "Tailoring", 100 }, { "Fishing", 50 } },
                          professionIndices = { 1, nil, nil, 2 } }:login()
      local t = text(w, "SupplyChainWelcome")
      assert.is_true(has(t, "Fishing")); assert.is_true(has(t, "Tailoring"))
      w:openProfession({ name = "Fishing", recipes = {} })
      w:closeProfession()
      -- Only Fishing has been opened: one box ticked, one not.
      local ticked, unticked = {}, {}
      for _, c in ipairs(checks(w)) do
        if c:IsShown() then table.insert(c:GetChecked() and ticked or unticked, c) end
      end
      assert.equal(1, #ticked); assert.equal(1, #unticked)
      local fishing = ticked[1]
      assert.is_true(fishing:IsEnabled())
      local r, g, b = fishing:GetCheckedTexture():GetVertexColor()
      assert.is_true(g > 0.8 and r < 0.5 and b < 0.5)
      fishing:Click()
      assert.is_true(fishing:GetChecked())
    end)

    it("draws above the Supply Chain window opened beside a profession", function()
      local w = newWorld{ professionList = { { "Tailoring", 100 }, { "Fishing", 50 } },
                          professionIndices = { 1, nil, nil, 2 } }:login()
      w:openProfession(tailoring())
      w.env.SupplyChainProfessionTab:Click(); w:runTimers()
      assert.is_true(w.env.SupplyChainFrame:IsShown())
      assert.is_true(w.env.SupplyChainWelcome:IsShown())
      assert.equal("MEDIUM", w.env.SupplyChainFrame:GetFrameStrata())
      assert.equal("DIALOG", w.env.SupplyChainWelcome:GetFrameStrata())
    end)

    it("Close hides it until the next login, while a profession is still unopened", function()
      local w = newWorld():login()
      Mock.findButton(w.env.SupplyChainWelcome, "Close"):Click()
      assert.is_false(w.env.SupplyChainWelcome:IsShown())
      local w2 = newWorld()
      w2.env.SupplyChainDB = w.env.SupplyChainDB
      w2:login()
      assert.is_true(w2.env.SupplyChainWelcome:IsShown())
    end)

    it("/sc welcome after the last profession was opened while it was closed stays open", function()
      local w = newWorld():login()
      Mock.findButton(w.env.SupplyChainWelcome, "Close"):Click()
      w:openProfession(tailoring())
      w:slashCmd("sc", "welcome")
      assert.is_true(w.env.SupplyChainWelcome:IsShown())
    end)

    it("does not show again once every profession was opened", function()
      local w = newWorld():login()
      w:openProfession(tailoring())
      local w2 = newWorld()
      w2.env.SupplyChainDB = w.env.SupplyChainDB
      w2:login()
      assert.is_true(w2.env.SupplyChainWelcome == nil or not w2.env.SupplyChainWelcome:IsShown())
    end)
  end)
end)

-- Ledger skin round 6 (preview only): single-hairline cells, expense cells in the
-- success token, boss-name labels (spacing, late and unstored labels), and the
-- raid tabs that have no background texture. Classic restores exactly.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } } }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    BG.BGNext.UIStyle = Style
    local savedHook = hooksecurefunc
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    local function near(a, b) return math.abs((a or 9) - b) < 0.002 end

    local function cell(width)
        local edit = mock.frame({ width = width, height = 20 })
        edit.objectType = "EditBox"
        edit.Left, edit.Middle, edit.Right = mock.texture("BACKGROUND"), mock.texture("BACKGROUND"), mock.texture("BACKGROUND")
        edit.textColor = { 1, 1, 1, 1 }
        function edit:GetTextColor() return unpack(self.textColor) end
        function edit:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
        return edit
    end
    local function boss(rows)
        local b = {}
        for i = 1, rows do b["zhuangbei" .. i], b["maijia" .. i], b["jine" .. i] = cell(165), cell(90), cell(70) end
        local label = mock.font()
        label:SetFont("Fonts\\ARKai_T.ttf", 15, "OUTLINE")
        label.spacing = 0
        function label:SetSpacing(v) self.spacing = v end
        function label:GetSpacing() return self.spacing end
        b.bossName = { text = label }
        return b
    end

    local parent = mock.frame({ width = 900, height = 600 })
    parent.regions = {}
    BG.FBtable = { "NAXX" }
    BG.FB1 = "NAXX"
    BG.Frame = { NAXX = { boss1 = boss(3), boss2 = boss(2), boss3 = boss(3), boss4 = boss(5) } }
    BG.FrameNAXX = parent
    local expense = BG.Frame.NAXX.boss3
    expense.zhuangbei1.text, expense.jine1.text = "T补贴", "100"
    expense.zhuangbei1.textColor = { 0, 1, 0, 1 }
    expense.jine1.textColor = { 0, 1, 0, 1 }
    function expense.zhuangbei1:GetText() return self.text or "" end
    function expense.zhuangbei1:SetText(t) self.text = t end
    function expense.jine1:GetText() return self.text or "" end
    function expense.jine1:SetText(t) self.text = t end
    function expense.zhuangbei2:GetText() return self.text or "" end
    local summary = BG.Frame.NAXX.boss4
    -- the wage label is created by the owner and never stored
    local wageFrame = mock.frame()
    wageFrame.text = mock.font(); wageFrame.text:SetFont("Fonts\\ARKai_T.ttf", 15, "OUTLINE")
    wageFrame.text:SetText("工\n资")
    wageFrame.text.spacing = 0
    function wageFrame.text:SetSpacing(v) self.spacing = v end
    function wageFrame.text:GetSpacing() return self.spacing end
    parent.children = { wageFrame }

    local Grid = dofile("Core/BGNext/LedgerGridSkin.lua")
    local plain = BG.Frame.NAXX.boss1.zhuangbei1
    local labels = {}
    for n = 1, 4 do labels[n] = BG.Frame.NAXX["boss" .. n].bossName.text end

    Grid.apply("classic")
    Grid.apply("preview")

    -- Cells: one 1px divider (the bottom), no top/left/right box; a focus ring is full gold.
    local entry = Grid.entryOf(plain)
    test.eq(near(entry.parts[2].color[4], Style.overlay("edge")), true, "plain cell: bottom divider is the edge overlay")
    test.eq(entry.parts[1].color[4], 0, "plain cell: no top line")
    test.eq(entry.parts[3].color[4], 0, "plain cell: no left line")
    test.eq(entry.parts[4].color[4], 0, "plain cell: no right line")
    local gold = Style.rgba("accent")
    plain.scripts.OnEditFocusGained(plain)
    for i = 1, 4 do test.eq(entry.parts[i].color[1], gold, "focus ring part " .. i .. " is gold") end
    for i = 1, 4 do test.eq(entry.parts[i].color[4], 1, "focus ring part " .. i .. " is opaque") end
    plain.scripts.OnEditFocusLost(plain)
    test.eq(entry.parts[1].color[4], 0, "focus lost: the top line is gone again")
    test.eq(near(entry.parts[2].color[4], Style.overlay("edge")), true, "focus lost: the bottom divider is back")

    local keyCell = Grid.entryOf(summary.jine3)
    for i = 1, 4 do test.eq(keyCell.parts[i].color[4] > 0.5, true, "net income keeps its full gold frame " .. i) end

    -- Expense cells: success token, same single hairline; owner recolour of pure green is toned.
    local ex = Grid.entryOf(expense.zhuangbei1)
    local sr, sg, sb = Style.rgba("success")
    test.eq(ex.parts[2].color[1], sr, "expense divider uses the success token")
    test.eq(ex.parts[2].color[2], sg, "expense divider uses the success token (green)")
    test.eq(ex.parts[1].color[4], 0, "expense cell: no box")
    local emptyEx = Grid.entryOf(expense.zhuangbei2)
    test.eq(emptyEx.parts[2].color[1], 1, "an empty expense row stays on the neutral divider")
    test.eq(near(expense.zhuangbei1.textColor[2], sg), true, "expense text uses the success token")
    expense.zhuangbei1:SetTextColor(0, 1, 0, 1) -- the owner repaints pure green on data load
    test.eq(near(expense.zhuangbei1.textColor[2], sg), true, "owner green is toned to success")
    expense.zhuangbei1:SetTextColor(1, 1, 1, 1) -- a cleared row turns white and stays white
    test.eq(expense.zhuangbei1.textColor[1], 1, "a cleared row keeps the owner's white")
    expense.zhuangbei1:SetTextColor(0, 1, 0, 1)

    -- Boss names: stroke gone, tighter line spacing, same size; the unstored wage label too.
    for n = 1, 4 do
        test.eq(labels[n].font[3], "", "label " .. n .. " has no stroke")
        test.eq(labels[n].font[2], 15, "label " .. n .. " keeps its size")
        test.eq(labels[n].spacing < 0, true, "label " .. n .. " has tighter line spacing")
    end
    test.eq(wageFrame.text.font[3], "", "wage label has no stroke")
    test.eq(wageFrame.text.font[2], 15, "wage label keeps its size")

    -- A label created after the first pass is picked up on the next skin call.
    local late = boss(1)
    BG.Frame.NAXX.boss5 = late
    Grid.skin("NAXX")
    test.eq(late.bossName.text.font[3], "", "a late boss label is skinned on the next pass")

    for _ = 1, 50 do Grid.apply("classic"); Grid.apply("preview") end
    Grid.apply("classic")
    test.eq(labels[1].font[3], "OUTLINE", "classic label stroke back")
    test.eq(labels[1].spacing, 0, "classic label spacing back")
    test.eq(wageFrame.text.font[3], "OUTLINE", "classic wage label stroke back")
    test.eq(late.bossName.text.font[3], "OUTLINE", "classic late label stroke back")
    test.eq(expense.zhuangbei1.textColor[2], 1, "classic expense text is the owner's green")
    test.eq(expense.zhuangbei1.textColor[1], 0, "classic expense text is the owner's green (red channel)")
    for i = 1, 4 do test.eq(entry.parts[i]:IsShown(), false, "classic hides cell part " .. i) end

    -- Raid tabs in the real client have no background texture: text and underline only.
    local function raidTab(enabled)
        local tab = mock.frame({ button = true })
        tab.Text = mock.font()
        tab.Text:SetFont("Fonts\\ARKai_T.ttf", 15, "OUTLINE")
        tab.Text:SetTextColor(enabled and 0 or 1, enabled and 0.75 or 1, enabled and 1 or 1, 1)
        tab.enabled = enabled
        tab:SetPoint("LEFT", "strip", "LEFT", 0, 0)
        return tab
    end
    local tabA, tabB = raidTab(false), raidTab(true)
    local main = mock.frame()
    local registry = {
        main = main, background = mock.texture("BACKGROUND"), title = mock.texture("BACKGROUND"),
        moduleTabs = {}, raidTabs = { tabA, tabB }, classic = {},
    }
    local Legacy = dofile("Core/BGNext/LegacyLedgerSkin.lua")
    test.eq(Legacy.apply("classic", registry, 0.8), true, "classic apply with bare raid tabs")
    test.eq(tabA.Text.font[3], "OUTLINE", "classic raid tab untouched")
    test.eq(Legacy.apply("preview", registry, 0.8), true, "preview apply with bare raid tabs")
    local mr = Style.rgba("textMuted")
    local pr = Style.rgba("text")
    test.eq(near(tabB.Text.color[1], mr), true, "inactive raid tab is textMuted")
    test.eq(near(tabA.Text.color[1], pr), true, "active raid tab is the primary text colour")
    test.eq(tabA.Text.font[3], "", "raid tab stroke dropped")
    local barA = tabA.textures[1]
    test.eq(barA ~= nil and barA:IsShown(), true, "active raid tab gets the underline")
    test.eq(barA ~= nil and barA.color[1], gold, "underline is gold")
    test.eq(#tabB.textures == 0 or not tabB.textures[1]:IsShown(), true, "inactive raid tab has no underline")
    test.eq(tabA:GetNumPoints() .. "x" .. tabA:GetWidth(), "1x200", "raid tab geometry untouched")
    -- selection moves
    tabA.enabled, tabB.enabled = true, false
    test.eq(Legacy.refreshRaidSelection(registry, 0.8), true, "selection refresh succeeds")
    test.eq(near(tabA.Text.color[1], mr), true, "old tab turns muted")
    test.eq(near(tabB.Text.color[1], pr), true, "new tab turns primary")
    test.eq(tabA.textures[1]:IsShown(), false, "old underline hides")
    test.eq(tabB.textures[1]:IsShown(), true, "new underline shows")
    local texturesBefore = #tabA.textures + #tabB.textures
    for _ = 1, 50 do
        Legacy.apply("classic", registry, 0.8); Legacy.apply("preview", registry, 0.8)
    end
    test.eq(#tabA.textures + #tabB.textures, texturesBefore, "50 toggles add no textures")
    Legacy.apply("classic", registry, 0.8)
    test.eq(tabA.Text.font[3], "OUTLINE", "classic raid tab stroke restored")
    test.eq(tabA.Text.font[2], 15, "classic raid tab size restored")
    -- classic colours follow the current selection, not a stale snapshot
    test.eq(tabA.Text.color[2], 0.75, "enabled raid tab is light blue again in classic")
    test.eq(tabB.Text.color[1], 1, "selected raid tab is white again in classic")
    test.eq(tabB.textures[1]:IsShown(), false, "classic hides the underline")
    hooksecurefunc = savedHook
end
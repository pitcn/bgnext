-- Bill grid cells in preview: flat cell, hairline edge, gold focus, hover
-- tint, header and summary typography. Classic restores exactly; toggling
-- never grows textures; hooks never replace the owner's scripts.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } } }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    BG.BGNext.UIStyle = Style

    local textureCount = 0
    local function cell(kind, width)
        local edit = mock.frame({ width = width, height = 20 })
        edit.objectType = "EditBox"
        edit.Left, edit.Middle, edit.Right = mock.texture("BACKGROUND"), mock.texture("BACKGROUND"), mock.texture("BACKGROUND")
        edit.Left:SetTexture("Interface\\Common\\Common-Input-Border")
        edit.regions = { edit.Left, edit.Middle, edit.Right }
        edit.textColor = { 1, 1, 1, 1 }
        function edit:GetTextColor() return unpack(self.textColor) end
        function edit:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
        local create = edit.CreateTexture
        function edit:CreateTexture(...)
            textureCount = textureCount + 1
            return create(self, ...)
        end
        edit:SetPoint("TOPLEFT", "previousCell", "TOPRIGHT", 5, 0)
        edit.calls = {}
        for _, event in ipairs({ "OnEditFocusGained", "OnEditFocusLost", "OnEnter", "OnLeave", "OnTextChanged" }) do
            edit:SetScript(event, function() edit.calls[event] = (edit.calls[event] or 0) + 1 end)
        end
        edit.kind = kind
        return edit
    end

    local function boss(rows)
        local b = {}
        for i = 1, rows do
            b["zhuangbei" .. i] = cell("zhuangbei", 165)
            b["maijia" .. i] = cell("maijia", 90)
            b["jine" .. i] = cell("jine", 70)
            b["guanzhu" .. i] = mock.frame() -- not a cell: never skinned
        end
        return b
    end

    BG.FBtable = { "NAXX" }
    BG.FB1 = "NAXX"
    BG.Frame = { NAXX = { boss1 = boss(3), boss2 = boss(2), boss3 = boss(4), boss4 = boss(5) } }
    local summary = BG.Frame.NAXX.boss4
    summary.zhuangbei1.textColor = { 0.93, 0.51, 0.93, 1 }
    summary.jine3.textColor = { 0.93, 0.51, 0.93, 1 }
    summary.jine5.textColor = { 0, 0.75, 1, 1 }
    local expense = BG.Frame.NAXX.boss3
    expense.zhuangbei1.text = "T补贴"
    expense.zhuangbei1.textColor = { 0, 1, 0, 1 }
    expense.jine1.text = "100"
    expense.jine1.textColor = { 0, 1, 0, 1 }
    function expense.zhuangbei1:GetText() return self.text or "" end
    function expense.jine1:GetText() return self.text or "" end

    local parent = mock.frame({ width = 900, height = 600 })
    local headerTexts = {}
    for _, text in ipairs({ "  项目", "装备", "买家", "金额" }) do
        local fs = mock.font()
        fs.objectType = "FontString"
        fs:SetText(text)
        fs:SetFont("Fonts\\ARKai_T.ttf", 15, "OUTLINE")
        fs:SetTextColor(1, 0.82, 0, 1)
        headerTexts[#headerTexts + 1] = fs
    end
    local other = mock.font(); other.objectType = "FontString"; other:SetText("其它说明")
    parent.regions = { headerTexts[1], headerTexts[2], headerTexts[3], headerTexts[4], other }
    local shownHooked = 0
    local hookScript = parent.HookScript
    function parent:HookScript(event, fn) if event == "OnShow" then shownHooked = shownHooked + 1 end; return hookScript(self, event, fn) end
    BG.FrameNAXX = parent

    local Grid = dofile("Core/BGNext/LedgerGridSkin.lua")
    local sample = BG.Frame.NAXX.boss1.zhuangbei1
    local originalFocus = sample.scripts.OnEditFocusGained

    -- Classic first: nothing is touched, nothing is created.
    Grid.apply("classic")
    test.eq(textureCount, 0, "classic creates no cell textures")
    test.eq(sample.Left:GetAlpha(), 1, "classic keeps template art")

    -- Preview: template art hidden, five textures per cell, geometry unchanged.
    local geometry = { sample:GetWidth(), sample:GetHeight(), sample:GetNumPoints(), select(5, sample:GetPoint(1)) }
    Grid.apply("preview")
    local cellCount = (3 + 2 + 4 + 5) * 3
    test.eq(textureCount, cellCount * 5, "five textures per cell, once")
    for bossKey, b in pairs(BG.Frame.NAXX) do
        for key, c in pairs(b) do
            if c.Left then
                test.eq(c.Left:GetAlpha() + c.Middle:GetAlpha() + c.Right:GetAlpha(), 0, bossKey .. "." .. key .. " old border hidden")
                local entry = Grid.entryOf(c)
                test.eq(entry ~= nil, true, key .. " registered")
                for _, tex in ipairs(entry.parts) do test.eq(tex:IsShown(), true, key .. " preview texture shown") end
            end
        end
    end
    test.eq(Grid.entryOf(BG.Frame.NAXX.boss1.guanzhu1), nil, "watch button is not a cell")
    test.eq(sample:GetWidth(), geometry[1], "cell width unchanged")
    test.eq(sample:GetHeight(), geometry[2], "cell height unchanged")
    test.eq(sample:GetNumPoints(), geometry[3], "cell points unchanged")
    test.eq(select(5, sample:GetPoint(1)), geometry[4], "cell offset unchanged")

    -- Headers: muted 13 without outline; other font strings untouched.
    test.eq(select(2, headerTexts[2]:GetFont()), 13, "header size")
    test.eq(select(3, headerTexts[2]:GetFont()), "", "header plain")
    local mr, mg, mb = Style.rgba("textMuted")
    test.eq(headerTexts[2].color[1], mr, "header muted colour")
    test.eq(other.color[1], 1, "unrelated text untouched")
    test.eq(other.font[2], 11, "unrelated font untouched")

    -- Summary emphasis: 净收入 and 人均工资 values gold, labels dim.
    local gr = Style.rgba("accent")
    test.eq(summary.jine3.textColor[1], gr, "net income gold")
    test.eq(summary.jine5.textColor[1], gr, "wage per player gold")
    test.eq(summary.zhuangbei1.textColor[1], (Style.rgba("textDim")), "summary label dim")
    test.eq(BG.Frame.NAXX.boss1.jine1.textColor[1], 1, "ordinary amount colour untouched")
    local sr, sg = Style.rgba("success")
    test.eq(expense.jine1.textColor[2], sg, "expense amounts use the success token")
    test.eq(expense.maijia1.textColor[1], 1, "hidden expense buyer cell keeps its colour")

    -- Focus and hover: hooks run after the owner's scripts, which still run.
    local entry = Grid.entryOf(sample)
    sample.scripts.OnEditFocusGained(sample)
    test.eq(sample.calls.OnEditFocusGained, 1, "owner focus script still runs")
    test.eq(entry.parts[1].color[1], gr, "focused cell edge is gold")
    sample.scripts.OnEditFocusLost(sample)
    test.eq(sample.calls.OnEditFocusLost, 1, "owner focus-lost script still runs")
    test.eq(entry.parts[1].color[1], 1, "unfocused edge back to white hairline")
    local groundBefore = entry.parts[5].color[4]
    sample.scripts.OnEnter(sample)
    test.eq(sample.calls.OnEnter, 1, "owner enter script still runs")
    test.eq(entry.parts[5].color[4] > groundBefore, true, "hover lifts the cell")
    sample.scripts.OnLeave(sample)
    test.eq(entry.parts[5].color[4], groundBefore, "leave restores the cell")
    test.eq(sample.scripts.OnTextChanged ~= nil, true, "text script kept")
    sample.scripts.OnTextChanged(sample)
    test.eq(sample.calls.OnTextChanged, 1, "text script is the owner's")

    -- Classic restores exactly.
    Grid.apply("classic")
    test.eq(sample.Left:GetAlpha(), 1, "classic restores left art")
    test.eq(sample.Middle:GetAlpha(), 1, "classic restores middle art")
    for _, tex in ipairs(entry.parts) do test.eq(tex:IsShown(), false, "classic hides preview textures") end
    test.eq(headerTexts[2].font[2], 15, "classic header size")
    test.eq(headerTexts[2].font[3], "OUTLINE", "classic header outline")
    test.eq(headerTexts[2].color[2], 0.82, "classic header colour")
    test.eq(summary.jine3.textColor[1], 0.93, "classic net income colour")
    test.eq(summary.jine5.textColor[3], 1, "classic wage colour")
    test.eq(summary.zhuangbei1.textColor[1], 0.93, "classic summary label colour")
    test.eq(expense.jine1.textColor[2], 1, "classic expense green")
    test.eq(expense.jine1.textColor[1], 0, "classic expense green (red channel)")

    -- An owner recolour during preview wins over the snapshot in classic.
    expense.zhuangbei2.textColor = { 0, 1, 0, 1 }
    Grid.apply("preview")
    expense.zhuangbei2:SetTextColor(1, 1, 1, 1) -- e.g. the row was cleared
    Grid.apply("classic")
    test.eq(expense.zhuangbei2.textColor[2], 1, "owner colour kept")
    test.eq(expense.zhuangbei2.textColor[1], 1, "owner colour kept (white, not the old green)")
    expense.zhuangbei2.textColor = { 0, 1, 0, 1 }

    -- Focus while classic paints nothing.
    sample.scripts.OnEditFocusGained(sample)
    test.eq(entry.parts[1].color[1], 1, "classic focus leaves the hidden edge alone")
    sample.scripts.OnEditFocusLost(sample)

    -- 50 toggles: no growth, no extra hooks, same final state.
    local hooksBefore = shownHooked
    for _ = 1, 50 do Grid.apply("preview"); Grid.apply("classic") end
    test.eq(textureCount, cellCount * 5, "toggling 50 times creates no textures")
    test.eq(shownHooked, hooksBefore, "OnShow hooked once")
    test.eq(sample.Left:GetAlpha(), 1, "classic after toggles")
    sample.scripts.OnEnter(sample)
    test.eq(sample.calls.OnEnter, 2, "owner enter script runs once per event after toggles")
    Grid.apply("preview")
    test.eq(sample.Left:GetAlpha(), 0, "preview after toggles")
    test.eq(textureCount, cellCount * 5, "still no growth")

    -- Combat: a protected cell waits for PLAYER_REGEN_ENABLED.
    Grid.apply("classic")
    local regen
    _G.CreateFrame = function()
        local f = mock.frame()
        function f:RegisterEvent(e) self.event = e end
        regen = f
        return f
    end
    _G.InCombatLockdown = function() return true end
    function sample:IsProtected() return true end
    Grid.apply("preview")
    test.eq(sample.Left:GetAlpha(), 1, "protected cell untouched in combat")
    test.eq(BG.Frame.NAXX.boss1.jine1.Left:GetAlpha(), 0, "unprotected cells still skinned")
    test.eq(regen and regen.event, "PLAYER_REGEN_ENABLED", "deferred to combat end")
    _G.InCombatLockdown = function() return false end
    regen.scripts.OnEvent(regen, "PLAYER_REGEN_ENABLED")
    test.eq(sample.Left:GetAlpha(), 0, "deferred cell skinned after combat")
    _G.InCombatLockdown, _G.CreateFrame = nil, nil

    -- Source rules: hook only, no per-frame work.
    local f = assert(io.open("Core/BGNext/LedgerGridSkin.lua", "rb")); local src = f:read("*a"); f:close()
    for _, needle in ipairs({ "SetScript(", "OnUpdate", "C_Timer", "NewTicker", "SetText(", "BiaoGe[" }) do
        test.eq(src:find(needle, 1, true), nil, "grid skin source avoids " .. needle)
    end
    local toc = assert(io.open("BGLite.toc", "rb")); local tocText = toc:read("*a"); toc:close()
    local gridAt = tocText:find("Core\\BGNext\\LedgerGridSkin.lua", 1, true)
    test.eq(gridAt ~= nil, true, "grid skin is in the toc")
    test.eq(gridAt < tocText:find("Core\\BGNext\\LegacyLedgerSkin.lua", 1, true), true, "grid skin loads before the ledger skin")

    BG = nil
end

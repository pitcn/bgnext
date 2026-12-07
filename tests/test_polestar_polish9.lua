-- Round 9 (r26): the 对账 grid joins the flat bill-cell look, amounts are right
-- aligned, and the pure-green totals take the success token. Classic restores
-- justification, text insets, colours and template art exactly.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    local savedHook = hooksecurefunc
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } } }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    BG.BGNext.UIStyle = Style

    local textureCount = 0
    local function cell(width)
        local edit = mock.frame({ width = width, height = 20 })
        edit.objectType = "EditBox"
        edit.Left, edit.Middle, edit.Right = mock.texture("BACKGROUND"), mock.texture("BACKGROUND"), mock.texture("BACKGROUND")
        edit.regions = { edit.Left, edit.Middle, edit.Right }
        edit.textColor = { 1, 1, 1, 1 }
        edit.justify = "LEFT"
        edit.insets = { 0, 0, 0, 0 }
        function edit:GetTextColor() return unpack(self.textColor) end
        function edit:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
        function edit:GetJustifyH() return self.justify end
        function edit:SetJustifyH(value) self.justify = value end
        function edit:GetTextInsets() return unpack(self.insets) end
        function edit:SetTextInsets(l, r, t, b) self.insets = { l, r, t, b } end
        function edit:GetText() return self.text or "" end
        local create = edit.CreateTexture
        function edit:CreateTexture(...)
            textureCount = textureCount + 1
            return create(self, ...)
        end
        edit:SetPoint("TOPLEFT", "previousCell", "TOPRIGHT", 5, 0)
        return edit
    end
    local function row(boss, i)
        boss["zhuangbei" .. i] = cell(165)
        boss["myjine" .. i] = cell(85)
        boss["otherjine" .. i] = cell(85)
        boss["myjine" .. i].textColor = { 0, 0.75, 1, 1 }
        boss["otherjine" .. i].textColor = { 1, 0.41, 0.71, 1 }
    end

    BG.FBtable = { "NAXX" }
    BG.FB1 = "NAXX"
    BG.Frame = { NAXX = { boss1 = { jine1 = cell(70), zhuangbei1 = cell(165), maijia1 = cell(90) } } }
    BG.DuiZhangFrame = { NAXX = { boss1 = {}, boss2 = {} } }
    row(BG.DuiZhangFrame.NAXX.boss1, 1)
    row(BG.DuiZhangFrame.NAXX.boss1, 2)
    row(BG.DuiZhangFrame.NAXX.boss2, 1)
    local total = BG.DuiZhangFrame.NAXX.boss2
    total.zhuangbei1.text = "装备总收入"
    total.zhuangbei1.textColor = { 0, 1, 0, 1 }
    total.myjine1.textColor = { 0, 1, 0, 1 }

    local parent = mock.frame({ width = 900, height = 600 })
    local headers = {}
    for _, spec in ipairs({ { "  项目", 1 }, { "装备", 1 }, { "我的金额", 2 } }) do
        local fs = mock.font()
        fs.objectType = "FontString"
        fs:SetText(spec[1])
        fs:SetFont("Fonts\\ARKai_T.ttf", 15, "OUTLINE")
        fs:SetTextColor(spec[2] == 2 and 0 or 1, spec[2] == 2 and 0.75 or 0.82, spec[2] == 2 and 1 or 0, 1)
        headers[#headers + 1] = fs
    end
    parent.regions = { headers[1], headers[2], headers[3] }
    BG.DuiZhangFrameNAXX = parent
    BG.FrameNAXX = mock.frame({ width = 900, height = 600 })
    BG.FrameNAXX.regions = {}

    local Grid = dofile("Core/BGNext/LedgerGridSkin.lua")
    local dz = BG.DuiZhangFrame.NAXX
    local mine, other, item = dz.boss1.myjine1, dz.boss1.otherjine1, dz.boss1.zhuangbei1
    local billAmount = BG.Frame.NAXX.boss1.jine1

    Grid.apply("classic")
    test.eq(textureCount, 0, "classic creates nothing")

    Grid.apply("preview")
    for key, c in pairs({ mine = mine, other = other, item = item, total = total.zhuangbei1 }) do
        local entry = Grid.entryOf(c)
        test.eq(entry ~= nil, true, "对账 " .. key .. " cell is registered")
        test.eq(c.Left:GetAlpha() + c.Middle:GetAlpha() + c.Right:GetAlpha(), 0, key .. " old gold edge hidden")
    end
    local created = textureCount
    test.eq(created > 0, true, "对账 cells got their flat parts")

    test.eq(mine.justify, "RIGHT", "my amount is right aligned")
    test.eq(other.justify, "RIGHT", "their amount is right aligned")
    test.eq(billAmount.justify, "RIGHT", "bill amount is right aligned")
    test.eq(mine.insets[2] >= 4, true, "right-aligned digits keep a gap from the edge")
    test.eq(mine.insets[1], 0, "left inset untouched")
    test.eq(item.justify, "LEFT", "item names stay left aligned")
    test.eq(BG.Frame.NAXX.boss1.maijia1.justify, "LEFT", "buyer names stay left aligned")

    local sr, sg, sb = Style.rgba("success")
    test.eq(total.zhuangbei1.textColor[2], sg, "pure-green 总收入 label uses the success token")
    test.eq(total.myjine1.textColor[2], sg, "pure-green total value uses the success token")
    test.eq(mine.textColor[2], 0.75, "owner colour for my amount is kept")
    test.eq(other.textColor[1], 1, "owner colour for their amount is kept")
    local mr = Style.rgba("textMuted")
    test.eq(headers[2].color[1], mr, "装备 header is muted")
    test.eq(headers[3].color[2], 0.75, "coloured 我的金额 header keeps its meaning")

    -- The owner turns a value green later (a balanced row): toned in preview.
    item:SetTextColor(0, 1, 0, 1)
    test.eq(item.textColor[2], sg, "a later pure green is toned too")
    item:SetTextColor(1, 0, 0, 1)
    test.eq(item.textColor[1], 1, "any other colour is the owner's")
    item:SetTextColor(0, 1, 0, 1)

    -- Toggling never grows textures or re-wraps anything.
    for _ = 1, 20 do Grid.apply("classic"); Grid.apply("preview") end
    test.eq(textureCount, created, "no texture growth after 20 toggles")

    Grid.apply("classic")
    test.eq(mine.justify, "LEFT", "classic restores justification")
    test.eq(billAmount.justify, "LEFT", "classic restores the bill amount")
    test.eq(table.concat(mine.insets, ","), "0,0,0,0", "classic restores text insets")
    test.eq(mine.Left:GetAlpha(), 1, "classic restores template art")
    test.eq(total.zhuangbei1.textColor[2], 1, "classic restores the pure green label")
    test.eq(total.zhuangbei1.textColor[1], 0, "classic restores the pure green exactly")
    test.eq(mine.textColor[2], 0.75, "classic keeps the owner colour")
    test.eq(item.textColor[2], 1, "classic restores a green set during preview")
    hooksecurefunc = savedHook
end
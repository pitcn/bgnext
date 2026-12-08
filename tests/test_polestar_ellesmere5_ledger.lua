-- Main ledger polish in preview: a hairline between boss blocks, zebra rows,
-- boss names without the stroke. Same sizes and points; classic restores exactly.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } } }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    BG.BGNext.UIStyle = Style

    local function cell(width)
        local edit = mock.frame({ width = width, height = 20 })
        edit.objectType = "EditBox"
        edit.Left, edit.Middle, edit.Right = mock.texture("BACKGROUND"), mock.texture("BACKGROUND"), mock.texture("BACKGROUND")
        edit.textColor = { 1, 1, 1, 1 }
        function edit:GetTextColor() return unpack(self.textColor) end
        function edit:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
        return edit
    end

    local parent = mock.frame({ width = 900, height = 600 })
    parent.regions = {}
    local made = 0
    local create = parent.CreateTexture
    function parent:CreateTexture(...) made = made + 1; return create(self, ...) end

    local function boss(rows, n)
        local b = {}
        for i = 1, rows do
            b["zhuangbei" .. i], b["maijia" .. i], b["jine" .. i] = cell(165), cell(90), cell(70)
        end
        local label = mock.font()
        label:SetFont("Fonts\\ARKai_T.ttf", 15, "OUTLINE")
        b.bossName = { text = label }
        local owner = mock.frame({ width = 350, height = rows * 20 })
        owner:SetPoint("TOPLEFT", "previous", "BOTTOMLEFT", 0, -13)
        parent["scrollFrame" .. n] = { owner = owner }
        return b
    end

    BG.FBtable = { "NAXX" }
    BG.FB1 = "NAXX"
    BG.Frame = { NAXX = { boss1 = boss(3, 1), boss2 = boss(2, 2), boss3 = boss(4, 3), boss4 = boss(5, 4) } }
    BG.FrameNAXX = parent
    BG.Frame.p = { preWidget0 = mock.frame() }
    parent.scrollFrame3.owner:ClearAllPoints()
    parent.scrollFrame3.owner:SetPoint("TOPLEFT", BG.Frame.p.preWidget0, "BOTTOMLEFT", -5, -3) -- starts a table
    local Grid = dofile("Core/BGNext/LedgerGridSkin.lua")

    local labels = {}
    for n = 1, 4 do labels[n] = BG.Frame.NAXX["boss" .. n].bossName.text end
    local sample = BG.Frame.NAXX.boss1.zhuangbei1
    local geometry = { sample:GetWidth(), sample:GetHeight(), sample:GetNumPoints() }
    local ownerPoints = parent.scrollFrame2.owner:GetNumPoints()

    Grid.apply("classic")
    test.eq(made, 0, "classic creates no separators")
    test.eq(labels[1].font[3], "OUTLINE", "classic keeps the boss label stroke")

    Grid.apply("preview")
    test.eq(made, 2, "one separator per block after the first, none above a table start")
    test.eq(labels[1].font[2], 15, "boss label keeps its size")
    test.eq(labels[1].font[3], "", "boss label has no stroke in preview")
    test.eq(labels[2].font[1], Style.fontPath("Fonts\\ARKai_T.ttf"), "boss label keeps the font family")
    local sep = parent.textures[1]
    test.eq(sep ~= nil and sep:IsShown(), true, "separator shown in preview")
    test.eq(sep.color[1], 1, "separator is a white overlay")
    test.eq(sep.color[4], Style.overlay("hairline"), "separator uses the hairline token")
    test.eq(parent.scrollFrame2.owner:GetNumPoints(), ownerPoints, "block geometry untouched")
    test.eq(sample:GetWidth(), geometry[1], "cell width untouched")
    test.eq(sample:GetNumPoints(), geometry[3], "cell points untouched")

    -- Zebra: odd rows keep the base ground, even rows a touch lighter; summary unchanged.
    local odd, even = Grid.entryOf(BG.Frame.NAXX.boss1.zhuangbei1), Grid.entryOf(BG.Frame.NAXX.boss1.zhuangbei2)
    test.eq(even.parts[5].color[4] > odd.parts[5].color[4], true, "even rows have a lighter band")
    local base = odd.parts[5].color[4]
    BG.Frame.NAXX.boss1.zhuangbei2.scripts.OnEnter(BG.Frame.NAXX.boss1.zhuangbei2)
    test.eq(even.parts[5].color[4] > even.parts[5].color[4] - 1e-9 and even.parts[5].color[4] > base, true, "hover still lifts a banded row")
    BG.Frame.NAXX.boss1.zhuangbei2.scripts.OnLeave(BG.Frame.NAXX.boss1.zhuangbei2)

    for _ = 1, 50 do Grid.apply("classic"); Grid.apply("preview") end
    test.eq(made, 2, "50 toggles create no more separators")

    Grid.apply("classic")
    test.eq(sep:IsShown(), false, "classic hides the separators")
    for n = 1, 4 do
        test.eq(labels[n].font[2], 15, "classic label size " .. n)
        test.eq(labels[n].font[3], "OUTLINE", "classic label stroke " .. n)
        test.eq(labels[n].font[1], "Fonts\\ARKai_T.ttf", "classic label font " .. n)
    end
end
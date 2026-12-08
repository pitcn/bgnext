-- Round 7: sidebar uses the main-window navy at the user alpha; only filled
-- 补贴 rows get the success hairline; the 拍卖记录 title-bar link is not a
-- state colour (it is always FontGreen15), so preview uses the utility voice.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
    BiaoGe = { options = { alpha = 0.8 }, BGNext = BG.BGNext.DB }
    local savedFont, savedCreate = BIAOGE_TEXT_FONT, CreateFont
    BIAOGE_TEXT_FONT = "Fonts\\ARKai_T.ttf"
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    CreateFont = function(name)
        local f = { name = name, font = { "Fonts\\ARKai_T.ttf", 15, "OUTLINE" }, color = { 1, 1, 1, 1 } }
        function f:SetFont(path, size, flags) self.font = { path, size, flags } end
        function f:GetFont() return unpack(self.font) end
        function f:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
        return f
    end
    BG.FontGreen15 = CreateFont("FontGreen15"); BG.FontGreen15:SetTextColor(0, 1, 0, 1)
    BG.FontDis15 = CreateFont("FontDis15"); BG.FontDis15:SetTextColor(0.5, 0.5, 0.5, 1)
    BG.FontWhite15 = CreateFont("FontWhite15"); BG.FontWhite15:SetTextColor(1, 1, 1, 1)
    local Theme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    local function near(a, b) return math.abs((a or 9) - b) < 0.002 end
    local wr, wg, wb = Style.rgba("window")
    local sr, sg = Style.rgba("success")
    local dim = Style.rgba("textDim")

    -- 1. Sidebar ground and border.
    local sidebar = mock.frame({ backdrop = true, width = 220, height = 500 })
    sidebar.bdColor = { 0, 0, 0, 0.8 }
    sidebar.bdBorder = { 0.2, 0.4, 0.8, 0.5 }
    sidebar:SetPoint("TOPRIGHT", "main", "TOPLEFT", 1, 0)
    BG.auctionLogFrame = sidebar
    BG.MainFrame = mock.frame({ backdrop = true })
    local auctionBtn = mock.frame({ button = true, width = 60, height = 20 })
    auctionBtn:SetPoint("LEFT", "move", "RIGHT", 5, 0)
    auctionBtn.normalFont, auctionBtn.highlightFont = BG.FontGreen15, BG.FontWhite15
    function auctionBtn:SetNormalFontObject(f) self.normalFont = f end
    function auctionBtn:GetNormalFontObject() return self.normalFont end
    function auctionBtn:SetHighlightFontObject(f) self.highlightFont = f end
    BG.ButtonAuctionLog = auctionBtn

    local initFns, init2Fns = {}, {}
    BG.Init = function(fn) initFns[#initFns + 1] = fn end
    BG.Init2 = function(fn) init2Fns[#init2Fns + 1] = fn end
    local Sidebar = dofile("Core/BGNext/SidebarSkin.lua")
    for _, fn in ipairs(initFns) do fn() end
    for _, fn in ipairs(init2Fns) do fn() end

    local geo = { sidebar:GetWidth(), sidebar:GetHeight(), sidebar:GetNumPoints() }
    local btnFont = auctionBtn:GetNormalFontObject()
    test.eq(btnFont, BG.FontGreen15, "classic 拍卖记录 is always green, not a panel-open state")
    Style.refreshAll("classic", 0.8)
    Sidebar.skinPass()
    test.eq(#sidebar.textures, 0, "classic creates no sidebar panel textures")
    test.eq(sidebar.bdColor[4], 0.8, "classic keeps the black 0.8 fill")
    test.eq(sidebar.bdBorder[1], 0.2, "classic keeps the class-coloured border")

    BG.BGNext.DB.settings.uiTheme = "preview"
    Style.refreshAll("preview", 0.8)
    Sidebar.skinPass()
    test.eq(#sidebar.textures > 0, true, "preview paints a panel on the sidebar")
    local ground = sidebar.textures[1]
    test.eq(near(ground.color[1], wr) and near(ground.color[2], wg) and near(ground.color[3], wb), true,
        "sidebar ground is the window navy")
    test.eq(near(ground.color[4], 0.8), true, "sidebar alpha follows the user setting (0.8)")
    test.eq(sidebar.bdColor[4], 0, "native black backdrop is hidden in preview")
    test.eq(sidebar:GetWidth(), geo[1], "sidebar width unchanged")
    test.eq(sidebar:GetHeight(), geo[2], "sidebar height unchanged")
    test.eq(sidebar:GetNumPoints(), geo[3], "sidebar points unchanged")

    BiaoGe.options.alpha = 0.95
    sidebar:SetBackdropColor(0, 0, 0, 0.95)
    test.eq(near(ground.color[4], 0.95), true, "sidebar alpha follows a later slider change")
    test.eq(sidebar.bdColor[4], 0, "native backdrop stays hidden after the slider change")

    local made = #sidebar.textures
    local previewFont = auctionBtn:GetNormalFontObject()
    test.eq(previewFont ~= BG.FontGreen15, true, "preview 拍卖记录 is not the green font")
    test.eq(previewFont ~= nil and near(previewFont.color[1], dim), true, "preview 拍卖记录 uses the utility (textDim) colour")
    test.eq(auctionBtn:GetWidth(), 60, "拍卖记录 size unchanged")
    test.eq(auctionBtn.highlightFont, BG.FontWhite15, "highlight font is left alone")

    for _ = 1, 50 do
        Style.refreshAll("classic", 0.95); Sidebar.skinPass()
        Style.refreshAll("preview", 0.95); Sidebar.skinPass()
    end
    test.eq(#sidebar.textures, made, "50 toggles add no sidebar textures")
    Style.refreshAll("classic", 0.95); Sidebar.skinPass()
    test.eq(near(sidebar.bdColor[4], 0.95), true, "classic restores the latest user alpha")
    test.eq(sidebar.bdColor[1], 0, "classic fill is black again")
    test.eq(sidebar.bdBorder[1], 0.2, "classic border is restored")
    test.eq(auctionBtn:GetNormalFontObject(), BG.FontGreen15, "classic 拍卖记录 is green again")

    -- 2. Expense rows: only rows with content get the success hairline.
    local function cell(width)
        local edit = mock.frame({ width = width, height = 20 })
        edit.objectType = "EditBox"
        edit.Left, edit.Middle, edit.Right = mock.texture("BACKGROUND"), mock.texture("BACKGROUND"), mock.texture("BACKGROUND")
        edit.textColor, edit.text = { 1, 1, 1, 1 }, ""
        function edit:GetTextColor() return unpack(self.textColor) end
        function edit:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
        function edit:GetText() return self.text or "" end
        function edit:SetText(t) self.text = t end
        return edit
    end
    local function boss(rows)
        local b = {}
        for i = 1, rows do b["zhuangbei" .. i], b["maijia" .. i], b["jine" .. i] = cell(165), cell(90), cell(70) end
        return b
    end
    local parent = mock.frame({ width = 900, height = 600 }); parent.regions = {}
    BG.FBtable, BG.FB1 = { "NAXX" }, "NAXX"
    BG.Frame = { NAXX = { boss1 = boss(2), boss2 = boss(4), boss3 = boss(5) } }
    BG.FrameNAXX = parent
    local expense = BG.Frame.NAXX.boss2
    expense.zhuangbei1:SetText("T补贴"); expense.zhuangbei1.textColor = { 0, 1, 0, 1 }
    expense.jine1:SetText("100"); expense.jine1.textColor = { 0, 1, 0, 1 }
    expense.zhuangbei2:SetText("N补贴"); expense.zhuangbei2.textColor = { 0, 1, 0, 1 }
    -- row 3 is empty; the owner still paints it green
    expense.zhuangbei3.textColor = { 0, 1, 0, 1 }
    expense.jine3.textColor = { 0, 1, 0, 1 }
    -- a fresh Grid after the sidebar setup
    package.loaded["Core/BGNext/LedgerGridSkin.lua"] = nil
    local Grid = dofile("Core/BGNext/LedgerGridSkin.lua")
    Grid.apply("classic")
    Grid.apply("preview")
    local filled = Grid.entryOf(expense.zhuangbei1)
    local empty = Grid.entryOf(expense.zhuangbei3)
    test.eq(near(filled.parts[2].color[1], sr) and near(filled.parts[2].color[2], sg), true,
        "a filled 补贴 row uses the success divider")
    test.eq(near(expense.zhuangbei1.textColor[2], sg), true, "filled 补贴 text uses the success token")
    test.eq(empty.parts[2].color[1], 1, "an empty expense row uses the neutral divider")
    test.eq(empty.parts[1].color[4], 0, "an empty expense row is not boxed")
    test.eq(expense.zhuangbei3.textColor[1], 0, "empty row text colour is left as the owner's green")

    expense.zhuangbei3:SetText("DPS补贴")
    expense.zhuangbei3:SetTextColor(0, 1, 0, 1)
    if expense.zhuangbei3.scripts.OnTextChanged then expense.zhuangbei3.scripts.OnTextChanged(expense.zhuangbei3) end
    test.eq(near(empty.parts[2].color[2], sg), true, "filling an empty row turns on the success divider")
    test.eq(near(expense.zhuangbei3.textColor[2], sg), true, "filling tones the new text to success")

    expense.zhuangbei1:SetText("")
    expense.jine1:SetText("")
    if expense.zhuangbei1.scripts.OnTextChanged then expense.zhuangbei1.scripts.OnTextChanged(expense.zhuangbei1) end
    test.eq(filled.parts[2].color[1], 1, "clearing a 补贴 row restores the neutral divider")

    Grid.apply("classic")
    test.eq(expense.zhuangbei2.textColor[2], 1, "classic expense text is the owner's green")
    test.eq(expense.zhuangbei2.textColor[1], 0, "classic expense text is the owner's green (red)")
    test.eq(filled.parts[2]:IsShown(), false, "classic hides the cell parts")

    hooksecurefunc, CreateFont, BIAOGE_TEXT_FONT = nil, savedCreate, savedFont
end
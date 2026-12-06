-- Regression stress for the r15-r19 popup and check-box skins (20261206): every skinned
-- popup is opened and closed 50 times in both themes, the theme is toggled while the
-- popups are open and hovered, builders re-run 50 times, and no hook chain grows.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
    BiaoGe = { options = { alpha = 0.8 }, BGNext = BG.BGNext.DB }
    local savedFont = BIAOGE_TEXT_FONT
    BIAOGE_TEXT_FONT = "Fonts\\BG.TTF"
    local Theme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    local function near(x, y) return math.abs((x or 9) - y) < 0.002 end
    local function sameColor(color, key)
        local r, g, b = Style.rgba(key, 1)
        return color ~= nil and near(color[1], r) and near(color[2], g) and near(color[3], b)
    end
    local function label(text, size, flags, color)
        local fs = mock.font(); fs.objectType = "FontString"
        fs.font = { "Fonts\\BG.TTF", size or 15, flags or "OUTLINE" }; fs.color = color or { 1, 0.82, 0, 1 }
        fs:SetText(text or "")
        return fs
    end
    local function editBox(parent)
        local e = mock.frame(); e.parent = parent; e.objectType = "EditBox"; e:SetSize(120, 20)
        e.regions = { mock.texture("BACKGROUND"), mock.texture("BACKGROUND") }
        for _, r in ipairs(e.regions) do r.objectType = "Texture" end
        return e
    end
    local calls = { sure = 0, check = 0, accept = 0 }

    -- 增加记录: tooltip-border frame, gold title, gold captions, three edit boxes
    local sidebar = mock.frame({ backdrop = true }); BG.auctionLogFrame = sidebar
    BG.MainFrame = mock.frame({ backdrop = true })
    local change = mock.frame({ backdrop = true }); change.parent = sidebar; change:SetSize(220, 140)
    change.title = label("增加记录", 15, "OUTLINE", { 1, 1, 1, 1 })
    local captions = { label("装备：", 15, "OUTLINE"), label("买家：", 15, "OUTLINE"), label("金额：", 15, "OUTLINE") }
    change.regions = { change.title, captions[1], captions[2], captions[3] }
    change.zhuangbei, change.maijia, change.jine = editBox(change), editBox(change), editBox(change)
    change.children = { change.zhuangbei, change.maijia, change.jine }
    sidebar.changeFrame = change
    sidebar.children = { change }
    change.scripts.OnShow = function() calls.show = (calls.show or 0) + 1 end

    -- 快速记账: dialog border with header art and UIPanelButtonTemplate buttons
    local acct = mock.frame({ backdrop = true }); acct:SetSize(430, 380)
    acct.bdColor = { 0, 0, 0, 0.8 }
    acct.texture = mock.texture("ARTWORK"); acct.texture:SetTexture("Interface/DialogFrame/UI-DialogBox-Header")
    local acctTitle = label("< 快速记账 >", 15, "OUTLINE", { 0.5, 0.8, 1, 1 })
    acctTitle:SetPoint("TOP", acct.texture, 0, -13)
    acct.regions = { acct.texture, acctTitle }
    local acctEdit = editBox(acct)
    local function panelButton(parent, text)
        local b = mock.frame({ button = true }); b.parent = parent; b:SetSize(100, 24)
        b.Left, b.Middle, b.Right = mock.texture("BACKGROUND"), mock.texture("BACKGROUND"), mock.texture("BACKGROUND")
        b.normal:SetTexture("Interface\\Buttons\\UI-Panel-Button-Up")
        b.Text = label(text, 12, "", { 1, 0.82, 0, 1 })
        b.scripts.OnClick = function() calls.accept = calls.accept + 1 end
        return b
    end
    local acctSure, acctPlain = panelButton(acct, "确定"), mock.frame({ button = true })
    acctPlain.parent = acct
    acct.children = { acctEdit, acctSure, acctPlain }
    BG.ChatAccountingFrame = acct

    -- 清空表格: lazy window with a check per boss
    local clear = mock.frame({ backdrop = true }); clear:SetSize(350, 450)
    clear.bdColor = { 0, 0, 0, 0.9 }; clear.bdBorder = { 1, 1, 1, 0.5 }
    clear.titleText = label("清空表格（25）", 15, "OUTLINE", { 1, 1, 1, 1 })
    clear.regions = { clear.titleText }
    clear.buttons = {}
    for index = 1, 3 do
        local c = mock.frame({ button = true, check = true }); c.parent = clear; c:SetSize(30, 30)
        c:SetPoint("TOPLEFT", index == 1 and clear or clear.buttons[index - 1], index == 1 and "TOPLEFT" or "BOTTOMLEFT", 10, index == 1 and -30 or 0)
        c.Text = label("boss" .. index, 15, "OUTLINE", { 1, 0, 0, 1 })
        c.scripts.OnClick = function() calls.check = calls.check + 1 end
        clear.buttons[index] = c
    end
    clear.children = clear.buttons
    local clearBuilt = 0
    BG.CreateFreeClearBiaoGeFrame = function() clearBuilt = clearBuilt + 1; BG.freeClearBiaoGeFrame = clear end

    -- pick lists rebuilt on every use
    local listBuilt = 0
    local function newList()
        local list = mock.frame({ backdrop = true }); list:SetSize(300, 200)
        list.bdColor = { 0, 0, 0, 0.8 }; list.bdBorder = { 0, 0, 0, 0 }
        return list
    end
    BG.SetListzhuangbei = function() listBuilt = listBuilt + 1; BG.FrameZhuangbeiList = newList() end
    BG.SetListmaijia = function() BG.FrameMaijiaList = newList() end
    BG.SetListjine = function() BG.FrameJineList = newList() end
    BG.CreateNumFrame = function() BG.FrameNumFrame = newList() end

    -- scroll bar
    local function newBar(parent)
        local bar = mock.frame(); bar.parent = parent
        local thumb = mock.texture("ARTWORK"); thumb:SetTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
        function bar:GetThumbTexture() return thumb end
        bar.ScrollUpButton = mock.frame({ button = true }); bar.ScrollDownButton = mock.frame({ button = true })
        local fill = mock.texture("ARTWORK"); fill.objectType = "Texture"; fill:SetColorTexture(0, 0, 0, 0.3)
        fill:SetPoint("TOPLEFT", bar.ScrollUpButton, 0, 0)
        bar.regions = { fill }
        bar.fill, bar.thumb = fill, thumb
        return bar
    end
    BG.CreateSrollBarBackdrop = function() end
    local barA = newBar(BG.MainFrame)
    local scrollA = mock.frame(); scrollA.parent = BG.MainFrame; scrollA.objectType = "ScrollFrame"; scrollA.ScrollBar = barA
    BG.MainFrame.children = { scrollA }

    local initFns, init2Fns = {}, {}
    BG.Init = function(fn) initFns[#initFns + 1] = fn end
    BG.Init2 = function(fn) init2Fns[#init2Fns + 1] = fn end
    local Skin = dofile("Core/BGNext/PopupSkin.lua")
    test.eq(type(Skin) == "table" and type(Skin.skinPass) == "function", true, "PopupSkin exposes skinPass")
    test.eq(#initFns, 1, "PopupSkin registers exactly one init callback")
    for _, fn in ipairs(initFns) do fn() end
    for _, fn in ipairs(init2Fns) do fn() end
    Skin.skinPass()
    BG.SetListzhuangbei(); BG.SetListmaijia(); BG.SetListjine(); BG.CreateNumFrame(); BG.CreateFreeClearBiaoGeFrame()
    local lateBar = newBar(BG.MainFrame)
    BG.CreateSrollBarBackdrop(lateBar)
    Style.applyFlatButton(acctSure)

    local function counts()
        local n = 0
        for _, f in ipairs({ change, acct, clear, acctEdit, acctSure, change.zhuangbei, change.maijia, change.jine,
            BG.FrameZhuangbeiList, BG.FrameMaijiaList, BG.FrameJineList, BG.FrameNumFrame, barA, lateBar }) do
            n = n + #f.textures + #f.fonts
        end
        for _, c in ipairs(clear.buttons) do n = n + #c.textures + #c.fonts end
        return n
    end
    local function snapshot()
        local out = {}
        local function add(...) for i = 1, select("#", ...) do out[#out + 1] = tostring((select(i, ...))) end end
        local function frame(f) add(f:GetWidth(), f:GetHeight(), f:GetAlpha()); for _, p in ipairs(f.points) do add(unpack(p, 1, 5)) end end
        for _, f in ipairs({ change, acct, clear }) do frame(f); add(f:GetBackdropColor()); add(f:GetBackdropBorderColor()) end
        for _, fs in ipairs({ change.title, captions[1], captions[2], captions[3], acctTitle, clear.titleText, acctSure.Text }) do
            add(fs:GetFont()); add(fs:GetTextColor())
        end
        add(acct.texture:GetAlpha())
        add(acctSure.Left:GetAlpha(), acctSure.Middle:GetAlpha(), acctSure.Right:GetAlpha(), acctSure.normal:GetAlpha())
        for _, c in ipairs(clear.buttons) do frame(c); add(c.normal:GetAlpha(), c.checked:GetAlpha()); add(c.Text:GetFont()); add(c.Text:GetTextColor()) end
        for _, e in ipairs({ change.zhuangbei, change.maijia, change.jine, acctEdit }) do for _, r in ipairs(e.regions) do add(r:GetAlpha()) end end
        for _, l in ipairs({ BG.FrameZhuangbeiList, BG.FrameMaijiaList, BG.FrameJineList, BG.FrameNumFrame }) do
            add(l:GetBackdropColor()); add(l:GetBackdropBorderColor())
        end
        for _, b in ipairs({ barA, lateBar }) do add(b.thumb:GetAlpha(), b.fill:GetAlpha()); add(b.thumb:GetVertexColor()) end
        return table.concat(out, ",")
    end
    test.eq(counts(), 0, "classic creates no preview textures or fonts on the popups")
    local classic = snapshot()

    -- keep the first preview state as the growth baseline
    BG.BGNext.DB.settings.uiTheme = "preview"
    Style.refreshAll("preview", 0.8); Skin.skinPass()
    local baseline = counts()
    local listTextures = #BG.FrameZhuangbeiList.textures
    Style.refreshAll("classic", 0.8)
    BG.BGNext.DB.settings.uiTheme = "classic"
    test.eq(snapshot(), classic, "stress baseline: classic is exact before the stress")

    local shownScripts = { change.scripts.OnShow, acctSure.scripts.OnEnter, acctSure.scripts.OnLeave }
    local hooksBefore = { acctSure.Enable, acctSure.Disable, acctSure.SetEnabled }
    local function openAll() for _, f in ipairs({ sidebar, change, acct, clear }) do f.shown = true; if f.scripts.OnShow then f.scripts.OnShow(f) end end end
    local function closeAll() for _, f in ipairs({ sidebar, change, acct, clear }) do f.shown = false; if f.scripts.OnHide then f.scripts.OnHide(f) end end end

    -- (a) open and close every skinned popup 50 times in each theme
    local showCalls = calls.show or 0
    for _, theme in ipairs({ "preview", "classic" }) do
        BG.BGNext.DB.settings.uiTheme = theme
        Style.refreshAll(theme, 0.8)
        for _ = 1, 50 do openAll(); closeAll() end
        showCalls = showCalls + 50
    end
    test.eq(calls.show, showCalls, "the owner's OnShow ran exactly once per open (no duplicated hook)")
    test.eq(change.scripts.OnShow == shownScripts[1], true, "opening never wraps the owner's OnShow again")
    test.eq(snapshot(), classic, "classic is exact after 100 open/close cycles")
    test.eq(counts() <= baseline, true, "100 open/close cycles never grow textures or fonts")

    -- (b) toggle the theme while the popups are open and a button is hovered
    openAll()
    for _ = 1, 50 do
        acctSure.scripts.OnEnter()
        BG.BGNext.DB.settings.uiTheme = "preview"; Style.refreshAll("preview", 0.8)
        acctSure.scripts.OnLeave(); acctSure.scripts.OnEnter()
        BG.BGNext.DB.settings.uiTheme = "classic"; Style.refreshAll("classic", 0.8)
        acctSure.scripts.OnLeave()
    end
    test.eq(snapshot(), classic, "classic is exact after toggling 50 times with popups open and hovered")
    test.eq(counts() <= baseline, true, "toggling with popups open never grows anything")
    acctSure:SetEnabled(false); Style.refreshAll("preview", 0.8); Style.refreshAll("classic", 0.8); acctSure:SetEnabled(true)
    test.eq(snapshot(), classic, "a disabled button restores exactly too")
    closeAll()

    -- (c) builders that rebuild their frame every use: constant cost per rebuilt list
    BG.BGNext.DB.settings.uiTheme = "preview"; Style.refreshAll("preview", 0.8)
    local before = listBuilt
    for _ = 1, 50 do BG.SetListzhuangbei() end
    test.eq(listBuilt - before, 50, "the owner's list builder still ran 50 times")
    test.eq(#BG.FrameZhuangbeiList.textures, listTextures, "a rebuilt list costs the same textures every time")
    test.eq(Style.isStyled(BG.FrameZhuangbeiList), true, "the 50th rebuilt list is skinned")
    BG.BGNext.DB.settings.uiTheme = "classic"; Style.refreshAll("classic", 0.8)
    BG.SetListzhuangbei()
    test.eq(#BG.FrameZhuangbeiList.textures, 0, "a list rebuilt in classic allocates nothing")

    -- (d) hook chains stay flat
    for _ = 1, 50 do Skin.skinPass(); Style.applyFlatButton(acctSure) end
    test.eq(acctSure.Enable == hooksBefore[1] and acctSure.Disable == hooksBefore[2] and acctSure.SetEnabled == hooksBefore[3], true,
        "state hooks on a panel button are installed once")
    test.eq(acctSure.scripts.OnEnter == shownScripts[2] and acctSure.scripts.OnLeave == shownScripts[3], true,
        "hover hooks on a panel button are installed once")

    -- (e) check boxes in trade, mail and confirm windows: skin passes never stack hooks
    local initC, init2C = {}, {}
    BG.Init = function(fn) initC[#initC + 1] = fn end
    BG.Init2 = function(fn) init2C[#init2C + 1] = fn end
    local savedTrade, savedPopup = TradeFrame, StaticPopup1
    TradeFrame = mock.frame(); TradeFrame.children = {}
    local function checkButton(parent)
        local b = mock.frame({ button = true, check = true }); b.parent = parent; b:SetSize(30, 30)
        b.normal:SetTexture("Interface\\Buttons\\UI-CheckBox-Up"); b.checked:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.Text = label("x"); parent.children[#parent.children + 1] = b
        b.scripts.OnClick = function() calls.check = calls.check + 1 end
        return b
    end
    local tradeCheck = checkButton(TradeFrame)
    StaticPopup1 = mock.frame(); StaticPopup1.children = {}
    local copyCheck = checkButton(StaticPopup1)
    BG.ShowAutoShowTradeCopyMoneyButton = function() copyCheck.parent = StaticPopup1; StaticPopup1.children = { copyCheck } end
    local Check = dofile("Core/BGNext/CheckSkin.lua")
    for _, fn in ipairs(initC) do fn() end
    for _, fn in ipairs(init2C) do fn() end
    BG.BGNext.DB.settings.uiTheme = "preview"; Style.refreshAll("preview", 0.8)
    local setChecked, enable, onShow = tradeCheck.SetChecked, tradeCheck.Enable, TradeFrame.scripts.OnShow
    local checkTextures = #tradeCheck.textures
    for _ = 1, 50 do
        Check.skinPass(); BG.ShowAutoShowTradeCopyMoneyButton()
        if TradeFrame.scripts.OnShow then TradeFrame.scripts.OnShow(TradeFrame) end
        Style.refreshAll("classic", 0.8); Style.refreshAll("preview", 0.8)
    end
    test.eq(tradeCheck.SetChecked == setChecked and tradeCheck.Enable == enable, true, "check box method hooks are installed once")
    test.eq(TradeFrame.scripts.OnShow == onShow, true, "the trade window OnShow is hooked once")
    test.eq(#tradeCheck.textures, checkTextures, "check box textures never grow over 50 passes")
    tradeCheck.scripts.OnClick()
    test.eq(calls.check >= 1, true, "the owner's check OnClick is untouched")
    Style.refreshAll("classic", 0.8)
    for _, t in ipairs(tradeCheck.textures) do test.eq(t:IsShown(), false, "classic hides check box preview textures") end
    test.eq(tradeCheck.normal:GetAlpha(), 1, "classic restores the native check box art")
    TradeFrame, StaticPopup1 = savedTrade, savedPopup

    -- (f) ink re-applied by owners that repaint their text on every refresh
    local ink = label("row", 13, "OUTLINE", { 1, 0.82, 0, 1 })
    local classicFont, classicColor = { ink:GetFont() }, { ink:GetTextColor() }
    BG.BGNext.DB.settings.uiTheme = "preview"; Style.refreshAll("preview", 0.8)
    for index = 1, 200 do
        ink:SetFont("Fonts\\BG.TTF", 13, "OUTLINE"); ink:SetTextColor(1, 0.82, 0, 1) -- the owner's own repaint
        Style.applyInk(ink, { role = index % 2 == 0 and "body" or "heading", color = index % 3 == 0 and "danger" or "accent", plain = true })
    end
    test.eq(sameColor(ink.color, "accent") or sameColor(ink.color, "danger"), true, "ink applies a theme colour in preview")
    test.eq(select(3, ink:GetFont()), "", "ink drops the outline in preview")
    BG.BGNext.DB.settings.uiTheme = "classic"; Style.refreshAll("classic", 0.8)
    local font, color = { ink:GetFont() }, { ink:GetTextColor() }
    test.eq(font[1] == classicFont[1] and font[2] == classicFont[2] and font[3] == classicFont[3], true, "200 ink repaints restore the classic font exactly")
    test.eq(color[1] == classicColor[1] and color[2] == classicColor[2] and color[3] == classicColor[3], true, "200 ink repaints restore the classic colour exactly")

    hooksecurefunc, BIAOGE_TEXT_FONT = nil, savedFont
end
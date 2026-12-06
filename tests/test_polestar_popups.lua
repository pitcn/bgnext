-- Small popup windows, preview theme (Polestar popups pass 20261206): 增加记录,
-- 快速记账, 清空表格, the bill-grid pick lists and thin scroll bars are flat;
-- classic is restored exactly, toggling never grows anything, and no script of
-- the owner is replaced.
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

    BG.BGNext.DB.settings.uiTheme = "preview"
    Style.refreshAll("preview", 0.8)

    -- 增加记录
    test.eq(select(4, change:GetBackdropColor()), 0, "the old tooltip fill is hidden")
    test.eq(select(4, change:GetBackdropBorderColor()), 0, "the old tooltip border is hidden")
    local ground
    for _, t in ipairs(change.textures) do if t.color and t.sub == -8 then ground = t end end
    test.eq(ground ~= nil and ground.shown, true, "增加记录 gets a flat ground")
    test.eq(ground ~= nil and sameColor(ground.color, "window") and near(ground.color[4], Theme.tokens.preview.popupAlpha), true,
        "ground is the navy window surface at popup opacity")
    test.eq(sameColor(change.title.color, "accent"), true, "title is gold")
    test.eq(select(3, change.title:GetFont()), "", "title has no outline")
    for _, c in ipairs(captions) do
        test.eq(sameColor(c.color, "textDim"), true, "the old gold caption is a calm dim label")
        test.eq(select(3, c:GetFont()), "", "caption has no outline")
    end
    for _, e in ipairs({ change.zhuangbei, change.maijia, change.jine }) do
        test.eq(e.regions[1]:GetAlpha(), 0, "edit box native art hidden")
        test.eq(Style.isStyled(e), true, "edit box is styled")
    end
    test.eq(change.scripts.OnShow ~= nil, true, "增加记录 keeps the owner's OnShow")
    change.scripts.OnShow()
    test.eq(calls.show, 1, "the owner's OnShow still runs")

    -- 快速记账
    test.eq(acct.texture:GetAlpha(), 0, "the dialog header art is hidden")
    test.eq(select(4, acct:GetBackdropBorderColor()), 0, "the dialog border is hidden")
    test.eq(sameColor(acctTitle.color, "accent"), true, "accounting title is gold")
    test.eq(Style.isStyled(acctEdit), true, "accounting edit box is styled")
    test.eq(acctSure.Left:GetAlpha() + acctSure.Middle:GetAlpha() + acctSure.Right:GetAlpha() + acctSure.normal:GetAlpha(), 0,
        "glossy panel button art hidden")
    test.eq(Style.isStyled(acctPlain), false, "only template buttons are flattened")
    test.eq(select(3, acctSure.Text:GetFont()), "", "button label has no outline")
    test.eq(sameColor(acctSure.Text.color, "textDim"), true, "button label is dim at rest")
    local buttonGround
    for _, t in ipairs(acctSure.textures) do if t.color and t.sub == -8 then buttonGround = t end end
    test.eq(buttonGround ~= nil and sameColor(buttonGround.color, "control"), true, "button ground is the control surface")
    acctSure.scripts.OnEnter()
    test.eq(sameColor(buttonGround.color, "sky"), true, "button ground lifts on hover")
    test.eq(sameColor(acctSure.Text.color, "text"), true, "button label brightens on hover")
    acctSure.scripts.OnLeave()
    test.eq(sameColor(buttonGround.color, "control"), true, "button ground settles on leave")
    acctSure:SetEnabled(false)
    test.eq(sameColor(acctSure.Text.color, "textMuted"), true, "disabled button label is muted")
    acctSure:SetEnabled(true)
    acctSure.scripts.OnClick()
    test.eq(calls.accept, 1, "the owner's button OnClick is untouched")

    -- 清空表格
    test.eq(sameColor(clear.titleText.color, "accent"), true, "clear window title is gold")
    for _, c in ipairs(clear.buttons) do
        test.eq(c.normal:GetAlpha() + c.checked:GetAlpha(), 0, "old yellow check art hidden")
        test.eq(c:GetHeight(), 18, "clear checks use the shared capsule")
        test.eq(select(3, c.Text:GetFont()), "", "check label has no outline")
    end
    clear.buttons[1].scripts.OnClick()
    test.eq(calls.check, 1, "check OnClick untouched")

    -- pick lists, rebuilt on demand
    for _, l in ipairs({ BG.FrameZhuangbeiList, BG.FrameMaijiaList, BG.FrameJineList, BG.FrameNumFrame }) do
        test.eq(Style.isStyled(l), true, "pick list is flat")
        test.eq(select(4, l:GetBackdropBorderColor()), 0, "pick list keeps no old border")
    end
    local first = BG.FrameZhuangbeiList
    BG.SetListzhuangbei()
    test.eq(BG.FrameZhuangbeiList ~= first and Style.isStyled(BG.FrameZhuangbeiList), true, "a rebuilt pick list is skinned on creation")
    test.eq(listBuilt, 2, "the owner's list builder still runs")
    test.eq(clearBuilt, 1, "the owner's clear window builder still runs")

    -- scroll bars
    for _, b in ipairs({ barA, lateBar }) do
        test.eq(Style.isStyled(b), true, "scroll bar is styled")
        test.eq(b.fill:GetAlpha(), 0, "scroll bar track fill is hidden")
    end

    -- classic restores everything exactly
    local afterFirst = counts()
    Style.refreshAll("classic", 0.8)
    test.eq(snapshot(), classic, "classic restores every popup exactly")
    for _, f in ipairs({ change, acct, clear }) do
        for _, t in ipairs(f.textures) do test.eq(t:IsShown(), false, "classic hides every preview texture") end
    end
    test.eq(calls.accept, 1, "classic keeps owner scripts")

    -- 50 toggles
    for _ = 1, 50 do
        Style.refreshAll("preview", 0.8); Skin.skinPass()
        Style.refreshAll("classic", 0.8); Skin.skinPass()
    end
    test.eq(counts(), afterFirst, "50 theme toggles create nothing new")
    test.eq(snapshot(), classic, "classic is exact after 50 toggles")
    Style.refreshAll("preview", 0.8)
    test.eq(sameColor(change.title.color, "accent"), true, "preview still applies after 50 toggles")
    Style.refreshAll("classic", 0.8)

    -- combat: a protected popup is not touched mid-combat
    InCombatLockdown = function() return true end
    local locked = panelButton(acct, "x")
    locked.IsProtected = function() return true end
    Style.applyFlatButton(locked)
    Style.refreshAll("preview", 0.8)
    test.eq(locked.Left:GetAlpha(), 1, "a protected button is not restyled in combat")
    InCombatLockdown = nil
    Style.refreshAll("classic", 0.8)

    -- nil safety
    test.eq(Style.applyFlatButton(nil), false, "applyFlatButton(nil) is a no-op")
    BG.auctionLogFrame, BG.ChatAccountingFrame, BG.freeClearBiaoGeFrame = nil, nil, nil
    Skin.skinPass()

    -- source rules
    local f = assert(io.open("Core/BGNext/PopupSkin.lua", "rb")); local source = f:read("*a"); f:close()
    test.eq(source:find("OnUpdate", 1, true), nil, "popup skin has no update handler")
    test.eq(source:find("C_Timer", 1, true), nil, "popup skin has no timers")
    test.eq(source:find("SetScript", 1, true), nil, "popup skin never replaces a script")
    local toc = assert(io.open("BGLite.toc", "rb")); local tocText = toc:read("*a"); toc:close()
    test.eq(tocText:find("Core\\BGNext\\PopupSkin.lua", 1, true) ~= nil, true, "toc loads the popup skin")
    local style = assert(io.open("Core/BGNext/UIStyle.lua", "rb")); local styleText = style:read("*a"); style:close()
    test.eq(styleText:find("OnUpdate", 1, true), nil, "style layer has no update handler")
    test.eq(styleText:find("C_Timer", 1, true), nil, "style layer has no timers")
    hooksecurefunc, BIAOGE_TEXT_FONT = nil, savedFont
end
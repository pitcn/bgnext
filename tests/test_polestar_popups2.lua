-- Old Blizzard check boxes and radios in the trade, mail and confirm windows,
-- preview theme (Polestar popups round 2 20261206): texture-only; size, anchors
-- and hit rect never change, labels keep the owner's colour and font; classic
-- is restored exactly and toggling never grows anything.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
    BiaoGe = { options = { alpha = 0.8 }, BGNext = BG.BGNext.DB }
    local savedFont, savedTrade = BIAOGE_TEXT_FONT, TradeFrame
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
    local calls = { click = 0 }
    local function label(text, color)
        local fs = mock.font(); fs.objectType = "FontString"
        fs.font = { "Fonts\\BG.TTF", 15, "OUTLINE" }; fs.color = color or { 1, 0.82, 0, 1 }
        fs:SetText(text)
        return fs
    end
    local function button(parent, kind, size, art)
        local b = mock.frame({ button = true, check = true }); b.parent = parent; b:SetSize(size, size)
        b:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 5, 0)
        b.normal:SetTexture(art or (kind == "radio" and "Interface\\Buttons\\UI-RadioButton" or "Interface\\Buttons\\UI-CheckBox-Up"))
        b.checked:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b:SetHitRectInsets(0, -80, -5, -5)
        b.Text = label("label")
        b.scripts.OnClick = function() calls.click = calls.click + 1 end
        parent.children[#parent.children + 1] = b
        return b
    end

    TradeFrame = mock.frame(); TradeFrame.children = {}
    local seeFrame = mock.frame(); seeFrame.parent = TradeFrame; seeFrame.children = {}
    TradeFrame.children[1] = seeFrame
    local autoCheck = button(seeFrame, "check", 20)
    local fineCheck = button(seeFrame, "check", 30)
    local group = mock.frame(); group.parent = seeFrame; group.children = {}
    seeFrame.children[#seeFrame.children + 1] = group
    local radio = button(group, "radio", 15)
    local custom = button(seeFrame, "check", 20, "Interface\\Buttons\\Custom-Art")
    local disabledCheck = button(seeFrame, "check", 30)
    disabledCheck.enabled = false
    -- settings window check: belongs to the settings skin
    local optionsRoot = mock.frame(); optionsRoot.children = {}
    BG.optionsBackground = mock.frame(); BG.optionsBackground.parent = optionsRoot; BG.optionsBackground.children = {}
    local settingsCheck = button(BG.optionsBackground, "check", 30)
    BG.options.buttonOptionsOne = settingsCheck
    -- mail history keeps its check in BG.options, parented outside the settings window
    local mailFrame = mock.frame(); mailFrame.children = {}
    BG.MailHistoryMainFrame = mailFrame
    local mailCheck = button(mailFrame, "check", 30)
    BG.options.buttonMail = mailCheck
    -- the confirm popup check is re-parented later
    local popup = mock.frame(); popup.children = {}
    StaticPopup1 = popup
    local copyCheck = mock.frame({ button = true, check = true }); copyCheck:SetSize(30, 30)
    copyCheck.normal:SetTexture("Interface\\Buttons\\UI-CheckBox-Up"); copyCheck.Text = label("copy")
    BG.ShowAutoShowTradeCopyMoneyButton = function() copyCheck.parent = popup; popup.children = { copyCheck } end

    local initFns, init2Fns = {}, {}
    BG.Init = function(fn) initFns[#initFns + 1] = fn end
    BG.Init2 = function(fn) init2Fns[#init2Fns + 1] = fn end
    local Skin = dofile("Core/BGNext/CheckSkin.lua")
    test.eq(type(Skin) == "table" and type(Skin.skinPass) == "function", true, "CheckSkin exposes skinPass")
    test.eq(#initFns, 1, "CheckSkin registers exactly one init callback")
    for _, fn in ipairs(initFns) do fn() end
    for _, fn in ipairs(init2Fns) do fn() end
    BG.ShowAutoShowTradeCopyMoneyButton()

    local all = { autoCheck, fineCheck, radio, disabledCheck, mailCheck, copyCheck }
    local function snapshot()
        local out = {}
        local function add(...) for i = 1, select("#", ...) do out[#out + 1] = tostring((select(i, ...))) end end
        for _, b in ipairs({ autoCheck, fineCheck, radio, custom, disabledCheck, mailCheck, copyCheck, settingsCheck }) do
            add(b:GetWidth(), b:GetHeight(), b:GetAlpha(), b:GetHitRectInsets())
            for _, p in ipairs(b.points) do add(unpack(p, 1, 5)) end
            add(b.normal:GetAlpha(), b.pushed:GetAlpha(), b.highlight:GetAlpha(), b.checked:GetAlpha())
            add(b.Text:GetFont()); add(b.Text:GetTextColor())
        end
        return table.concat(out, ",")
    end
    local function counts()
        local n = 0
        for _, b in ipairs(all) do n = n + #b.textures + #b.fonts end
        return n
    end
    test.eq(counts(), 0, "classic creates no preview textures")
    local classic = snapshot()

    BG.BGNext.DB.settings.uiTheme = "preview"
    Style.refreshAll("preview", 0.8)
    for _, b in ipairs(all) do
        test.eq(b.normal:GetAlpha() + b.pushed:GetAlpha() + b.highlight:GetAlpha(), 0, "old check art is hidden")
        test.eq(b.checked:GetAlpha(), 0, "old yellow tick is hidden")
        test.eq(Style.isStyled(b), true, "check is flat")
    end
    local function box(b) return b.textures[1] end
    test.eq(box(autoCheck):GetWidth(), 12, "a 20px check gets a 12px square")
    test.eq(box(fineCheck):GetWidth(), 18, "a 30px check gets an 18px square")
    test.eq(box(radio):GetWidth(), 13, "a 15px radio keeps the 13px square")
    test.eq(Style.isStyled(custom), false, "a button without the template art is left alone")
    test.eq(Style.isStyled(settingsCheck), false, "settings window checks are left to the settings skin")
    -- no geometry change, labels untouched
    test.eq(autoCheck:GetWidth() .. "x" .. autoCheck:GetHeight(), "20x20", "check size is unchanged")
    test.eq(fineCheck:GetWidth() .. "x" .. fineCheck:GetHeight(), "30x30", "30px check size is unchanged")
    test.eq(table.concat({ fineCheck:GetHitRectInsets() }, ","), "0,-80,-5,-5", "hit rect is unchanged")
    test.eq(#fineCheck.points, 1, "no anchor is added or moved")
    test.eq(select(2, fineCheck.Text:GetFont()), 15, "label keeps the owner's size")
    test.eq(select(3, fineCheck.Text:GetFont()), "", "label stroke is dropped in preview")
    test.eq(select(2, radio.Text:GetFont()), 15, "radio label keeps the owner's size")
    test.eq(select(3, radio.Text:GetFont()), "", "radio label stroke is dropped in preview")
    test.eq(select(3, custom.Text:GetFont()), "OUTLINE", "a label of a button that is not skinned keeps its stroke")
    test.eq(sameColor(fineCheck.Text.color, "textDim"), false, "label colour is the owner's")
    -- state
    test.eq(fineCheck.textures[3].shown, false, "unchecked: no mark")
    fineCheck:SetChecked(true)
    test.eq(fineCheck.textures[3].shown, true, "checked: gold mark")
    test.eq(sameColor(fineCheck.textures[3].color, "accent"), true, "mark is gold")
    test.eq(sameColor(fineCheck.textures[1].color, "accent"), true, "checked edge is gold")
    fineCheck:SetChecked(false)
    fineCheck.scripts.OnEnter()
    test.eq(sameColor(fineCheck.textures[1].color, "textDim"), true, "hover lifts the edge")
    fineCheck.scripts.OnLeave()
    test.eq(near(disabledCheck.textures[1].color[4], 0.45), true, "a disabled check is dimmed")
    disabledCheck:SetEnabled(true)
    test.eq(near(disabledCheck.textures[1].color[4], 1), true, "an enabled check is fully drawn")
    disabledCheck:SetEnabled(false)
    fineCheck.scripts.OnClick()
    test.eq(calls.click, 1, "the owner's OnClick still runs")

    local afterFirst = counts()
    Style.refreshAll("classic", 0.8)
    fineCheck:SetChecked(false)
    test.eq(snapshot(), classic, "classic restores every check exactly")
    for _, b in ipairs(all) do for _, t in ipairs(b.textures) do test.eq(t:IsShown(), false, "classic hides preview squares") end end
    for _ = 1, 50 do
        Style.refreshAll("preview", 0.8); Skin.skinPass()
        Style.refreshAll("classic", 0.8); Skin.skinPass()
    end
    test.eq(counts(), afterFirst, "50 toggles create nothing new")
    test.eq(snapshot(), classic, "classic is exact after 50 toggles")

    -- a later pass picks up a button built afterwards
    local late = button(seeFrame, "check", 30)
    Style.refreshAll("preview", 0.8); Skin.skinPass()
    test.eq(Style.isStyled(late), true, "a check built later is skinned on the next pass")
    Style.refreshAll("classic", 0.8)
    test.eq(Style.applyFlatRadio(nil), false, "applyFlatRadio(nil) is a no-op")

    local f = assert(io.open("Core/BGNext/CheckSkin.lua", "rb")); local source = f:read("*a"); f:close()
    test.eq(source:find("OnUpdate", 1, true), nil, "no update handler")
    test.eq(source:find("C_Timer", 1, true), nil, "no timers")
    test.eq(source:find("SetScript", 1, true), nil, "never replaces a script")
    test.eq(source:find("SetSize", 1, true), nil, "never resizes")
    test.eq(source:find("SetPoint", 1, true), nil, "never moves")
    test.eq(source:find("SetHitRectInsets", 1, true), nil, "never touches the hit rect")
    local toc = assert(io.open("BGLite.toc", "rb")); local tocText = toc:read("*a"); toc:close()
    test.eq(tocText:find("Core\\BGNext\\CheckSkin.lua", 1, true) ~= nil, true, "toc loads the check skin")
    hooksecurefunc, BIAOGE_TEXT_FONT, TradeFrame = nil, savedFont, savedTrade
    StaticPopup1 = nil
end
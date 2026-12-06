-- Settings window, preview theme (Polestar pass 20261206): every control on
-- every settings page is flat, glow-free and gold when selected; classic is
-- restored exactly and toggling never grows anything.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
    BiaoGe = { options = { alpha = 0.8 }, BGNext = BG.BGNext.DB }
    local Theme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    local callbacks = {}
    BG.Init = function(fn) callbacks[#callbacks + 1] = fn end
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    local function sameColor(color, key)
        local r, g, b = Style.rgba(key, 1)
        local function near(x, y) return math.abs((x or 9) - y) < 0.002 end
        return color ~= nil and near(color[1], r) and near(color[2], g) and near(color[3], b)
    end
    -- BG.CreateButton shape: backdrop edge, flat .bg, outlined gold 15px text.
    local function settingsButton(parent)
        local bt = mock.frame({button = true, backdrop = true})
        bt.parent = parent
        bt.bg = mock.texture("BACKGROUND")
        bt.bg:SetColorTexture(0, 0, 0, 0.7)
        bt.bdBorder = { 0, 0, 0, 1 } -- BG.CreateButton's black edge
        bt.Text = mock.font(); bt.Text.objectType = "FontString"
        bt.Text.font = { "Fonts\\BG.TTF", 15, "OUTLINE" }
        function bt:SetText(text) self.Text:SetText(text) end
        function bt:LockHighlight() self.locked = true end
        function bt:UnlockHighlight() self.locked = false end
        Style.registerButton(bt)
        return bt
    end
    BG.CreateButton = function(parent)
        local bt = settingsButton(parent)
        if parent and parent.children then parent.children[#parent.children + 1] = bt end
        return bt
    end

    local main = mock.frame()
    BG.optionsBackground = mock.frame({backdrop = true})
    BG.optionsBackground.parent = main
    local tab, page, scroll, content = mock.frame({button = true}), mock.frame(), mock.frame(), mock.frame()
    tab.Text = mock.font(); tab.parent = main; page.parent = tab; scroll.parent = page; content.parent = page
    page.children = {content, scroll}
    scroll.objectType = "ScrollFrame"
    function scroll:GetScrollChild() return content end
    BG.ButtonOptions_1, BG.FrameOptions_1 = tab, page

    -- Role-overview-style sort buttons: native ButtonHilight-Square glow.
    local sortA, sortB = settingsButton(content), settingsButton(content)
    sortA.highlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    sortB.highlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    -- An upstream check whose label carries the green feature markup, and a nested one.
    local check = mock.frame({button = true, check = true}); check:SetSize(30, 30)
    check.parent = content; check:SetPoint("TOPLEFT", content, "TOPLEFT", 20, -40)
    check.Text = mock.font(); check.Text.objectType = "FontString"
    check.Text.font = { "Fonts\\BG.TTF", 15, "OUTLINE" }; check.Text:SetText("|cff00FF00交易自动记账|r")
    local holder = mock.frame(); holder.parent = content
    local inner = mock.frame({button = true, check = true}); inner:SetSize(30, 30)
    inner.parent = holder; inner:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    inner.Text = mock.font(); inner.Text.objectType = "FontString"; inner.Text:SetText("plain")
    holder.children = {inner}
    local heading, plain = mock.font(), mock.font()
    heading.objectType, plain.objectType = "FontString", "FontString"
    heading.font = { "Fonts\\BG.TTF", 15, "OUTLINE" }; heading:SetText("|cff00FF00原生功能|r")
    plain.font = { "Fonts\\BG.TTF", 15, "OUTLINE" }; plain:SetText("|cffFFFFFF10人团本分钱人数：|r")
    plain.color = { 1, 1, 1, 1 }
    content.regions = {heading, plain}
    content.children = {sortA, sortB, check, holder}

    local function snapshot()
        local out = {}
        local function add(...) for i = 1, select("#", ...) do out[#out + 1] = tostring((select(i, ...))) end end
        for _, bt in ipairs({sortA, sortB}) do
            add(bt.highlight:GetAlpha(), bt.pushed:GetAlpha()); add(bt.Text:GetFont()); add(bt.Text:GetTextColor())
            add(bt:GetBackdropBorderColor())
        end
        for _, c in ipairs({check, inner}) do
            add(c:GetWidth(), c:GetHeight(), c.normal:GetAlpha()); add(c.Text:GetFont()); add(c.Text:GetText())
            for _, p in ipairs(c.points) do add(unpack(p)) end
        end
        add(heading:GetFont()); add(heading:GetText()); add(heading:GetTextColor())
        add(plain:GetFont()); add(plain:GetText()); add(plain:GetTextColor())
        return table.concat(out, ",")
    end

    dofile("Core/BGNext/OptionsSkin.lua")
    for _, fn in ipairs(callbacks) do fn() end
    -- Owner selects A the way RoleOverviewSettings does.
    sortA:LockHighlight(); Style.setButtonSelected(sortA, true); Style.setButtonSelected(sortB, false)
    BG.BGNext.OptionsSkin.skinPass()
    test.eq(#sortA.textures, 0, "classic creates no preview textures on settings buttons")
    local classic = snapshot()

    BG.BGNext.DB.settings.uiTheme = "preview"
    Style.refreshAll("preview", 0.8)
    -- No Blizzard glow or pushed art stays visible on any settings button.
    for _, bt in ipairs({sortA, sortB}) do
        test.eq(bt.highlight:GetAlpha(), 0, "native highlight glow hidden in preview")
        test.eq(bt.pushed:GetAlpha(), 0, "native pushed art hidden in preview")
        test.eq(select(3, bt.Text:GetFont()), "", "button text has no outline")
        test.eq(select(2, bt.Text:GetFont()) <= 13, true, "button text never outgrows 13")
    end
    -- The selected option is gold: gold edge plus a 2px gold bar; others are not.
    test.eq(sameColor({sortA:GetBackdropBorderColor()}, "accent"), true, "selected sort option has a gold edge")
    test.eq(sortA.textures[1]:IsShown(), true, "selected sort option shows the gold bar")
    test.eq(sameColor(sortA.textures[1].color, "accent"), true, "selection bar is the accent")
    test.eq(sameColor({sortB:GetBackdropBorderColor()}, "accent"), false, "unselected option has no gold edge")
    test.eq(sortB.textures[1]:IsShown(), false, "unselected option has no bar")
    -- Selection while hovered survives the leave handler.
    sortB._BGNextRestState = "normal"
    Style.setButtonSelected(sortB, true); Style.setButtonSelected(sortA, false)
    test.eq(sortB._BGNextRestState, "selected", "hovered button keeps its new selection for the leave handler")
    sortB._BGNextRestState = nil
    test.eq(sortB.textures[1]:IsShown(), true, "new selection shows its bar")
    test.eq(sortA.textures[1]:IsShown(), false, "old selection loses its bar")
    test.eq(sameColor({sortA:GetBackdropBorderColor()}, "accent"), false, "old selection loses the gold edge")
    Style.setButtonSelected(sortA, true); Style.setButtonSelected(sortB, false)
    -- Checks anywhere on the page, nested too, become the shared toggle.
    test.eq(check:GetHeight(), 18, "page check becomes the preview toggle")
    test.eq(inner:GetHeight(), 18, "nested page check becomes the preview toggle")
    test.eq(check.Text:GetText(), "交易自动记账", "green feature markup is dropped in preview")
    test.eq(select(3, check.Text:GetFont()), "", "check label has no outline")
    test.eq(select(2, heading:GetFont()), 15, "page heading uses the section title size")
    test.eq(sameColor(heading.color, "accent"), true, "page heading is gold")
    test.eq(heading:GetText(), "原生功能", "page heading markup stripped")
    test.eq(select(2, plain:GetFont()), 14, "body label capped at 14")
    test.eq(select(3, plain:GetFont()), "", "body label loses the outline")
    test.eq(plain:GetText(), "|cffFFFFFF10人团本分钱人数：|r", "body label text untouched")

    local counts = function()
        local n = 0
        for _, f in ipairs({sortA, sortB, check, inner, content, holder}) do n = n + #f.textures + #f.fonts end
        return n
    end
    local afterFirst = counts()
    Style.refreshAll("classic", 0.8)
    test.eq(snapshot(), classic, "classic restores settings buttons, checks and labels exactly")
    test.eq(sortA.textures[1]:IsShown(), false, "classic hides the selection bar")
    for _ = 1, 50 do
        Style.refreshAll("preview", 0.8); BG.BGNext.OptionsSkin.skinPass()
        Style.refreshAll("classic", 0.8); BG.BGNext.OptionsSkin.skinPass()
    end
    test.eq(counts(), afterFirst, "50 theme toggles create nothing new")
    test.eq(snapshot(), classic, "classic is exact after 50 toggles")
    test.eq(check.points[1][5], -40, "toggle anchors do not drift over 50 toggles")
    Style.refreshAll("preview", 0.8)
    test.eq(check:GetHeight(), 18, "preview still applies after 50 toggles")
    test.eq(sortA.highlight:GetAlpha(), 0, "glow still hidden after 50 toggles")
    Style.refreshAll("classic", 0.8)

    -- 功能管理: gold section headers, a muted required tag in the toggle
    -- column, descriptions under the name, the current mode gold.
    BG.BGNext.FeatureCatalog = dofile("Core/BGNext/FeatureCatalog.lua")
    BG.BGNext.FeatureSettings = dofile("Core/BGNext/FeatureSettings.lua")
    local fmPanel = mock.frame()
    BG.OptionsCreateTab = function() return fmPanel end
    CreateFrame = function(kind, _, parent)
        local f = mock.frame({button = kind ~= "Frame", check = kind == "CheckButton"})
        f.parent = parent
        if parent and parent.children then parent.children[#parent.children + 1] = f end
        if kind == "CheckButton" then f:SetSize(30, 30) end
        return f
    end
    BG.IsTitan = true
    local savedFont = BIAOGE_TEXT_FONT
    BIAOGE_TEXT_FONT = "Fonts\\BG.TTF"
    BG.BGNext.DB = { settings = {} }
    BiaoGe.BGNext = BG.BGNext.DB
    local ui = dofile("Core/BGNext/FeatureManagementUI.lua")
    ui.buildPanel()
    local fmButtons = {}
    -- full/basic buttons are the first two BG.CreateButton children of the panel.
    for _, f in ipairs(fmPanel.children) do if f.bg then fmButtons[#fmButtons + 1] = f end end
    local lines = {}
    for _, f in ipairs(fmPanel.children) do if f.check then lines[#lines + 1] = f end end
    local requiredLine, optionalLine
    for _, line in ipairs(lines) do
        if line.required.shown and not requiredLine then requiredLine = line end
        if line.check.shown and not optionalLine then optionalLine = line end
    end
    test.eq(requiredLine ~= nil and optionalLine ~= nil, true, "catalog has required and optional rows")
    local function tagOf(line)
        for _, fs in ipairs(line.fonts) do if fs.text == "必需" then return fs end end
    end
    local function fmSnapshot()
        local out = {}
        for _, line in ipairs(lines) do
            out[#out + 1] = table.concat({tostring(line.required.shown), tostring(line.name.shown),
                tostring(line.check.shown), tostring(line.summary.font[2]), tostring(line.summary.font[3]),
                tostring(tagOf(line) and tagOf(line).shown or false), tostring(line.points[1] and line.points[1][4])}, "/")
        end
        return table.concat(out, ",")
    end
    local fmClassic = fmSnapshot()
    BG.BGNext.DB.settings.uiTheme = "preview"
    Style.refreshAll("preview", 0.8)
    test.eq(requiredLine.required.shown, false, "preview hides the inline blue (必需) text")
    test.eq(tagOf(requiredLine) ~= nil and tagOf(requiredLine).shown, true, "preview shows the required tag")
    test.eq(tagOf(requiredLine).text, "必需", "required tag text")
    test.eq(sameColor(tagOf(requiredLine).color, "textMuted"), true, "required tag is muted")
    test.eq(tagOf(requiredLine).points[1][2], requiredLine.check, "required tag sits in the toggle column")
    test.eq(requiredLine.name.shown, true, "required row name is shown beside the tag")
    test.eq(optionalLine.name.points[1][2], optionalLine.check, "optional name sits beside its toggle")
    local summary = optionalLine.summary
    test.eq(summary.font[2] >= 13, true, "description is at least 13px")
    test.eq(sameColor(summary.color, "textMuted"), true, "description is muted")
    test.eq(summary.points[1][2], optionalLine.name, "description sits under the name")
    local headingFs
    for _, fs in ipairs(fmPanel.fonts) do if fs.text == "个人工具" then headingFs = fs end end
    test.eq(headingFs ~= nil and sameColor(headingFs.color, "accent"), true, "section header is gold")
    fmButtons[1].scripts.OnClick()
    test.eq(sameColor({fmButtons[1]:GetBackdropBorderColor()}, "accent"), true, "current mode button is gold")
    test.eq(sameColor({fmButtons[2]:GetBackdropBorderColor()}, "accent"), false, "other mode button is not gold")
    local fmCount = #fmPanel.fonts + #fmPanel.children
    for _ = 1, 50 do Style.refreshAll("classic", 0.8); Style.refreshAll("preview", 0.8) end
    test.eq(#fmPanel.fonts + #fmPanel.children, fmCount, "feature page creates nothing across 50 toggles")
    Style.refreshAll("classic", 0.8)
    fmButtons[2].scripts.OnClick(); fmButtons[1].scripts.OnClick() -- classic mode clicks still work
    BG.BGNext.DB.settings = { uiTheme = "classic" }
    Style.refreshAll("classic", 0.8)
    test.eq(fmSnapshot(), fmClassic, "classic feature page layout is restored exactly")
    test.eq(requiredLine.required.text:find("|cff80c0ff", 1, true) ~= nil, true, "classic keeps the original required text")

    local f = assert(io.open("Core/BGNext/UIStyle.lua", "rb")); local source = f:read("*a"); f:close()
    test.eq(source:find("OnUpdate", 1, true), nil, "style layer has no update handler")
    test.eq(source:find("C_Timer", 1, true), nil, "style layer has no timers")
    CreateFrame, BG.OptionsCreateTab, BG.CreateButton, BG.IsTitan, hooksecurefunc = nil, nil, nil, nil, nil
    BIAOGE_TEXT_FONT = savedFont
end

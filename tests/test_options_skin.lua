return function(test)
    local mock = dofile("tests/options_skin_mock.lua")({ badFile = "toggle-", dropFailed = true }) -- stepped-capsule fallback; textured toggles: test_ui_toggle.lua
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
    local Theme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    local callbacks = {}
    BG.Init = function(fn) callbacks[#callbacks + 1] = fn end
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    local main = mock.frame()
    BG.optionsBackground = mock.frame({backdrop = true})
    BG.optionsBackground.parent = main
    local title, hint = mock.font(), mock.font()
    title.objectType, hint.objectType = "FontString", "FontString"
    title:SetText("|cff00bfffBGNext|r"); hint:SetText("|cff808080hint|r")
    main.regions = {title, hint}
    local geometry = {main = main}
    local tabs = {}
    for i = 1, 3 do
        local tab, page, scroll, content = mock.frame({button=true}), mock.frame(), mock.frame(), mock.frame()
        tab.Text = mock.font(); tab.parent = main; page.parent = tab; scroll.parent = page; content.parent = page
        tab:SetPoint("TOPLEFT", main, "TOPLEFT", i * 80, -35)
        page.children = {content, scroll}
        scroll.objectType = "ScrollFrame"
        function scroll:GetScrollChild() return content end
        BG["ButtonOptions_"..i], BG["FrameOptions_"..i] = tab, page
        geometry["tab"..i], geometry["page"..i], geometry["scroll"..i] = tab, page, scroll
        tabs[i] = tab
        -- Classic tab fonts come from per-state font objects (blue 15 / white 18).
        local function fontObject(size, r, g, b)
            return { GetFont = function() return "Fonts\\TAB.TTF", size, "OUTLINE" end,
                GetTextColor = function() return r, g, b, 1 end }
        end
        tab.normalFont, tab.disabledFont = fontObject(15, 0, 0.75, 1), fontObject(18, 1, 1, 1)
        function tab:GetNormalFontObject() return self.normalFont end
        function tab:GetDisabledFontObject() return self.disabledFont end
        tab.Text.font, tab.Text.color = { "Fonts\\TAB.TTF", 15, "OUTLINE" }, { 0, 0.75, 1, 1 }
        function tab:SetEnabled(v) -- like the client: the state font object is applied
            self.enabled = v
            local object = v and self.normalFont or self.disabledFont
            self.Text.font, self.Text.color = { object.GetFont() }, { object.GetTextColor() }
        end
    end
    local checks = {}
    for i = 1, 4 do
        local c = mock.frame({button=true, check=true, width=30, height=30})
        c.parent = i == 4 and mock.frame() or main
        c:SetPoint("TOPLEFT", c.parent, "TOPLEFT", 20, -50*i)
        BG.options["button"..i], checks[i] = c, c
    end
    local snapshot = Theme.captureGeometry(geometry)
    local function appearance()
        local values = {}
        local function add(...) for _, v in ipairs({...}) do values[#values+1] = tostring(v) end end
        add(title:GetFont()); add(title:GetTextColor()); add(title:GetText())
        add(hint:GetFont()); add(hint:GetTextColor()); add(hint:GetText())
        add(BG.optionsBackground:GetBackdropColor()); add(BG.optionsBackground:GetBackdropBorderColor())
        for _, tab in ipairs(tabs) do add(tab.Text:GetFont()); add(tab.Text:GetTextColor()); add(tab.highlight:GetAlpha()) end
        for _, check in ipairs(checks) do add(check:GetAlpha()); add(check.normal:GetAlpha()); add(check.checked:GetAlpha()) end
        return table.concat(values, ",")
    end
    local classicAppearance = appearance()
    local slider = mock.frame()
    slider.parent = main; slider.objectType = "Slider"
    local thumb = mock.texture("OVERLAY")
    thumb:SetTexture("nativeThumb"); thumb:SetSize(18,24)
    function slider:GetThumbTexture() return thumb end
    slider.Text, slider.Low, slider.High = mock.font(), mock.font(), mock.font()
    BG.options.buttonSlider = slider
    local drop = mock.frame(); drop.parent = main
    drop.Left, drop.Middle, drop.Right = mock.texture(), mock.texture(), mock.texture()
    drop.Button = mock.frame({button=true})
    BG.options.buttonDrop = drop
    local content = BG.FrameOptions_1.children[1]
    local line = mock.texture()
    line.objectType = "Line"
    line:SetTexture("nativeLine"); line:SetVertexColor(0.5,0.5,0.5,1)
    line.thickness = 1.5
    function line:GetThickness() return self.thickness end
    function line:SetThickness(v) self.thickness = v end
    content.regions = {line}
    local scroll = BG.FrameOptions_1.children[2]
    local bar = mock.frame()
    local barThumb = mock.texture(); barThumb:SetTexture("nativeScrollThumb"); barThumb:SetSize(18,24)
    function bar:GetThumbTexture() return barThumb end
    bar.ScrollUpButton, bar.ScrollDownButton = mock.frame(), mock.frame()
    -- Production shape: a solid fill anchored between the arrow buttons.
    local backdrop = mock.texture(); backdrop.objectType = "Texture"; backdrop:SetColorTexture(0,0,0,0.3)
    backdrop:SetPoint("TOPLEFT", bar.ScrollUpButton, 0, 0); backdrop:SetPoint("BOTTOMRIGHT", bar.ScrollDownButton, 0, 0)
    local otherArt = mock.texture(); otherArt.objectType = "Texture"; otherArt:SetPoint("TOP", bar, "TOP", 0, 0)
    bar.regions = {backdrop, otherArt}; scroll.ScrollBar = bar
    dofile("Core/BGNext/OptionsSkin.lua")
    for _, fn in ipairs(callbacks) do fn() end
    test.eq(#checks[1].textures, 0, "classic registration is lazy")
    Style.refreshAll("preview")
    test.eq(thumb:GetWidth(), 10, "slider thumb width")
    test.eq(select(2, slider.Low:GetFont()), 12, "slider captions use 12px")
    test.eq(line:GetThickness(), 1, "page divider is a hairline")
    test.eq(drop.Left:GetAlpha(), 0, "dropdown art hidden")
    test.eq(drop.Button:GetNormalTexture():GetAlpha(), 1, "native dropdown arrow untouched")
    test.eq(backdrop:GetAlpha(), 0, "black scrollbar backdrop covered")
    test.eq(barThumb:GetWidth(), 4, "scrollbar thumb thin")
    for i=1,3 do
        test.eq(checks[i]:GetHeight(), 18, "settings checks become toggles")
        test.eq(checks[i].points[1][5] - checks[i]:GetHeight()/2, -50*i-15, "toggle centre preserved")
    end
    checks[1]:SetChecked(true); checks[1].scripts.OnClick()
    test.eq(checks[1].textures[6].color[1], 245/255, "checked capsule track is gold")
    checks[1].enabled = false; checks[1].scripts.OnDisable()
    test.eq(checks[1]:GetAlpha(), 0.45, "disabled toggle fades to 45 percent")
    checks[1].enabled = true; checks[1].scripts.OnEnable()
    test.eq(checks[1]:GetAlpha(), 1, "enabled toggle restores alpha")
    test.eq(checks[1].hit[3], -6, "hit area retains its original height")
    -- Review pass (20261206): off toggles stay visible, knobs keep contrast,
    -- hover is visible, slider tracks and tab hover are readable.
    local function sameColor(tex, key, alpha)
        local r, g, b, a = Style.rgba(key, alpha)
        local c = tex.color or {}
        local function near(x, y) return math.abs((x or 9) - y) < 0.002 end
        return near(c[1], r) and near(c[2], g) and near(c[3], b) and near(c[4], a)
    end
    local off, on = checks[2], checks[1]
    test.eq(sameColor(off.textures[1], "controlEdge", 1), true, "off toggle outline uses the control edge token")
    test.eq(sameColor(off.textures[11], "textDim", 1), true, "off knob is secondary text")
    test.eq(sameColor(on.textures[11], "text", 1), true, "on knob is white on the accent track")
    -- Object budget: each capsule is a centre block plus two stepped ends (5 + 5 + 5).
    test.eq(#off.textures, 15, "each toggle owns 15 textures instead of 48")
    test.eq(off.textures[1]:GetHeight(), 18, "the edge centre block covers the full 18px")
    test.eq(off.textures[6]:GetHeight(), 16, "the track centre block covers the full 16px")
    test.eq(off.textures[11]:GetHeight(), 14, "the knob centre block covers the full 14px")
    test.eq(off.textures[1]:GetWidth() + 2 * 9 == 36, true, "edge centre plus rounded ends spans 36px")
    test.eq(off.textures[2]:GetHeight() < off.textures[1]:GetHeight(), true, "the stepped ends are shorter than the centre")    off.scripts.OnEnter()
    test.eq(sameColor(off.textures[1], "text", 1), true, "hovered toggle outline brightens")
    off.scripts.OnLeave()
    test.eq(sameColor(off.textures[1], "controlEdge", 1), true, "toggle outline returns after hover")
    off.enabled = false; off.scripts.OnDisable(); off.scripts.OnEnter()
    test.eq(sameColor(off.textures[1], "text", 1), false, "disabled toggle gives no hover feedback")
    off.scripts.OnLeave(); off.enabled = true; off.scripts.OnEnable()
    test.eq(sameColor(slider.textures[1], "controlEdge", 1), true, "slider track is visible against the window")
    -- The filled segment runs from the left end to the thumb centre; anchoring it
    -- to the thumb keeps it correct with no script or value maths.
    local fill = slider.textures[2]
    test.eq(sameColor(fill, "accent", 1), true, "slider fill is the accent")
    test.eq(fill:GetHeight(), 4, "slider fill matches the track height")
    test.eq(fill:IsShown(), true, "slider fill is visible in the preview")
    test.eq(fill.points[1][1] == "LEFT" and fill.points[1][2] == slider, true, "slider fill starts at the left end")
    test.eq(fill.points[2][1] == "RIGHT" and fill.points[2][2] == thumb and fill.points[2][3] == "CENTER", true,
        "slider fill ends at the thumb centre")
    tabs[2].scripts.OnEnter()
    test.eq(tabs[2].textures[1]:IsShown(), true, "hovered tab shows a hint underline")
    test.eq(sameColor(tabs[2].textures[1], "controlEdge", 1), true, "hint underline is not the gold selection bar")
    tabs[2].scripts.OnLeave()
    test.eq(tabs[2].textures[1]:IsShown(), false, "hint underline leaves with the pointer")
    tabs[1]:SetEnabled(false); tabs[1].scripts.OnEnter()
    test.eq(sameColor(tabs[1].textures[1], "accent", 1), true, "selected tab keeps the gold bar while hovered")
    tabs[1].scripts.OnLeave(); tabs[1]:SetEnabled(true)
    test.eq(checks[4]:GetHeight(), 30, "outside-root check is untouched")
    tabs[1]:SetEnabled(false)
    test.eq(tabs[1].textures[1]:IsShown(), true, "selected tab underline follows SetEnabled")
    tabs[1]:SetEnabled(true)
    test.eq(tabs[1].textures[1]:IsShown(), false, "enabled tab hides underline")
    test.eq(otherArt:GetAlpha(), 1, "only the anchored black fill is covered")
    tabs[2]:SetEnabled(false) -- user switches to tab 2 while preview is on
    test.eq(Theme.geometryMatches(snapshot, geometry), true, "tabs pages and scroll geometry stays fixed")
    Style.refreshAll("classic")
    test.eq(select(2, tabs[2].Text:GetFont()), 18, "tab selected during preview restores the classic selected font")
    test.eq(tabs[2].Text.color[1], 1, "tab selected during preview restores white")
    test.eq(select(2, tabs[1].Text:GetFont()), 15, "unselected tab restores the classic normal font")
    test.eq(tabs[1].Text.color[3], 1, "unselected tab restores blue")
    tabs[2]:SetEnabled(true)
    test.eq(thumb:GetTexture(), "nativeThumb", "classic restores slider thumb")
    test.eq(thumb:GetWidth(), 18, "classic restores slider thumb size")
    test.eq(fill:IsShown(), false, "classic hides the slider fill")
    test.eq(select(2, slider.Low:GetFont()), 11, "classic restores slider captions")
    test.eq(line:GetThickness(), 1.5, "classic restores divider thickness")
    test.eq(line:GetTexture(), "nativeLine", "classic restores divider art")
    test.eq(select(1, line:GetVertexColor()), 0.5, "classic restores divider tint")
    test.eq(drop.Left:GetAlpha(), 1, "classic restores dropdown art")
    test.eq(backdrop:GetAlpha(), 1, "classic restores black backdrop")
    test.eq(barThumb:GetWidth(), 18, "classic restores scrollbar thumb")
    test.eq(checks[1]:GetHeight(), 30, "classic restores toggle size")
    test.eq(checks[1].points[1][5], -50, "classic restores toggle anchors")
    test.eq(title:GetText(), "|cff00bfffBGNext|r", "classic restores header markup")
    test.eq(select(2, title:GetFont()), 11, "classic restores header size")
    test.eq(Theme.geometryMatches(snapshot, geometry), true, "classic geometry equality")
    test.eq(appearance(), classicAppearance, "classic font colour and artwork snapshot equality")
    Style.refreshAll("preview")
    checks[1]:ClearAllPoints(); checks[1]:SetPoint("TOPLEFT", main, "TOPLEFT", 20, -200)
    Style.applyToggle(checks[1], {keepCenter=true, reanchored=true})
    test.eq(checks[1].points[1][5], -206, "dynamic layout preserves the new toggle centre")
    Style.refreshAll("classic")
    test.eq(checks[1].points[1][5], -200, "classic restores the latest dynamic layout")
    local f = assert(io.open("Core/BGNext/OptionsSkin.lua", "rb")); local source=f:read("*a"); f:close()
    test.eq(source:find("OnUpdate", 1, true), nil, "skin has no update handler")
    test.eq(source:find("C_Timer", 1, true), nil, "skin has no timers")
    f = assert(io.open("BGLite.toc", "rb")); local toc=f:read("*a"):gsub("\r", ""); f:close()
    test.eq(toc:find("Core\\Options.lua\nCore\\BGNext\\OptionsSkin.lua\nCore\\BGNext\\FeatureManagementUI.lua", 1, true) ~= nil,
        true, "TOC loads settings skin immediately after Options")
    hooksecurefunc = nil
end

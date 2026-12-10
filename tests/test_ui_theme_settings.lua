return function(test)
    BG = { BGNext = {} }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    BG.BGNext.LegacyLedgerSkin = dofile("Core/BGNext/LegacyLedgerSkin.lua")
    local Settings = dofile("Core/BGNext/UIThemeSettings.lua")

    local function read(path)
        local f = assert(io.open(path, "rb"))
        local s = f:read("*a")
        f:close()
        return s
    end

    -- read: no saved choice is preview; an explicit classic is kept; invalid
    -- values still fall back to classic. read never writes.
    test.eq(Settings.read({ settings = {} }), "preview", "empty settings read preview")
    test.eq(Settings.read({ settings = { uiTheme = "classic" } }), "classic", "explicit classic is kept")
    test.eq(Settings.read({ settings = { uiTheme = "future" } }), "classic", "invalid theme reads classic")
    test.eq(Settings.read(nil), "preview", "missing root reads preview")

    local noAdd = { settings = {} }
    Settings.read(noAdd)
    test.eq(noAdd.settings.uiTheme, nil, "read does not add uiTheme")

    local invalid = { settings = { uiTheme = "future" } }
    Settings.read(invalid)
    test.eq(invalid.settings.uiTheme, "future", "read does not rewrite invalid value")

    -- choose: persists only after a successful apply.
    local called = 0
    local root = { settings = {} }
    test.eq(Settings.choose(root, "preview", function(id)
        called = called + 1
        return true
    end), true, "choose preview succeeds")
    test.eq(root.settings.uiTheme, "preview", "preview persisted only after success")
    test.eq(called, 1, "apply called exactly once on success")

    root.settings.uiTheme = "classic"
    test.eq(Settings.choose(root, "preview", function(id) return false, "boom" end), false, "failed choose returns false")
    test.eq(root.settings.uiTheme, "classic", "failed apply leaves prior value unchanged")

    called = 0
    test.eq(Settings.choose(root, "future", function(id) called = called + 1; return true end), false, "invalid theme rejected")
    test.eq(called, 0, "invalid theme does not call apply")

    -- buildPanel returns harmlessly when prerequisites are missing.
    test.eq(Settings.buildPanel(), nil, "buildPanel returns nil without prerequisites")

    -- Source safety: never assign options.alpha, never reload, never mutate ledger geometry.
    local source = read("Core/BGNext/UIThemeSettings.lua")
    test.eq(source:find("options%.alpha%s*="), nil, "settings source never assigns options.alpha")
    test.eq(source:find("ReloadUI", 1, true), nil, "settings source has no ReloadUI")
    local _, refreshCount = source:gsub("UIStyle%.refreshAll%(id, BiaoGe%.options%.alpha%)", "")
    test.eq(refreshCount, 2, "both appearance buttons refresh every styled surface live")
    test.eq(source:find("UIStyle.refreshButtons(", 1, true), nil,
        "settings go through refreshAll rather than the button-only refresh")
    test.eq(source:find("if ok then", 1, true) ~= nil, true,
        "button refresh is guarded by successful skin apply")
    for _, token in ipairs({
        "ClearAllPoints", "SetWidth", "SetHeight", "SetParent",
        "SetFrameLevel", "SetFrameStrata",
    }) do
        test.eq(source:find(token, 1, true), nil, "settings source forbids ledger geometry " .. token)
    end

    -- TOC loads the settings module after Core\Options.lua.
    local toc = read("BGLite.toc")
    local optionsPos = toc:find("Core\\Options.lua", 1, true)
    local settingsPos = toc:find("Core\\BGNext\\UIThemeSettings.lua", 1, true)
    test.eq(settingsPos ~= nil, true, "TOC loads settings module")
    test.eq(optionsPos and settingsPos and optionsPos < settingsPos, true, "settings loads after options")

    local mock = dofile("tests/options_skin_mock.lua")()
    local Style = dofile("Core/BGNext/UIStyle.lua")
    local panel, buttons = mock.frame(), {}
    BG.BGNext.DB = {settings={uiTheme="classic"}}
    BG.OptionsCreateTab = function() return panel end
    BG.CreateButton = function(parent)
        local b = mock.frame({button=true, backdrop=true}); b.parent = parent
        b.Text = mock.font(); b.bg = b:CreateTexture(nil,"BACKGROUND")
        function b:SetText(text) self.Text:SetText(text) end
        buttons[#buttons+1] = b
        return b
    end
    BIAOGE_TEXT_FONT = "Fonts\\BGNEXT.TTF"
    BiaoGe = {options={alpha=0.6}}
    BG.BGNext.LegacyLedgerSkin = {apply=function() return true end, buildRuntimeRegistry=function() return {} end}
    Settings = dofile("Core/BGNext/UIThemeSettings.lua")
    Settings.buildPanel()
    local classicClick, previewClick = buttons[1].scripts.OnClick, buttons[2].scripts.OnClick
    local geometry = BG.BGNext.UITheme.captureGeometry(buttons)
    previewClick()
    test.eq(buttons[2]._BGNextVisualState, "selected", "preview segment is selected")
    test.eq(buttons[1]._BGNextVisualState, "normal", "classic segment is unselected")
    test.eq(buttons[1]:GetWidth(), 120, "preview segment width")
    test.eq(buttons[2].points[1][4], 0, "segments have no gap")
    test.eq(panel.fonts[3]:GetAlpha(), 0, "preview hides redundant status")
    Style.setButtonState(buttons[1], "hover")
    test.eq(buttons[1].bg:GetAlpha(), 0, "hover keeps native segment fill hidden")
    test.eq(select(4, buttons[1]:GetBackdropBorderColor()), 0, "segments hide ordinary button borders")
    classicClick()
    test.eq(BG.BGNext.UITheme.geometryMatches(geometry, buttons), true, "classic restores segment geometry")
    test.eq(panel.fonts[3]:GetAlpha(), 1, "classic restores status")
    test.eq(buttons[1].scripts.OnClick == classicClick and buttons[2].scripts.OnClick == previewClick, true,
        "theme switches preserve click handlers")

    Style.refreshAll("preview")
    local savedPreviewButton = mock.frame({button=true, backdrop=true})
    savedPreviewButton.Text = mock.font(); savedPreviewButton.bg = mock.texture()
    savedPreviewButton:SetSize(100,25)
    Style.registerButton(savedPreviewButton)
    Style.setButtonState(savedPreviewButton, "normal", 0.6)
    Style.applySegment(savedPreviewButton, {selected=true})
    Style.refreshAll("classic")
    test.eq(select(1, savedPreviewButton:GetBackdropBorderColor()), 0.5,
        "saved-preview session restores native segment border")

    -- Review pass: every player-facing string of the appearance tab goes through L,
    -- so English and Traditional Chinese clients do not see Simplified Chinese.
    do
        local ns = { L = setmetatable({}, { __index = function(_, key) return "<" .. key .. ">" end }) }
        local panel2, buttons2, tabName = mock.frame(), {}, nil
        BG.OptionsCreateTab = function(_, name) tabName = name; return panel2 end
        BG.CreateButton = function(parent)
            local b = mock.frame({button=true, backdrop=true}); b.parent = parent
            b.Text = mock.font(); b.bg = b:CreateTexture(nil, "BACKGROUND")
            function b:SetText(text) self.Text:SetText(text) end
            buttons2[#buttons2 + 1] = b
            return b
        end
        BG.BGNext.DB = {settings={uiTheme="classic"}}
        loadfile("Core/BGNext/UIThemeSettings.lua")("BGNext", ns).buildPanel()
        test.eq(tabName, "<外观预览>", "appearance tab name is localized")
        test.eq(#panel2.fonts, 5, "appearance tab has five texts (heading, description, status, note, palette label)")
        for index, fs in ipairs(panel2.fonts) do
            test.eq(tostring(fs:GetText()):sub(1, 1), "<", "appearance text " .. index .. " is localized")
        end
        test.eq(panel2.fonts[5]:GetText(), "<配色>", "palette label is localized")
        test.eq(buttons2[1].Text:GetText(), "<经典外观>", "classic button label is localized")
        test.eq(buttons2[2].Text:GetText(), "<BGNext 预览>", "preview button label is localized")
        test.eq(buttons2[3].Text:GetText(), "<黑色>", "black button label is localized")
        test.eq(buttons2[4].Text:GetText(), "<深蓝>", "deep blue button label is localized")
    end

    -- 外观增强 off must never hide the appearance page: those players still get the
    -- preview theme when nothing is saved, so 经典外观 has to stay reachable.
    do
        local mock2 = dofile("tests/options_skin_mock.lua")()
        -- Real chain (Core/Options.lua BG.OptionsCreateTab): button -> page container
        -- (shown/hidden by BG.HideTab) -> ScrollFrame -> scroll child (the returned panel).
        local button = mock2.frame()
        local page = mock2.frame(); page.parent = button
        local scroll = mock2.frame(); scroll.parent = page
        local child = mock2.frame(); child.parent = scroll
        page:Hide() -- another settings tab is selected; the page container belongs to HideTab
        BG.OptionsCreateTab = function() return child end
        BG.CreateButton = function(parent)
            local b = mock2.frame({button=true, backdrop=true}); b.parent = parent
            b.Text = mock2.font(); b.bg = b:CreateTexture(nil, "BACKGROUND")
            function b:SetText(text) self.Text:SetText(text) end
            return b
        end
        local appearanceOn = false
        BG.BGNext.FeatureSettings = { isCurrentEnabled = function() return appearanceOn end }
        BG.BGNext.DB = {settings={}}
        local S = dofile("Core/BGNext/UIThemeSettings.lua")
        S.buildPanel()
        test.eq(child:IsShown(), true, "page stays visible with 外观增强 off")
        test.eq(scroll:IsShown(), true, "page scroll stays visible with 外观增强 off")
        test.eq(button:IsShown(), true, "tab button stays visible with 外观增强 off")
        test.eq(page:IsShown(), false, "page container is left to BG.HideTab (no overlap with other tabs)")
        child:Hide(); scroll:Hide()
        S.refreshFeatureState()
        test.eq(child:IsShown() and scroll:IsShown(), true, "refresh re-shows a previously hidden page")
        test.eq(page:IsShown(), false, "refresh never force-shows the page container")
        appearanceOn = true
        S.refreshFeatureState()
        test.eq(child:IsShown() and scroll:IsShown(), true, "page visible with 外观增强 on")
        test.eq(page:IsShown(), false, "page container still untouched with 外观增强 on")
        BG.BGNext.FeatureSettings = nil
    end

    -- The page description must not claim the theme leaves transparency alone: the new
    -- look's 背景材质透明度 slider is the real opacity (new players default 0.94).
    do
        local old = "不改变布局、透明度"
        for _, path in ipairs({"Core/BGNext/UIThemeSettings.lua", "Locales/zhCN.lua", "Locales/enUS.lua", "Locales/zhTW.lua"}) do
            test.eq(read(path):find(old, 1, true), nil, path .. " drops the false transparency claim")
        end
        local zh = read("Locales/zhCN.lua")
        test.eq(zh:find("真实不透明度", 1, true) ~= nil and zh:find("0.94", 1, true) ~= nil, true,
            "zhCN description explains the real-opacity slider and 0.94 default")
        test.eq(read("Locales/enUS.lua"):find("real window opacity", 1, true) ~= nil, true, "enUS description updated")
        test.eq(read("Locales/zhTW.lua"):find("真實不透明度", 1, true) ~= nil, true, "zhTW description updated")
        test.eq(read("Core/BGNext/UIThemeSettings.lua"):find("• 账单、设置", 1, true), nil,
            "preview no longer overrides the description with the short text")
    end

    -- 配色: two more segments below the theme row. The default palette (black) is selected
    -- until the player picks. Clicking repaints live (no /reload), persists only after a
    -- successful apply, and just stores the choice under classic.
    do
        local mock3 = dofile("tests/options_skin_mock.lua")()
        local Theme = BG.BGNext.UITheme
        Theme.setPalette(Theme.DEFAULT_PALETTE)
        local panel3, buttons3 = mock3.frame(), {}
        BG.OptionsCreateTab = function() return panel3 end
        BG.CreateButton = function(parent)
            local b = mock3.frame({button=true, backdrop=true}); b.parent = parent
            b.Text = mock3.font(); b.bg = b:CreateTexture(nil, "BACKGROUND")
            function b:SetText(text) self.Text:SetText(text) end
            buttons3[#buttons3 + 1] = b
            return b
        end
        BIAOGE_TEXT_FONT = "Fonts\BGNEXT.TTF"
        BiaoGe = {options = {alpha = 0.6}}
        BG.options = {}
        BG.BGNext.DB = {settings = {uiTheme = "preview"}}
        local applies, applyOk = 0, true
        BG.BGNext.LegacyLedgerSkin = {
            apply = function(id) applies = applies + 1; return applyOk, applyOk and nil or "boom" end,
            buildRuntimeRegistry = function() return {} end,
        }
        local Style3 = BG.BGNext.UIStyle
        local S = dofile("Core/BGNext/UIThemeSettings.lua")
        Style3.refreshAll("preview", 0.6)
        S.buildPanel()
        test.eq(#buttons3, 4, "four segment buttons (theme x2, palette x2)")
        local blackButton, blueButton = buttons3[3], buttons3[4]
        test.eq(blackButton.Text:GetText(), "黑色", "the first palette segment is 黑色")
        test.eq(blueButton.Text:GetText(), "深蓝", "the second palette segment is 深蓝")
        test.eq(blackButton.points[1][2], panel3, "palette buttons live on the page")
        test.eq(blackButton.points[1][4] < buttons3[1].points[1][4], true, "palette row sits below the theme row")

        local heading = mock3.font()
        Style3.applyLabel(heading, {color = "accent"})
        Style3.refreshAll("preview", 0.6)
        local function red(fs) return math.floor(fs.color[1] * 255 + 0.5) end
        test.eq(Theme.DEFAULT_PALETTE == "black" and blackButton._BGNextVisualState or blueButton._BGNextVisualState,
            "selected", "the default palette's segment is selected")
        test.eq(blackButton._BGNextVisualState, "selected", "black (the default) is selected without a saved choice")
        test.eq(blueButton._BGNextVisualState, "normal", "deep blue is not selected by default")
        test.eq(red(heading), 0x3B, "a registered surface starts with the default cyan accent")
        test.eq(BG.BGNext.DB.settings.uiPalette, nil, "building the page never writes uiPalette")

        blueButton.scripts.OnClick()
        test.eq(BG.BGNext.DB.settings.uiPalette, "blue", "clicking deep blue persists the explicit choice")
        test.eq(Theme.getPalette(), "blue", "clicking deep blue switches the active palette")
        test.eq(applies, 1, "the ledger skin is re-applied live")
        test.eq(red(heading), 0xF5, "a registered surface repaints with the gold accent live")
        test.eq(blueButton._BGNextVisualState, "selected", "deep blue becomes selected")
        test.eq(blackButton._BGNextVisualState, "normal", "black is deselected")

        blackButton.scripts.OnClick()
        test.eq(BG.BGNext.DB.settings.uiPalette, "black", "clicking black persists the choice")
        test.eq(red(heading), 0x3B, "the surface returns to the cyan accent")
        test.eq(blackButton._BGNextVisualState, "selected", "black is selected again")

        applyOk = false
        blueButton.scripts.OnClick()
        test.eq(Theme.getPalette(), "black", "a failed apply rolls the palette back")
        test.eq(BG.BGNext.DB.settings.uiPalette, "black", "a failed apply persists nothing")
        applyOk = true

        -- Under the classic theme the choice is only stored; nothing is repainted.
        BG.BGNext.DB.settings.uiTheme = "classic"
        local before = applies
        blueButton.scripts.OnClick()
        test.eq(BG.BGNext.DB.settings.uiPalette, "blue", "classic: the choice is stored")
        test.eq(applies, before, "classic: no skin re-apply")
        Theme.setPalette(Theme.DEFAULT_PALETTE)
        Style3.refreshAll("classic")
        BiaoGe = nil
    end
end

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
        test.eq(#panel2.fonts, 4, "appearance tab has four texts")
        for index, fs in ipairs(panel2.fonts) do
            test.eq(tostring(fs:GetText()):sub(1, 1), "<", "appearance text " .. index .. " is localized")
        end
        test.eq(buttons2[1].Text:GetText(), "<经典外观>", "classic button label is localized")
        test.eq(buttons2[2].Text:GetText(), "<BGNext 预览>", "preview button label is localized")
    end
end

return function(test)
    BG = { BGNext = {} }
    BG.BGNext.FeatureCatalog = dofile("Core/BGNext/FeatureCatalog.lua")
    BG.BGNext.FeatureSettings = dofile("Core/BGNext/FeatureSettings.lua")
    local ui = dofile("Core/BGNext/FeatureManagementUI.lua")

    local root = { settings = {} }
    local model = ui.viewModel(root, "titan")
    test.eq(model.mode, "custom", "new opt-in tools keep an untouched install custom")
    test.eq(#model.groups, 4, "view keeps catalog group order")
    test.eq(model.groups[1].id, "personal", "personal group remains first")

    local rows = {}
    for _, group in ipairs(model.groups) do
        for _, row in ipairs(group.rows) do rows[row.id] = row end
    end
    test.eq(rows.auction_safety.required, true, "required row has no editable state")
    test.eq(rows.auction_safety.saved, nil, "required row has no saved toggle")
    test.eq(rows.trade_announcement.required, true,
        "trade announcements expose no second master toggle")
    test.eq(rows.trade_announcement.saved, nil,
        "trade announcement sending remains controlled by its dedicated settings")
    test.eq(rows.wishlist.required, false, "optional row is toggleable")
    test.eq(rows.wishlist.enabled, true, "optional row reports effective state")
    test.eq(rows.local_history.enabled, false, "history is visibly opt-in")

    local ok, reason = ui.toggleFeature(root, "titan", "auction_safety", false)
    test.eq(ok, false, "UI refuses required toggle")
    test.eq(reason, "required", "UI returns required reason")
    test.eq(ui.toggleFeature(root, "titan", "wishlist", false), true, "UI delegates optional toggle")
    test.eq(ui.viewModel(root, "titan").mode, "custom", "toggle refreshes derived mode")
    test.eq(ui.applyMode(root, "titan", "basic"), true, "UI applies basic mode")
    test.eq(ui.viewModel(root, "titan").mode, "basic", "basic mode appears in view")

    local unknown, unknownReason = ui.toggleFeature(root, "titan", "missing", false)
    test.eq(unknown, false, "unknown feature is rejected")
    test.eq(unknownReason, "unknown", "unknown result is explicit")
    local unavailable, unavailableReason = ui.toggleFeature(root, "unknown", "wishlist", false)
    test.eq(unavailable, false, "unavailable feature is rejected")
    test.eq(unavailableReason, "unavailable", "unavailable result is explicit")
    test.eq(ui.buildPanel(), nil, "frame creation is harmless without WoW UI helpers")

    local file = assert(io.open("Core/BGNext/FeatureManagementUI.lua", "rb"))
    local source = file:read("*a")
    file:close()
    test.eq(source:find("GetStringWidth", 1, true) ~= nil, true, "localized buttons calculate their width")

    -- Repeated renders (toggle clicks, mode clicks) reuse pooled widgets.
    local created = 0
    local function widget(kind)
        created = created + 1
        local w = { kind = kind, shown = true, scripts = {} }
        setmetatable(w, { __index = function() return function() end end })
        function w:Show() self.shown = true end
        function w:Hide() self.shown = false end
        function w:SetScript(event, fn) self.scripts[event] = fn end
        function w:SetText(text) self.text = text end
        function w:SetChecked(v) self.checked = v end
        function w:GetChecked() return self.checked end
        function w:CreateFontString() return widget("font") end
        function w:CreateTexture() return widget("texture") end
        function w:GetFontString() return widget("font") end
        function w:GetStringWidth() return 40 end
        return w
    end
    local checkButtons = {}
    CreateFrame = function(kind)
        local w = widget(kind)
        if kind == "CheckButton" then checkButtons[#checkButtons + 1] = w end
        return w
    end
    local buttons = {}
    BG.OptionsCreateTab = function() return widget("panel") end
    BG.CreateButton = function() local b = widget("Button"); buttons[#buttons + 1] = b; return b end
    BG.BGNext.DB = { settings = {} }
    BG.IsTitan = true
    local panelRoot = ui.buildPanel()
    test.eq(type(panelRoot), "table", "panel builds with WoW helpers")
    local afterFirst = created
    for _ = 1, 5 do buttons[1].scripts.OnClick(); buttons[2].scripts.OnClick() end
    test.eq(created, afterFirst, "mode clicks create no new widgets")
    -- A toggle click flips the saved feature and re-renders into the same widgets.
    local firstCheck = checkButtons[1]
    test.eq(firstCheck ~= nil, true, "optional rows own a check button")
    local beforeCount = created
    local wasEnabled = firstCheck.checked
    firstCheck.checked = not wasEnabled
    firstCheck.scripts.OnClick(firstCheck)
    firstCheck.checked = wasEnabled
    firstCheck.scripts.OnClick(firstCheck)
    test.eq(created, beforeCount, "toggle clicks create no new widgets")
    local before = ui.viewModel(BG.BGNext.DB, "titan").mode
    test.eq(before, "basic", "last mode click applied")
    CreateFrame, BG.OptionsCreateTab, BG.CreateButton, BG.IsTitan = nil, nil, nil, nil
end
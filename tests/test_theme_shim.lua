return function(test)
    local shim = dofile("tests/theme_shim.lua")
    local savedBG = BG
    local savedDofile, savedLoadfile = dofile, loadfile

    local ok, err = pcall(function()
        shim.install("preview")
        test.eq(dofile ~= savedDofile, true, "dofile is wrapped")

        -- A suite-like BG without UIStyle gets one when a Core file loads.
        BG = { BGNext = {} }
        dofile("Core/BGNext/UITheme.lua")
        BG = { BGNext = {} }
        dofile("Core/BGNext/UIThemeSettings.lua")
        test.eq(type(BG.BGNext.UIStyle), "table", "UIStyle injected for Core file")
        test.eq(BG.BGNext.UIStyle.isPreviewActive(), true, "injected UIStyle is preview-active")
        test.eq(BG.BGNext.UIStyle.isPreviewEnabled({}), true, "injected UIStyle is preview-enabled")

        -- A suite loading UIStyle itself also gets the patched module.
        BG = { BGNext = {} }
        BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
        test.eq(dofile("Core/BGNext/UIStyle.lua").isPreviewActive(), true, "direct UIStyle is preview-active")

        -- setfenv-based loading is covered through the wrapped loadfile.
        local env = setmetatable({ BG = { BGNext = {} } }, { __index = _G })
        local chunk = assert(loadfile("Core/BGNext/UIThemeSettings.lua"))
        setfenv(chunk, env)
        chunk()
        test.eq(type(env.BG.BGNext.UIStyle), "table", "UIStyle injected into setfenv env")
        test.eq(env.BG.BGNext.UIStyle.isPreviewActive(), true, "env UIStyle is preview-active")
    end)

    shim.uninstall()
    BG = savedBG
    test.eq(dofile, savedDofile, "dofile restored")
    test.eq(loadfile, savedLoadfile, "loadfile restored")
    if not ok then error(err, 0) end

    for _, name in ipairs({
        "test_ui_theme", "test_ui_style", "test_ui_style_appliers", "test_ui_surfaces_preview",
        "test_legacy_ledger_skin", "test_ui_theme_settings", "test_entry_menu_runtime",
        "test_feature_runtime_gates",
    }) do
        test.eq(shim.isExcluded("tests/" .. name .. ".lua"), true, name .. " excluded")
    end
    test.eq(shim.isExcluded("tests\\test_auction_queue.lua"), false, "ordinary suite included")
end

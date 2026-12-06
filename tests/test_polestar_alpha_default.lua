-- Preview-only first-time default for 背景材质透明度: 0.94 when the user has
-- never set it, a saved or explicit number is never overwritten, classic stays 0.8.
return function(test)
    BG = { BGNext = {} }
    local Theme = dofile("Core/BGNext/UITheme.lua")
    local preview = Theme.tokens.preview.defaultAlpha
    test.eq(preview, 0.94, "preview default token is 0.94")

    -- Slider default depends only on the theme choice, never on a saved alpha.
    test.eq(Theme.defaultSliderAlpha(nil), preview, "no theme root: preview default")
    test.eq(Theme.defaultSliderAlpha({}), preview, "empty root (unset theme) is preview")
    test.eq(Theme.defaultSliderAlpha({ settings = {} }), preview, "empty settings is preview")
    test.eq(Theme.defaultSliderAlpha({ settings = { uiTheme = "preview" } }), preview, "preview is 0.94")
    test.eq(Theme.defaultSliderAlpha({ settings = { uiTheme = "classic" } }), 0.8, "classic stays 0.8")
    test.eq(Theme.defaultSliderAlpha({ settings = { uiTheme = "future" } }), 0.8, "unknown theme stays classic 0.8")

    local function ensure(opts, legacy, theme)
        local options = {}
        for k, v in pairs(opts or {}) do options[k] = v end
        local alpha, reset = Theme.ensureOptionsAlpha(options, legacy, theme)
        return alpha, reset, options.alpha
    end
    local previewRoot = { settings = { uiTheme = "preview" } }
    local classicRoot = { settings = { uiTheme = "classic" } }

    -- Never set.
    local a, reset, written = ensure({}, nil, previewRoot)
    test.eq(a, preview, "unset + preview writes 0.94")
    test.eq(written, preview, "unset + preview persists 0.94 through the options default path")
    test.eq(reset, preview, "unset + preview: right-click restore is 0.94")
    a, reset, written = ensure({}, nil, classicRoot)
    test.eq(a, 0.8, "unset + classic writes 0.8")
    test.eq(written, 0.8, "unset + classic persists 0.8")
    test.eq(reset, 0.8, "unset + classic: right-click restore is 0.8")
    a, reset, written = ensure({}, nil, nil)
    test.eq(a, preview, "unset + no theme root (new user) writes 0.94")

    -- A saved number is never touched, including the old 0.8 default and an explicit 0.
    for _, saved in ipairs({ 0.8, 0.95, 1, 0, 0.5 }) do
        a, reset, written = ensure({ alpha = saved }, nil, previewRoot)
        test.eq(a, saved, "preview keeps saved " .. tostring(saved))
        test.eq(written, saved, "preview does not rewrite saved " .. tostring(saved))
        test.eq(reset, preview, "preview restore token stays 0.94 even when a value is saved")
        a, reset, written = ensure({ alpha = saved }, 0.3, classicRoot)
        test.eq(written, saved, "classic keeps saved " .. tostring(saved) .. " over a legacy Alpha")
    end

    -- A legacy BiaoGe.Alpha is an explicit saved value; used only when options.alpha is missing.
    a, _, written = ensure({}, 0.6, previewRoot)
    test.eq(written, 0.6, "legacy Alpha is kept in preview when options.alpha is missing")
    a, _, written = ensure({ alpha = 0.8 }, 0.6, previewRoot)
    test.eq(written, 0.8, "a saved options.alpha wins over a legacy Alpha")

    -- Invalid stored values are filled like the existing type-check, not treated as saved.
    a, _, written = ensure({ alpha = "0.8" }, nil, previewRoot)
    test.eq(written, preview, "a non-number stored value is filled with the preview default")
    a, _, written = ensure({ alpha = "0.8" }, nil, classicRoot)
    test.eq(written, 0.8, "a non-number stored value is filled with the classic default")

    -- ensureOptionsAlpha always returns the same table (it writes in place, no extra keys).
    local options = {}
    Theme.ensureOptionsAlpha(options, nil, previewRoot)
    local keys = {}
    for k in pairs(options) do keys[#keys + 1] = k end
    test.eq(table.concat(keys, ","), "alpha", "only options.alpha is written")

    -- Options.lua uses this helper and no longer hard-codes the first-time write of 0.8.
    local f = assert(io.open("Core/Options.lua", "rb")); local source = f:read("*a"); f:close()
    test.eq(source:find("ensureOptionsAlpha", 1, true) ~= nil, true, "Options.lua uses the theme-aware default")
    -- The first-time assignment must not be a bare 0.8 anymore; the shipped classic
    -- fallback may still mention 0.8 as the no-theme-module backup.
    local hardAssign = source:match('BG%.options%[name %.%. "reset"%] = 0%.8')
    test.eq(hardAssign == nil, true, "Options.lua no longer hard-codes alphareset = 0.8 before the helper")
end
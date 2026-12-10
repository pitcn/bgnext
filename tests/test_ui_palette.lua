-- Preview palettes: deep blue (default, byte-identical to the shipped values) and an
-- optional black set with the cyan accent. Pure token + style tests; the settings
-- buttons are covered in test_ui_theme_settings.lua.
return function(test)
    BG = { BGNext = {} }
    local UITheme = dofile("Core/BGNext/UITheme.lua")
    BG.BGNext.UITheme = UITheme
    local Style = dofile("Core/BGNext/UIStyle.lua")
    BG.BGNext.UIStyle = Style
    local colors = UITheme.tokens.preview.colors

    local BLUE = {
        side = "0B1220", window = "101A2C", panel = "15223A",
        control = "1C2B47", sky = "22345A", controlEdge = "5A7099",
        accent = "F5B230", gold = "F5B230", onAccent = "0A0D14",
        text = "F2F6FB", textDim = "BAC6D8", textMuted = "9AA7BD",
        success = "38C878", warning = "FF9F5A", danger = "FF8098",
        surface = "15223A", raised = "1C2B47", secondaryText = "BAC6D8",
        border = "2E4366",
    }
    local BLACK = {
        side = "0E0E0E", window = "141414", panel = "1E1E1E",
        control = "262626", sky = "2E2E2E", controlEdge = "6B6B6B",
        accent = "3BA3C4", gold = "3BA3C4", onAccent = "0A0D14",
        text = "F2F2F2", textDim = "BBBBBB", textMuted = "9C9C9C",
        success = "38C878", warning = "FF9F5A", danger = "FF8098",
        surface = "1E1E1E", raised = "262626", secondaryText = "BBBBBB",
        border = "333333",
    }
    local function same(expected, label)
        for key, hex in pairs(expected) do test.eq(colors[key], hex, label .. " " .. key) end
        local count = 0
        for _ in pairs(colors) do count = count + 1 end
        local expectedCount = 0
        for _ in pairs(expected) do expectedCount = expectedCount + 1 end
        test.eq(count, expectedCount, label .. " has no extra colour keys")
    end

    -- Normalisation: only an explicit "black" selects black.
    -- The default lives in one constant. This literal is the single place the test suite
    -- pins its value: flipping the default is a one-line change plus this line.
    test.eq(UITheme.DEFAULT_PALETTE, "black", "the default palette is black")
    local DEFAULT = UITheme.DEFAULT_PALETTE
    test.eq(UITheme.normalizePalette(nil), DEFAULT, "nil palette is the default")
    test.eq(UITheme.normalizePalette(""), DEFAULT, "empty palette is the default")
    test.eq(UITheme.normalizePalette("purple"), DEFAULT, "unknown palette is the default")
    test.eq(UITheme.normalizePalette(42), DEFAULT, "non-string palette is the default")
    test.eq(UITheme.normalizePalette("black"), "black", "an explicit black is black")
    test.eq(UITheme.normalizePalette("blue"), "blue", "an explicit blue is kept")
    test.eq(UITheme.getPalette(), DEFAULT, "the initial active palette is the default")
    same(BLACK, "default (black)")

    -- Reading the saved root never writes.
    test.eq(UITheme.readPalette({ settings = {} }), DEFAULT, "no saved palette reads the default")
    test.eq(UITheme.readPalette(nil), DEFAULT, "missing root reads the default")
    test.eq(UITheme.readPalette({ settings = { uiPalette = "black" } }), "black", "saved black reads black")
    test.eq(UITheme.readPalette({ settings = { uiPalette = "blue" } }), "blue", "a saved blue stays blue")
    test.eq(UITheme.readPalette({ settings = { uiPalette = "future" } }), DEFAULT, "invalid saved palette reads the default")
    local untouched = { settings = {} }
    UITheme.readPalette(untouched)
    test.eq(untouched.settings.uiPalette, nil, "readPalette does not add uiPalette")

    -- setPalette swaps in place: existing references see the change, nothing is allocated.
    local previewTokens = UITheme.tokens.preview
    test.eq(UITheme.setPalette("blue"), "blue", "setPalette returns the normalised id")
    test.eq(UITheme.tokens.preview.colors == colors and previewTokens.colors == colors, true,
        "the colour table is swapped in place")
    test.eq(UITheme.getPalette(), "blue", "getPalette follows setPalette")
    same(BLUE, "deep blue is byte-identical to the old preview colours")
    test.eq(UITheme.setPalette("nonsense"), DEFAULT, "unknown id normalises to the default")
    same(BLACK, "default again")
    UITheme.setPalette("blue")
    test.eq(UITheme.tokens.classic.id, "classic", "classic tokens are untouched")
    test.eq(next(UITheme.tokens.classic, next(UITheme.tokens.classic)), nil, "classic tokens stay a single entry")

    -- Contrast (WCAG): text >= 4.5:1 on every ground, non-text edge >= 3:1 on window/panel/side.
    local function lum(hex)
        local n = tonumber(hex, 16)
        local function ch(v)
            v = v / 255
            return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        end
        return 0.2126 * ch(math.floor(n / 65536)) + 0.7152 * ch(math.floor(n / 256) % 256) + 0.0722 * ch(n % 256)
    end
    local function ratio(a, b)
        local la, lb = lum(a), lum(b)
        if la < lb then la, lb = lb, la end
        return (la + 0.05) / (lb + 0.05)
    end
    for _, id in ipairs({ "blue", "black" }) do
        UITheme.setPalette(id)
        for _, text in ipairs({ "text", "textDim", "textMuted", "accent" }) do
            for _, ground in ipairs({ "side", "window", "panel", "control", "sky" }) do
                test.eq(ratio(colors[text], colors[ground]) >= 4.5, true,
                    id .. ": " .. text .. " on " .. ground .. " is at least 4.5:1")
            end
        end
        for _, ground in ipairs({ "side", "window", "panel" }) do
            test.eq(ratio(colors.controlEdge, colors[ground]) >= 3, true,
                id .. ": control edge on " .. ground .. " is at least 3:1")
        end
        test.eq(ratio(colors.onAccent, colors.accent) >= 4.5, true, id .. ": text on the accent is at least 4.5:1")
    end
    UITheme.setPalette("blue")

    -- Button palettes and text roles follow the active palette; blue stays exact.
    local function pal(state) local p = Style.palette(state); return p.fill, p.border, p.text end
    local function eq3(state, fill, border, text, label)
        local f, b, t = pal(state)
        test.eq(f .. "/" .. b .. "/" .. t, fill .. "/" .. border .. "/" .. text, label .. " " .. state)
    end
    eq3("normal", "1C2B47", "2E4366", "F5B230", "blue")
    eq3("hover", "22345A", "3C5580", "F2F6FB", "blue")
    eq3("selected", "22345A", "F5B230", "F2F6FB", "blue")
    eq3("disabled", "15223A", "2E4366", "7D8AA3", "blue")
    eq3("danger", "2A1018", "8F3347", "FF8098", "blue")
    eq3("listNormal", "15223A", "2E4366", "BAC6D8", "blue")
    eq3("listSelected", "22345A", "F5B230", "F2F6FB", "blue")
    test.eq(Style.textColor("brand") .. Style.textColor("primary") .. Style.textColor("secondary") .. Style.textColor("muted"),
        "F5B230F2F6FBBAC6D89AA7BD", "blue text roles")
    UITheme.setPalette("black")
    eq3("normal", "262626", "333333", "3BA3C4", "black")
    eq3("hover", "2E2E2E", "444444", "F2F2F2", "black")
    eq3("selected", "2E2E2E", "3BA3C4", "F2F2F2", "black")
    eq3("disabled", "1E1E1E", "333333", "888888", "black")
    eq3("danger", "2A1018", "8F3347", "FF8098", "black")
    eq3("listNormal", "1E1E1E", "333333", "BBBBBB", "black")
    eq3("listSelected", "2E2E2E", "3BA3C4", "F2F2F2", "black")
    test.eq(Style.textColor("brand") .. Style.textColor("primary") .. Style.textColor("secondary") .. Style.textColor("muted"),
        "3BA3C4F2F2F2BBBBBB9C9C9C", "black text roles")
    local r, g, b = Style.rgba("accent")
    test.eq(math.abs(r - 0x3B / 255) < 1e-9 and math.abs(g - 0xA3 / 255) < 1e-9 and math.abs(b - 0xC4 / 255) < 1e-9, true,
        "Style.rgba follows the active palette")
    UITheme.setPalette("blue")
    eq3("normal", "1C2B47", "2E4366", "F5B230", "blue restored")

    -- Persistence helpers: only an explicit choice writes uiPalette; a "reload" reads it back.
    BG.BGNext.FeatureSettings = nil
    local Settings = dofile("Core/BGNext/UIThemeSettings.lua")
    local root = { settings = {} }
    test.eq(Settings.readPalette(root), DEFAULT, "no choice reads the default")
    test.eq(root.settings.uiPalette, nil, "reading does not write")
    local applied
    test.eq(Settings.choosePalette(root, "black", function(id) applied = id; return true end), true, "choose black succeeds")
    test.eq(applied, "black", "apply is called with the choice")
    test.eq(root.settings.uiPalette, "black", "black is persisted after a successful apply")
    local reloaded = { settings = { uiPalette = root.settings.uiPalette } }
    test.eq(Settings.readPalette(reloaded), "black", "the choice reads back after a simulated reload")
    test.eq(Settings.choosePalette(root, "blue", function() return false, "boom" end), false, "failed apply reports failure")
    test.eq(root.settings.uiPalette, "black", "failed apply leaves the saved palette unchanged")
    -- A deliberate blue is an explicit choice: it persists and survives a reload.
    local blueRoot = { settings = {} }
    test.eq(Settings.choosePalette(blueRoot, "blue", function() return true end), true, "choosing blue succeeds")
    test.eq(blueRoot.settings.uiPalette, "blue", "blue is persisted as an explicit choice")
    local blueReloaded = { settings = { uiPalette = blueRoot.settings.uiPalette } }
    test.eq(Settings.readPalette(blueReloaded), "blue", "a saved blue survives a simulated reload")
    local calls = 0
    test.eq(Settings.choosePalette(root, "purple", function() calls = calls + 1; return true end), false, "invalid palette rejected")
    test.eq(Settings.choosePalette(root, nil, function() calls = calls + 1; return true end), false, "nil palette rejected")
    test.eq(calls, 0, "invalid palette never reaches apply")
    test.eq(root.settings.uiPalette, "black", "invalid choice leaves the saved palette unchanged")
    test.eq(Settings.choosePalette(nil, "black", function() return true end), false, "missing root rejected")
    test.eq(Settings.choosePalette(root, "black"), false, "missing apply rejected")

    -- Startup: the saved palette is applied by the first Init callback, before any surface
    -- paints. Nothing is ever written; an explicit pick (either value) is always kept.
    do
        local function boot(saved)
            local inits = {}
            BG = { BGNext = {}, Init = function(fn) inits[#inits + 1] = fn end }
            BiaoGe = saved
            local theme = dofile("Core/BGNext/UITheme.lua")
            return theme, inits
        end
        local theme, inits = boot({ BGNext = { settings = { uiPalette = "blue" } } })
        test.eq(theme.getPalette(), DEFAULT, "loading the file alone does not read saved variables")
        test.eq(#inits >= 1, true, "UITheme registers an Init callback")
        inits[1]()
        test.eq(theme.getPalette(), "blue", "a saved blue stays blue after startup apply")
        test.eq(theme.tokens.preview.colors.accent, "F5B230", "the blue accent is active before anything paints")
        test.eq(BiaoGe.BGNext.settings.uiPalette, "blue", "startup does not rewrite the saved blue")

        theme, inits = boot({ BGNext = { settings = { uiPalette = "black" } } })
        inits[1]()
        test.eq(theme.getPalette(), "black", "a saved black stays black")
        test.eq(theme.tokens.preview.colors.accent, "3BA3C4", "the black accent is active before anything paints")

        theme, inits = boot({ BGNext = { settings = {} } })
        inits[1]()
        test.eq(theme.getPalette(), DEFAULT, "no saved choice applies the default (existing preview users get black)")
        test.eq(BiaoGe.BGNext.settings.uiPalette, nil, "startup never writes uiPalette (no migration)")

        theme, inits = boot({ BGNext = { settings = { uiPalette = "purple" } } })
        inits[1]()
        test.eq(theme.getPalette(), DEFAULT, "an unknown saved value falls back to the default")
        test.eq(BiaoGe.BGNext.settings.uiPalette, "purple", "the unknown value is left alone, not rewritten")

        theme, inits = boot(nil)
        inits[1]()
        test.eq(theme.getPalette(), DEFAULT, "missing saved variables apply the default")
        BiaoGe = nil
    end
end

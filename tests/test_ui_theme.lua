return function(test)
    BG = { BGNext = {} }
    local Theme = dofile("Core/BGNext/UITheme.lua")

    test.eq(Theme.normalize(nil), "classic", "missing preference stays classic")
    test.eq(Theme.normalize("classic"), "classic", "classic is accepted")
    test.eq(Theme.normalize("preview"), "preview", "preview is accepted")
    test.eq(Theme.normalize("future"), "classic", "unknown value safely falls back")
    test.eq(Theme.clampAlpha(-1), 0, "alpha lower bound")
    test.eq(Theme.clampAlpha(2), 1, "alpha upper bound")
    test.eq(Theme.clampAlpha(nil), 0.8, "missing alpha uses legacy default")

    local p = Theme.tokens.preview
    local expected = {
        side = "0B1220", window = "101A2C", panel = "15223A", control = "1C2B47", sky = "22345A",
        accent = "F5B230", gold = "F5B230", onAccent = "0A0D14",
        text = "F2F6FB", textDim = "BAC6D8", textMuted = "9AA7BD",
        success = "38C878", warning = "FF9F5A", danger = "FF8098",
        -- Legacy ledger-skin aliases follow the new surface ladder.
        surface = "15223A", raised = "1C2B47", secondaryText = "BAC6D8",
    }
    for key, value in pairs(expected) do
        test.eq(p.colors[key], value, "preview colour " .. key)
    end
    test.eq(p.colors.cyan, nil, "cyan is retired as an accent")
    test.eq(p.overlays.hairline, 0.10, "hairline is white at 10%")
    test.eq(p.overlays.edge, 0.14, "edge hairline is white at 14%")
    test.eq(p.colors.border, "2E4366", "border alias matches the button palettes")
    test.eq(p.overlays.hover, 0.06, "hover wash is white at 6%")
    test.eq(p.overlays.selected, 0.11, "selected wash is white at 11%")
    test.eq(p.defaultAlpha, 0.94, "preview window alpha defaults to 94%")

    local type_ = p.type
    test.eq(type_.windowTitle, 18, "window title size")
    test.eq(type_.sectionTitle, 15, "section title size")
    test.eq(type_.heading, 14, "heading size")
    test.eq(type_.body, 13, "body size")
    test.eq(type_.control, 13, "control size")
    test.eq(type_.table, 12, "table size")
    test.eq(type_.caption, 12, "caption size is the 12px minimum")

    local s = p.spacing
    test.eq(table.concat({ s.xs, s.sm, s.md, s.lg }, ","), "4,8,12,16", "spacing ladder")
    test.eq(s.windowPadding, 16, "window padding")
    test.eq(s.cardGap, 24, "card gap")
    test.eq(s.listRow, 28, "list row height")
    test.eq(s.settingRow, 36, "setting row height")
    test.eq(s.button, 28, "button height")
    test.eq(s.accentBar, 2, "accent bar width")
    test.eq(s.toggleWidth, 36, "toggle width")
    test.eq(s.toggleHeight, 18, "toggle height")
    test.eq(s.hairline, 1, "hairline width")

    test.eq(Theme.tokens.classic.colors, nil, "classic theme owns no palette")

    -- Review pass (20261206): contrast floors the tokens must keep.
    local function lum(hex)
        local c = {}
        for i = 1, 3 do
            local v = tonumber(hex:sub(i * 2 - 1, i * 2), 16) / 255
            c[i] = v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        end
        return 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]
    end
    local function contrast(a, b)
        local x, y = lum(p.colors[a]), lum(p.colors[b])
        if x < y then x, y = y, x end
        return (x + 0.05) / (y + 0.05)
    end
    test.eq(p.colors.controlEdge, "5A7099", "control edge token exists")
    for _, ground in ipairs({ "window", "panel" }) do
        test.eq(contrast("controlEdge", ground) >= 3, true, "non-text control edge keeps 3:1 on " .. ground)
    end
    for _, ground in ipairs({ "window", "panel", "control" }) do
        test.eq(contrast("textMuted", ground) >= 4.5, true, "muted text keeps 4.5:1 on " .. ground)
        test.eq(contrast("textDim", ground) >= 7, true, "secondary text keeps 7:1 on " .. ground)
    end
    test.eq(contrast("onAccent", "accent") >= 7, true, "text on the gold fill keeps 7:1")
    -- Muted text must also clear 4.5:1 on the sky band and on a selected row wash.
    test.eq(contrast("textMuted", "sky") >= 4.5, true, "muted text keeps 4.5:1 on the sky band")
    local function blendHex(fg, bg, a)
        local out = {}
        for i = 1, 3 do
            local f, b = tonumber(fg:sub(i * 2 - 1, i * 2), 16), tonumber(bg:sub(i * 2 - 1, i * 2), 16)
            out[i] = string.format("%02X", math.floor(f * a + b * (1 - a) + 0.5))
        end
        return table.concat(out)
    end
    local selectedRow = blendHex("FFFFFF", p.colors.panel, p.overlays.selected)
    local function contrastOn(fgKey, hex)
        local x, y = lum(p.colors[fgKey]), lum(hex)
        if x < y then x, y = y, x end
        return (x + 0.05) / (y + 0.05)
    end
    test.eq(contrastOn("textMuted", selectedRow) >= 4.5, true, "muted text keeps 4.5:1 on a selected row")

    local frame = {
        GetParent = function() return "parent" end,
        GetNumPoints = function() return 1 end,
        GetPoint = function() return "TOP", "relative", "BOTTOM", 3, -4 end,
        GetWidth = function() return 900 end,
        GetHeight = function() return 700 end,
    }
    local before = Theme.captureGeometry({ main = frame })
    test.eq(Theme.geometryMatches(before, { main = frame }), true, "unchanged geometry passes")
    frame.GetWidth = function() return 901 end
    test.eq(Theme.geometryMatches(before, { main = frame }), false, "changed width fails")
    test.eq(Theme.geometryMatches(before, {}), false, "missing key frame fails")
end

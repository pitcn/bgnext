-- Tooltip lines: one role vocabulary (title, body, hint, warn, danger). The
-- preview theme paints each role from the tokens; classic keeps the colours the
-- caller passed, through the same AddLine call.
return function(test)
    local function near(a, b) return math.abs((a or 9) - b) < 0.003 end
    local function hexOf(key, Theme) return Theme.tokens.preview.colors[key] end
    local function rgb(hex)
        return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
    end
    local function tooltip()
        local t = { lines = {} }
        function t:AddLine(text, r, g, b, wrap) self.lines[#self.lines + 1] = { text, r, g, b, wrap } end
        return t
    end
    local function load(theme)
        BG = { BGNext = { DB = { settings = { uiTheme = theme } } } }
        local Theme = dofile("Core/BGNext/UITheme.lua")
        BG.BGNext.UITheme = Theme
        local Style = dofile("Core/BGNext/UIStyle.lua")
        Style.refreshAll(theme)
        return Style, Theme
    end

    local Style = load("classic")
    local t = tooltip()
    Style.tooltipLine(t, "hint", "x", true, 0.5, 1, 0.5)
    test.eq(#t.lines, 1, "classic adds exactly one line")
    local line = t.lines[1]
    test.eq(line[1] == "x" and line[2] == 0.5 and line[3] == 1 and line[4] == 0.5 and line[5] == true, true,
        "classic passes text, colour and wrap through unchanged")

    local Style, Theme = load("preview")
    for role, key in pairs({ title = "text", body = "textDim", hint = "textMuted", warn = "warning", danger = "danger" }) do
        local tip = tooltip()
        Style.tooltipLine(tip, role, role, true, 1, 0, 0)
        local r, g, b = rgb(hexOf(key, Theme))
        local got = tip.lines[1]
        test.eq(near(got[2], r) and near(got[3], g) and near(got[4], b), true, "preview " .. role .. " uses " .. key)
        test.eq(got[5], true, "preview " .. role .. " keeps the wrap flag")
    end
    local tip = tooltip()
    Style.tooltipLine(tip, "mystery", "m", nil, 0.2, 0.3, 0.4)
    test.eq(tip.lines[1][2], 0.2, "an unknown role keeps the caller colour")
    test.eq(Style.tooltipLine(nil, "hint", "x"), nil, "a missing tooltip is a harmless no-op")
end
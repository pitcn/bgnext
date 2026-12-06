-- Focus state: a focused preview input shows a gold edge; classic is untouched
-- and no texture is added for it (the existing hairline is recoloured).
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    local function load(theme)
        BG = { BGNext = { DB = { settings = { uiTheme = theme } } } }
        dofile("Core/BGNext/UITheme.lua")
        local Style = dofile("Core/BGNext/UIStyle.lua")
        Style.refreshAll(theme)
        return Style
    end
    local function near(a, b) return math.abs((a or 9) - b) < 0.003 end
    local function allLines(frame, r, g, b, a)
        local count = 0
        for _, t in ipairs(frame.textures) do
            local c = t.color
            if t.shown and c and near(c[1], r) and near(c[2], g) and near(c[3], b) and near(c[4], a) then count = count + 1 end
        end
        return count
    end
    local function hex(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end
    local gr, gg, gb = hex("F5B230")

    local Style = load("classic")
    local edit = mock.frame()
    Style.applyInput(edit)
    test.eq(#edit.textures, 0, "classic input builds no textures")
    edit.scripts.OnEditFocusGained(edit)
    test.eq(#edit.textures, 0, "classic focus builds no textures")
    edit.scripts.OnEditFocusLost(edit)

    Style.refreshAll("preview")
    local before = #edit.textures
    test.eq(allLines(edit, gr, gg, gb, 1), 0, "an unfocused input has no gold edge")
    edit.scripts.OnEditFocusGained(edit)
    test.eq(allLines(edit, gr, gg, gb, 1), 4, "a focused input gets a gold edge on all four sides")
    test.eq(#edit.textures, before, "focus recolours the hairline, it adds no textures")
    edit.scripts.OnEditFocusLost(edit)
    test.eq(allLines(edit, gr, gg, gb, 1), 0, "losing focus removes the gold edge")
    test.eq(allLines(edit, 1, 1, 1, 0.10), 4, "the hairline returns")

    edit.scripts.OnEditFocusGained(edit)
    Style.refreshAll("classic")
    test.eq(allLines(edit, gr, gg, gb, 1), 0, "switching to classic hides the gold edge")
    Style.refreshAll("preview")
    test.eq(allLines(edit, gr, gg, gb, 1), 4, "an input still focused when preview returns keeps its edge")
    edit.scripts.OnEditFocusLost(edit)
end
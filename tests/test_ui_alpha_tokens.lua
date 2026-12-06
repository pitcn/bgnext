-- Two window-opacity tokens (window 94%, popup 97%) and a readable floor for
-- panels that carry body text.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "preview" } } } }
    local Theme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    local p = Theme.tokens.preview
    test.eq(p.windowAlpha, 0.94, "window opacity token")
    test.eq(p.popupAlpha, 0.97, "popup opacity token")
    test.eq(p.minBodyAlpha, 0.85, "minimum opacity for windows with body text")
    test.eq(p.defaultAlpha, p.windowAlpha, "the default panel opacity is the window token")
    test.eq(p.popupAlpha > p.windowAlpha, true, "popups are more opaque than windows")
    test.eq(Style.alpha("window"), 0.94, "Style.alpha window")
    test.eq(Style.alpha("popup"), 0.97, "Style.alpha popup")
    test.eq(Style.alpha("unknown"), 0.94, "unknown role falls back to the window token")
    test.eq(Style.bodyAlpha(0.3), 0.85, "body text never sits on a ground below the floor")
    test.eq(Style.bodyAlpha(0.9), 0.9, "a more opaque ground is untouched")
    test.eq(Style.bodyAlpha(nil), 0.94, "missing opacity uses the window token")

    local function groundAlpha(opts)
        local frame = mock.frame({ backdrop = true })
        Style.refreshAll("preview")
        Style.applyPanel(frame, opts)
        return frame.textures[1].color[4]
    end
    test.eq(groundAlpha({ alphaRole = "window" }), 0.94, "window role paints the window token")
    test.eq(groundAlpha({ alphaRole = "popup" }), 0.97, "popup role paints the popup token")
    test.eq(groundAlpha({ alpha = 0.5 }), 0.5, "an explicit alpha without body text is honoured")
    test.eq(groundAlpha({ alpha = 0.5, body = true }), 0.85, "body text lifts a low explicit alpha to the floor")
    test.eq(groundAlpha({ alphaRole = "popup", alpha = 0.5 }), 0.97, "a role wins over a stray explicit alpha")
    test.eq(groundAlpha({}), 0.94, "no alpha at all uses the window token")
end
-- Ellesmere-derived pass (preview only): navigation tabs as text tabs with a
-- gold underline, dimmed disabled state, row bands, title-bar link voice.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } } }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    BG.BGNext.UIStyle = Style

    local function tab()
        local b = mock.frame({ backdrop = true, button = true, width = 90, height = 28 })
        b.bg = mock.texture("BACKGROUND")
        b.Text = mock.font()
        b.Text.font = { "Fonts\\BGN.TTF", 15, "OUTLINE" }
        return b
    end
    local function near(color, key)
        local r, g, b = Style.rgba(key)
        return math.abs(color[1] - r) < 0.001 and math.abs(color[2] - g) < 0.001 and math.abs(color[3] - b) < 0.001
    end

    Style.refreshAll("preview")
    local a, b = tab(), tab()
    Style.applyNavigationTab(a, "selected", 0.9)
    Style.applyNavigationTab(b, "normal", 0.9)
    test.eq(near(a.Text.color, "text"), true, "selected tab text is white")
    test.eq(near(b.Text.color, "textMuted"), true, "inactive tab text is muted")
    test.eq(a.bdBorder[4], 0, "tab frame line removed")
    local bar = a.textures[1]
    test.eq(bar ~= nil and bar:IsShown(), true, "selected tab shows the underline")
    test.eq(near(bar.color, "accent"), true, "underline is gold")
    test.eq(bar.height, 2, "underline is 2px")
    test.eq(#b.textures, 0, "an inactive tab creates no texture")
    Style.applyNavigationTab(b, "hover", 0.9)
    test.eq(near(b.Text.color, "textDim"), true, "hovered tab brightens")
    Style.applyNavigationTab(a, "normal", 0.9)
    test.eq(bar:IsShown(), false, "deselected tab hides its underline")

    -- The selected tab is disabled upstream; its hover/leave repaint keeps it selected.
    local sel = tab()
    function sel:IsEnabled() return false end
    Style.applyNavigationTab(sel, "selected", 0.9)
    Style.applyNavigationTab(sel, "hover", 0.9)
    Style.applyNavigationTab(sel, "normal", 0.9)
    test.eq(sel.textures[1]:IsShown(), true, "hovering the selected tab keeps the underline")
    test.eq(near(sel.Text.color, "text"), true, "selected tab stays white after leave")
    Style.applyNavigationTab(sel, "disabled", 0.9)
    test.eq(sel.textures[1]:IsShown(), false, "explicit disabled clears selection")

    -- Group helper (leader tools tabs) and the classic switch.
    local group = { one = tab(), two = tab() }
    Style.registerButton(group.one); Style.registerButton(group.two)
    test.eq(Style.paintTabs(group, "two", 0.9), true, "paintTabs paints in preview")
    test.eq(group.two.textures[1]:IsShown(), true, "selected group tab underlined")
    for _ = 1, 50 do Style.refreshAll("classic"); Style.refreshAll("preview") end
    test.eq(#group.two.textures, 1, "50 switches: still one underline texture")
    test.eq(group.two.textures[1]:IsShown(), true, "underline back after switches")
    Style.refreshAll("classic")
    test.eq(group.two.textures[1]:IsShown(), false, "classic hides every underline")
    test.eq(Style.paintTabs(group, "one", 0.9), false, "paintTabs is a no-op in classic")
    test.eq(group.one.textures[1], nil, "classic paints nothing")
    Style.clearNavigationTab(a)
    test.eq(bar:IsShown(), false, "clearNavigationTab hides the underline")

    -- Disabled is dimmer than muted text.
    local function lum(hex) return tonumber(hex:sub(1, 2), 16) + tonumber(hex:sub(3, 4), 16) + tonumber(hex:sub(5, 6), 16) end
    test.eq(lum(Style.palette("disabled").text) < lum("9AA7BD"), true, "disabled text dimmer than textMuted")

    -- Row bands: created once, shown in preview, hidden in classic.
    Style.refreshAll("preview")
    local row = mock.frame({ width = 300, height = 22 })
    Style.applyRow(row)
    local before = #row.textures
    test.eq(Style.setRowBand(row, true), true, "band set")
    test.eq(#row.textures, before + 1, "one band texture")
    local band = row.textures[#row.textures]
    test.eq(band:IsShown(), true, "band shown in preview")
    Style.setRowBand(row, false)
    test.eq(band:IsShown(), false, "unbanded row hides it")
    Style.setRowBand(row, true)
    for _ = 1, 20 do Style.refreshAll("classic"); Style.refreshAll("preview") end
    test.eq(#row.textures, before + 1, "no band growth")
    Style.refreshAll("classic")
    test.eq(band:IsShown(), false, "classic hides the band")
    test.eq(Style.setRowBand(mock.frame(), true), false, "unregistered row is ignored")

    -- Title-bar links share one textDim font object in preview.
    local fonts = {}
    _G.CreateFont = function(name)
        local f = { name = name }
        function f:SetFont(...) self.font = { ... } end
        function f:GetFont() return unpack(self.font) end
        function f:SetTextColor(...) self.color = { ... } end
        fonts[#fonts + 1] = f
        return f
    end
    local dis = { font = { "Fonts\\BGN.TTF", 15, "OUTLINE" } }
    function dis:GetFont() return unpack(self.font) end
    local green = {}
    local link1, link2 = {}, {}
    for _, l in ipairs({ link1, link2 }) do function l:SetNormalFontObject(v) self.normalFont = v end end
    Style.registerUtilityButton(link1, dis, green)
    Style.registerUtilityButton(link2, dis, green)
    test.eq(#fonts, 1, "one shared link font")
    test.eq(fonts[1].font[2], 15, "link keeps its size")
    test.eq(near(fonts[1].color, "textDim"), true, "link voice is textDim like 说明书")
    Style.refreshAll("preview")
    test.eq(link1.normalFont, fonts[1], "preview applies the link font")
    Style.refreshAll("classic")
    test.eq(link2.normalFont, green, "classic restores the link font")
    _G.CreateFont = nil

    -- Raid tab strip: the class-coloured underline Lines become the shared hairline.
    local Grid = dofile("Core/BGNext/LedgerGridSkin.lua")
    local strip = mock.frame()
    local line = mock.texture("ARTWORK"); line.objectType = "Line"
    local label = mock.font(); label.objectType = "FontString"
    strip.regions = { line, label }
    BG.TabButtonsFB = strip
    local hairlined = {}
    local realHairline = Style.applyHairline
    Style.applyHairline = function(region) hairlined[#hairlined + 1] = region; return true end
    for _ = 1, 10 do Grid.apply("preview"); Grid.apply("classic") end
    test.eq(#hairlined, 1, "strip line registered once with the hairline applier")
    test.eq(hairlined[1], line, "only the Line region is registered")
    Style.applyHairline = realHairline

    local function read(path) local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s end
    test.eq(read("Core/BGNext/LeaderToolsUI.lua"):find("Style.paintTabs(state.frame.tabButtons", 1, true) ~= nil, true, "leader tools tabs use paintTabs")
    local price = read("Core/BGNext/AuctionPriceUI.lua")
    test.eq(price:find("Style.applyNavigationTab(bt, selected and \"selected\" or \"normal\"", 1, true) ~= nil, true, "price page tab strips")
    test.eq(price:find("Style.setRowBand(row, rowInColumn % 2 == 1)", 1, true) ~= nil, true, "price rows banded")
    test.eq(read("Core/BGNext/EquipmentFilterUI.lua"):find('{ role = "caption", color = "textMuted", plain = true }', 1, true) ~= nil, true, "filter section headers low-key")
    local ledger = read("Core/BGNext/LedgerGridSkin.lua")
    test.eq(ledger:find('hooksecurefunc(BG, "ClickTabButton"', 1, true) ~= nil, true, "module tabs repainted by a secure hook")
    test.eq(ledger:find("ClickTabButton =", 1, true), nil, "ClickTabButton is never replaced")

    BG = nil
end

-- Shared preview appliers: every applier is lazy in classic, paints the
-- preview tokens, restores exactly what it captured, and never creates
-- textures again after the first preview pass.
return function(test)
    local created = 0

    local function region(kind)
        local r = { kind = kind, shown = true, alpha = 1, points = {} }
        function r:Show() self.shown = true end
        function r:Hide() self.shown = false end
        function r:IsShown() return self.shown end
        function r:SetShown(v) self.shown = v and true or false end
        function r:SetAlpha(a) self.alpha = a end
        function r:GetAlpha() return self.alpha end
        function r:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function r:SetAllPoints(target) self.points = { { "ALL", target } } end
        function r:ClearAllPoints() self.points = {} end
        function r:GetNumPoints() return #self.points end
        function r:GetPoint(i) return unpack(self.points[i]) end
        function r:SetWidth(w) self.width = w end
        function r:SetHeight(h) self.height = h end
        function r:SetSize(w, h) self.width, self.height = w, h end
        function r:GetWidth() return self.width or 0 end
        function r:GetHeight() return self.height or 0 end
        return r
    end

    local function texture(layer, sub)
        created = created + 1
        local t = region("texture")
        t.layer, t.sub = layer, sub
        function t:SetColorTexture(r, g, b, a) self.color = { r, g, b, a }; self.file = nil end
        function t:SetTexture(file) self.file = file; self.color = nil end
        function t:GetTexture() return self.file end
        function t:SetTexCoord(...) self.coords = { ... } end
        function t:GetTexCoord() return unpack(self.coords or { 0, 0, 0, 1, 1, 0, 1, 1 }) end
        function t:SetVertexColor(...) self.vertex = { ... } end
        function t:GetVertexColor() return unpack(self.vertex or { 1, 1, 1, 1 }) end
        function t:SetDrawLayer(l, s) self.layer, self.sub = l, s end
        function t:GetDrawLayer() return self.layer, self.sub end
        return t
    end

    local function fontString()
        created = created + 1
        local fs = region("font")
        fs.font = { "Fonts\\CLASSIC.TTF", 11, "" }
        fs.color = { 1, 0.82, 0, 1 }
        function fs:SetFont(path, size, flags) self.font = { path, size, flags } end
        function fs:GetFont() return unpack(self.font) end
        function fs:SetText(text) self.text = text end
        function fs:GetText() return self.text end
        function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
        function fs:GetTextColor() return unpack(self.color) end
        function fs:SetJustifyH() end
        return fs
    end

    local function frame(opts)
        opts = opts or {}
        local f = region("frame")
        f.width, f.height = opts.width or 200, opts.height or 100
        f.textures, f.fonts = {}, {}
        function f:CreateTexture(_, layer, _, sub)
            local t = texture(layer, sub)
            self.textures[#self.textures + 1] = t
            return t
        end
        function f:CreateFontString()
            local fs = fontString()
            self.fonts[#self.fonts + 1] = fs
            return fs
        end
        if opts.backdrop then
            f.bdColor = { 0.1, 0.2, 0.3, 0.8 }
            f.bdBorder = { 0.5, 0.5, 0.5, 1 }
            function f:GetBackdropColor() return unpack(self.bdColor) end
            function f:SetBackdropColor(r, g, b, a) self.bdColor = { r, g, b, a } end
            function f:GetBackdropBorderColor() return unpack(self.bdBorder) end
            function f:SetBackdropBorderColor(r, g, b, a) self.bdBorder = { r, g, b, a } end
        end
        if opts.button then
            f.normal, f.pushed, f.highlight, f.disabled =
                texture("ARTWORK"), texture("ARTWORK"), texture("HIGHLIGHT"), texture("ARTWORK")
            f.normal:SetTexture("Native\\Normal")
            function f:GetNormalTexture() return self.normal end
            function f:GetPushedTexture() return self.pushed end
            function f:GetHighlightTexture() return self.highlight end
            function f:GetDisabledTexture() return self.disabled end
            function f:SetHighlightTexture() end
        end
        if opts.check then
            f.checked = texture("OVERLAY", 0)
            f.checked:SetTexture("Native\\Check")
            f.checked:SetTexCoord(0.1, 0.1, 0.1, 0.9, 0.9, 0.1, 0.9, 0.9)
            f.checked:SetVertexColor(0.2, 1, 0.2, 1)
            f.checked:SetPoint("CENTER", f, "CENTER", 1, 2)
            f.disabledChecked = texture("OVERLAY", 0)
            function f:GetCheckedTexture() return self.checked end
            function f:GetDisabledCheckedTexture() return self.disabledChecked end
        end
        return f
    end

    local function hex(h)
        return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
    end
    local function isColor(color, h, alpha, label)
        local r, g, b = hex(h)
        test.eq(color ~= nil and math.abs(color[1] - r) < 1e-6 and math.abs(color[2] - g) < 1e-6
            and math.abs(color[3] - b) < 1e-6 and (alpha == nil or math.abs(color[4] - alpha) < 1e-6), true, label)
    end
    local function same(a, b) return table.concat(a, ",") == table.concat(b, ",") end
    local function shownCount(f)
        local n = 0
        for _, t in ipairs(f.textures) do if t.shown then n = n + 1 end end
        return n
    end

    local function load(themeId)
        BG = { BGNext = { DB = { settings = { uiTheme = themeId } } } }
        BIAOGE_TEXT_FONT = "Fonts\\BGNEXT.TTF"
        BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
        return dofile("Core/BGNext/UIStyle.lua")
    end

    -- Saved preview: a fresh session applies preview without a refresh call.
    local Style = load("preview")
    test.eq(Style.isPreviewActive(), true, "saved preview preference is active")
    local early = frame({ backdrop = true })
    test.eq(Style.applyCard(early), true, "card applies under a saved preview preference")
    test.eq(#early.textures > 0, true, "preview session paints immediately")

    -- No saved choice: a fresh session applies preview without a refresh call.
    Style = load(nil)
    test.eq(Style.isPreviewActive(), true, "missing preference is preview")

    -- An explicit classic choice: appliers are registered but lazy.
    Style = load("classic")
    test.eq(Style.isPreviewActive(), false, "explicit classic stays off")
    created = 0
    local close = frame({ button = true, width = 24, height = 24 })
    created = 0
    local panel = frame({ backdrop = true, width = 400, height = 200 })
    local title = fontString()
    created = 0
    test.eq(Style.applyPanel(panel, { title = title, closeButton = close, header = true }), true,
        "panel registers in classic")
    test.eq(created, 0, "classic creates no textures or font strings")
    test.eq(same(panel.bdColor, { 0.1, 0.2, 0.3, 0.8 }), true, "classic leaves the backdrop alone")

    -- Live switch to preview.
    Style.refreshAll("preview", 0.6)
    test.eq(Style.isPreviewActive(), true, "refreshAll switches the live theme")
    test.eq(panel.bdColor[4], 0, "preview mutes the classic backdrop fill")
    test.eq(panel.bdBorder[4], 0, "preview mutes the classic backdrop edge")
    local ground = panel.textures[1]
    isColor(ground.color, "15223A", 0.94, "panel ground uses the panel token at default alpha")
    local hairlines, band = 0, nil
    for _, t in ipairs(panel.textures) do
        if t.color and t.color[1] == 1 and math.abs(t.color[4] - 0.10) < 1e-6 then hairlines = hairlines + 1 end
        local r, g, b = hex("22345A")
        if t.color and math.abs(t.color[1] - r) < 1e-6 and math.abs(t.color[3] - b) < 1e-6 then band = t end
    end
    test.eq(hairlines >= 4, true, "panel draws four 1px hairlines")
    test.eq(band ~= nil and band.shown and band.height == 28, true, "header band uses the sky token at 28px")
    test.eq(select(2, title:GetFont()), 18, "panel title uses the window-title size")
    test.eq(select(1, title:GetFont()), "Fonts\\BGNEXT.TTF", "panel title keeps the one font voice")
    isColor(title.color, "F2F6FB", 1, "panel title uses primary text")
    test.eq(close.normal.alpha, 0, "preview hides native close artwork")
    local glyph = close.fonts[1]
    test.eq(glyph ~= nil and glyph.shown and glyph.text == "×", true, "preview close draws a text glyph")
    isColor(glyph.color, "BAC6D8", 1, "close glyph is dim text")
    -- Hover brightens the glyph through HookScript only (no SetScript on the button).
    local hooks = {}
    close.HookScript = close.HookScript or function(self, event, fn) hooks[event] = hooks[event] or {}; table.insert(hooks[event], fn) end
    local lateClose = frame()
    lateClose.GetNumPoints = function() return 0 end
    lateClose.HookScript = function(self, event, fn) hooks[event] = hooks[event] or {}; table.insert(hooks[event], fn) end
    lateClose.GetParent = function() return panel end
    lateClose.normal = texture("ARTWORK")
    lateClose.GetNormalTexture = function(self) return self.normal end
    Style.applyCloseButton(lateClose)
    test.eq(#(hooks.OnEnter or {}), 1, "close registers one OnEnter hook")
    test.eq(#(hooks.OnLeave or {}), 1, "close registers one OnLeave hook")
    Style.applyCloseButton(lateClose)
    test.eq(#hooks.OnEnter, 1, "applying twice does not stack hooks")
    local lateGlyph = lateClose.fonts[1]
    hooks.OnEnter[1]()
    isColor(lateGlyph.color, "F2F6FB", 1, "close glyph brightens on hover")
    hooks.OnLeave[1]()
    isColor(lateGlyph.color, "BAC6D8", 1, "close glyph dims again on leave")
    local panelTextures, closeTextures = #panel.textures, #close.textures

    -- Back to classic: exact restore.
    Style.refreshAll("classic", 0.6)
    test.eq(same(panel.bdColor, { 0.1, 0.2, 0.3, 0.8 }), true, "classic restores the captured backdrop fill")
    test.eq(same(panel.bdBorder, { 0.5, 0.5, 0.5, 1 }), true, "classic restores the captured backdrop edge")
    test.eq(shownCount(panel), 0, "classic hides every preview texture")
    test.eq(same({ title:GetFont() }, { "Fonts\\CLASSIC.TTF", 11, "" }), true, "classic restores the title font")
    test.eq(same(title.color, { 1, 0.82, 0, 1 }), true, "classic restores the title colour")
    test.eq(close.normal.alpha, 1, "classic restores native close artwork")
    test.eq(glyph.shown, false, "classic hides the close glyph")

    Style.refreshAll("preview")
    test.eq(#panel.textures, panelTextures, "re-entering preview reuses panel textures")
    test.eq(#close.textures, closeTextures, "re-entering preview reuses close textures")
    Style.refreshAll("classic")

    -- Rows: one hover, one wash, one bar per row; gold selection.
    local rows = {}
    for i = 1, 3 do
        rows[i] = frame({ button = true, width = 300, height = 28 })
        Style.applyRow(rows[i])
    end
    local plain = frame({ width = 300, height = 28 })
    Style.applyRow(plain)
    Style.setRowSelected(rows[2], true)
    test.eq(#rows[2].textures, 0, "classic rows stay untouched even when selected")
    Style.refreshAll("preview")
    test.eq(#rows[1].textures, 1, "an unselected row owns one preview texture")
    test.eq(#rows[2].textures, 3, "a selected row adds its wash and gold bar lazily")
    local hover, wash, bar
    for _, t in ipairs(rows[2].textures) do
        if t.layer == "HIGHLIGHT" then hover = t elseif t.width == 2 then bar = t else wash = t end
    end
    isColor(hover.color, "FFFFFF", 0.06, "button rows hover with a 6% white wash")
    test.eq(hover.shown, true, "button row hover is engine-driven through the highlight layer")
    isColor(bar.color, "F5B230", 1, "selected row bar is gold")
    test.eq(bar.shown and bar.width == 2, true, "selected bar is 2px wide")
    isColor(wash.color, "FFFFFF", 0.11, "selected wash is 11% white")
    test.eq(#rows[1].textures, 1, "unselected rows never build wash and bar")
    Style.setRowSelected(rows[2], false)
    test.eq(bar.shown, false, "deselecting hides the bar")
    Style.setRowSelected(rows[2], true)

    local plainHover
    for _, t in ipairs(plain.textures) do if t.layer ~= "HIGHLIGHT" and t.width ~= 2 and t.sub == 2 then plainHover = t end end
    test.eq(plainHover ~= nil and plainHover.shown, false, "plain frame rows wait for an explicit hover")
    Style.setRowHover(plain, true)
    test.eq(plainHover.shown, true, "setRowHover shows the shared wash")
    Style.setRowHover(plain, false)
    test.eq(plainHover.shown, false, "setRowHover hides the shared wash")

    local accentRow = frame({ button = true })
    Style.applyRow(accentRow, { hover = "accent" })
    isColor(accentRow.textures[1].color, "F5B230", 1, "accent rows hover full gold")

    local before = #rows[2].textures
    for _ = 1, 3 do Style.refreshAll("classic"); Style.refreshAll("preview") end
    test.eq(#rows[2].textures, before, "toggling themes never adds row textures")
    Style.refreshAll("classic")
    test.eq(shownCount(rows[2]), 0, "classic hides every row texture")

    -- Toggle: 36x18 track with knob; exact restore of native check artwork.
    local check = frame({ button = true, check = true, width = 26, height = 26 })
    Style.applyToggle(check)
    test.eq(#check.textures, 0, "classic toggle is untouched")
    Style.refreshAll("preview")
    test.eq(check.width, 36, "toggle track is 36px wide")
    test.eq(check.height, 18, "toggle track is 18px high")
    isColor(check.checked.color, "F5B230", 1, "checked state paints a gold track")
    test.eq(check.checked.layer, "ARTWORK", "gold track sits between the off knob and the on knob")
    test.eq(check.normal.alpha, 0, "native box art is hidden")
    local layers = {}
    for _, t in ipairs(check.textures) do layers[t.layer] = t end
    isColor(layers.BACKGROUND.color, "1C2B47", 1, "toggle track uses the control token")
    isColor(layers.BORDER.color, "9AA7BD", 1, "off knob is muted")
    isColor(layers.OVERLAY.color, "0A0D14", 1, "on knob is near-black on gold")
    test.eq(layers.BORDER.width, 14, "knob is 14px")
    Style.refreshAll("classic")
    test.eq(check.width == 26 and check.height == 26, true, "classic restores the toggle size")
    test.eq(check.checked.file, "Native\\Check", "classic restores the native check texture")
    test.eq(same({ check.checked:GetTexCoord() }, { 0.1, 0.1, 0.1, 0.9, 0.9, 0.1, 0.9, 0.9 }), true,
        "classic restores check texcoords")
    test.eq(same(check.checked.vertex, { 0.2, 1, 0.2, 1 }), true, "classic restores check tint")
    test.eq(check.checked.layer, "OVERLAY", "classic restores the check draw layer")
    test.eq(check.checked.points[1][1], "CENTER", "classic restores the check anchor")
    test.eq(check.normal.alpha, 1, "classic restores native box art")
    test.eq(shownCount(check), 0, "classic hides the track and knobs")

    -- Scroll bar: thin muted thumb, exact restore; unsupported bars are skipped.
    local bar_ = frame({ width = 16, height = 200 })
    local thumb = texture("OVERLAY")
    thumb:SetTexture("Native\\Knob")
    thumb:SetSize(18, 24)
    function bar_:GetThumbTexture() return thumb end
    local up, down = frame({ button = true }), frame({ button = true })
    bar_.ScrollUpButton, bar_.ScrollDownButton = up, down
    local scroll = frame()
    scroll.ScrollBar = bar_
    test.eq(Style.applyScrollBar(frame()), false, "a frame without a thumb texture is left alone")
    test.eq(Style.applyScrollBar(scroll), true, "scroll frames resolve their scroll bar")
    Style.refreshAll("preview")
    isColor(thumb.color, "9AA7BD", 1, "thumb uses muted text colour")
    test.eq(thumb.width, 4, "thumb is 4px wide")
    test.eq(up.alpha, 0, "arrow buttons are hidden in preview")
    local track, thumbHover
    for _, t in ipairs(bar_.textures) do
        if t.layer == "HIGHLIGHT" then thumbHover = t else track = t end
    end
    test.eq(track.width, 4, "scroll track is 4px")
    isColor(thumbHover.color, "BAC6D8", 1, "thumb brightens to dim text on hover")
    test.eq(bar_.width, 16, "scroll bar geometry is not changed")
    Style.refreshAll("classic")
    test.eq(thumb.file, "Native\\Knob", "classic restores the thumb texture")
    test.eq(thumb.width == 18 and thumb.height == 24, true, "classic restores thumb size")
    test.eq(up.alpha == 1 and down.alpha == 1, true, "classic restores arrow buttons")
    test.eq(shownCount(bar_), 0, "classic hides track and hover")

    -- Scroll bars resolve through the global "<name>ScrollBar" convention and
    -- skip bars whose thumb texture is missing.
    local named = frame({ width = 16, height = 100 })
    local namedThumb = texture("OVERLAY")
    namedThumb:SetTexture("Native\\Knob2")
    function named:GetThumbTexture() return namedThumb end
    _G["BGNStyleTestScrollBar"] = named
    local owner = frame()
    function owner:GetName() return "BGNStyleTest" end
    test.eq(Style.applyScrollBar(owner), true, "scroll frames resolve the global named scroll bar")
    local noThumb = frame()
    function noThumb:GetThumbTexture() return nil end
    test.eq(Style.applyScrollBar(noThumb), false, "a scroll bar without a thumb is skipped")
    _G["BGNStyleTestScrollBar"] = nil

    -- Re-registering while preview is live never captures a preview-painted
    -- state: classic still restores the original values.
    Style.refreshAll("preview")
    local again = frame({ backdrop = true })
    Style.applyPanel(again, { header = true })
    Style.applyPanel(again, { header = true })
    Style.applyCard(again)
    Style.refreshAll("preview")
    Style.refreshAll("classic")
    test.eq(same(again.bdColor, { 0.1, 0.2, 0.3, 0.8 }), true, "re-registration keeps the original backdrop fill")
    test.eq(same(again.bdBorder, { 0.5, 0.5, 0.5, 1 }), true, "re-registration keeps the original backdrop edge")
    test.eq(shownCount(again), 0, "re-registered panel hides all preview textures in classic")

    -- A frame registered while preview is already live still restores exactly.
    Style.refreshAll("preview")
    local late = frame({ backdrop = true })
    Style.applyPanel(late)
    test.eq(#late.textures > 0, true, "frames registered under preview paint immediately")
    Style.refreshAll("classic")
    test.eq(same(late.bdColor, { 0.1, 0.2, 0.3, 0.8 }), true, "late registration restores the classic fill")

    -- Hover on a plain accent row paints full gold.
    Style.refreshAll("preview")
    local menuRow = frame()
    Style.applyRow(menuRow, { hover = "accent" })
    Style.setRowHover(menuRow, true)
    local gold
    for _, t in ipairs(menuRow.textures) do
        if t.color and t.color[1] == select(1, hex("F5B230")) and t.shown and t.sub == 2 then gold = t end
    end
    test.eq(gold ~= nil, true, "setRowHover paints a full gold row for accent menus")
    Style.refreshAll("classic")

    -- A frame that cannot be skinned reports false instead of raising.
    local broken = {}
    Style.refreshAll("preview")
    test.eq(Style.applyPanel(broken), false, "an unskinnable frame returns false without raising")
    Style.refreshAll("classic")

    -- Close button re-anchors inside the corner in preview, exact restore in classic.
    local host = frame({ width = 300, height = 200 })
    local edgeClose = frame({ button = true, width = 18, height = 20 })
    edgeClose.parent = host
    function edgeClose:GetParent() return self.parent end
    edgeClose:SetPoint("TOPRIGHT", host, "TOPRIGHT", 5, 5)
    Style.applyCloseButton(edgeClose)
    test.eq(edgeClose.points[1][4], 5, "classic leaves the close anchor alone")
    Style.refreshAll("preview")
    test.eq(same({ edgeClose.points[1][1], edgeClose.points[1][4], edgeClose.points[1][5] },
        { "TOPRIGHT", -4, -4 }), true, "preview anchors the close button at TOPRIGHT -4,-4")
    test.eq(edgeClose.width == 24 and edgeClose.height == 24, true, "preview sizes the close button 24x24")
    Style.refreshAll("classic")
    test.eq(#edgeClose.points == 1 and edgeClose.points[1][2] == host and edgeClose.points[1][4] == 5
        and edgeClose.points[1][5] == 5, true, "classic restores the close anchor exactly")
    test.eq(edgeClose.width == 18 and edgeClose.height == 20, true, "classic restores the close size")

    -- onRefresh listeners run after every refreshAll.
    local seen = {}
    test.eq(Style.onRefresh(function(id) seen[#seen + 1] = id end), true, "onRefresh accepts a listener")
    test.eq(Style.onRefresh("nope"), false, "onRefresh rejects non-functions")
    Style.onRefresh(function() error("listener failure is contained") end)
    Style.refreshAll("preview")
    Style.refreshAll("classic")
    test.eq(table.concat(seen, ","), "preview,classic", "listeners receive the new theme after each refreshAll")

    -- A build that throws partway is not repeated on every refresh.
    local flaky = frame({ backdrop = true })
    local calls = 0
    local realCreate = flaky.CreateTexture
    function flaky:CreateTexture(...)
        calls = calls + 1
        if calls == 3 then error("create failed") end
        return realCreate(self, ...)
    end
    Style.applyCard(flaky)
    Style.refreshAll("preview")
    local afterFirst = calls
    for _ = 1, 5 do Style.refreshAll("preview") end
    test.eq(calls, afterFirst, "a failed build creates no further textures on later refreshes")
    Style.refreshAll("classic")

    local flakyBox = frame()
    local boxCalls = 0
    local boxCreate = flakyBox.CreateTexture
    function flakyBox:CreateTexture(...)
        boxCalls = boxCalls + 1
        if boxCalls == 3 then error("create failed") end
        return boxCreate(self, ...)
    end
    test.eq(Style.applySquareBox(flakyBox, { 0, 0, 0, 1 }, { 1, 1, 1, 1 }), false, "partial square box reports failure")
    local boxAfterFirst = boxCalls
    for _ = 1, 5 do Style.applySquareBox(flakyBox, { 0, 0, 0, 1 }, { 1, 1, 1, 1 }) end
    test.eq(boxCalls, boxAfterFirst, "a failed square box is not rebuilt")

    -- Public token helpers used by migrations.
    local r, g, b, a = Style.rgba("accent", 0.5)
    isColor({ r, g, b, a }, "F5B230", 0.5, "rgba resolves colour tokens")
    test.eq(Style.fontSize("windowTitle"), 18, "fontSize resolves type tokens")
    test.eq(Style.fontSize("unknown"), 13, "unknown type role falls back to body")
    test.eq(Style.space("listRow"), 28, "space resolves spacing tokens")
    test.eq(Style.applyPanel(nil), false, "nil frames are rejected")

    BG = nil
    BIAOGE_TEXT_FONT = nil
end

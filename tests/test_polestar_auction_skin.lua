-- Polestar preview skin for the auction price page, the auction queue and
-- the settlement windows: the new appliers (tint, input, rule) are lazy in
-- classic, paint preview tokens, restore exactly, and build textures once;
-- the three surfaces wire them only through the shared style layer.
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


    local function regions(f, list)
        function f:GetRegions() return unpack(list) end
        for _, r in ipairs(list) do function r:GetObjectType() return "Texture" end end
    end
    local function edit()
        local e = frame({ width = 58, height = 20 })
        e.insets = { 0, 0, 0, 0 }
        function e:SetTextInsets(l, r, t, b) self.insets = { l, r, t, b } end
        function e:GetTextInsets() return unpack(self.insets) end
        local left, mid, right = texture("BACKGROUND"), texture("BACKGROUND"), texture("BACKGROUND")
        left:SetTexture("Native\\Left"); mid:SetTexture("Native\\Mid"); right:SetTexture("Native\\Right")
        e.art = { left, mid, right }
        regions(e, e.art)
        return e
    end

    -- Classic: registering creates nothing and touches nothing.
    local Style = load("classic")
    local CLASSIC_DIVIDER = { 0.141, 0.267, 0.369, 0.55 }
    local host = frame()
    local divider = host:CreateTexture(nil, "BORDER")
    divider:SetColorTexture(unpack(CLASSIC_DIVIDER))
    local thumb = host:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
    thumb:SetVertexColor(0.15, 0.75, 0.95, 0.9)
    local box = edit()
    local header = frame({ width = 300, height = 20 })
    created = 0
    test.eq(Style.applyTint(divider, { color = "white", alpha = 0.10, classic = CLASSIC_DIVIDER }), true, "tint registers in classic")
    test.eq(Style.applyTint(thumb, { color = "textMuted", mode = "vertex" }), true, "vertex tint registers in classic")
    test.eq(Style.applyInput(box), true, "input registers in classic")
    test.eq(Style.applyRule(header), true, "rule registers in classic")
    test.eq(created, 0, "classic creates no textures")
    test.eq(same(divider.color, CLASSIC_DIVIDER), true, "classic divider untouched")
    test.eq(same(thumb.vertex, { 0.15, 0.75, 0.95, 0.9 }), true, "classic thumb untouched")
    test.eq(box.art[1].alpha, 1, "classic input art untouched")
    test.eq(same(box.insets, { 0, 0, 0, 0 }), true, "classic insets untouched")

    -- Preview paints tokens.
    Style.refreshAll("preview")
    isColor(divider.color, "FFFFFF", 0.10, "preview divider is a hairline")
    isColor(thumb.vertex, "9AA7BD", 1, "preview thumb is muted, cyan retired")
    test.eq(box.art[1].alpha + box.art[2].alpha + box.art[3].alpha, 0, "preview hides template input art")
    test.eq(box.insets[1] >= 4 and box.insets[2] >= 4, true, "preview input text clears the hairline")
    test.eq(shownCount(box) >= 5, true, "preview input has ground and four hairlines")
    test.eq(shownCount(header), 1, "preview rule shows one hairline")
    isColor(header.textures[1].color, "FFFFFF", 0.10, "rule is a 10% hairline")
    local built = created

    -- Back to classic restores exactly.
    Style.refreshAll("classic")
    test.eq(same(divider.color, CLASSIC_DIVIDER), true, "divider restored exactly")
    test.eq(same(thumb.vertex, { 0.15, 0.75, 0.95, 0.9 }), true, "thumb restored exactly")
    test.eq(box.art[1].alpha + box.art[2].alpha + box.art[3].alpha, 3, "input art restored")
    test.eq(same(box.insets, { 0, 0, 0, 0 }), true, "insets restored")
    test.eq(shownCount(box), 0, "input preview art hidden")
    test.eq(shownCount(header), 0, "rule hidden")

    -- Repeated switches never build more.
    for _ = 1, 3 do Style.refreshAll("preview"); Style.refreshAll("classic") end
    test.eq(created, built, "repeated switches create no textures")
    Style.refreshAll("preview")
    test.eq(box.art[1].alpha, 0, "input cover list is stable across switches")
    Style.refreshAll("classic")

    -- Ink restyles runtime text without ever restoring stale text.
    local hint = fontString()
    hint:SetText("first")
    test.eq(Style.applyInk(hint, { role = "caption", color = "textDim" }), true, "ink registers")
    Style.refreshAll("preview")
    isColor(hint.color, "BAC6D8", nil, "ink paints secondary text")
    hint:SetText("second")
    Style.refreshAll("classic")
    test.eq(hint.text, "second", "ink never restores stale text")
    test.eq(same(hint.color, { 1, 0.82, 0, 1 }), true, "ink restores classic colour")
    test.eq(hint.font[2], 11, "ink restores classic size")

    -- Selected state for button groups (settlement filters, leader tabs).
    local function plainButton()
        local b = frame({ button = true })
        b.bg = texture("BACKGROUND")
        return b
    end
    local group = { all = plainButton(), pending = plainButton(), complete = plainButton() }
    Style.refreshAll("classic")
    test.eq(Style.paintSelected(group, "pending", 1), false, "paintSelected does nothing in classic")
    test.eq(group.pending.bg.color, nil, "classic buttons keep their own paint")
    Style.refreshAll("preview")
    test.eq(Style.paintSelected(group, "pending", 1), true, "paintSelected paints in preview")
    test.eq(group.pending._BGNextVisualState, "selected", "chosen button is selected")
    test.eq(group.all._BGNextVisualState, "normal", "other buttons are normal")
    Style.paintSelected(group, "complete", 1)
    test.eq(group.pending._BGNextVisualState, "normal", "previous choice is released")
    test.eq(group.complete._BGNextVisualState, "selected", "new choice is selected")
    test.eq(Style.paintSelected(nil, "x"), false, "paintSelected refuses nil")
    Style.refreshAll("classic")

    -- Row hover survives the pointer moving onto an inner button.
    local function hoverRow()
        local row = frame({ button = true })
        row.hooks, row.locks, row.over = {}, 0, false
        function row:HookScript(name, fn) self.hooks[name] = fn end
        function row:IsMouseOver() return self.over end
        function row:LockHighlight() self.locked = true; self.locks = self.locks + 1 end
        function row:UnlockHighlight() self.locked = false end
        return row
    end
    local function innerButton()
        local b = frame({ button = true })
        b.hooks = {}
        function b:HookScript(name, fn) self.hooks[name] = fn end
        return b
    end
    local row, minus, plus = hoverRow(), innerButton(), innerButton()
    test.eq(Style.keepRowHover(row, { minus, plus }), true, "keepRowHover hooks the row and its buttons")
    minus.hooks.OnEnter(minus)
    row.over = true
    row.hooks.OnLeave(row)
    test.eq(row.locked or false, false, "classic never locks the row highlight")
    Style.refreshAll("preview")
    row.over = true
    minus.hooks.OnEnter(minus)
    test.eq(row.locked, true, "pointer on an inner button keeps the row lit")
    row.hooks.OnLeave(row)
    test.eq(row.locked, true, "row leave onto a button keeps the row lit")
    row.over = false
    minus.hooks.OnLeave(minus)
    test.eq(row.locked, false, "pointer leaving the row releases it")
    row.over = true
    plus.hooks.OnEnter(plus)
    Style.refreshAll("classic")
    row.over = false
    plus.hooks.OnLeave(plus)
    test.eq(row.locked, false, "switching back to classic releases a held highlight")
    test.eq(Style.keepRowHover(nil, {}), false, "keepRowHover refuses nil")

    -- Row cover hides a native highlight in preview and restores it.
    local native = frame({ button = true })
    test.eq(Style.applyRow(native, { cover = { native.highlight } }), true, "row with cover registers")
    test.eq(native.highlight.alpha, 1, "classic keeps the native highlight")
    Style.refreshAll("preview")
    test.eq(native.highlight.alpha, 0, "preview hides the native highlight")
    Style.refreshAll("classic")
    test.eq(native.highlight.alpha, 1, "classic restores the native highlight")

    -- Non-frames are refused.
    test.eq(Style.applyTint(nil, {}), false, "tint refuses nil")
    test.eq(Style.applyInput(nil), false, "input refuses nil")

    -- Wiring: each surface uses the shared layer and paints nothing itself.
    local function source(path)
        local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
    end
    local function wires(label, path, needles)
        local text = source(path)
        for _, needle in ipairs(needles) do
            test.eq(text:find(needle, 1, true) ~= nil, true, label .. " wires " .. needle)
        end
        test.eq(text:find("SetColorTexture%(M%.rgba") == nil, true, label .. " paints only through UIStyle")
    end
    wires("price page", "Core/BGNext/AuctionPriceUI.lua", { "applyInput(row.edit, { lite = true })", "applyInput(basePriceEdit)",
        "applyInput(searchBox)", "applyTint(main.columnDivider", "applyTint(sliderThumb", "applyRow(row)",
        "setRowHover(self, true)", "applyPanel(main.itemScroll", "applyPanel(main.bossScroll",
        "applyInk(main.description" })
    wires("queue", "Core/BGNext/AuctionQueueRuntime.lua", { "applyInput(frame.input)", "applyRow(row)", "applyPanel(row, { surface = \"panel\", alpha = 1, lite = true })",
        "keepRowHover(row" })
    wires("settlement", "Core/BGNext/CurrentSettlementUI.lua", { "applyRule(header)", "applyTint(row.stripe",
        "applyLabel(scopeText", "applyLabel(hint",
        "paintSelected(win.filterButtons" })
end

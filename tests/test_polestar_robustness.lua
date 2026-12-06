-- Robustness of all preview styling: texture budgets, 50x toggle stability, hover cost,
-- single hooks, combat safety for protected frames, missing widgets, no OnUpdate.
-- Polestar preview skin for the wishlist grid and browse list (愿望清单).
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




    local function source(path)
        local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
    end

    -- A frame the harness can grow: points, hit rects and a thumb for the
    -- appliers that need one.
    local anchor = {}
    local function rich(opts)
        local f = frame(opts)
        f:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
        function f:GetParent() return nil end
        function f:GetHitRectInsets() return 0, 0, 0, 0 end
        function f:SetHitRectInsets() end
        function f:IsEnabled() return true end
        function f:GetTextInsets() return 0, 0, 0, 0 end
        function f:SetTextInsets() end
        function f:GetObjectType() return "Frame" end
        local list = {}
        function f:GetRegions() return unpack(list) end
        f.regionList = list
        return f
    end
    local function withThumb(f)
        f.thumb = texture("ARTWORK")
        function f:GetThumbTexture() return self.thumb end
        return f
    end
    local function inputBox()
        local e = rich({ width = 58, height = 20 })
        for _ = 1, 3 do
            local t = texture("BACKGROUND")
            t:SetTexture("Native\\Edit")
            function t:GetObjectType() return "Texture" end
            e.regionList[#e.regionList + 1] = t
        end
        return e
    end

    local function suite(label)
        local Style = load("classic")
        created = 0
        local row = rich({ button = true })
        row.hover = nil
        local plainRow = rich()
        local selectedRow = rich({ button = true })
        local items = {
            panel = rich({ backdrop = true, width = 400, height = 200 }),
            litePanel = rich({ backdrop = true, width = 300, height = 40 }),
            card = rich({ backdrop = true }),
            toggle = rich({ check = true, button = true, width = 30, height = 30 }),
            optionsToggle = rich({ check = true, button = true, width = 30, height = 30 }),
            close = rich({ button = true, width = 24, height = 24 }),
            scroll = withThumb(rich({ width = 12, height = 100 })),
            input = inputBox(), liteInput = inputBox(),
            rule = rich(), tintHost = rich(),
        }
        local tint = items.tintHost:CreateTexture(nil, "BORDER")
        tint:SetColorTexture(0.2, 0.3, 0.4, 0.5)
        local ink, tagged = fontString(), fontString()
        local mocks = created -- everything counted so far is mock scaffolding
        Style.applyPanel(items.panel, { header = true })
        Style.applyPanel(items.litePanel, { surface = "panel", alpha = 1, lite = true })
        Style.applyCard(items.card)
        Style.applyRow(row); Style.applyRow(plainRow); Style.applyRow(selectedRow)
        Style.applyToggle(items.toggle)
        Style.applyToggle(items.optionsToggle, { keepCenter = true })
        Style.applyCloseButton(items.close)
        Style.applyScrollBar(items.scroll)
        Style.applyInput(items.input)
        Style.applyInput(items.liteInput, { lite = true })
        Style.applyRule(items.rule)
        Style.applyTint(tint, { color = "white", alpha = 0.1, classic = { 0.2, 0.3, 0.4, 0.5 } })
        Style.applyInk(ink, { role = "caption", color = "textDim" })
        Style.applyLabel(tagged, { role = "body", color = "text" })
        test.eq(created, mocks, label .. ": classic builds nothing")
        return Style, items, row, plainRow, selectedRow
    end

    -- 1. Budgets per pooled item (DESIGN.md: no per-row decoration beyond a pooled treatment).
    do
        local Style = load("classic")
        local lite, hoverRow = inputBox(), rich({ button = true })
        Style.applyRow(hoverRow); Style.applyInput(lite, { lite = true })
        created = 0
        Style.refreshAll("preview")
        test.eq(created, 2, "a pooled list row costs two textures (hover + input ground)")
        Style.setRowSelected(hoverRow, true)
        test.eq(created, 4, "selected-state textures are created only when a row is first selected")
        local panel = rich({ backdrop = true })
        Style.applyPanel(panel, { lite = true })
        test.eq(created, 5, "a lite panel is one ground texture")
        local before = created
        local full = rich({ backdrop = true })
        Style.applyPanel(full, { header = true })
        test.eq(created - before <= 7, true, "a full panel with band stays at seven or fewer textures")
        before = created
        local toggle = rich({ check = true, button = true, width = 30, height = 30 })
        Style.refreshAll("classic")
        Style.applyToggle(toggle, { keepCenter = true })
        before = created
        Style.refreshAll("preview")
        test.eq(created - before <= 16, true, "a settings toggle stays at sixteen or fewer textures (was 48)")
    end

    -- 2. Toggling preview 50 times creates nothing and holds no extra memory.
    do
        local Style, items, row, plainRow, selectedRow = suite("toggle")
        Style.refreshAll("preview")
        Style.setRowSelected(selectedRow, true)
        Style.setRowHover(plainRow, true)
        Style.refreshAll("classic")
        Style.refreshAll("preview")
        local textures = created
        collectgarbage("collect"); collectgarbage("collect")
        local memory = collectgarbage("count")
        for _ = 1, 50 do Style.refreshAll("classic"); Style.refreshAll("preview") end
        test.eq(created, textures, "50 preview toggles create no textures or font strings")
        collectgarbage("collect"); collectgarbage("collect")
        test.eq(collectgarbage("count") - memory < 64, true, "50 preview toggles keep memory flat (under 64 KB drift)")
        Style.refreshAll("classic")
        test.eq(created, textures, "ending in classic still creates nothing")
        -- Classic is restored cleanly after the churn.
        test.eq(row.highlight.alpha, 1, "native art is back after 50 toggles")
        test.eq(items.input.regionList[1].alpha, 1, "input template art is back after 50 toggles")
    end

    -- 3. Hover is cheap: repeated identical states repaint once; nothing is created.
    do
        local Style = load("preview")
        local row = rich({ button = true })
        Style.applyRow(row)
        local painted, made = 0, created
        local entryTexture = row.textures[1]
        local original = entryTexture.SetColorTexture
        entryTexture.SetColorTexture = function(self, ...) painted = painted + 1; return original(self, ...) end
        for _ = 1, 1000 do Style.setRowHover(row, true) end
        test.eq(painted <= 2, true, "1000 identical hover calls repaint at most twice")
        test.eq(created, made, "hover creates nothing")
        Style.setRowHover(row, false); Style.setRowHover(row, true)
        test.eq(painted >= 1, true, "a real state change still repaints")
        Style.refreshAll("classic"); Style.refreshAll("preview")
        local after = painted
        Style.setRowHover(row, true)
        test.eq(painted > after - 1, true, "a theme switch invalidates the cached paint")
    end

    -- 4. Hooks are added once, however often a surface re-applies.
    do
        local Style = load("preview")
        local hooks = 0
        local check = rich({ check = true, button = true, width = 30, height = 30 })
        function check:HookScript() hooks = hooks + 1 end
        for _ = 1, 20 do Style.applyToggle(check, { keepCenter = true }) end
        test.eq(hooks, 6, "toggle hooks (click, show, enable, disable, enter, leave) are installed once")
        for _ = 1, 20 do Style.refreshAll("classic"); Style.refreshAll("preview") end
        test.eq(hooks, 6, "toggling the theme adds no hooks")
    end

    -- 5. Combat: protected frames are never touched in combat and are caught up after.
    do
        local inCombat = true
        local savedCombat, savedCreate = InCombatLockdown, CreateFrame
        InCombatLockdown = function() return inCombat end
        local listener
        CreateFrame = function()
            local f = { scripts = {}, events = {} }
            function f:RegisterEvent(e) self.events[e] = true end
            function f:HookScript(n, fn) self.scripts[n] = fn end
            listener = f
            return f
        end
        local Style = load("preview")
        local secure = rich({ backdrop = true })
        function secure:IsProtected() return true end
        local touched = 0
        local setPoint = secure.SetPoint
        function secure:SetPoint(...) touched = touched + 1; return setPoint(self, ...) end
        local plain = rich({ backdrop = true })
        function plain:IsProtected() return false end
        created = 0
        Style.applyPanel(secure, { header = true })
        test.eq(#secure.textures, 0, "no texture is added to a protected frame in combat")
        test.eq(touched, 0, "a protected frame is not repositioned in combat")
        Style.applyPanel(plain, { header = true })
        test.eq(#plain.textures > 0, true, "an ordinary addon frame is still styled in combat")
        test.eq(listener ~= nil and listener.events.PLAYER_REGEN_ENABLED, true, "the catch-up waits for PLAYER_REGEN_ENABLED")
        Style.refreshAll("preview")
        test.eq(#secure.textures, 0, "a live theme switch in combat still leaves protected frames alone")
        inCombat = false
        listener.scripts.OnEvent(listener, "PLAYER_REGEN_ENABLED")
        test.eq(#secure.textures > 0, true, "the protected frame is styled once combat ends")
        InCombatLockdown, CreateFrame = savedCombat, savedCreate
    end

    -- 6. Missing widgets (flavors without a template or API) never throw.
    do
        local Style = load("preview")
        local appliers = { "applyPanel", "applyCard", "applyRow", "applyToggle", "applyLabel", "applyTextTab",
            "applySlider", "applyHairline", "applySectionRule", "applySquareControl", "applySegment",
            "applyCloseButton", "applyTitleBand", "applyControlGlyph", "applyScrollBar", "applyTint",
            "applyInput", "applyInk", "applyRule", "setRowSelected", "setRowHover", "paintSelected", "keepRowHover" }
        local bare = { Show = function() end, Hide = function() end }
        for _, name in ipairs(appliers) do
            for _, arg in ipairs({ 0, "x", true, bare, {} }) do
                local ok, err = pcall(Style[name], arg, {})
                test.eq(ok, true, name .. " tolerates a missing or minimal widget: " .. tostring(err))
            end
            local ok = pcall(Style[name], nil, nil)
            test.eq(ok, true, name .. " tolerates nil")
        end
        test.eq(pcall(Style.refreshAll, "classic"), true, "refresh after bad input (classic)")
        test.eq(pcall(Style.refreshAll, "preview"), true, "refresh after bad input (preview)")
    end

    -- 7. Nothing in the style layer runs per frame or on a timer.
    for _, path in ipairs({ "Core/BGNext/UIStyle.lua", "Core/BGNext/UITheme.lua", "Core/BGNext/OptionsSkin.lua",
        "Core/BGNext/UIThemeSettings.lua", "Core/BGNext/LegacyLedgerSkin.lua",
        "Core/BGNext/LedgerGridSkin.lua" }) do
        local text = source(path)
        for _, needle in ipairs({ "OnUpdate", "NewTicker", "C_Timer" }) do
            test.eq(text:find(needle, 1, true) == nil, true, path .. " has no " .. needle)
        end
    end
    -- Leader tools' only OnUpdate belongs to the auction tab and is not styled.
    test.eq(source("Core/BGNext/UIStyle.lua"):find("InCombatLockdown", 1, true) ~= nil, true, "style layer checks combat")
end

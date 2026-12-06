-- The style layer on a minimal fake client that exposes only older, Classic Era-era
-- widget APIs: no colour-object SetGradient, no CreateColor, no C_* namespaces, no
-- Line widgets, no IsMouseOver / GetGradient / CanWordWrap / GetClassColor. Preview is
-- toggled 20 times: nothing may raise (including errors the layer swallows with pcall)
-- and no frame, texture or font string may be created after the first cycle.
return function(test)
    local counts = { frames = 0, textures = 0, fonts = 0 }
    local anchor = {}

    local function region(kind)
        local r = { kind = kind, shown = true, alpha = 1, points = {} }
        function r:Show() self.shown = true end
        function r:Hide() self.shown = false end
        function r:IsShown() return self.shown end
        function r:IsVisible() return self.shown end
        function r:SetShown(v) self.shown = v and true or false end
        function r:SetAlpha(a) self.alpha = a end
        function r:GetAlpha() return self.alpha end
        function r:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function r:SetAllPoints(target) self.points = { { "TOPLEFT", target or anchor } } end
        function r:ClearAllPoints() self.points = {} end
        function r:GetNumPoints() return #self.points end
        function r:GetPoint(i) local p = self.points[i or 1]; if p then return unpack(p) end end
        function r:SetWidth(w) self.width = w end
        function r:SetHeight(h) self.height = h end
        function r:SetSize(w, h) self.width, self.height = w, h end
        function r:GetWidth() return self.width or 0 end
        function r:GetHeight() return self.height or 0 end
        function r:GetParent() return nil end
        function r:GetName() return nil end
        return r
    end

    local function texture(layer, sub)
        counts.textures = counts.textures + 1
        local t = region("texture")
        t.layer, t.sub = layer, sub
        function t:GetObjectType() return "Texture" end
        function t:SetColorTexture(r, g, b, a) self.color = { r, g, b, a }; self.file = nil end
        function t:SetTexture(file) self.file = file; self.color = nil end
        function t:GetTexture() return self.file end
        function t:SetTexCoord(...) self.coords = { ... } end
        function t:GetTexCoord() return unpack(self.coords or { 0, 0, 0, 1, 1, 0, 1, 1 }) end
        function t:SetVertexColor(...) self.vertex = { ... } end
        function t:GetVertexColor() return unpack(self.vertex or { 1, 1, 1, 1 }) end
        function t:SetDrawLayer(l, s) self.layer, self.sub = l, s end
        function t:GetDrawLayer() return self.layer, self.sub end
        function t:SetBlendMode() end
        -- Older gradient signature only.
        function t:SetGradientAlpha(orientation, ...)
            if select("#", ...) ~= 8 then error("bad argument: eight numbers expected") end
            self.gradient = { ... }
        end
        return t
    end

    local function fontString()
        counts.fonts = counts.fonts + 1
        local fs = region("font")
        fs.font = { "Fonts\\CLASSIC.TTF", 11, "OUTLINE" }
        fs.color = { 1, 0.82, 0, 1 }
        function fs:GetObjectType() return "FontString" end
        function fs:SetFont(path, size, flags) self.font = { path, size, flags } end
        function fs:GetFont() return unpack(self.font) end
        function fs:SetText(text) self.text = text end
        function fs:GetText() return self.text end
        function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
        function fs:GetTextColor() return unpack(self.color) end
        function fs:SetJustifyH() end
        function fs:SetWordWrap() end
        function fs:GetStringWidth() return 40 end
        return fs
    end

    local function frame(opts)
        opts = opts or {}
        counts.frames = counts.frames + 1
        local f = region("frame")
        f.width, f.height = opts.width or 200, opts.height or 100
        f.textures, f.fonts, f.list = {}, {}, {}
        f:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
        function f:GetObjectType() return opts.type or "Frame" end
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
        function f:GetRegions() return unpack(self.list) end
        function f:GetChildren() return end
        function f:HookScript(name, fn) self.hooks = self.hooks or {}; self.hooks[name] = (self.hooks[name] or 0) + 1 end
        function f:SetScript() end
        function f:RegisterEvent() end
        function f:IsProtected() return false end
        function f:IsEnabled() return true end
        function f:SetEnabled() end
        function f:GetHitRectInsets() return 0, 0, 0, 0 end
        function f:SetHitRectInsets() end
        function f:GetTextInsets() return 0, 0, 0, 0 end
        function f:SetTextInsets() end
        function f:LockHighlight() end
        function f:UnlockHighlight() end
        if opts.backdrop then
            f.bdColor = { 0.1, 0.2, 0.3, 0.8 }
            f.bdBorder = { 0.5, 0.5, 0.5, 1 }
            function f:SetBackdrop() end
            function f:GetBackdropColor() return unpack(self.bdColor) end
            function f:SetBackdropColor(r, g, b, a) self.bdColor = { r, g, b, a } end
            function f:GetBackdropBorderColor() return unpack(self.bdBorder) end
            function f:SetBackdropBorderColor(r, g, b, a) self.bdBorder = { r, g, b, a } end
        end
        if opts.button then
            f.normal, f.pushed, f.highlight, f.disabled =
                texture("ARTWORK"), texture("ARTWORK"), texture("HIGHLIGHT"), texture("ARTWORK")
            f.normal:SetTexture("Native\\Normal")
            f.label = fontString()
            function f:GetNormalTexture() return self.normal end
            function f:GetPushedTexture() return self.pushed end
            function f:GetHighlightTexture() return self.highlight end
            function f:GetDisabledTexture() return self.disabled end
            function f:SetHighlightTexture() end
            function f:GetFontString() return self.label end
            function f:SetText(text) self.label:SetText(text) end
            function f:GetText() return self.label:GetText() end
        end
        if opts.check then
            f.checked = texture("OVERLAY", 0)
            f.checked:SetTexture("Native\\Check")
            f.disabledChecked = texture("OVERLAY", 0)
            function f:GetCheckedTexture() return self.checked end
            function f:GetDisabledCheckedTexture() return self.disabledChecked end
            function f:GetChecked() return true end
        end
        if opts.thumb then
            f.thumb = texture("ARTWORK")
            function f:GetThumbTexture() return self.thumb end
        end
        if opts.edit then
            for _ = 1, 3 do
                local t = texture("BACKGROUND")
                t:SetTexture("Native\\Edit")
                f.list[#f.list + 1] = t
            end
        end
        return f
    end

    local function hex(h)
        return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
    end

    -- Installs the fake client, runs fn, restores every global it touched.
    local function withEraClient(fn)
        local names = { "CreateFrame", "CreateColor", "GetClassColor", "UnitClass", "InCombatLockdown",
            "hooksecurefunc", "C_Timer", "C_Item", "C_Container", "C_Spell", "C_TooltipInfo", "C_CurrencyInfo",
            "BIAOGE_TEXT_FONT", "pcall", "BG", "BiaoGe" }
        local saved = {}
        for _, name in ipairs(names) do saved[name] = _G[name] end
        local swallowed = {}
        local realPcall = pcall
        CreateFrame = function() return frame({ backdrop = true }) end
        CreateColor, GetClassColor, C_Timer, C_Item, C_Container, C_Spell, C_TooltipInfo, C_CurrencyInfo = nil
        UnitClass = function() return "Warrior", "WARRIOR" end
        InCombatLockdown = function() return false end
        hooksecurefunc = function() end
        BIAOGE_TEXT_FONT = "Fonts\\BGNEXT.TTF"
        -- Errors the layer would otherwise swallow with its own pcall are recorded; the
        -- mock's deliberate "bad argument" signature errors are expected and ignored.
        pcall = function(f, ...)
            local results = { realPcall(f, ...) }
            if not results[1] and type(results[2]) == "string" and not results[2]:find("bad argument", 1, true)
                and results[2]:find("attempt to", 1, true) then
                swallowed[#swallowed + 1] = results[2]
            end
            return unpack(results)
        end
        local ok, err = realPcall(fn, swallowed)
        for _, name in ipairs(names) do _G[name] = saved[name] end
        if not ok then error(err, 0) end
    end

    withEraClient(function(swallowed)
        BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } } }
        BiaoGe = { BGNext = BG.BGNext.DB, options = { alpha = 0.5 } }
        BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
        local Style = dofile("Core/BGNext/UIStyle.lua")
        BG.BGNext.UIStyle = Style
        local Ledger = dofile("Core/BGNext/LegacyLedgerSkin.lua")

        local panel = frame({ backdrop = true, width = 400, height = 200 })
        local card = frame({ backdrop = true })
        local lite = frame({ backdrop = true, width = 300, height = 40 })
        local row = frame({ button = true })
        local plainRow = frame()
        local selectedRow = frame({ button = true })
        local toggle = frame({ check = true, button = true, width = 30, height = 30 })
        local optionsToggle = frame({ check = true, button = true, width = 30, height = 30 })
        local close = frame({ button = true, width = 24, height = 24 })
        local scroll = frame({ thumb = true, width = 12, height = 100 })
        local input, liteInput = frame({ edit = true, width = 58, height = 20 }), frame({ edit = true, width = 58, height = 20 })
        local rule, tintHost = frame(), frame()
        local tint = tintHost:CreateTexture(nil, "BORDER")
        tint:SetColorTexture(0.2, 0.3, 0.4, 0.5)
        local ink, label = fontString(), fontString()
        local tab = frame({ button = true })
        local button = frame({ backdrop = true, button = true })
        button.bg = button:CreateTexture(nil, "BACKGROUND")
        button.bg:SetGradientAlpha("VERTICAL", 0, 0, 0, 0.7, 0.3, 0.3, 0.3, 0.7)
        local band = frame({ backdrop = true })
        band.titleBg = band:CreateTexture(nil, "BACKGROUND")
        band.titleBg:SetGradientAlpha("VERTICAL", 0.3, 0.6, 0.9, 0.2, 0.3, 0.6, 0.9, 0)
        band.titleText = band:CreateFontString()
        band.closeButton = frame({ button = true, width = 24, height = 24 })
        BG.optionsBackground = frame({ backdrop = true })

        local function applyAll()
            Style.applyPanel(panel, { header = true })
            Style.applyPanel(lite, { surface = "panel", alpha = 1, lite = true })
            Style.applyCard(card)
            Style.applyRow(row); Style.applyRow(plainRow); Style.applyRow(selectedRow)
            Style.setRowSelected(selectedRow, true)
            Style.keepRowHover(row, { close })
            Style.applyToggle(toggle)
            Style.applyToggle(optionsToggle, { keepCenter = true })
            Style.applyCloseButton(close)
            Style.applyScrollBar(scroll)
            Style.applyInput(input)
            Style.applyInput(liteInput, { lite = true })
            Style.applyRule(rule)
            Style.applyTint(tint, { color = "white", alpha = 0.1, classic = { 0.2, 0.3, 0.4, 0.5 } })
            Style.applyInk(ink, { role = "caption", color = "textDim" })
            Style.applyLabel(label, { role = "body", color = "text" })
            Style.applyTextTab(tab)
            Style.registerButton(button)
            Style.applyTitleBand(band, { titleBg = band.titleBg, title = band.titleText, closeButton = band.closeButton })
        end

        applyAll()
        local classicBaseline = { counts.frames, counts.textures, counts.fonts }
        local setUp = {}
        for k, v in pairs(counts) do setUp[k] = v end

        -- Toggling before anything was ever shown in preview creates nothing in classic.
        Style.refreshAll("classic")
        test.eq(counts.textures, setUp.textures, "era client: classic refresh builds no textures")

        local function snapshot() return { counts.frames, counts.textures, counts.fonts } end
        local function same(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end

        local okPreview, errPreview = pcall(Style.refreshAll, "preview")
        test.eq(okPreview, true, "era client: first preview pass does not raise: " .. tostring(errPreview))
        Style.setButtonState(button, "hover", 0.5)
        Style.setButtonState(button, "normal", 0.5)
        Style.refreshAll("classic")
        local warm = snapshot()
        test.eq(warm[3] - classicBaseline[3] <= 4, true, "era client: the first preview pass adds only the close glyphs")

        for cycle = 1, 20 do
            local okOn, errOn = pcall(Style.refreshAll, "preview")
            local okOff, errOff = pcall(Style.refreshAll, "classic")
            Style.setButtonState(button, "hover", 0.5)
            Style.setButtonState(button, "normal", 0.5)
            if not (okOn and okOff) then
                test.eq(false, true, "era client: toggle " .. cycle .. " raised: " .. tostring(errOn or errOff))
                break
            end
        end
        test.eq(same(snapshot(), warm), true, "era client: 20 toggles add no frames, textures or font strings")
        test.eq(counts.frames, setUp.frames, "era client: no frames are created by styling")

        -- The final state after toggling is the classic one again (colours restored).
        test.eq(math.abs(panel.bdColor[1] - 0.1) < 1e-6 and math.abs(panel.bdColor[4] - 0.8) < 1e-6, true,
            "era client: panel backdrop returns to its classic fill")
        test.eq(button.bg.gradient ~= nil, true, "era client: classic button gradient is restored through SetGradientAlpha")
        test.eq(band.titleBg.gradient ~= nil, true, "era client: classic title band gradient is restored through SetGradientAlpha")

        -- Preview painted the layer when on: ground textures use solid colours.
        Style.refreshAll("preview")
        local painted = 0
        for _, t in ipairs(panel.textures) do if t.color then painted = painted + 1 end end
        test.eq(painted > 0, true, "era client: preview paints the panel with solid colours")
        Style.refreshAll("classic")

        -- Options skin and a late registry on the same fake client.
        local Options = dofile("Core/BGNext/OptionsSkin.lua")
        BG.optionsBackground.GetParent = function() return frame() end
        test.eq(pcall(Options.skinPass), true, "era client: options skin pass does not raise")
        test.eq(pcall(Ledger.apply, "preview", {}), true, "era client: ledger apply with no registry does not raise")

        if #swallowed > 0 then
            test.eq(swallowed[1], "", "era client: no error was swallowed inside the style layer (" .. #swallowed .. ")")
        else
            test.eq(#swallowed, 0, "era client: no error was swallowed inside the style layer")
        end
    end)
end

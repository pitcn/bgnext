-- Polestar preview skin for the equipment filter (装备筛选): shared appliers only, classic untouched.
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
        function t:SetDesaturated(value) self.desaturated = value end
        function t:GetDesaturated() return self.desaturated or false end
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
        f.scripts = {}
        function f:SetScript(name, fn) self.scripts[name] = fn end
        function f:RegisterForClicks(...) self.clicks = { ... } end
        function f:SetHighlightTexture() end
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
    local function wires(label, path, needles)
        local text = source(path)
        for _, needle in ipairs(needles) do
            test.eq(text:find(needle, 1, true) ~= nil, true, label .. " wires " .. needle)
        end
        test.eq(text:find("SetColorTexture%(M%.rgba") == nil, true, label .. " paints only through UIStyle")
    end
    local function absent(label, path, needles)
        local text = source(path)
        for _, needle in ipairs(needles) do
            test.eq(text:find(needle, 1, true) == nil, true, label .. " does not use " .. needle)
        end
    end

    -- Section titles are recoloured by the surface on every rebuild; the skin
    -- re-applies on top and classic restores the first capture.
    local Style = load("classic")
    local title = fontString()
    title.color = { 0, 1, 1, 1 }
    Style.applyInk(title, { role = "heading", color = "text" })
    Style.refreshAll("preview")
    isColor(title.color, "F2F6FB", nil, "section title is primary text in preview")
    title:SetTextColor(0.2, 0.65, 1)
    Style.applyInk(title, { role = "heading", color = "text" })
    isColor(title.color, "F2F6FB", nil, "re-applied after the surface repaints it")
    Style.refreshAll("classic")
    test.eq(same(title.color, { 0, 1, 1, 1 }), true, "classic restores the first captured colour")

    local status = fontString()
    status:SetFont("Fonts\\CLASSIC.TTF", 16, "OUTLINE")
    status:SetTextColor(1, 0, 0, 1)
    Style.applyInk(status, { role = "sectionTitle", color = false, plain = true })
    Style.refreshAll("preview")
    test.eq(same(status.color, { 1, 0, 0, 1 }), true, "font-only ink preserves the business status colour")
    status:SetTextColor(0, 1, 0, 1)
    Style.applyInk(status, { role = "sectionTitle", color = false, plain = true })
    Style.refreshAll("preview")
    test.eq(same(status.color, { 0, 1, 0, 1 }), true, "live status survives preview repaint")
    Style.refreshAll("classic")
    test.eq(same(status.color, { 0, 1, 0, 1 }), true, "classic keeps the latest business status")
    test.eq(status.font[2], 16, "classic restores the original status size")
    test.eq(status.font[3], "OUTLINE", "classic restores the original status outline")

    -- Exercise the actual UI refresh path, with no global Style to hide scope bugs.
    local oldCreate, oldHook, oldStyle, oldClass = CreateFrame, hooksecurefunc, _G.Style, UnitClass
    local ok, err = pcall(function()
        _G.Style = nil
        CreateFrame = function() return frame() end
        hooksecurefunc = function(object, method, callback)
            local original = object[method]
            object[method] = function(self, ...)
                original(self, ...)
                callback(self, ...)
            end
        end
        UnitClass = function() return "Warrior", "WARRIOR" end
        for _, palette in ipairs({ "black", "blue" }) do
            Style = load("classic")
            BG.BGNext.UITheme.setPalette(palette)
            BG.realmID, BG.playerName = 1, "Test-Realm"
            local current = { enabled = true, selectionMode = "follow-spec", selectedId = "one",
                order = { "one" }, profiles = { one = { id = "one", name = "Test", icon = 134400 } } }
            BG.BGNext.DB.equipmentFilters = { [1] = { [BG.playerName] = current } }
            BG.BGNext.EquipmentFilter = {
                setEnabled = function(s, value) s.enabled = value end,
                selectProfile = function(s, id) s.selectedId = id; s.selectionMode = "manual"; s.enabled = true end,
            }
            local specIcon
            BG.BGNext.SpecializationAdapter = {
                detect = function() return "test" end,
                resolve = function() if specIcon then return { specKey = "one", icon = specIcon } end end,
            }
            BG.BGNext.EquipmentFilterSpecializations = { getDefault = function() return { builtInKey = "one" } end }
            BG.EquipmentFilterShortcutFrame = frame()
            BG.EquipmentFilterShortcutFrame.buttons = {}
            BG.FilterClassItemMainFrame = { ProfileRow = frame() }
            BG.FilterClassItemMainFrame.ProfileRow.buttons = {}
            local ui = assert(loadfile("Core/BGNext/EquipmentFilterUI.lua"))("BGNext", {
                L = setmetatable({}, { __index = function(_, key) return key end }), LibBG = {},
            })
            ui.refreshSpecialization()
            local row = BG.EquipmentFilterShortcutFrame
            test.eq(row.buttons[1].selected.width, 40, "classic selection keeps native 40px halo")
            local click = row.buttons[1].scripts.OnClick
            Style.refreshAll("preview")
            test.eq(row.buttons[1].selected.width, 29, "preview profile selection uses a visible 29px frame")
            test.eq(row.disableButton.selected.width, 29, "preview bypass selection uses the same frame")
            isColor(row.buttons[1].selected.color, BG.BGNext.UITheme.tokens.preview.colors.accent, 1,
                "selection follows the active palette")
            test.eq(row.buttons[1].width, 25, "selection styling keeps the button hit area")
            test.eq(row.buttons[1].scripts.OnClick, click, "selection styling preserves click handlers")
            isColor(row.followButton.icon.vertex, BG.BGNext.UITheme.tokens.preview.colors.textMuted, 1,
                "unknown specialization is muted")
            specIcon = "Interface/Icons/Ability_Warrior_BattleShout"
            ui.refreshSpecialization()
            test.eq(same(row.followButton.icon.vertex, { 1, 1, 1, 1 }), true, "real specialization keeps its colour")
            current.enabled = false
            ui.refreshSpecialization()
            test.eq(row.disableButton.selected.shown, true, "bypass selection stays visible")
            test.eq(row.buttons[1].selected.shown, false, "inactive profile is not selected")
            row.buttons[1].scripts.OnClick(row.buttons[1], "LeftButton")
            test.eq(current.enabled, true, "profile click still restores filtering")
            test.eq(current.selectionMode, "manual", "profile click still chooses manual selection")
            Style.refreshAll("classic")
            test.eq(row.buttons[1].selected.width, 40, "classic restores the native halo size")
            test.eq(row.buttons[1].selected.file, "Interface/ChatFrame/UI-ChatIcon-BlinkHilight", "classic restores native halo art")
        end
    end)
    CreateFrame, hooksecurefunc, _G.Style, UnitClass = oldCreate, oldHook, oldStyle, oldClass
    if not ok then error(err, 0) end

    wires("equipment filter", "Core/BGNext/EquipmentFilterUI.lua", { "applyPanel(main", "applyPanel(edit",
        "applyInput(edit.NameEdit)", "applyInk(title", "applyTint(background", "applyInk(disableText" })
end

-- Preview restyle of the popups, guide, about window, role overview and own
-- character renderer. For every surface:
--   * the classic theme issues exactly the same calls on the surface's own
--     widgets as a run without the style layer (nothing added, nothing moved),
--   * the preview theme paints the shared tokens,
--   * refreshAll("classic") restores the captured classic look,
--   * repeated switches never create more textures.
return function(test)
    local named, created, log, inStyle, nextId, Style
    local L = setmetatable({}, { __index = function(_, key) return key end })

    local function hex(h)
        return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
    end
    local function near(a, b) return math.abs((a or 1) - b) < 0.004 end
    local function isColor(color, h, alpha, label)
        local r, g, b = hex(h)
        test.eq(color ~= nil and near(color[1], r) and near(color[2], g) and near(color[3], b)
            and (alpha == nil or near(color[4], alpha)), true, label)
    end
    local function isRGBA(color, r, g, b, a, label)
        test.eq(color ~= nil and near(color[1], r) and near(color[2], g) and near(color[3], b)
            and (a == nil or near(color[4], a)), true, label)
    end

    local function describe(value)
        if type(value) == "table" then return "#" .. tostring(value.id or "?") end
        if type(value) == "function" then return "fn" end
        return tostring(value)
    end

    local function newObject(kind)
        local owned = inStyle > 0
        local o = { kind = kind, shown = true, alpha = 1, points = {}, textures = {}, fonts = {}, scripts = {},
            owned = owned, level = 5, width = 0, height = 0 }
        if not owned then
            o.id = nextId
            nextId = nextId + 1
            created[#created + 1] = o
        end
        local function record(name, ...)
            if owned then return end
            local args = {}
            for index = 1, select("#", ...) do args[index] = describe((select(index, ...))) end
            log[#log + 1] = o.id .. "." .. name .. "(" .. table.concat(args, ",") .. ")"
        end
        local function def(name, fn)
            o[name] = function(self, ...)
                if not name:find("^Get") and not name:find("^Is") then record(name, ...) end
                return fn(self, ...)
            end
        end
        def("Show", function(self) self.shown = true end)
        def("Hide", function(self) self.shown = false end)
        def("IsShown", function(self) return self.shown end)
        def("SetShown", function(self, v) self.shown = v and true or false end)
        def("SetAlpha", function(self, a) self.alpha = a end)
        def("GetAlpha", function(self) return self.alpha end)
        def("SetPoint", function(self, ...) self.points[#self.points + 1] = { ... } end)
        def("SetAllPoints", function(self, target) self.points = { { "ALL", target } } end)
        def("ClearAllPoints", function(self) self.points = {} end)
        def("GetNumPoints", function(self) return #self.points end)
        def("GetPoint", function(self, i) return unpack(self.points[i]) end)
        def("SetWidth", function(self, w) self.width = w end)
        def("SetHeight", function(self, h) self.height = h end)
        def("SetSize", function(self, w, h) self.width, self.height = w, h end)
        def("GetWidth", function(self) return self.width end)
        def("GetHeight", function(self) return self.height end)
        def("GetName", function(self) return self.name end)
        def("GetFrameLevel", function(self) return self.level end)
        def("SetFrameLevel", function(self, v) self.level = v end)
        def("GetEffectiveScale", function() return 1 end)
        def("GetParent", function(self) return self.parent end)
        def("SetScript", function(self, name, fn) self.scripts[name] = fn end)
        def("SetBackdrop", function(self, b) self.backdrop = b end)
        def("SetBackdropColor", function(self, ...) self.bdColor = { ... } end)
        def("GetBackdropColor", function(self) return unpack(self.bdColor or { 0, 0, 0, 1 }) end)
        def("SetBackdropBorderColor", function(self, ...) self.bdBorder = { ... } end)
        def("GetBackdropBorderColor", function(self) return unpack(self.bdBorder or { 0, 0, 0, 1 }) end)
        def("CreateTexture", function(self)
            local t = newObject("texture")
            self.textures[#self.textures + 1] = t
            return t
        end)
        def("CreateFontString", function(self)
            local f = newObject("font")
            self.fonts[#self.fonts + 1] = f
            return f
        end)
        if kind == "texture" then
            def("SetColorTexture", function(self, ...) self.color = { ... }; self.file = nil end)
            def("SetTexture", function(self, file) self.file = file; self.color = nil end)
            def("GetTexture", function(self) return self.file end)
            def("SetTexCoord", function(self, ...) self.coords = { ... } end)
            def("GetTexCoord", function(self) return unpack(self.coords or { 0, 0, 0, 1, 1, 0, 1, 1 }) end)
            def("SetVertexColor", function(self, ...) self.vertex = { ... } end)
            def("GetVertexColor", function(self) return unpack(self.vertex or { 1, 1, 1, 1 }) end)
            def("SetDrawLayer", function(self, l, s) self.layer, self.sub = l, s end)
            def("GetDrawLayer", function(self) return self.layer, self.sub end)
        elseif kind == "font" then
            o.font, o.color = { "Fonts\\CLASSIC.TTF", 12, "" }, { 1, 1, 1, 1 }
            def("SetFont", function(self, ...) self.font = { ... } end)
            def("GetFont", function(self) return unpack(self.font) end)
            def("SetTextColor", function(self, ...) self.color = { ... } end)
            def("GetTextColor", function(self) return unpack(self.color) end)
            def("SetText", function(self, text) self.text = text end)
            def("GetText", function(self) return self.text end)
            def("GetStringWidth", function() return 10 end)
            def("GetStringHeight", function() return 10 end)
        elseif kind == "Button" then
            o.normal, o.pushed, o.highlight, o.disabled =
                newObject("texture"), newObject("texture"), newObject("texture"), newObject("texture")
            o.normal:SetTexture("Native\\Normal")
            def("GetNormalTexture", function(self) return self.normal end)
            def("GetPushedTexture", function(self) return self.pushed end)
            def("GetHighlightTexture", function(self) return self.highlight end)
            def("GetDisabledTexture", function(self) return self.disabled end)
            def("GetFontString", function(self)
                self.fontString = self.fontString or newObject("font")
                return self.fontString
            end)
            def("SetText", function(self, text) self.text = text end)
        elseif kind == "ScrollFrame" then
            local bar = newObject("Frame")
            bar.thumb = newObject("texture")
            bar.thumb:SetTexture("Native\\Thumb")
            bar.GetThumbTexture = function(self) return self.thumb end
            bar.ScrollUpButton, bar.ScrollDownButton = newObject("Button"), newObject("Button")
            o.ScrollBar = bar
        end
        return setmetatable(o, { __index = function(_, key)
            if type(key) == "string" and key:find("^Set") or key == "EnableMouse" or key == "Raise"
                or key == "RegisterForDrag" or key == "RegisterEvent" or key == "SetToplevel" then
                return function(self, ...) record(key, ...) end
            end
        end })
    end

    local function wrapStyle()
        for _, name in ipairs({ "applyPanel", "applyCard", "applyRow", "applyCloseButton", "applyScrollBar",
            "styleText", "setRowHover", "setRowSelected", "refreshAll" }) do
            local original = Style[name]
            Style[name] = function(...)
                inStyle = inStyle + 1
                local result = { original(...) }
                inStyle = inStyle - 1
                return unpack(result)
            end
        end
    end

    local function setup(themeId)
        named, created, log, inStyle, nextId, Style = {}, {}, {}, 0, 1, nil
        BG = { BGNext = {} }
        BIAOGE_TEXT_FONT = "Fonts\\BGN.TTF"
        STANDARD_TEXT_FONT = "Fonts\\STD.TTF"
        UIParent = newObject("Frame")
        UISpecialFrames = nil
        CreateFrame = function(kind, name, parent)
            local o = newObject(kind)
            o.name, o.parent = name, parent
            if name then named[name] = o end
            return o
        end
        BG.CreateButton = function(parent) return CreateFrame("Button", nil, parent) end
        BG.BGNext.DB = { settings = { uiTheme = themeId or "classic" } }
        if themeId then
            BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
            Style = dofile("Core/BGNext/UIStyle.lua")
            wrapStyle()
        end
    end

    local function shownTextures(f)
        local n = 0
        for _, t in ipairs(f.textures) do if t.shown then n = n + 1 end end
        return n
    end
    local function hasGround(f, h, alpha, label)
        local found = false
        local r, g, b = hex(h)
        for _, t in ipairs(f.textures) do
            local c = t.color
            if t.shown and c and near(c[1], r) and near(c[2], g) and near(c[3], b) and near(c[4], alpha) then
                found = true
            end
        end
        test.eq(found, true, label)
    end
    local function fontOfSize(owner, size)
        for _, f in ipairs(owner.fonts) do
            if f.font[2] == size then return f end
        end
    end
    local function totalTextures()
        local n = 0
        for _, o in ipairs(created) do n = n + #o.textures end
        return n
    end

    -- Runs the shared contract for one surface.
    local function surface(label, build, checks)
        setup(nil)
        build()
        local bare = table.concat(log, "\n")

        setup("classic")
        local classic = build()
        local classicLog = table.concat(log, "\n")
        local diff = ""
        if classicLog ~= bare then
            local a, b = {}, {}
            for line in (bare .. "\n"):gmatch("(.-)\n") do a[#a + 1] = line end
            for line in (classicLog .. "\n"):gmatch("(.-)\n") do b[#b + 1] = line end
            for index = 1, math.max(#a, #b) do
                if a[index] ~= b[index] then
                    diff = " [line " .. index .. ": bare=" .. tostring(a[index]) .. " classic=" .. tostring(b[index]) .. "]"
                    break
                end
            end
        end
        test.eq(diff, "", label .. ": classic issues the same calls as without the style layer")
        checks.classic(classic)

        setup("preview")
        local preview = build()
        checks.preview(preview)
        local textures = totalTextures()
        Style.refreshAll("classic")
        checks.back(preview)
        Style.refreshAll("preview")
        checks.preview(preview)
        Style.refreshAll("classic")
        test.eq(totalTextures(), textures, label .. ": switching themes never creates textures again")
    end

    local TOKEN_TEXT, TOKEN_DIM, TOKEN_MUTED = "F2F6FB", "BAC6D8", "8C99B0"

    ---------------------------------------------------------------- bill reset
    surface("bill reset prompt", function()
        local P = assert(loadfile("Core/BGNext/BillResetPromptUI.lua"))("BGLite", { L = L })
        P.show({ fbName = "T", newTeam = true })
        local f = named.BGNextBillResetPromptFrame
        return { frame = f, title = f.title, message = f.message }
    end, {
        classic = function(s)
            isRGBA(s.frame.bdColor, 0, 0, 0, 0.9, "bill: classic ground unchanged")
            isRGBA(s.frame.bdBorder, 1, 1, 1, 0.5, "bill: classic border unchanged")
            isRGBA(s.title.color, 1, 0.82, 0, 1, "bill: classic title stays gold")
            test.eq(s.title.font[2], 16, "bill: classic title size unchanged")
            test.eq(#s.frame.textures, 0, "bill: classic creates no textures")
        end,
        preview = function(s)
            hasGround(s.frame, "101A2C", 0.96, "bill: preview ground is the window token")
            test.eq(s.frame.bdColor[4], 0, "bill: backdrop fill hidden under the panel")
            test.eq(s.frame.bdBorder[4], 0, "bill: backdrop border hidden under the hairline")
            isColor(s.title.color, TOKEN_TEXT, 1, "bill: preview title uses the text token")
            test.eq(s.title.font[2], 15, "bill: preview title is 15")
            isColor(s.message.color, TOKEN_TEXT, 1, "bill: preview message uses primary text")
            test.eq(s.message.font[2], 14, "bill: message size is untouched")
        end,
        back = function(s)
            isRGBA(s.frame.bdColor, 0, 0, 0, 0.9, "bill: switching back restores the ground")
            isRGBA(s.frame.bdBorder, 1, 1, 1, 0.5, "bill: switching back restores the border")
            isRGBA(s.title.color, 1, 0.82, 0, 1, "bill: switching back restores the gold title")
            test.eq(s.title.font[2], 16, "bill: switching back restores the title size")
            isRGBA(s.message.color, 1, 1, 1, 1, "bill: switching back restores the message colour")
            test.eq(shownTextures(s.frame), 0, "bill: switching back hides every preview texture")
        end,
    })

    -------------------------------------------------------------- trade expiry
    surface("trade expiry popup", function()
        local M = dofile("Core/BGNext/TradeExpiryRuntime.lua")
        M.install({ L = L })
        local f = BG.itemGuoQiFrame
        return { frame = f, close = f.close, row = f.buttons[1], last = f.buttons[12] }
    end, {
        classic = function(s)
            isRGBA(s.frame.bdColor, 0.03, 0.04, 0.06, 0.96, "trade: classic ground unchanged")
            isRGBA(s.frame.bdBorder, 0.15, 0.65, 0.85, 0.9, "trade: classic cyan border unchanged")
            test.eq(#s.frame.textures, 0, "trade: classic frame has no preview textures")
            test.eq(#s.last.textures, 0, "trade: classic rows have no preview textures")
            test.eq(s.close.normal.alpha, 1, "trade: classic close art unchanged")
        end,
        preview = function(s)
            hasGround(s.frame, "101A2C", 0.96, "trade: preview ground is the window token")
            test.eq(s.frame.bdBorder[4], 0, "trade: cyan border hidden in preview")
            isColor(s.frame.title.color or s.frame.fonts[1].color, TOKEN_TEXT, 1, "trade: preview title uses the text token")
            test.eq(s.close.normal.alpha, 0, "trade: native close art hidden")
            test.eq(s.close.fonts[1].text, "×", "trade: close uses the glyph")
            test.eq(#s.last.textures, 3, "trade: each pooled row gets its three hover/selected textures once")
            isColor(s.row.timeText.color, TOKEN_DIM, 1, "trade: remaining time uses textDim")
            isColor(s.frame.empty.color, TOKEN_MUTED, 1, "trade: empty text uses textMuted")
        end,
        back = function(s)
            isRGBA(s.frame.bdBorder, 0.15, 0.65, 0.85, 0.9, "trade: switching back restores the cyan border")
            isRGBA(s.frame.bdColor, 0.03, 0.04, 0.06, 0.96, "trade: switching back restores the ground")
            test.eq(s.close.normal.alpha, 1, "trade: switching back restores the close art")
            test.eq(shownTextures(s.frame), 0, "trade: switching back hides panel textures")
            test.eq(shownTextures(s.last), 0, "trade: switching back hides row textures")
            isRGBA(s.row.timeText.color, 1, 1, 1, 1, "trade: switching back restores the time colour")
        end,
    })

    ------------------------------------------------------------------- guide
    surface("guide window", function()
        local main
        BG.IsTitan = true
        BG.CreateMainFrame = function()
            local f = CreateFrame("Frame", nil, UIParent)
            f.Bg, f.titleBg = f:CreateTexture(), f:CreateTexture()
            f.titleText = f:CreateFontString()
            f.titleText:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
            f.titleText:SetTextColor(0, 0.749, 1)
            f.CloseButton = CreateFrame("Button", nil, f)
            -- CreateMainFrame's class-coloured title divider is an anonymous Line.
            f.divider = newObject("Line")
            f.divider.GetObjectType = function() return "Line" end
            f.GetRegions = function(self) return self.Bg, self.titleBg, self.divider end
            main = f
            return f
        end
        BG.CreateScrollFrame = function(parent)
            local f = CreateFrame("Frame", nil, parent)
            f:SetBackdrop({ bgFile = "x" })
            f:SetBackdropColor(0, 0, 0, 0.8)
            f.scroll = CreateFrame("ScrollFrame", nil, f)
            return f, CreateFrame("Frame", nil, f.scroll)
        end
        BG.BGNext.FeatureCatalog = dofile("Core/BGNext/FeatureCatalog.lua")
        BG.BGNext.FeatureSettings = dofile("Core/BGNext/FeatureSettings.lua")
        local G = dofile("Core/BGNext/GuideUI.lua")
        G.toggle()
        main.scripts.OnShow()
        local scroll
        for _, o in ipairs(created) do if o.kind == "Frame" and o.scroll then scroll = o end end
        return { frame = main, scroll = scroll, child = scroll.scroll.parent and nil, heading = nil }
    end, {
        classic = function(s)
            test.eq(s.frame.Bg.alpha, 1, "guide: classic ground texture untouched")
            test.eq(s.frame.titleBg.alpha, 1, "guide: classic title band untouched")
            test.eq(s.frame.divider.alpha, 1, "guide: classic title divider untouched")
            isRGBA(s.frame.titleText.color, 0, 0.749, 1, 1, "guide: classic title stays cyan")
            isRGBA(s.scroll.bdColor, 0, 0, 0, 0.8, "guide: classic content ground unchanged")
            test.eq(#s.frame.textures, 2, "guide: classic frame gains no textures")
            test.eq(#s.scroll.textures, 0, "guide: classic content frame gains no textures")
        end,
        preview = function(s)
            test.eq(s.frame.Bg.alpha, 0, "guide: classic ground is covered in preview")
            test.eq(s.frame.titleBg.alpha, 0, "guide: classic title band is covered in preview")
            test.eq(s.frame.divider.alpha, 0, "guide: classic title divider is covered in preview")
            hasGround(s.frame, "101A2C", 0.96, "guide: preview ground is the window token")
            isColor(s.frame.titleText.color, TOKEN_TEXT, 1, "guide: preview title uses the text token")
            test.eq(s.frame.titleText.font[2], 15, "guide: preview title is 15")
            test.eq(s.scroll.bdColor[4], 0, "guide: content backdrop hidden under the card")
            hasGround(s.scroll, "101A2C", 1, "guide: content card uses the window token")
            local heading, body
            for _, o in ipairs(created) do
                if o.kind == "font" and o.font[2] == 16 then heading = heading or o end
                if o.kind == "font" and o.font[2] == 13 then body = body or o end
            end
            isColor(heading.color, TOKEN_TEXT, 1, "guide: headings use the text token, not cyan")
            isColor(body.color, TOKEN_DIM, 1, "guide: body lines use textDim")
        end,
        back = function(s)
            test.eq(s.frame.Bg.alpha, 1, "guide: switching back restores the ground")
            test.eq(s.frame.titleBg.alpha, 1, "guide: switching back restores the title band")
            test.eq(s.frame.divider.alpha, 1, "guide: switching back restores the title divider")
            isRGBA(s.frame.titleText.color, 0, 0.749, 1, 1, "guide: switching back restores the cyan title")
            isRGBA(s.scroll.bdColor, 0, 0, 0, 0.8, "guide: switching back restores the content ground")
            local heading, body
            for _, o in ipairs(created) do
                if o.kind == "font" and o.font[2] == 16 then heading = heading or o end
                if o.kind == "font" and o.font[2] == 13 then body = body or o end
            end
            isRGBA(heading.color, 0, 0.749, 1, 1, "guide: switching back restores the cyan heading")
            isRGBA(body.color, 0.9, 0.9, 0.9, 1, "guide: switching back restores the body grey")
        end,
    })

    -------------------------------------------------------------------- about
    surface("about window", function()
        BG.Init = function(fn) fn() end
        BG.MainFrame = CreateFrame("Frame", nil, UIParent)
        BG.BGNext.ReleaseInfo = {
            projectName = "P", version = "1", summary = "S", author = "A", activityUrl = "u",
            repositoryUrl = "r", changelog = {}, history = {}, credits = { upstream = {}, contributors = {} },
        }
        dofile("Core/BGNext/About.lua")
        local panel = BG.BGNext.AboutPanel
        panel:ShowSection("about", "关于")
        local scroll, close
        for _, o in ipairs(created) do
            if o.kind == "ScrollFrame" then scroll = o end
            if o.kind == "Button" and o.parent == panel then close = o end
        end
        return { panel = panel, title = fontOfSize(panel, 17) or panel.fonts[1], scroll = scroll, close = close }
    end, {
        classic = function(s)
            isRGBA(s.panel.bdColor, 0.03, 0.03, 0.03, 0.97, "about: classic ground unchanged")
            isRGBA(s.panel.bdBorder, 0.35, 0.35, 0.35, 1, "about: classic border unchanged")
            isRGBA(s.title.color, 1, 0.82, 0, 1, "about: classic title stays gold")
            test.eq(s.title.font[2], 17, "about: classic title size unchanged")
            test.eq(#s.panel.textures, 0, "about: classic panel gains no textures")
            test.eq(s.close.normal.alpha, 1, "about: classic close art unchanged")
            test.eq(s.scroll.ScrollBar.thumb.file, "Native\\Thumb", "about: classic scroll thumb unchanged")
        end,
        preview = function(s)
            hasGround(s.panel, "101A2C", 0.97, "about: preview ground is the window token")
            test.eq(s.panel.bdBorder[4], 0, "about: old border hidden under the hairline")
            isColor(s.title.color, TOKEN_TEXT, 1, "about: preview title uses the text token")
            test.eq(s.title.font[2], 18, "about: preview title is 18")
            test.eq(s.close.normal.alpha, 0, "about: native close art hidden")
            isColor(s.scroll.ScrollBar.thumb.color, TOKEN_MUTED, 1, "about: scroll thumb uses textMuted")
        end,
        back = function(s)
            isRGBA(s.panel.bdColor, 0.03, 0.03, 0.03, 0.97, "about: switching back restores the ground")
            isRGBA(s.panel.bdBorder, 0.35, 0.35, 0.35, 1, "about: switching back restores the border")
            isRGBA(s.title.color, 1, 0.82, 0, 1, "about: switching back restores the gold title")
            test.eq(s.title.font[2], 17, "about: switching back restores the title size")
            test.eq(s.close.normal.alpha, 1, "about: switching back restores the close art")
            test.eq(s.scroll.ScrollBar.thumb.file, "Native\\Thumb", "about: switching back restores the thumb")
            test.eq(shownTextures(s.panel), 0, "about: switching back hides preview textures")
        end,
    })

    ----------------------------------------------------------- role overview
    surface("role overview window", function()
        BG.BGNext.OwnCharactersAdapters = dofile("Core/BGNext/OwnCharactersAdapters.lua")
        BG.BGNext.OwnCharactersCatalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")
        BG.BGNext.OwnCharactersView = dofile("Core/BGNext/OwnCharactersView.lua")
        BG.BGNext.OwnCharactersUI = dofile("Core/BGNext/OwnCharactersUI.lua")
        local Entry = dofile("Core/BGNext/RoleOverviewEntry.lua")
        Entry.setPinned(true)
        return { frame = named.BGNextRoleOverviewFrame }
    end, {
        classic = function(s)
            isRGBA(s.frame.bdColor, 0, 0, 0, 0.85, "overview: classic ground unchanged")
            isRGBA(s.frame.bdBorder, 0, 0, 0, 1, "overview: classic black border unchanged")
            test.eq(#s.frame.textures, 0, "overview: classic window gains no textures")
        end,
        preview = function(s)
            hasGround(s.frame, "101A2C", 0.96, "overview: preview ground is the window token")
            test.eq(s.frame.bdBorder[4], 0, "overview: black border hidden under the hairline")
            test.eq(s.frame.bdColor[4], 0, "overview: backdrop fill hidden under the panel")
        end,
        back = function(s)
            isRGBA(s.frame.bdColor, 0, 0, 0, 0.85, "overview: switching back restores the ground")
            isRGBA(s.frame.bdBorder, 0, 0, 0, 1, "overview: switching back restores the black border")
            test.eq(shownTextures(s.frame), 0, "overview: switching back hides preview textures")
        end,
    })

    -------------------------------------------------------- own characters UI
    do
        local function draw(themeId)
            setup(themeId)
            BG.BGNext.OwnCharactersAdapters = dofile("Core/BGNext/OwnCharactersAdapters.lua")
            BG.BGNext.OwnCharactersCatalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")
            BG.BGNext.OwnCharactersView = dofile("Core/BGNext/OwnCharactersView.lua")
            local UI = dofile("Core/BGNext/OwnCharactersUI.lua")
            local host = CreateFrame("Frame", nil, UIParent)
            UI.SetFrame(host)
            local function render()
                UI.Draw({ width = 200, height = 60, isEmpty = true, emptyText = "none",
                    sections = { { titleY = -8 } } })
            end
            render()
            return UI, host, render
        end
        local function messageOf(host)
            for _, f in ipairs(host.fonts) do if f.text == "none" then return f end end
        end

        local classicUI, classicHost = draw("classic")
        local bareUI, bareHost = draw(nil)
        test.eq(#classicHost.textures, 0, "own characters: classic renderer creates no extra textures")
        local classicMessage, bareMessage = messageOf(classicHost), messageOf(bareHost)
        isRGBA(classicMessage.color, 0.56, 0.65, 0.73, 1, "own characters: classic hint colour unchanged")
        isRGBA(bareMessage.color, 0.56, 0.65, 0.73, 1, "own characters: no style layer keeps the hint colour")
        isRGBA({ classicUI.colors.stripeLight.r, classicUI.colors.stripeLight.g, classicUI.colors.stripeLight.b,
            classicUI.colors.stripeLight.a }, 0.07, 0.10, 0.14, 0.55, "own characters: classic stripes unchanged")
        isRGBA({ classicUI.colors.title.r, classicUI.colors.title.g, classicUI.colors.title.b, 1 },
            0, 0.90, 1, 1, "own characters: classic section title stays cyan")

        local UI, host, render = draw("preview")
        local message = messageOf(host)
        isColor(message.color, TOKEN_MUTED, 1, "own characters: preview empty/hint text uses textMuted")
        local colors = UI.colors
        isColor({ colors.title.r, colors.title.g, colors.title.b }, TOKEN_TEXT, nil, "own characters: preview section title uses text")
        isColor({ colors.header.r, colors.header.g, colors.header.b }, TOKEN_MUTED, nil, "own characters: preview captions use textMuted")
        isColor({ colors.text.r, colors.text.g, colors.text.b }, TOKEN_DIM, nil, "own characters: preview values use textDim")
        isColor({ colors.complete.r, colors.complete.g, colors.complete.b }, "38C878", nil, "own characters: preview completion uses success")
        isRGBA({ colors.stripeLight.r, colors.stripeLight.g, colors.stripeLight.b, colors.stripeLight.a },
            1, 1, 1, 0.06, "own characters: preview light stripe is the 6% hover wash")
        test.eq(colors.stripeDark.a, 0, "own characters: preview dark stripe is transparent")
        test.eq(UI.metrics.rowHeight, 20, "own characters: metrics are untouched")

        -- A live switch redraws the overview only while it is visible.
        local redraws = 0
        UI.Refresh = function() redraws = redraws + 1 end
        Style.refreshAll("preview")
        test.eq(redraws, 1, "own characters: a visible overview redraws once on refreshAll")
        host:Hide()
        Style.refreshAll("classic")
        test.eq(redraws, 1, "own characters: a hidden overview is not redrawn on refreshAll")
        host:Show()

        Style.refreshAll("classic")
        render()
        isRGBA(message.color, 0.56, 0.65, 0.73, 1, "own characters: switching back restores the hint colour on redraw")
        isRGBA({ colors.stripeLight.r, colors.stripeLight.g, colors.stripeLight.b, colors.stripeLight.a },
            0.07, 0.10, 0.14, 0.55, "own characters: switching back restores the stripes")
        isRGBA({ colors.title.r, colors.title.g, colors.title.b, 1 }, 0, 0.90, 1, 1,
            "own characters: switching back restores the cyan section title")
    end
end

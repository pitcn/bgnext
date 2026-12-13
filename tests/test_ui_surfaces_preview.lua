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
        def("GetObjectType", function(self) return self.kind end)
        def("GetRegions", function(self) return unpack(self.regions or self.textures) end)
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
            if type(key) == "string" and key:find("^Set") or key == "EnableMouse" or key == "EnableMouseWheel" or key == "Raise"
                or key == "RegisterForDrag" or key == "RegisterEvent" or key == "SetToplevel" then
                return function(self, ...) record(key, ...) end
            end
        end })
    end

    local function wrapStyle()
        for _, name in ipairs({ "applyTitleBand", "applyPanel", "applyCard", "applyRow", "applyCloseButton", "applyScrollBar",
            "applyLabel", "applyControlGlyph", "setControlGlyphHover", "styleText", "setRowHover", "setRowSelected", "refreshAll" }) do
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
        test.loadClientCompat()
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

        -- Compare every pre-existing object's geometry and visual values on a
        -- live classic -> preview -> classic cycle. Close controls alone have
        -- an intentional preview geometry change.
        if label:find(" band$") then
        local function values(value)
            if type(value) ~= "table" then return tostring(value) end
            local keys, out = {}, {}
            for key in pairs(value) do keys[#keys+1] = key end
            table.sort(keys, function(a,b) return tostring(a)<tostring(b) end)
            for _, key in ipairs(keys) do out[#out+1] = tostring(key).."="..values(value[key]) end
            return "{"..table.concat(out,",").."}"
        end
        local originals, frames, visual = {}, {}, {}
        for index, object in ipairs(created) do
            originals[index] = object
            local isClose = object.kind == "Button" and object.parent and object.parent.CloseButton == object
            if not isClose then frames[index] = object end
            visual[index] = values({object.color,object.alpha,object.file,object.font,{object:GetBackdropColor()},
                {object:GetBackdropBorderColor()},{object.GetVertexColor and object:GetVertexColor()},object.gradient})
        end
        local Theme = BG.BGNext.UITheme
        local geometry = Theme.captureGeometry(frames)
        local allGeometry = Theme.captureGeometry(originals)
        Style.refreshAll("preview")
        test.eq(Theme.geometryMatches(geometry,frames),true,label..": all content geometry unchanged")
        Style.refreshAll("classic")
        test.eq(Theme.geometryMatches(allGeometry,originals),true,label..": all classic geometry restored")
        for index, object in ipairs(originals) do
            test.eq(values({object.color,object.alpha,object.file,object.font,{object:GetBackdropColor()},
                {object:GetBackdropBorderColor()},{object.GetVertexColor and object:GetVertexColor()},object.gradient}),visual[index],label..": classic snapshot object "..index)
        end
        end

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

    local TOKEN_TEXT, TOKEN_DIM, TOKEN_MUTED = "F2F6FB", "BAC6D8", "9AA7BD"

    local function nativeMainFrames()
        local frames = {}
        BG.Init = function() end
        BG.Init2 = function() end
        BG.CreateButton = function(parent)
            local button = CreateFrame("Button",nil,parent)
            button:GetFontString()
            return button
        end
        UnitClass = function() return "Warrior", "WARRIOR" end
        GetClassColor = function() return 0.3, 0.6, 0.9 end
        BG.borderAlpha = 0.5
        BG.CreateMainFrame = function()
            local frame = CreateFrame("Frame", nil, UIParent)
            frame:SetBackdropBorderColor(0.3, 0.6, 0.9, 0.5)
            frame.titleBg = frame:CreateTexture()
            frame.titleBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
            frame.titleBg:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, -22)
            frame.titleBg:SetTexture("Interface\\Buttons\\WHITE8x8")
            frame.titleBg.SetGradient = function(self, dir, lo, hi) self.gradient = {dir,lo,hi} end
            frame.titleBg:SetGradient("VERTICAL", {r=.3,g=.6,b=.9,a=.2}, {r=.3,g=.6,b=.9,a=0})
            local line = newObject("texture")
            line.kind = "Line"
            line.GetStartPoint = function() return "TOPLEFT",nil,1,-21 end
            line:SetColorTexture(.3,.6,.9,.5)
            frame.regions = {frame.titleBg,line}
            frame.titleLine = line
            frame.Bg = frame:CreateTexture(); frame.Bg:SetColorTexture(.01,.01,.01,.8)
            frame.titleText = frame:CreateFontString()
            frame.titleText:SetFont("Fonts\\CLASSIC.TTF",15,"OUTLINE")
            frame.CloseButton = CreateFrame("Button", nil, frame)
            frame.CloseButton:SetSize(32,32)
            frame.CloseButton:SetPoint("TOPRIGHT",frame,"TOPRIGHT",0,0)
            frames[#frames+1] = frame
            return frame
        end
        BG.CreateScrollFrame = function(parent, width, height)
            local scroll = CreateFrame("ScrollFrame",nil,parent)
            scroll:SetSize(width,height)
            return scroll, CreateFrame("Frame",nil,scroll)
        end
        return frames
    end
    local function compactChecks(label)
        return {
            classic = function(s) test.eq(s.frame.titleText.font[3],"OUTLINE",label.." native title") end,
            preview = function(s)
                isColor(s.frame.titleBg.color,"22345A",1,label.." sky band")
                test.eq(s.frame.titleText.font[3],"",label.." no outline")
                test.eq(s.frame.CloseButton.height,18,label.." close fits band")
                test.eq(s.frame.CloseButton.points[1][5],-2,label.." close centred")
                test.eq(s.frame.Bg.alpha,0,label.." native ground covered")
                isRGBA(s.frame.titleLine.color,1,1,1,.1,label.." white title hairline")
                if s.frame.countText then isColor(s.frame.countText.color,TOKEN_DIM,1,label.." dim count") end
            end,
            back = function(s)
                test.eq(s.frame.titleText.font[3],"OUTLINE",label.." restored title")
                test.eq(s.frame.CloseButton.height,32,label.." restored close")
                test.eq(s.frame.Bg.alpha,1,label.." restored ground")
                test.eq(s.frame.titleBg.gradient[2].g,.6,label.." restored gradient")
                isRGBA(s.frame.titleLine.color,.3,.6,.9,.5,label.." restored class hairline")
            end,
        }
    end
    surface("auction queue band", function()
        nativeMainFrames()
        BG.BGNext.AuctionQueue = dofile("Core/BGNext/AuctionQueue.lua")
        BG.BGNext.AuctionPreSend = dofile("Core/BGNext/AuctionPreSend.lua")
        local Queue = dofile("Core/BGNext/AuctionQueueRuntime.lua")
        return {frame=Queue.openFrame()}
    end, compactChecks("queue"))
    for _, kind in ipairs({"trade", "mail", "checklist"}) do
        surface("settlement "..kind.." band", function()
            local frames = nativeMainFrames()
            local UI = dofile("Core/BGNext/CurrentSettlementUI.lua")
            UI.Show(kind)
            return {frame=frames[1]}
        end, compactChecks(kind))
    end
    surface("settlement return selector band", function()
        local frames = nativeMainFrames()
        BG.IsML = true
        BG.BGNext.ReturnMarker = {
            pendingForTrade = function() return nil end,
            candidates = function() return {
                {boss=1,slot=1,buyer="A",amount=100}, {boss=1,slot=2,buyer="A",amount=100},
            } end,
        }
        local UI = dofile("Core/BGNext/CurrentSettlementUI.lua")
        test.eq(UI.OpenReturnAction(1),true,"return selector opens")
        return {frame=frames[1]}
    end, compactChecks("return selector"))

    -- Compact bands preserve the existing content and restore native title art.
    do
        setup("classic")
        nativeMainFrames()
        BG.MainFrame = BG.CreateMainFrame()
        BG.Title = BG.MainFrame.titleText
        local Skin = dofile("Core/BGNext/LegacyLedgerSkin.lua")
        Skin.buildRuntimeRegistry()
        Style.refreshAll("preview")
        test.eq(BG.MainFrame.CloseButton.height,18,"main ledger close fits the compact band")
        Style.refreshAll("classic")
        test.eq(BG.MainFrame.CloseButton.height,32,"main ledger classic close restored")
    end
    do
        setup("classic")
        local frame = CreateFrame("Frame", nil, UIParent)
        local bg = frame:CreateTexture()
        bg:SetTexture("Interface\\Buttons\\WHITE8x8")
        bg.SetGradient = function(self, direction, lo, hi) self.gradient = {direction, lo, hi} end
        local title = frame:CreateFontString()
        title:SetFont("Fonts\\CLASSIC.TTF", 15, "OUTLINE")
        local close = CreateFrame("Button", nil, frame)
        close:SetSize(32, 32); close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
        local child = CreateFrame("Frame", nil, frame)
        child:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -30); child:SetSize(100, 25)
        local Theme = BG.BGNext.UITheme
        test.eq(Style.space("headerCompact"),22,"compact header token is 22")
        test.eq(Style.space("header"),28,"popup header token remains 28")
        local geometry = Theme.captureGeometry({child = child, title = title})
        test.eq(Style.applyTitleBand(frame, {titleBg=bg, title=title, closeButton=close}), true, "band registers")
        Style.refreshAll("preview")
        isColor(bg.color, "22345A", 1, "band is solid sky")
        test.eq(title.font[2], 15, "band title size")
        test.eq(title.font[3], "", "band title has no outline")
        test.eq(close.height, 18, "compact close size")
        test.eq(close.points[1][5], -2, "compact close centred in 22px")
        test.eq(Theme.geometryMatches(geometry, {child=child, title=title}), true, "content geometry unchanged")
        Style.refreshAll("classic")
        test.eq(title.font[3], "OUTLINE", "classic title restored")
        test.eq(close.height, 32, "classic close restored")
        test.eq(bg.gradient[1], "VERTICAL", "classic gradient restored without getter")
    end

    ---------------------------------------------------------------- bill reset
    surface("bill reset prompt", function()
        local P = assert(loadfile("Core/BGNext/BillResetPromptUI.lua"))("BGLite", { L = L })
        P.show({ fbName = "T", newTeam = true })
        local f = named.BGNextBillResetPromptFrame
        return { frame = f, title = f.title, message = f.message, clear = f.clearButton, keep = f.keepButton }
    end, {
        classic = function(s)
            isRGBA(s.frame.bdColor, 0, 0, 0, 0.9, "bill: classic ground unchanged")
            isRGBA(s.frame.bdBorder, 1, 1, 1, 0.5, "bill: classic border unchanged")
            isRGBA(s.title.color, 1, 0.82, 0, 1, "bill: classic title stays gold")
            test.eq(s.title.font[2], 16, "bill: classic title size unchanged")
            test.eq(#s.frame.textures, 0, "bill: classic creates no textures")
        end,
        preview = function(s)
            hasGround(s.frame, "101A2C", 0.97, "bill: preview ground is the popup token")
            test.eq(s.frame.bdColor[4], 0, "bill: backdrop fill hidden under the panel")
            test.eq(s.frame.bdBorder[4], 0, "bill: backdrop border hidden under the hairline")
            isColor(s.title.color, TOKEN_TEXT, 1, "bill: preview title uses the text token")
            test.eq(s.title.font[2], 15, "bill: preview title is 15")
            isColor(s.message.color, TOKEN_TEXT, 1, "bill: preview message uses primary text")
            test.eq(s.message.font[2], 14, "bill: message size is untouched")
            test.eq(s.clear._BGNextVisualState, "danger", "bill: the destructive clear button rests in the danger state")
            test.eq(s.keep._BGNextVisualState ~= "danger", true, "bill: the safe keep button is not styled as danger")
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
            hasGround(s.frame, "101A2C", 0.97, "trade: preview ground is the popup token")
            test.eq(s.frame.bdBorder[4], 0, "trade: cyan border hidden in preview")
            isColor(s.frame.title.color or s.frame.fonts[1].color, TOKEN_TEXT, 1, "trade: preview title uses the text token")
            test.eq(s.close.normal.alpha, 0, "trade: native close art hidden")
            test.eq(s.close.fonts[1].text, "×", "trade: close uses the glyph")
            test.eq(#s.last.textures, 1, "trade: each pooled row gets one hover texture (selected parts are lazy)")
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
            hasGround(s.frame, "101A2C", 0.94, "guide: preview ground is the window token")
            isColor(s.frame.titleText.color, TOKEN_TEXT, 1, "guide: preview title uses the text token")
            test.eq(s.frame.titleText.font[2], 18, "guide: preview title is the 18 window title")
            test.eq(s.scroll.bdColor[4], 0, "guide: content backdrop hidden under the card")
            hasGround(s.scroll, "101A2C", 1, "guide: content card uses the window token")
            local heading, body
            for _, o in ipairs(created) do
                if o.kind == "font" and o.font[2] == 15 then heading = heading or o end
                if o.kind == "font" and o.font[2] == 13 then body = body or o end
            end
            isColor(heading.color, TOKEN_TEXT, 1, "guide: headings use the text token, not cyan")
            isColor(body.color, TOKEN_DIM, 1, "guide: body lines use textDim")
            test.eq(heading.font[2] < s.frame.titleText.font[2], true, "guide: headings stay below the window title")
            test.eq(heading.font[3], "", "guide: preview headings drop the outline on the solid ground")
            test.eq(body.font[3], "", "guide: preview body drops the outline on the solid ground")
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
            test.eq(heading.font[3], "OUTLINE", "guide: switching back restores the heading outline")
            test.eq(body.font[3], "OUTLINE", "guide: switching back restores the body outline")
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
            hasGround(s.frame, "101A2C", 0.94, "overview: preview ground is the window token")
            test.eq(s.frame.bdBorder[4], 0, "overview: black border hidden under the hairline")
            test.eq(s.frame.bdColor[4], 0, "overview: backdrop fill hidden under the panel")
            local glyph
            for _, object in ipairs(created) do
                if object.parent == s.frame and object.action == "close" then glyph = object end
            end
            isColor(glyph:GetFontString().color, TOKEN_DIM, 1, "overview close glyph is textDim")
            glyph.scripts.OnEnter(glyph)
            isColor(glyph:GetFontString().color, TOKEN_TEXT, 1, "overview hover glyph is text")
            glyph.scripts.OnLeave(glyph)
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
        local messagePoint = classicMessage.points[1]
        test.eq(messagePoint[#messagePoint] > -22, true, "overview content overlaps a 22px band; use glyphs only")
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

        -- Full-row hover: one shared 11% wash that follows the pointer (preview only).
        do
            local rowLayout = { width = 400, height = 120, sections = { { key = "raid", title = "t", titleY = -8,
                headerY = -30, addX = 0, nameHeader = "n", columns = {}, rows = { { y = -50, stripe = "light",
                class = "WARRIOR", cells = {}, name = "A" } } } } }
            local realCreateFrame = CreateFrame
            CreateFrame = function(kind, name, parent)
                local o = realCreateFrame(kind, name, parent)
                o.RegisterForClicks = function() end
                return o
            end
            local hoverHost = CreateFrame("Frame", nil, UIParent)
            UI.SetFrame(hoverHost)
            UI.SetRowHandler(function() end)
            local function hoverWash()
                for _, t in ipairs(hoverHost.textures) do
                    local c = t.color
                    if t.shown and c and c[1] == 1 and c[2] == 1 and c[3] == 1 and near(c[4], 0.11) then return t end
                end
            end
            local function rowButton()
                for _, o in ipairs(created) do
                    if o.kind == "Button" and o.parent == hoverHost and o.__row and not o.__cell then return o end
                end
            end
            Style.refreshAll("classic")
            UI.Draw(rowLayout)
            local classicButton = rowButton()
            test.eq(classicButton ~= nil, true, "own characters: rows keep their hit button")
            local texturesBefore = #hoverHost.textures
            classicButton.scripts.OnEnter(classicButton)
            test.eq(hoverWash(), nil, "own characters: classic shows no row hover wash")
            test.eq(#hoverHost.textures, texturesBefore, "own characters: classic hover creates no texture")
            Style.refreshAll("preview")
            UI.Draw(rowLayout)
            local previewButton = rowButton()
            previewButton.scripts.OnEnter(previewButton)
            local wash = hoverWash()
            test.eq(wash ~= nil, true, "own characters: preview hover paints a row wash")
            test.eq(wash.points[1][3], 8, "own characters: the wash starts at the window padding")
            test.eq(wash.points[1][4], -50, "own characters: the wash sits on the hovered row")
            test.eq(wash.width, 384, "own characters: the wash spans the row width")
            local washCount = #hoverHost.textures
            previewButton.scripts.OnLeave(previewButton)
            test.eq(hoverWash(), nil, "own characters: the wash leaves with the pointer")
            previewButton.scripts.OnEnter(previewButton)
            test.eq(#hoverHost.textures, washCount, "own characters: repeated hover reuses one texture")
            UI.Draw(rowLayout)
            test.eq(hoverWash(), nil, "own characters: a redraw clears a stale wash")
            CreateFrame = realCreateFrame
            UI.SetFrame(host)
            UI.SetRowHandler(nil)
            Style.refreshAll("preview")
        end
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

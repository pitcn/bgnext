-- Client compatibility of preview styling: gradient signatures, shared button hooks,
-- lazy UIStyle resolution and a source scan for unguarded newer-client APIs.
return function(test)
    local function read(path)
        local f = assert(io.open(path, "rb"))
        local s = f:read("*a")
        f:close()
        return s
    end

    local function loadStyle()
        BG = { BGNext = {} }
        BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
        BG.BGNext.UIStyle = dofile("Core/BGNext/UIStyle.lua")
        return BG.BGNext.UIStyle
    end

    -- A texture that behaves like one client family. Wrong-signature calls raise,
    -- as the real widget API does.
    local function clientTexture(kind)
        local t = { calls = {}, shown = true }
        local function isColor(c) return type(c) == "table" and c.r ~= nil and c.a ~= nil end
        function t:SetTexture(path) self.file = path end
        function t:SetAlpha(a) self.alpha = a end
        function t:GetAlpha() return self.alpha or 1 end
        if kind == "new" then
            function t:SetGradient(orientation, lo, hi)
                if not (isColor(lo) and isColor(hi)) then error("bad argument #2: colorRGBA expected") end
                self.gradient = { "color", orientation, lo, hi }; self.solid = nil
            end
        elseif kind == "alpha" then
            function t:SetGradient(orientation, lo, hi)
                if type(lo) ~= "number" or type(hi) ~= "number" then error("bad argument #2: number expected") end
                self.gradient = { "rgb", orientation }; self.solid = nil
            end
            function t:SetGradientAlpha(orientation, ...)
                local n = select("#", ...)
                if n ~= 8 then error("bad argument count") end
                self.gradient = { "alpha", orientation, { ... } }; self.solid = nil
            end
        elseif kind == "rgb" then
            function t:SetGradient(orientation, ...)
                if select("#", ...) ~= 6 or type((...)) ~= "number" then error("bad argument") end
                self.gradient = { "rgb", orientation, { ... } }; self.solid = nil
            end
        end
        function t:SetColorTexture(r, g, b, a) self.solid = { r, g, b, a }; self.gradient = nil end
        return t
    end

    local function withClientColor(hasCreateColor, fn)
        local saved = CreateColor
        if hasCreateColor then
            CreateColor = function(r, g, b, a)
                return { r = r, g = g, b = b, a = a, GetRGBA = function(self) return self.r, self.g, self.b, self.a end }
            end
        else
            CreateColor = nil
        end
        local ok, err = pcall(fn)
        CreateColor = saved
        if not ok then error(err, 0) end
    end

    -- 1. setGradient picks the signature the client accepts and degrades to a solid colour.
    do
        local Style = loadStyle()
        test.eq(type(Style.setGradient), "function", "UIStyle exposes one gradient helper")
        local low, high = { r = 0, g = 0, b = 0, a = 0.2 }, { r = 0.4, g = 0.6, b = 0.8, a = 0 }

        withClientColor(true, function()
            local tex = clientTexture("new")
            test.eq(Style.setGradient(tex, low, high), "color", "new clients take colour objects")
            test.eq(tex.gradient[1], "color", "new client gradient recorded")
            test.eq(tex.gradient[2], "VERTICAL", "default orientation is vertical")
            test.eq(tex.gradient[4].g, 0.6, "high colour is passed through")

            tex = clientTexture("alpha")
            test.eq(Style.setGradient(tex, low, high), "alpha", "SetGradientAlpha clients take eight numbers")
            test.eq(tex.gradient[3][4], 0.2, "alpha clients keep the low alpha")
            test.eq(tex.gradient[3][6], 0.6, "alpha clients keep the high green")

            tex = clientTexture("rgb")
            test.eq(Style.setGradient(tex, low, high, "HORIZONTAL"), "rgb", "numeric SetGradient clients take six numbers")
            test.eq(tex.gradient[2], "HORIZONTAL", "orientation argument is honoured")

            tex = clientTexture("none")
            test.eq(Style.setGradient(tex, low, high), "solid", "clients without gradients get a solid midpoint")
            test.eq(math.abs(tex.solid[4] - 0.1) < 1e-6, true, "solid fallback averages the alpha")
            tex = clientTexture("none")
            test.eq(Style.setGradient(tex, low, high, nil, true), false, "noSolid leaves the texture alone")
            test.eq(tex.solid, nil, "noSolid paints nothing")
        end)
        withClientColor(false, function()
            local tex = clientTexture("new")
            test.eq(Style.setGradient(tex, low, high), "color", "plain r/g/b/a tables work without CreateColor")
        end)

        -- Never throws on odd input.
        for _, bad in ipairs({ 0, "x", true, {}, function() end }) do
            test.eq(pcall(Style.setGradient, bad, low, high), true, "setGradient tolerates a bad texture")
            test.eq(pcall(Style.setGradient, clientTexture("new"), bad, high), true, "setGradient tolerates a bad colour")
        end
        test.eq(pcall(Style.setGradient, nil, nil, nil), true, "setGradient tolerates nil")
        -- GetRGBA-style colour objects and arrays are readable too.
        local tex = clientTexture("alpha")
        test.eq(Style.setGradient(tex, { 0, 0, 0, 0.5 }, { GetRGBA = function() return 1, 1, 1, 1 end }), "alpha",
            "array and GetRGBA colours are accepted")
    end

    -- 2. Restoring the classic title band and buttons works on every client family.
    for _, kind in ipairs({ "new", "alpha", "rgb", "none" }) do
        withClientColor(true, function()
            local Style = loadStyle()
            BG.BGNext.DB = { settings = { uiTheme = "preview" } }
            local titleBg = clientTexture(kind)
            titleBg.GetGradient = nil
            local frame = { }
            Style.applyTitleBand(frame, { titleBg = titleBg })
            Style.refreshAll("preview")
            test.eq(titleBg.solid ~= nil, true, kind .. ": preview paints the band solid")
            local ok, err = pcall(Style.refreshAll, "classic")
            test.eq(ok, true, kind .. ": switching back never throws: " .. tostring(err))
            test.eq(titleBg.gradient ~= nil or titleBg.solid ~= nil, true, kind .. ": classic band is repainted")
            if kind ~= "none" then
                test.eq(titleBg.gradient ~= nil and titleBg.solid == nil, true,
                    kind .. ": classic band is a gradient again where the client supports it")
            end

            local button = { bg = clientTexture(kind) }
            function button:IsEnabled() return true end
            Style.registerButton(button)
            test.eq(pcall(Style.refreshButtons, "classic", 1), true, kind .. ": classic buttons repaint")
            test.eq(button.bg.gradient ~= nil or button.bg.solid ~= nil, true, kind .. ": classic button has a fill")
        end)
    end

    -- 3. BG.CreateButton: one stable hover handler pair, however often SetScript is called.
    do
        local source = read("Core/function2.lua")
        local from = source:find('local r, g, b = GetClassColor(select(2, UnitClass("player")))', 1, true)
        local to = source:find("function BG.SkinDropDown(", 1, true)
        test.eq(from ~= nil and to ~= nil and from < to, true, "the shared button factory can be located")
        local chunk = source:sub(from, to - 1)

        local function newFrame()
            local f = { hooks = {}, scripts = {}, textures = {}, enabled = true, backdropBorder = {} }
            function f:SetBackdrop() end
            function f:SetBackdropBorderColor(...) self.backdropBorder = { ... } end
            function f:CreateTexture()
                local t = clientTexture("new")
                function t:SetAllPoints() end
                self.textures[#self.textures + 1] = t
                return t
            end
            function f:CreateFontString()
                local fs = { color = {} }
                function fs:SetAllPoints() end
                function fs:SetTextColor(...) self.color = { ... } end
                function fs:SetFont() end
                return fs
            end
            function f:SetFontString(fs) self.fontString = fs end
            function f:GetFontString() return self.fontString end
            function f:SetScript(name, fn) self.scripts[name] = fn; self.hooks[name] = {} end
            function f:HookScript(name, fn)
                if not self.scripts[name] and not (self.hooks[name] and #self.hooks[name] > 0) then
                    self.scripts[name] = fn; self.hooks[name] = {}
                    return
                end
                self.hooks[name] = self.hooks[name] or {}
                table.insert(self.hooks[name], fn)
            end
            function f:SetEnabled(v) self.enabled = v end
            function f:fire(name)
                if self.scripts[name] then self.scripts[name](self) end
                for _, fn in ipairs(self.hooks[name] or {}) do fn(self) end
            end
            return f
        end

        local function build(previewOn)
            local states, tooltipHides = {}, 0
            local style = {
                registerButton = function() end,
                isPreviewEnabled = function() return previewOn end,
                setButtonState = function(_, state) states[#states + 1] = state end,
            }
            local env = setmetatable({
                BG = { BGNext = { UIStyle = style } },
                BiaoGe = { BGNext = {}, options = { alpha = 0.5 } },
                GetClassColor = function() return 0.3, 0.6, 0.9 end,
                UnitClass = function() return "Warrior", "WARRIOR" end,
                CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end,
                CreateFrame = function() return newFrame() end,
                hooksecurefunc = function(object, method, hook)
                    local original = object[method]
                    object[method] = function(self, ...)
                        local result = original(self, ...)
                        hook(self, ...)
                        return result
                    end
                end,
                GameTooltip = { Hide = function() tooltipHides = tooltipHides + 1 end },
                BIAOGE_TEXT_FONT = "Fonts\\X.TTF",
            }, { __index = _G })
            local fn = assert(loadstring(chunk, "function2-button"))
            setfenv(fn, env)
            fn()
            return env.BG.CreateButton({}), states, function() return tooltipHides end, env.BG.CreateButton
        end

        local bt, _, _, factory = build(false)
        test.eq(#bt.hooks.OnEnter, 0, "one enter handler is installed at creation (as the script itself)")
        local firstEnter, firstLeave = bt.scripts.OnEnter, bt.scripts.OnLeave
        test.eq(type(firstEnter), "function", "creation installs the hover enter handler")
        for i = 1, 25 do
            bt:SetScript("OnEnter", function() end)
            bt:SetScript("OnLeave", function() end)
        end
        test.eq(#bt.hooks.OnEnter, 1, "25 SetScript calls leave exactly one enter hook")
        test.eq(#bt.hooks.OnLeave, 1, "25 SetScript calls leave exactly one leave hook")
        local enterHook, leaveHook = bt.hooks.OnEnter[1], bt.hooks.OnLeave[1]
        bt:SetScript("OnEnter", function() end)
        bt:SetScript("OnLeave", function() end)
        test.eq(bt.hooks.OnEnter[1], enterHook, "the enter hook is one shared function, not a new closure per SetScript")
        test.eq(bt.hooks.OnLeave[1], leaveHook, "the leave hook is one shared function, not a new closure per SetScript")
        local other = factory({})
        other:SetScript("OnEnter", function() end)
        test.eq(other.hooks.OnEnter[1], enterHook, "every shared button uses the same hover functions")

        -- Classic hover is unchanged: class-coloured gradient and border, then restored.
        bt:fire("OnEnter")
        test.eq(bt.backdropBorder[1], 0.3, "classic hover recolours the border to the class colour")
        test.eq(bt.fontString.color[1], 1, "classic hover turns the label white")
        bt:fire("OnLeave")
        test.eq(bt.backdropBorder[1], 0, "classic leave restores the black border")
        test.eq(bt.fontString.color[2], 0.82, "classic leave restores the gold label")

        -- Preview hover goes through UIStyle states and returns to the resting state.
        local pv, states, hides = build(true)
        pv:SetScript("OnEnter", function() end)
        pv:SetScript("OnLeave", function() end)
        local before = #states
        pv:fire("OnEnter")
        pv:fire("OnLeave")
        test.eq(states[before + 1], "hover", "preview enter uses the hover state")
        test.eq(states[before + 2], "normal", "preview leave restores the resting state")
        test.eq(hides() >= 1, true, "leave still hides the tooltip")
        pv:SetEnabled(false)
        test.eq(states[#states], "disabled", "SetEnabled(false) uses the disabled state")
        test.eq(states[#states - 1], "normal", "an earlier hover state is cleared by SetEnabled")

        test.eq(chunk:find('bt:HookScript("OnEnter", function()', 1, true), nil, "no per-SetScript enter closure")
        test.eq(chunk:find('bt:HookScript("OnLeave", function()', 1, true), nil, "no per-SetScript leave closure")
    end

    -- 4. OptionsSkin resolves UIStyle lazily (load order must not matter).
    do
        local source = read("Core/BGNext/OptionsSkin.lua")
        test.eq(source:find("^local Style = BG%.BGNext%.UIStyle", 1) == nil
            and source:find("\nlocal Style = BG%.BGNext%.UIStyle") == nil, true, "no load-time UIStyle capture")
        BG = { BGNext = {} }
        local initFns, parentCalls = {}, 0
        BG.Init = function(fn) initFns[#initFns + 1] = fn end
        BG.Init2 = function() end
        local Skin = dofile("Core/BGNext/OptionsSkin.lua")
        test.eq(#initFns, 1, "OptionsSkin registers its init even when UIStyle is not loaded yet")
        test.eq(pcall(Skin.skinPass), true, "skinPass without UIStyle is a no-op")
        BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
        BG.BGNext.UIStyle = dofile("Core/BGNext/UIStyle.lua")
        BG.BGNext.DB = { settings = { uiTheme = "preview" } }
        local main = { HookScript = function() end }
        BG.optionsBackground = { GetParent = function() parentCalls = parentCalls + 1; return main end }
        test.eq(pcall(initFns[1]), true, "init after a late UIStyle works")
        BG.BGNext.UIStyle.refreshAll("preview")
        test.eq(parentCalls > 0, true, "the late UIStyle drives the options skin through refresh")
    end

    -- 5. The price page asks about the theme once per refresh, not once per row.
    do
        local source = read("Core/BGNext/AuctionPriceUI.lua")
        local from = source:find("function refreshRows()", 1, true)
        local to = source:find("function clearRow(row)", 1, true)
        local body = source:sub(from, to - 1)
        local _, asks = body:gsub("isPreviewEnabled", "")
        test.eq(asks, 1, "refreshRows asks isPreviewEnabled once")
        local askAt = body:find("isPreviewEnabled", 1, true)
        local loopAt = body:find("for i = 1, #main.rows do", 1, true)
        test.eq(askAt < loopAt, true, "the theme question is hoisted above the row loop")
    end

    -- 6. Scan: newer-client-only calls in preview code are guarded or go through helpers.
    do
        for _, path in ipairs({ "Core/BGNext/UIStyle.lua", "Core/BGNext/LegacyLedgerSkin.lua",
            "Core/BGNext/OptionsSkin.lua", "Core/BGNext/UIThemeSettings.lua" }) do
            local lines = {}
            for line in (read(path) .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
            local helperFrom, helperTo
            for i, line in ipairs(lines) do
                if not helperFrom and line:find("function M.setGradient", 1, true) then helperFrom = i end
                if helperFrom and not helperTo and i > helperFrom and line == "end" then helperTo = i end
            end
            local outside = 0
            for i, line in ipairs(lines) do
                if line:find("SetGradient", 1, true) and not line:match("^%s*%-%-") and not line:find("type(", 1, true) then
                    if not (helperFrom and i >= helperFrom and i <= helperTo) then outside = outside + 1 end
                end
            end
            test.eq(outside, 0, path .. " sets gradients only through UIStyle.setGradient")
        end
        local style = read("Core/BGNext/UIStyle.lua")
        local lines, bad = {}, 0
        for line in (style .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
        for i, line in ipairs(lines) do
            if line:find("frame:SetBackdropColor(", 1, true) or line:find("frame:SetBackdropBorderColor(", 1, true) then
                local guarded = false
                for back = 0, 3 do
                    local prior = lines[i - back] or ""
                    if prior:find("type(frame.SetBackdrop", 1, true) then guarded = true end
                end
                if not guarded then bad = bad + 1 end
            end
        end
        test.eq(bad, 0, "UIStyle backdrop recolouring is guarded for frames without BackdropTemplate")
    end
end

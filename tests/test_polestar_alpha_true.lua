-- Preview: the 背景材质透明度 slider is the composite opacity of the main
-- window and the auction-log side panel. Classic keeps its current product
-- of colour alpha and region alpha (黑夜 0.8 x slider, when the 4th colour
-- component is present).
return function(test)
    BG = { BGNext = {} }
    BiaoGe = { options = { alpha = 0.95, bg = "0.01,0.01,0.01,0.8" }, BGNext = { settings = { uiTheme = "classic" } } }
    local Theme = dofile("Core/BGNext/UITheme.lua")
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    local function near(a, b) return math.abs((a or 9) - (b or 0)) < 0.002 end

    -- Independent colour alpha and region alpha, as the client composites them.
    local function tex(r, g, b, colorA, regionA)
        local t = { color = { r, g, b, colorA or 1 }, alpha = regionA or 1, parentAlpha = 1 }
        function t:GetColorTexture() return unpack(self.color) end
        function t:SetColorTexture(rr, gg, bb, aa)
            self.color = { rr, gg, bb, aa == nil and 1 or aa }
        end
        function t:GetAlpha() return self.alpha end
        function t:SetAlpha(aa) self.alpha = aa end
        function t:GetParent() return { GetEffectiveAlpha = function() return t.parentAlpha end } end
        return t
    end

    test.eq(near(Theme.compositeAlpha(tex(0.01, 0.01, 0.01, 0.8, 0.95)), 0.8 * 0.95), true,
        "composite is colour alpha times region alpha")
    test.eq(near(Theme.compositeAlpha(tex(0.06, 0.10, 0.17, 1, 0.95)), 0.95), true,
        "an opaque colour at slider 0.95 composites to 0.95")
    test.eq(near(Theme.compositeAlpha(tex(0.01, 0.01, 0.01, 0.8, 0.95), { GetEffectiveAlpha = function() return 1 end }), 0.76), true,
        "parent alpha 1 does not change the product")

    -- 黑夜 as a 4-component colour (the material string ends in 0.8) plus the slider.
    local bg = tex(0.01, 0.01, 0.01, 0.8, 0.95)
    local sidebar = tex(0, 0, 0, 1, 1)
    sidebar.bdColor, sidebar.bdBorder = { 0, 0, 0, 0.8 }, { 0.2, 0.4, 0.8, 0.5 }
    function sidebar:GetBackdropColor() return unpack(self.bdColor) end
    function sidebar:SetBackdropColor(r, g, b, a) self.bdColor = { r, g, b, a } end
    function sidebar:GetBackdropBorderColor() return unpack(self.bdBorder) end
    function sidebar:SetBackdropBorderColor(r, g, b, a) self.bdBorder = { r, g, b, a } end
    function sidebar:CreateTexture()
        local p = tex(1, 1, 1, 1, 1)
        self.textures = self.textures or {}
        self.textures[#self.textures + 1] = p
        function p:SetAllPoints() end
        function p:SetPoint() end
        function p:SetHeight() end
        function p:SetWidth() end
        function p:Show() self.shown = true end
        function p:Hide() self.shown = false end
        function p:IsShown() return self.shown ~= false end
        function p:GetParent() return sidebar end
        return p
    end
    test.eq(near(Theme.compositeAlpha(bg), 0.76), true, "classic 黑夜 at slider 0.95 composites to 0.76")

    local main = { border = { 1, 0, 0, 1 } }
    function main:GetParent() return "parent" end
    function main:GetNumPoints() return 1 end
    function main:GetPoint() return "CENTER", "parent", "CENTER", 0, 0 end
    function main:GetWidth() return 900 end
    function main:GetHeight() return 700 end
    function main:GetBackdropBorderColor() return unpack(self.border) end
    function main:SetBackdropBorderColor(r, g, b, a) self.border = { r, g, b, a } end
    local title = tex(0.4, 0.4, 0.4, 1, 1)
    function title:SetGradient() end
    function title:GetGradient()
        return { r = 0.4, g = 0.4, b = 0.4, a = 0.2 }, { r = 0.4, g = 0.4, b = 0.4, a = 0 }
    end

    main.Bg, main.titleBg = bg, title
    BG.MainFrame = main
    BG.auctionLogFrame = sidebar
    local Skin = dofile("Core/BGNext/LegacyLedgerSkin.lua")
    -- UIStyle is required for the side panel
    BG.BGNext.UIStyle = dofile("Core/BGNext/UIStyle.lua")
    local Style = BG.BGNext.UIStyle
    local registry = {
        main = main, background = bg, title = title,
        moduleTabs = {}, raidTabs = {},
        classic = {
            main = { border = { 1, 0, 0, 1 } },
            background = { color = { 0.01, 0.01, 0.01, 0.8 }, alpha = 0.95 },
            title = { gradient = { 0.4, 0.4, 0.4, 0.2, 0.4, 0.4, 0.4, 0 }, alpha = 1 },
        },
    }
    local classicComposite = Theme.compositeAlpha(bg)
    test.eq(near(classicComposite, 0.76), true, "pre-preview classic composite is 0.76")
    test.eq(Skin.apply("classic", registry, 0.95), true, "classic apply leaves it alone")
    test.eq(near(Theme.compositeAlpha(bg), 0.76), true, "classic apply does not change the 0.76 product")
    test.eq(bg.color[4], 0.8, "classic keeps the 黑夜 colour alpha")
    test.eq(bg.alpha, 0.95, "classic keeps the slider on the region")

    test.eq(Skin.apply("preview", registry, 0.95), true, "preview applies")
    test.eq(near(Theme.compositeAlpha(bg), 0.95), true, "preview main-window composite equals the slider 0.95")
    test.eq(bg.color[4], 1, "preview colour alpha is opaque so it does not remultiply the slider")

    -- The owner retouches the texture the way UpdateAlpha / 黑夜 would.
    bg:SetColorTexture(0.01, 0.01, 0.01, 0.8)
    bg:SetAlpha(0.95)
    test.eq(near(Theme.compositeAlpha(bg), 0.95), true, "a 黑夜 retouch during preview still composites to the slider")

    -- Side panel at the same slider.
    Style.applyPanel(sidebar, { surface = "window", followUserAlpha = true })
    local ground = sidebar.textures[1]
    test.eq(near(Theme.compositeAlpha(ground, sidebar), 0.95), true, "preview side panel composite equals the slider 0.95")
    BiaoGe.options.alpha = 0.80
    sidebar:SetBackdropColor(0, 0, 0, 0.80)
    test.eq(near(Theme.compositeAlpha(ground, sidebar), 0.80), true, "side panel follows a later slider value")
    BiaoGe.options.alpha = 0.95
    sidebar:SetBackdropColor(0, 0, 0, 0.95)

    test.eq(Skin.apply("classic", registry, 0.95), true, "classic restores")
    test.eq(near(Theme.compositeAlpha(bg), 0.76), true, "classic main-window composite is again 0.8 x 0.95")
    test.eq(bg.color[4], 0.8, "classic colour alpha is restored")
    test.eq(near(bg.color[1], 0.01) and near(bg.color[3], 0.01), true, "classic 黑夜 colour is restored")
    test.eq(bg.alpha, 0.95, "classic region alpha is the slider again")

    hooksecurefunc = nil
end
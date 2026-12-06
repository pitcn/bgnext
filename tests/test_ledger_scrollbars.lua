return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } } }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    BG.BGNext.UIStyle = Style

    -- A bill scroll frame shaped like BG.CreateFBScrollFrame output.
    local function billScroll()
        local scroll, bar = mock.frame(), mock.frame()
        bar.ScrollUpButton, bar.ScrollDownButton = mock.frame(), mock.frame()
        local thumb = mock.texture(); thumb:SetTexture("nativeScrollThumb"); thumb:SetSize(18, 24)
        function bar:GetThumbTexture() return thumb end
        local fill = mock.texture(); fill.objectType = "Texture"; fill:SetColorTexture(0, 0, 0, 0.3)
        fill:SetPoint("TOPLEFT", bar.ScrollUpButton, 0, 0); fill:SetPoint("BOTTOMRIGHT", bar.ScrollDownButton, 0, 0)
        bar.regions = { fill }
        scroll.ScrollBar = bar
        local child = mock.frame(); child.owner = scroll
        return child, thumb, fill
    end
    local child1, thumb1, fill1 = billScroll()
    BG.FrameNAXX = { scrollFrame1 = child1, boss1 = {} }
    local receiveChild = billScroll()
    BG.ReceiveFrameULD = { scrollFrame2 = receiveChild }
    BG.FrameOptions_1 = { scrollFrame1 = {} } -- not a bill list: no owner

    local Skin = dofile("Core/BGNext/LegacyLedgerSkin.lua")
    test.eq(Skin.skinLedgerScrollBars(), 2, "every bill list scrollbar is registered")
    test.eq(thumb1:GetTexture(), "nativeScrollThumb", "classic bill scrollbar untouched")
    test.eq(fill1:GetAlpha(), 1, "classic bill scrollbar fill untouched")

    Style.refreshAll("preview")
    test.eq(thumb1:GetWidth(), Style.space("scrollTrack"), "preview bill scrollbar thumb is thin")
    test.eq(fill1:GetAlpha(), 0, "preview hides the black bill scrollbar fill")
    local lateThumb = receiveChild.owner.ScrollBar:GetThumbTexture()
    test.eq(lateThumb:GetWidth(), Style.space("scrollTrack"), "receive-table scrollbar also gets the thin bar")
    test.eq(Skin.skinLedgerScrollBars(), 2, "re-registering is idempotent")

    Style.refreshAll("classic")
    test.eq(thumb1:GetTexture(), "nativeScrollThumb", "classic restores bill scrollbar art")
    test.eq(thumb1:GetWidth(), 18, "classic restores bill scrollbar width")
    test.eq(fill1:GetAlpha(), 1, "classic restores the black fill")
    test.eq(lateThumb:GetWidth(), 18, "classic restores the later raid's scrollbar")

    BG = nil
end
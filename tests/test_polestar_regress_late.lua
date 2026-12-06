-- Load-order regression (r16 popup pass): BG.CreateFreeClearBiaoGeFrame is defined by
-- BG.ClearBiaoGeUI during the Init phase, after PopupSkin.lua has loaded, so the hook
-- has to be installed again once Init has run or the 清空表格 window is never skinned.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "preview" } } }, options = {} }
    BiaoGe = { options = { alpha = 0.8 }, BGNext = BG.BGNext.DB }
    local savedFont = BIAOGE_TEXT_FONT
    BIAOGE_TEXT_FONT = "Fonts\\BG.TTF"
    dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    BG.BGNext.UIStyle = Style
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    local initFns, init2Fns = {}, {}
    BG.Init = function(fn) initFns[#initFns + 1] = fn end
    BG.Init2 = function(fn) init2Fns[#init2Fns + 1] = fn end
    dofile("Core/BGNext/PopupSkin.lua")

    -- game order: the Init phase defines the lazy builder after the skin file loaded
    local clear = mock.frame({ backdrop = true }); clear:SetSize(350, 450)
    clear.bdColor = { 0, 0, 0, 0.9 }; clear.bdBorder = { 1, 1, 1, 0.5 }
    local title = mock.font(); title.objectType = "FontString"
    title.font = { "Fonts\\BG.TTF", 15, "OUTLINE" }; title.color = { 1, 1, 1, 1 }
    clear.titleText = title; clear.regions = { title }; clear.buttons = {}
    local built = 0
    BG.CreateFreeClearBiaoGeFrame = function() built = built + 1; BG.freeClearBiaoGeFrame = clear end
    for _, fn in ipairs(initFns) do fn() end
    for _, fn in ipairs(init2Fns) do fn() end
    Style.refreshAll("preview", 0.8)

    BG.CreateFreeClearBiaoGeFrame() -- the player right-clicks the clear button
    test.eq(built, 1, "the owner's builder still runs once")
    test.eq(Style.isStyled(clear), true, "a clear window built after the skin loaded is skinned on creation")
    BG.CreateFreeClearBiaoGeFrame()
    test.eq(built, 2, "the owner's builder still runs on every use")

    hooksecurefunc, BIAOGE_TEXT_FONT = nil, savedFont
end
-- In-place skin for the small popup windows that still carry the old tooltip
-- or dialog borders: 增加记录, 快速记账, 清空表格, the bill-grid pick lists and
-- the number pad, plus thin scroll bars. Hook and skin only: no script is
-- replaced, nothing here changes behaviour, filters or saved data, and classic
-- is restored by the appliers themselves.
BG = BG or {}
BG.BGNext = BG.BGNext or {}
-- UIStyle is resolved when used, so file load order cannot disable the skin.
local function resolveStyle() return BG.BGNext and BG.BGNext.UIStyle end
local M = {}
local pendingBars = setmetatable({}, {__mode = "k"})
local function call(object, method, ...)
    if (type(object) == "table" or type(object) == "userdata") and type(object[method]) == "function" then
        return object[method](object, ...)
    end
end
local function children(frame) return {call(frame, "GetChildren")} end
local function regions(frame) return {call(frame, "GetRegions")} end
local function beneath(frame, root)
    if not root then return false end
    for _ = 1, 12 do
        if frame == root then return true end
        frame = call(frame, "GetParent")
        if not frame then return false end
    end
    return false
end

local function ready(Style)
    return Style and Style.applyPanel and Style.applyInput and Style.applyInk and Style.applyFlatButton
end

-- Flat navy ground at popup opacity with a hairline edge; optional gold title.
local function skinPanel(Style, frame, opts)
    if type(frame) ~= "table" or Style.isStyled(frame) then return false end
    opts = opts or {}
    local panel = {surface = "window", alphaRole = "popup", cover = opts.cover}
    if opts.title then
        panel.title = opts.title
        panel.titleRole = "sectionTitle"
        panel.titleColor = "accent"
        panel.titlePlain = true
    end
    return Style.applyPanel(frame, panel)
end

local function skinInput(Style, edit)
    if type(edit) == "table" and not Style.isStyled(edit) then Style.applyInput(edit) end
end

-- 增加记录 / 修改记录 / 设为已拍: the sidebar's small input window.
local function skinChangeFrame(Style, frame)
    if type(frame) ~= "table" or Style.isStyled(frame) then return end
    skinPanel(Style, frame, {title = frame.title})
    for _, region in ipairs(regions(frame)) do
        if region ~= frame.title and call(region, "GetObjectType") == "FontString" and not Style.isStyled(region) then
            Style.applyInk(region, {role = "body", color = "textDim", plain = true})
        end
    end
    skinInput(Style, frame.zhuangbei)
    skinInput(Style, frame.maijia)
    skinInput(Style, frame.jine)
end

-- 快速记账: dialog-border window with its own header art.
local function headerTitle(frame)
    local header = frame.texture
    for _, region in ipairs(regions(frame)) do
        if call(region, "GetObjectType") == "FontString" then
            local _, relativeTo = call(region, "GetPoint", 1)
            if header and relativeTo == header then return region end
        end
    end
end

local function isPanelButton(frame)
    return call(frame, "GetObjectType") == "Button" and type(frame.Left) == "table" and type(frame.Right) == "table"
end

local function skinAccounting(Style, frame)
    if type(frame) ~= "table" or Style.isStyled(frame) then return end
    skinPanel(Style, frame, {title = headerTitle(frame), cover = {frame.texture}})
    for _, child in ipairs(children(frame)) do
        local kind = call(child, "GetObjectType")
        if kind == "EditBox" then
            skinInput(Style, child)
        elseif isPanelButton(child) and not Style.isStyled(child) then
            Style.applyFlatButton(child)
        end
    end
end

-- 清空表格: the custom clear window with a check per boss.
local function skinClearFrame(Style, frame)
    if type(frame) ~= "table" or Style.isStyled(frame) then return end
    skinPanel(Style, frame, {title = frame.titleText})
    for _, region in ipairs(regions(frame)) do
        if call(region, "GetObjectType") == "Line" and not Style.isStyled(region) then Style.applyHairline(region) end
    end
    for _, check in ipairs(type(frame.buttons) == "table" and frame.buttons or {}) do
        if type(check) == "table" and not Style.isStyled(check) then Style.applyToggle(check, {keepCenter = true}) end
        if type(check) == "table" and check.Text and not Style.isStyled(check.Text) then Style.applyFontOnly(check.Text) end
    end
end

-- Pick lists and the number pad: ground and hairline only; their rows keep the
-- owner's own look.
local function skinList(Style, frame)
    skinPanel(Style, frame)
end

local function skinBar(Style, bar)
    if type(bar) ~= "table" or Style.isStyled(bar) then return end
    -- Settings scroll bars are drawn by the settings skin.
    local settings = call(BG.optionsBackground, "GetParent")
    if beneath(bar, settings) then return end
    Style.applyScrollBar(bar, {cover = Style.findScrollBarFill and Style.findScrollBarFill(bar) or nil})
end

local function scanScrolls(Style, node, depth)
    if not node or depth > 8 then return end
    for _, child in ipairs(children(node)) do
        if call(child, "GetObjectType") == "ScrollFrame" and type(child.ScrollBar) == "table" then
            skinBar(Style, child.ScrollBar)
        end
        scanScrolls(Style, child, depth + 1)
    end
end

-- The popups only: cheap, so it can follow every list rebuild.
function M.skinPopups()
    local Style = resolveStyle()
    if not ready(Style) then return end
    local sidebar = BG.auctionLogFrame
    if type(sidebar) == "table" then pcall(skinChangeFrame, Style, sidebar.changeFrame) end
    pcall(skinAccounting, Style, BG.ChatAccountingFrame)
    pcall(skinClearFrame, Style, BG.freeClearBiaoGeFrame)
    for _, name in ipairs({"FrameZhuangbeiList", "FrameMaijiaList", "FrameJineList", "FrameNumFrame", "FrameLootLog"}) do
        pcall(skinList, Style, BG[name])
    end
end

function M.skinPass()
    local Style = resolveStyle()
    if not ready(Style) then return end
    M.skinPopups()
    for bar in pairs(pendingBars) do pcall(skinBar, Style, bar) end
    if type(BG.MainFrame) == "table" then pcall(scanScrolls, Style, BG.MainFrame, 1) end
    if type(BG.auctionLogFrame) == "table" then pcall(scanScrolls, Style, BG.auctionLogFrame, 1) end
end
-- Pick lists, the number pad and the clear window are rebuilt or created on
-- demand: skin them right after their builder returns. Some builders (the clear
-- window) are only defined during the Init phase, after this file has loaded, so
-- install() runs again once Init and Init2 begin; each name is hooked once.
local hookedNames = {}
local barHooked = false
local function install()
    if type(hooksecurefunc) ~= "function" then return end
    for _, name in ipairs({"SetListzhuangbei", "SetListmaijia", "SetListjine", "CreateNumFrame", "CreateFreeClearBiaoGeFrame"}) do
        if not hookedNames[name] and type(BG[name]) == "function" then
            hookedNames[name] = true
            hooksecurefunc(BG, name, function() pcall(M.skinPopups) end)
        end
    end
    if not barHooked and type(BG.CreateSrollBarBackdrop) == "function" then
        barHooked = true
        hooksecurefunc(BG, "CreateSrollBarBackdrop", function(bar)
            if type(bar) ~= "table" then return end
            pendingBars[bar] = true
            local Style = resolveStyle()
            if ready(Style) then pcall(skinBar, Style, bar) end
        end)
    end
end
install()

if type(BG.Init) == "function" then
    BG.Init(function()
        local Style = resolveStyle()
        if not Style then return end
        install()
        Style.onRefresh(M.skinPass)
        local sidebar = BG.auctionLogFrame
        if type(sidebar) == "table" then call(sidebar, "HookScript", "OnShow", M.skinPass) end
        -- Init2 follows the complete Init queue, so every window exists.
        if type(BG.Init2) == "function" then BG.Init2(function() install(); M.skinPass() end) end
    end)
end
BG.BGNext.PopupSkin = M
return M
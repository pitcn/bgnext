-- In-place skin for the auction-log sidebar and the small upstream controls
-- around the bill window (close buttons, dropdowns). Hook and skin only: no
-- script is replaced, nothing here changes a filter, setting or message, and
-- classic is restored by the appliers themselves.
BG = BG or {}
BG.BGNext = BG.BGNext or {}
-- UIStyle is resolved when used, so file load order cannot disable the skin.
local function resolveStyle() return BG.BGNext and BG.BGNext.UIStyle end
local M = {}
local pendingClose = setmetatable({}, {__mode = "k"})
local pendingDrop = setmetatable({}, {__mode = "k"})
local function call(object, method, ...)
    if (type(object) == "table" or type(object) == "userdata") and type(object[method]) == "function" then
        return object[method](object, ...)
    end
end
local function children(frame) return {call(frame, "GetChildren")} end
local function beneath(frame, root)
    if not root then return false end
    for _ = 1, 12 do
        if frame == root then return true end
        frame = call(frame, "GetParent")
        if not frame then return false end
    end
    return false
end

-- Upstream label colours of the filter radios (green selected, gold otherwise);
-- classic is repainted from the live selection with these.
local function radioClassicColor(on)
    if on then return 0, 1, 0 end
    return 1, 0.82, 0
end

local function isDropDown(frame)
    return type(frame) == "table" and type(frame.bg) == "table" and frame.Text ~= nil and frame.Button ~= nil
end

local function skinClose(Style, button)
    if type(button) ~= "table" or Style.isStyled(button) then return end
    -- The bill window's own close belongs to the ledger skin.
    if BG.MainFrame and button == BG.MainFrame.CloseButton then return end
    Style.applyFlatClose(button)
end

local function skinDropDown(Style, dropDown)
    if not isDropDown(dropDown) or Style.isStyled(dropDown) then return end
    -- Settings dropdowns are drawn by the settings skin.
    local settings = call(BG.optionsBackground, "GetParent")
    if beneath(dropDown, settings) then return end
    Style.applyFlatDropdown(dropDown)
end

-- Every dropdown below a window, a few levels deep.
local function scanDropDowns(Style, node, depth)
    if not node or depth > 6 then return end
    for _, child in ipairs(children(node)) do
        if isDropDown(child) then
            skinDropDown(Style, child)
        else
            scanDropDowns(Style, child, depth + 1)
        end
    end
end

local function skinSidebar(Style, sidebar)
    -- Same navy ground as the main window, at the user's 背景材质透明度.
    if Style.applyPanel then
        Style.applyPanel(sidebar, { surface = "window", followUserAlpha = true })
    end
    -- 拍卖记录 is always FontGreen15 in classic (decoration, not an open-state
    -- colour). Preview uses the same utility voice as 说明书 / 设置 / 通知移动.
    if Style.registerUtilityButton and type(BG.ButtonAuctionLog) == "table" then
        Style.registerUtilityButton(BG.ButtonAuctionLog, BG.FontDis15, BG.FontGreen15)
    end
    skinClose(Style, sidebar.CloseButton)
    if sidebar.notText then
        Style.applyInk(sidebar.notText, {role = "body", color = "textMuted", plain = true})
    end
    if sidebar.sumText then
        Style.applyInk(sidebar.sumText, {role = "body", color = "text", plain = true})
    end
    local edit = sidebar.serachEdit
    if edit and not Style.isStyled(edit) then
        local icon = edit.searchIcon
        Style.applyInput(edit, {keep = icon and {[icon] = true} or nil})
        if icon then Style.applyMutedArt(icon) end
    end
    for _, child in ipairs(children(sidebar)) do
        local kind = call(child, "GetObjectType")
        if kind == "CheckButton" then
            -- The 自动生成表格账单 check: the shared capsule toggle.
            if not Style.isStyled(child) then Style.applyToggle(child, {keepCenter = true}) end
            if child.Text and not Style.isStyled(child.Text) then Style.applyFontOnly(child.Text) end
        elseif kind == "Frame" and (call(child, "GetWidth") or 99) <= 1.5 then
            -- The invisible 1x1 holder of the filter radios.
            for _, radio in ipairs(children(child)) do
                if call(radio, "GetObjectType") == "CheckButton" and radio.Text and not Style.isStyled(radio) then
                    Style.applyFlatRadio(radio, {classicColor = radioClassicColor})
                end
            end
        end
    end
end

function M.skinPass()
    local Style = resolveStyle()
    if not (Style and Style.applyFlatClose and Style.applyFlatRadio and Style.applyFlatDropdown) then return end
    if type(BG.auctionLogFrame) == "table" then pcall(skinSidebar, Style, BG.auctionLogFrame) end
    for button in pairs(pendingClose) do skinClose(Style, button) end
    for dropDown in pairs(pendingDrop) do skinDropDown(Style, dropDown) end
    if type(BG.MainFrame) == "table" then
        scanDropDowns(Style, BG.MainFrame, 1)
        if isDropDown(BG.NanDuDropDown and BG.NanDuDropDown.DropDown) then
            skinDropDown(Style, BG.NanDuDropDown.DropDown)
        end
    end
    if type(BG.auctionLogFrame) == "table" then scanDropDowns(Style, BG.auctionLogFrame, 1) end
end

-- Windows and dropdowns built later (lazy windows) are collected as they are
-- created and skinned on the next pass or right away.
local function install()
    if type(hooksecurefunc) ~= "function" then return end
    if type(BG.CreateCloseButton) == "function" then
        hooksecurefunc(BG, "CreateCloseButton", function(owner)
            local button = type(owner) == "table" and owner.CloseButton
            if not button then return end
            pendingClose[button] = true
            local Style = resolveStyle()
            if Style and Style.applyFlatClose then pcall(skinClose, Style, button) end
        end)
    end
    if type(BG.SkinDropDown) == "function" then
        hooksecurefunc(BG, "SkinDropDown", function(dropDown)
            if type(dropDown) == "table" then pendingDrop[dropDown] = true end
        end)
    end
end
install()

if type(BG.Init) == "function" then
    BG.Init(function()
        local Style = resolveStyle()
        if not Style then return end
        local sidebar = BG.auctionLogFrame
        if type(sidebar) == "table" then call(sidebar, "HookScript", "OnShow", M.skinPass) end
        Style.onRefresh(M.skinPass)
        -- Init2 follows the complete Init queue, so every window exists.
        if type(BG.Init2) == "function" then BG.Init2(M.skinPass) end
    end)
end
BG.BGNext.SidebarSkin = M
return M
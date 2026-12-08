-- In-place skin for the old Blizzard check boxes and radios in the trade,
-- mail and confirm windows (交易记账, 邮件记录, 邮寄, 交易确认). Texture-only:
-- the button keeps its size, anchors and hit rect, and its label stays under the
-- owner's colour and size (only the stroke is dropped). Hook and skin only; classic is restored by the
-- applier itself.
BG = BG or {}
BG.BGNext = BG.BGNext or {}
-- UIStyle is resolved when used, so file load order cannot disable the skin.
local function resolveStyle() return BG.BGNext and BG.BGNext.UIStyle end
local M = {}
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

-- "check", "radio" or nil: only buttons still wearing the template art.
local function artKind(button)
    if call(button, "GetObjectType") ~= "CheckButton" then return nil end
    local file = call(call(button, "GetNormalTexture"), "GetTexture")
    if type(file) ~= "string" then return nil end
    file = file:lower()
    if file:find("radiobutton", 1, true) then return "radio" end
    if file:find("checkbox", 1, true) then return "check" end
end

local function skinButton(Style, button, settings)
    if Style.isStyled(button) or beneath(button, settings) then return end
    local kind = artKind(button)
    if not kind then return end
    local opts = {keepText = true}
    if kind == "check" then
        local size = math.min(call(button, "GetWidth") or 0, call(button, "GetHeight") or 0)
        local box = math.max(12, math.min(18, math.floor(size - 8)))
        opts.box, opts.markSize = box, math.max(5, box - 8)
    end
    Style.applyFlatRadio(button, opts)
    -- The label keeps its size, colour and wrapping; only the stroke is dropped.
    local label = button.Text
    if type(label) == "table" and type(label.GetFont) == "function" and Style.applyFontOnly
        and not Style.isStyled(label) then
        Style.applyFontOnly(label, {cap = 100})
    end
end

local function scan(Style, node, depth, settings)
    if not node or depth > 8 then return end
    for _, child in ipairs(children(node)) do
        skinButton(Style, child, settings)
        scan(Style, child, depth + 1, settings)
    end
end

local function roots()
    local list = {TradeFrame, BG.MailHistoryMainFrame, BG.SendMailMainFrame, BG.SendMailMemberFrame,
        BG.ReceiveMainFrame, BG.ReceiveAuctionLogFrame}
    for index = 1, 4 do list[#list + 1] = _G["StaticPopup" .. index] end
    return list
end

function M.skinPass()
    local Style = resolveStyle()
    if not (Style and Style.applyFlatRadio) then return end
    local settings = call(BG.optionsBackground, "GetParent")
    for _, root in pairs(roots()) do
        if type(root) == "table" then pcall(scan, Style, root, 1, settings) end
    end
    -- Check boxes the owner keeps in BG.options but parents outside the settings window.
    if type(BG.options) == "table" then
        for _, button in pairs(BG.options) do
            if type(button) == "table" and type(button.GetObjectType) == "function" then
                pcall(skinButton, Style, button, settings)
            end
        end
    end
end

if type(BG.Init) == "function" then
    BG.Init(function()
        local Style = resolveStyle()
        if not Style then return end
        Style.onRefresh(M.skinPass)
        -- Init2 follows the complete Init queue, so every window exists.
        if type(BG.Init2) == "function" then
            BG.Init2(function()
                for _, root in pairs(roots()) do
                    if type(root) == "table" then call(root, "HookScript", "OnShow", M.skinPass) end
                end
                -- The copy-money check is re-parented onto the confirm popup each time.
                if type(hooksecurefunc) == "function" and type(BG.ShowAutoShowTradeCopyMoneyButton) == "function" then
                    hooksecurefunc(BG, "ShowAutoShowTradeCopyMoneyButton", M.skinPass)
                end
                M.skinPass()
            end)
        end
    end)
end
BG.BGNext.CheckSkin = M
return M
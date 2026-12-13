local _, ns = ...
local L = ns and ns.L or setmetatable({}, {__index = function(_, key) return key end})
BG = BG or {}
BG.BGNext = BG.BGNext or {}
local M = {}
BG.BGNext.BidIncrement = M

local function defaultIncrement()
    return BG.IsForever and 10 or 100
end

local function normalize(value)
    if type(value) == 'string' then
        if not value:match('^%d+$') then return defaultIncrement() end
        value = tonumber(value)
    end
    if type(value) ~= 'number' or value ~= value or value < 1
        or value > 9007199254740991 or value % 1 ~= 0 then return defaultIncrement() end
    return value
end

function M.read(root)
    local settings = type(root) == 'table' and root.settings
    return normalize(type(settings) == 'table' and settings.bidIncrement or nil)
end

function M.apply(root)
    local wa = BGA and BGA.aura_env
    local rows = wa and wa.MiniMoneyTbl
    if type(rows) ~= 'table' then return end
    for _, row in ipairs(rows) do
        if row[1] == 2000 then
            row[2], row[3] = M.read(root), M.read(root)
            return
        end
    end
end

function M.save(root, value)
    if type(root) ~= 'table' then return end
    root.settings = type(root.settings) == 'table' and root.settings or {}
    root.settings.bidIncrement = normalize(value)
    M.apply(root)
end

function M.buildPanel(parent, y)
    local Style = BG.BGNext.UIStyle
    local title = parent:CreateFontString(nil, 'OVERLAY')
    title:SetFont(BIAOGE_TEXT_FONT, 14, 'OUTLINE')
    title:SetPoint('TOPLEFT', parent, 15, y)
    title:SetWidth(560); title:SetJustifyH('LEFT')
    title:SetText(L['每次加价幅度'])
    local edit = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
    edit:SetSize(140, 28); edit:SetAutoFocus(false)
    edit:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 5, -10)
    local note = parent:CreateFontString(nil, 'OVERLAY')
    note:SetFont(BIAOGE_TEXT_FONT, 13, 'OUTLINE')
    note:SetPoint('TOPLEFT', edit, 'BOTTOMLEFT', -5, -10)
    note:SetWidth(560); note:SetJustifyH('LEFT')
    note:SetText(string.format(L['默认%d金币；仅影响100至1999金币档的加减幅度和最小加价，其他档位不变。输入正整数后按回车保存；非法值恢复%d，Esc取消。'], defaultIncrement(), defaultIncrement()))
    local function refresh() edit:SetText(tostring(M.read(BG.BGNext.DB))) end
    edit:SetScript('OnEnterPressed', function()
        M.save(BG.BGNext.DB, edit:GetText())
        refresh(); edit:ClearFocus()
    end)
    edit:SetScript('OnEscapePressed', function() refresh(); edit:ClearFocus() end)
    parent:HookScript('OnShow', refresh)
    parent:HookScript('OnHide', function() refresh(); edit:ClearFocus() end)
    refresh()
    if Style then
        Style.applyLabel(title, {role = 'heading', color = 'text'})
        Style.applyLabel(note, {color = 'textMuted', width = 560})
        Style.applySquareControl(edit, {cover = {edit.Left, edit.Middle, edit.Right}})
    end
    parent:SetSize(math.max(600, parent:GetWidth()), math.max(parent:GetHeight(), -y + 80 + note:GetStringHeight() + title:GetStringHeight()))
    return edit
end

if BG.Init then BG.Init(function() M.apply(BG.BGNext.DB) end) end
return M

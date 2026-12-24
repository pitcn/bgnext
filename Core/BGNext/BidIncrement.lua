local _, ns = ...
local L = ns and ns.L or setmetatable({}, {__index = function(_, key) return key end})
BG = BG or {}
BG.BGNext = BG.BGNext or {}
local M = {}
BG.BGNext.BidIncrement = M

local function defaultIncrement()
    return BG.IsForever and 10 or 100
end

local function valid(value)
    if type(value) == 'string' then
        if not value:match('^%d+$') then return nil end
        value = tonumber(value)
    end
    if type(value) ~= 'number' or value ~= value or value < 1
        or value > 9007199254740991 or value % 1 ~= 0 then return nil end
    return value
end

local function normalize(value) return valid(value) or defaultIncrement() end

-- Stable keys are exclusive upper price boundaries; 'top' is unbounded.
M.tiers = {{'50', 1}, {'100', 10}, {'200', 10}, {'2000', 50},
    {'5000', 100}, {'10000', 500}, {'20000', 1000}, {'50000', 2000},
    {'100000', 5000}, {'200000', 10000}, {'500000', 20000},
    {'1000000', 50000}, {'top', 100000}}

local function tierDefault(key)
    for _, tier in ipairs(M.tiers) do
        if tier[1] == key then return tier[2] end
    end
end

function M.readStep(root, key)
    local fallback = tierDefault(key)
    if not fallback then return nil end
    local settings = type(root) == 'table' and root.settings
    settings = type(settings) == 'table' and settings or {}
    local steps = settings.foreverBidSteps
    local override = type(steps) == 'table' and valid(steps[key])
    if override then return override end
    if key == '200' or key == '2000' then
        return valid(settings.bidIncrement) or fallback
    end
    return fallback
end

function M.saveStep(root, key, value)
    local fallback = tierDefault(key)
    if not BG.IsForever or type(root) ~= 'table' or not fallback then return end
    root.settings = type(root.settings) == 'table' and root.settings or {}
    local settings = root.settings
    settings.foreverBidSteps = type(settings.foreverBidSteps) == 'table' and settings.foreverBidSteps or {}
    settings.foreverBidSteps[key] = valid(value) or fallback
    M.apply(root)
end

function M.resetStep(root, key) M.saveStep(root, key, tierDefault(key)) end

function M.read(root)
    local settings = type(root) == 'table' and root.settings
    return normalize(type(settings) == 'table' and settings.bidIncrement or nil)
end

function M.apply(root)
    local wa = BGA and BGA.aura_env
    local rows = wa and wa.MiniMoneyTbl
    if type(rows) ~= 'table' then return end
    if BG.IsForever then
        -- Split the old 100-1999 tier once; repeated Init/settings refreshes
        -- must not insert duplicate boundaries.
        if rows[3] and rows[3][1] == 2000 then
            table.insert(rows, 3, {200, 10, 10})
        end
        local settings = type(root) == 'table' and root.settings
        local legacy = normalize(type(settings) == 'table' and settings.bidIncrement)
        for _, row in ipairs(rows) do
            row[2] = M.readStep(root, row[1] and tostring(row[1]) or 'top')
            if row[1] == 200 or row[1] == 2000 then
                row[3] = legacy
            end
        end
        return
    end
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

local function buildForeverPanel(parent, y)
    local Style = BG.BGNext.UIStyle
    local title = parent:CreateFontString(nil, 'OVERLAY')
    title:SetFont(BIAOGE_TEXT_FONT, 14, 'OUTLINE')
    title:SetPoint('TOPLEFT', parent, 15, y)
    title:SetWidth(560); title:SetJustifyH('LEFT')
    title:SetText(L['每次加价幅度'])
    local note = parent:CreateFontString(nil, 'OVERLAY')
    note:SetFont(BIAOGE_TEXT_FONT, 13, 'OUTLINE')
    note:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -10)
    note:SetWidth(560); note:SetJustifyH('LEFT')
    note:SetText(L['无限服：按加价前金额分档，影响自动出价和加减按钮。旧设置继续覆盖100至1999金币，直到逐档修改或恢复默认。最低加价保持原规则。输入正整数后回车保存；非法值恢复本档默认，Esc或关闭取消。'])
    local controls, lower = {}, 0
    local offset = y - title:GetStringHeight() - note:GetStringHeight() - 25
    for i, tier in ipairs(M.tiers) do
        local key = tier[1]
        local upper = tonumber(key)
        local label = parent:CreateFontString(nil, 'OVERLAY')
        label:SetFont(BIAOGE_TEXT_FONT, 13, 'OUTLINE')
        label:SetPoint('TOPLEFT', parent, 15, offset - (i - 1) * 40)
        label:SetWidth(205); label:SetJustifyH('LEFT')
        label:SetText(upper and string.format(L['%d至%d金币'], lower, upper - 1)
            or string.format(L['%d金币及以上'], lower))
        local edit = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
        edit:SetSize(100, 28); edit:SetAutoFocus(false)
        edit:SetPoint('TOPLEFT', label, 'TOPRIGHT', 10, 5)
        local reset = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
        reset:SetSize(225, 28)
        reset:SetPoint('LEFT', edit, 'RIGHT', 10, 0)
        reset:SetText(string.format(L['恢复本档默认（%d）'], tier[2]))
        local function refresh() edit:SetText(tostring(M.readStep(BG.BGNext.DB, key))) end
        edit:SetScript('OnEnterPressed', function()
            M.saveStep(BG.BGNext.DB, key, edit:GetText())
            refresh(); edit:ClearFocus()
        end)
        edit:SetScript('OnEscapePressed', function() refresh(); edit:ClearFocus() end)
        reset:SetScript('OnClick', function()
            M.resetStep(BG.BGNext.DB, key)
            refresh(); edit:ClearFocus()
        end)
        controls[i] = {edit = edit, reset = reset, refresh = refresh}
        refresh()
        if Style then
            Style.applyLabel(label, {color = 'text'})
            Style.applySquareControl(edit, {cover = {edit.Left, edit.Middle, edit.Right}})
            Style.applyButton(reset)
        end
        lower = upper
    end
    local function refreshAll()
        for _, control in ipairs(controls) do control.refresh(); control.edit:ClearFocus() end
    end
    parent:HookScript('OnShow', refreshAll)
    parent:HookScript('OnHide', refreshAll)
    if Style then
        Style.applyLabel(title, {role = 'heading', color = 'text'})
        Style.applyLabel(note, {color = 'textMuted', width = 560})
    end
    parent:SetSize(math.max(600, parent:GetWidth()), math.max(parent:GetHeight(), -offset + #controls * 40 + 20))
    return controls
end

function M.buildPanel(parent, y)
    if BG.IsForever then return buildForeverPanel(parent, y) end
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

local _, ns = ...

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local L = ns and ns.L or setmetatable({}, { __index = function(_, key) return tostring(key) end })
local M = {}

local function familyFromGlobals()
    local adapters = BG.BGNext.OwnCharactersAdapters
    if adapters and type(adapters.detect) == "function" then return adapters.detect(BG) end
    if BG.IsRetail then return "retail" end
    if BG.IsMOP then return "mop" end
    if BG.IsCTM then return "cata" end
    if BG.IsTitan then return "titan" end
    if BG.IsWLK then return "wrath" end
    if BG.IsTBC then return "tbc" end
    if BG.IsForever then return "forever" end
    if BG.IsVanilla then return "vanilla" end
end

function M.viewModel(root, family)
    local catalog, settings = BG.BGNext.FeatureCatalog, BG.BGNext.FeatureSettings
    local result = { mode = settings.mode(root, family), groups = {} }
    for _, group in ipairs(catalog.groups()) do
        local projected = { id = group.id, titleKey = group.titleKey, rows = {} }
        for _, entry in ipairs(catalog.all()) do
            if entry.group == group.id and catalog.available(entry, family) then
                local required = entry.policy == "required"
                projected.rows[#projected.rows + 1] = {
                    id = entry.id,
                    nameKey = entry.nameKey,
                    summaryKey = entry.summaryKey,
                    required = required,
                    saved = required and nil or settings.savedValue(root, entry.id),
                    enabled = settings.isEnabled(root, entry.id, family),
                }
            end
        end
        if #projected.rows > 0 then result.groups[#result.groups + 1] = projected end
    end
    return result
end

function M.applyMode(root, family, mode)
    return BG.BGNext.FeatureSettings.applyMode(root, mode, family)
end

function M.toggleFeature(root, family, id, value)
    local catalog = BG.BGNext.FeatureCatalog
    local entry = catalog.get(id)
    if not entry then return false, "unknown" end
    if not catalog.available(entry, family) then return false, "unavailable" end
    return BG.BGNext.FeatureSettings.setEnabled(root, id, value)
end

local function refreshRuntimes()
    for _, name in ipairs({ "AuctionPriceUI", "AuctionQueueRuntime", "LootAuctionEntry", "WishlistUI", "OwnCharactersRuntime", "EquipmentFilterRuntime", "EquipmentFilterUI", "CurrentSettlementUI", "LeaderToolsUI", "UIThemeSettings" }) do
        local runtime = BG.BGNext[name]
        if runtime and type(runtime.refreshFeatureState) == "function" then runtime.refreshFeatureState() end
    end
end

function M.buildPanel()
    if type(CreateFrame) ~= "function" or type(BG.OptionsCreateTab) ~= "function"
        or type(BG.CreateButton) ~= "function" or type(BG.BGNext.DB) ~= "table"
        or not BG.BGNext.FeatureCatalog or not BG.BGNext.FeatureSettings then return nil end

    local family = familyFromGlobals()
    if not family then return nil end
    local panel = BG.OptionsCreateTab("Options_featureManagement", L["功能管理"])
    if type(panel) ~= "table" then return nil end
    local Style = BG.BGNext.UIStyle
    local widgets, y = {}, 0

    local title = panel:CreateFontString()
    title:SetFont(BIAOGE_TEXT_FONT, 16, "OUTLINE")
    title:SetPoint("TOPLEFT", panel, 15, y)
    title:SetText(L["BGNext 功能管理"])
    if Style then Style.applyLabel(title, {role = "sectionTitle", color = "text"}) end
    y = y - 28

    local modeText = panel:CreateFontString()
    modeText:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
    modeText:SetPoint("TOPLEFT", panel, 15, y)
    if Style then Style.applyLabel(modeText, {role = "body", color = "textDim", plain = true}) end
    y = y - 28

    local fullButton = BG.CreateButton(panel)
    fullButton:SetPoint("TOPLEFT", panel, 15, y)
    fullButton:SetText(L["完整模式"])
    fullButton:SetSize(math.max(95, fullButton:GetFontString():GetStringWidth() + 24), 24)
    local basicButton = BG.CreateButton(panel)
    basicButton:SetPoint("LEFT", fullButton, "RIGHT", 10, 0)
    basicButton:SetText(L["基础模式"])
    basicButton:SetSize(math.max(95, basicButton:GetFontString():GetStringWidth() + 24), 24)
    y = y - 42

    -- Headings and rows are pooled by position: a refresh after a toggle or a
    -- mode click reuses the same widgets instead of creating new ones.
    local headingPool, rowPool = {}, {}
    local render -- assigned below; the row checks call it after a toggle

    local function heading(index)
        local text = headingPool[index]
        if not text then
            text = panel:CreateFontString()
            text:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
            text:SetTextColor(0, 0.75, 1)
            headingPool[index] = text
            if Style then Style.applyLabel(text, {role = "sectionTitle", color = "accent", plain = true}) end
        end
        return text
    end

    local function rowFrame(index)
        local line = rowPool[index]
        if line then return line end
        line = CreateFrame("Frame", nil, panel)
        line:SetSize(620, 46)
        line.required = line:CreateFontString()
        line.required:SetPoint("TOPLEFT", line, 24, 0)
        line.required:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
        line.check = CreateFrame("CheckButton", nil, line, "UICheckButtonTemplate")
        line.check:SetPoint("TOPLEFT", line, 0, 4)
        line.check:SetScript("OnClick", function(self)
            if not line.rowId then return end
            M.toggleFeature(BG.BGNext.DB, family, line.rowId, self:GetChecked() and true or false)
            refreshRuntimes()
            render()
        end)
        line.name = line:CreateFontString()
        line.name:SetPoint("TOPLEFT", line, 24, 0)
        line.name:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
        line.summary = line:CreateFontString()
        line.summary:SetPoint("TOPLEFT", line, 24, -20)
        line.summary:SetWidth(570)
        line.summary:SetJustifyH("LEFT")
        line.summary:SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
        line.summary:SetTextColor(0.75, 0.75, 0.75)
        if Style then
            Style.applyToggle(line.check, {keepCenter = true})
            Style.applyLabel(line.name, {after = line.check, color = "text", plain = true})
            -- Description sits under the name, muted, one step larger than classic.
            Style.applyLabel(line.summary, {role = "body", color = "textMuted", plain = true,
                anchor = {"TOPLEFT", line.name, "BOTTOMLEFT", 0, -4}})
        end
        rowPool[index] = line
        return line
    end

    -- Preview-only required tag, created on first use (never in classic).
    local tags = {}
    local function requiredTag(line)
        local tag = tags[line]
        if not tag then
            tag = line:CreateFontString()
            tags[line] = tag
            tag:SetFont(BIAOGE_TEXT_FONT, 12, "")
            tag:SetJustifyH("CENTER")
            tag:SetText(L["必需"])
            tag:Hide()
            if Style then Style.applyLabel(tag, {role = "caption", color = "textMuted", plain = true}) end
        end
        local width = 36
        if type(tag.GetStringWidth) == "function" then
            width = math.max(36, tonumber((tag:GetStringWidth())) or 0)
        end
        tag:SetWidth(width)
        tag:ClearAllPoints()
        tag:SetPoint("LEFT", line.check, "LEFT", 0, 0)
        return tag
    end

    -- Preview row height follows the wrapped description: name band (26) +
    -- description + 14 gap, never tighter than the classic 49.
    local function rowStep(line)
        local height = tonumber((line.summary:GetStringHeight())) or 0
        return math.max(49, math.ceil(26 + (height or 0) + 14))
    end

    render = function()
        for _, widget in ipairs(widgets) do
            widget:Hide()
            if Style then Style.hideSectionRule(widget) end
        end
        widgets, y = {}, -98
        local preview = Style and Style.isPreviewActive() or false
        local model = M.viewModel(BG.BGNext.DB, family)
        local modeLabels = { full = L["完整模式"], basic = L["基础模式"], custom = L["自定义模式"] }
        modeText:SetText(L["当前模式："] .. (modeLabels[model.mode] or model.mode))
        if Style and Style.setButtonSelected then
            Style.setButtonSelected(fullButton, model.mode == "full")
            Style.setButtonSelected(basicButton, model.mode == "basic")
        end
        local headingIndex, rowIndex = 0, 0
        for _, group in ipairs(model.groups) do
            headingIndex = headingIndex + 1
            local title = heading(headingIndex)
            widgets[#widgets + 1] = title
            title:ClearAllPoints()
            title:SetPoint("TOPLEFT", panel, 15, y)
            title:SetText(L[group.titleKey])
            title:Show()
            if Style then Style.applySectionRule(title) end
            y = y - (preview and 32 or 25)
            for _, row in ipairs(group.rows) do
                rowIndex = rowIndex + 1
                local line = rowFrame(rowIndex)
                widgets[#widgets + 1] = line
                line:ClearAllPoints()
                line:SetPoint("TOPLEFT", panel, 15, y)
                line:Show()
                if tags[line] then tags[line]:Hide() end
                if row.required and preview then
                    -- Preview: a muted tag sits in the toggle column so every
                    -- name starts on the same edge.
                    line.rowId = nil
                    line.check:Hide(); line.required:Hide()
                    local tag = requiredTag(line)
                    line.name:SetText(L[row.nameKey])
                    line.name:ClearAllPoints()
                    line.name:SetPoint("LEFT", tag, "RIGHT", 4, 0)
                    line.name:Show()
                    tag:Show()
                elseif row.required then
                    line.rowId = nil
                    line.check:Hide(); line.name:Hide()
                    line.required:SetText(L[row.nameKey] .. " |cff80c0ff" .. L["（必需）"] .. "|r")
                    line.required:Show()
                else
                    line.rowId = row.id
                    line.required:Hide()
                    line.check:SetChecked(row.enabled)
                    line.check:Show()
                    line.name:SetText(L[row.nameKey])
                    if preview then
                        line.name:ClearAllPoints()
                        line.name:SetPoint("LEFT", line.check, "RIGHT", 4, 0)
                    end
                    line.name:Show()
                end
                line.summary:SetText(L[row.summaryKey])
                y = y - (preview and rowStep(line) or 49)
            end
            y = y - (preview and 16 or 8)
        end
        panel:SetSize(650, math.max(1, -y + 20))
    end
    fullButton:SetScript("OnClick", function() M.applyMode(BG.BGNext.DB, family, "full"); refreshRuntimes(); render() end)
    basicButton:SetScript("OnClick", function() M.applyMode(BG.BGNext.DB, family, "basic"); refreshRuntimes(); render() end)
    render()
    -- A theme switch re-lays the rows (tag column, spacing) in the new theme.
    if Style and type(Style.onRefresh) == "function" then Style.onRefresh(function() render() end) end
    return panel
end

if type(BG.Init) == "function" then BG.Init(function() M.buildPanel() end) end

BG.BGNext.FeatureManagementUI = M
return M

local _, ns = ...
local L = ns and ns.L or setmetatable({}, {__index = function(_, key) return key end})
BG = BG or {}
BG.BGNext = BG.BGNext or {}

local UITheme = BG.BGNext.UITheme

local M = {}
local featurePanel

function M.isFeatureEnabled(root)
    local settings = BG.BGNext.FeatureSettings
    return not settings or type(settings.isCurrentEnabled) ~= "function"
        or settings.isCurrentEnabled("appearance", BG, root or BG.BGNext.DB)
end

function M.refreshFeatureState()
    local enabled = M.isFeatureEnabled(BG.BGNext.DB)
    -- The page is never hidden: with 外观增强 off the saved/default theme is still
    -- applied at startup, so 经典外观 must stay reachable. The page container is
    -- left to BG.HideTab; only the scroll child and its ScrollFrame are shown here.
    if featurePanel then
        featurePanel:Show()
        local scroll = featurePanel:GetParent()
        if scroll and type(scroll.Show) == "function" then scroll:Show() end
    end
    return enabled
end

-- read resolves the saved theme choice to a normalized value without writing.
-- No saved choice (missing root, settings, or uiTheme) is preview; an explicit
-- classic choice is kept.
function M.read(root)
    local theme
    if type(root) == "table" and type(root.settings) == "table" then
        theme = root.settings.uiTheme
    end
    return UITheme.normalize(theme)
end

-- choose validates the theme, applies it through the supplied function, and
-- persists the value only after a successful apply.
function M.choose(root, themeId, apply)
    if themeId ~= "classic" and themeId ~= "preview" then
        return false, "invalid-theme"
    end
    if type(root) ~= "table" then
        return false, "no-root"
    end
    if type(apply) ~= "function" then
        return false, "no-apply"
    end
    local ok, err = apply(themeId)
    if not ok then
        return false, err
    end
    if type(root.settings) ~= "table" then
        root.settings = {}
    end
    root.settings.uiTheme = themeId
    -- Right-click "还原设置" on 背景材质透明度 follows the current theme.
    -- This only updates the in-memory reset; the saved alpha is not written.
    if type(BG.options) == "table" then
        BG.options.alphareset = UITheme.defaultSliderAlpha(root)
    end
    return true
end

-- buildPanel constructs the isolated appearance tab. It returns harmlessly
-- unless every required existing API and runtime module is available.
function M.buildPanel()
    if type(BG) ~= "table"
        or type(BG.OptionsCreateTab) ~= "function"
        or type(BG.CreateButton) ~= "function"
        or type(BG.BGNext) ~= "table"
        or type(BG.BGNext.DB) ~= "table"
        or type(BG.BGNext.LegacyLedgerSkin) ~= "table" then
        return
    end

    local Skin = BG.BGNext.LegacyLedgerSkin
    local UIStyle = BG.BGNext.UIStyle
    local panel = BG.OptionsCreateTab("Options_appearance", L["外观预览"])
    if type(panel) ~= "table" then
        return
    end
    featurePanel = panel

    local y = 0

    local heading = panel:CreateFontString()
    heading:SetFont(BIAOGE_TEXT_FONT, 16, "OUTLINE")
    heading:SetTextColor(1, 1, 1)
    heading:SetText(L["BGNext 外观"])
    heading:SetPoint("TOPLEFT", panel, 15, y)
    y = y - 32

    local description = panel:CreateFontString()
    description:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
    description:SetTextColor(1, 1, 1)
    description:SetText(L["新外观只改变界面样式（团队账单、小地图菜单、弹窗、说明书、关于窗口、角色总览），不改变布局、拍卖或账单数据。\n使用新外观时，「背景材质透明度」滑块就是窗口的真实不透明度，新玩家默认 0.94，已保存的值不会改变。"])
    description:SetPoint("TOPLEFT", panel, 15, y)
    y = y - 40

    local status = panel:CreateFontString()
    status:SetFont(BIAOGE_TEXT_FONT, 14, "OUTLINE")
    status:SetTextColor(1, 0.82, 0)
    status:SetPoint("TOPLEFT", panel, 15, y)

    local classicButton, previewButton, note
    local function refresh()
        local current = M.read(BG.BGNext.DB)
        status:SetText(current == "preview" and L["当前：BGNext 预览"] or L["当前：经典外观"])
        if UIStyle and type(UIStyle.applySegment) == "function" and classicButton and previewButton and note then
            if UIStyle.isPreviewActive() then
                UIStyle.setButtonState(classicButton, current == "classic" and "selected" or "normal")
                UIStyle.setButtonState(previewButton, current == "preview" and "selected" or "normal")
            end
            UIStyle.applySegment(classicButton, {selected = current == "classic"})
            UIStyle.applySegment(previewButton, {selected = current == "preview", after = classicButton})
            UIStyle.applyLabel(heading, {role = "sectionTitle", color = "accent", plain = true})
            UIStyle.applyLabel(description, {color = "textDim", width = 520})
            UIStyle.applyLabel(status, {alpha = 0})
            UIStyle.applyLabel(note, {role = "caption", color = "textMuted"})
        end
    end

    classicButton = BG.CreateButton(panel)
    classicButton:SetSize(100, 25)
    classicButton:SetPoint("TOPLEFT", panel, 15, y - 32)
    classicButton:SetText(L["经典外观"])
    classicButton:SetScript("OnClick", function()
        local ok = M.choose(BG.BGNext.DB, "classic", function(id)
            local applied, err = Skin.apply(id, Skin.buildRuntimeRegistry(), BiaoGe.options.alpha)
            if applied and UIStyle then UIStyle.refreshAll(id, BiaoGe.options.alpha) end
            return applied, err
        end)
        if ok then
            refresh()
        end
    end)

    previewButton = BG.CreateButton(panel)
    previewButton:SetSize(100, 25)
    previewButton:SetPoint("LEFT", classicButton, "RIGHT", 10, 0)
    previewButton:SetText(L["BGNext 预览"])
    previewButton:SetScript("OnClick", function()
        local ok = M.choose(BG.BGNext.DB, "preview", function(id)
            local applied, err = Skin.apply(id, Skin.buildRuntimeRegistry(), BiaoGe.options.alpha)
            if applied and UIStyle then UIStyle.refreshAll(id, BiaoGe.options.alpha) end
            return applied, err
        end)
        if ok then
            refresh()
        end
    end)

    note = panel:CreateFontString()
    note:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
    note:SetTextColor(0.8, 0.8, 0.8)
    note:SetText(L["预览主题仍在测试；如遇显示问题可立即切回经典外观。"])
    note:SetPoint("TOPLEFT", panel, 15, y - 72)

    refresh()
    if UIStyle and type(UIStyle.onRefresh) == "function" then UIStyle.onRefresh(refresh) end
    M.refreshFeatureState()
end

if type(BG) == "table" and type(BG.Init) == "function" then
    BG.Init(function()
        -- After Options.lua's Init, which hard-codes alphareset = 0.8.
        if type(BG.options) == "table" then
            BG.options.alphareset = UITheme.defaultSliderAlpha(BG.BGNext and BG.BGNext.DB)
        end
        M.buildPanel()
    end)
end

BG.BGNext.UIThemeSettings = M
return M

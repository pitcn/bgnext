-- BGNext role-overview column settings.
--
-- Stores which columns the user hid, scoped per client family, so hiding
-- "熔火之心" on the anniversary client leaves the retail or MoP layout alone.
--
-- Only booleans are stored, and only for columns the catalog declares. Hiding
-- a column changes the projection and the window size; it never deletes a
-- stored character snapshot.

local AddonName, ns = ...
local L = ns and ns.L or setmetatable({}, { __index = function(_, key) return tostring(key) end })

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local M = {}

local SECTIONS = { raid = "raidColumns", resource = "resourceColumns" }

M.sortOptions = {
    { id = "default", title = "默认" },
    { id = "class", title = "职业-装等-名字" },
    { id = "itemLevel", title = "装等高到低" },
    { id = "level", title = "等级高到低" },
    { id = "name", title = "名字" },
    { id = "updatedAt", title = "最近更新" },
}

local function validSortMode(value)
    for _, option in ipairs(M.sortOptions) do
        if value == option.id then return true end
    end
    return false
end

function M.sortMode(root)
    local settings = type(root) == "table" and root.settings
    local mode = type(settings) == "table" and settings.roleOverviewSortMode
    return validSortMode(mode) and mode or "default"
end

function M.setSortMode(root, mode)
    if type(root) ~= "table" or not validSortMode(mode) then return false end
    root.settings = type(root.settings) == "table" and root.settings or {}
    root.settings.roleOverviewSortMode = mode
    return true
end

local function isFamily(family)
    return type(family) == "string" and family ~= ""
end

local function store(root, create)
    if type(root) ~= "table" then return nil end
    local existing = root.roleOverviewColumns
    if type(existing) ~= "table" then
        if not create then return nil end
        existing = {}
        root.roleOverviewColumns = existing
    end
    return existing
end

local function familyStore(root, family, create)
    if not isFamily(family) then return nil end
    local columns = store(root, create)
    if not columns then return nil end
    local entry = columns[family]
    if type(entry) ~= "table" then
        if not create then return nil end
        entry = { raid = {}, resource = {} }
        columns[family] = entry
    end
    entry.raid = type(entry.raid) == "table" and entry.raid or {}
    entry.resource = type(entry.resource) == "table" and entry.resource or {}
    return entry
end

-- Creates the per-family override table. Defaults are not written out: an
-- absent override means "use the catalog default", so a later catalog change
-- is picked up instead of being frozen into the save.
function M.ensure(root, family, catalog)
    if type(catalog) ~= "table" then return nil end
    return familyStore(root, family, true)
end

function M.isVisible(root, family, section, columnId, catalog)
    local sectionKey = SECTIONS[section]
    if not sectionKey or type(catalog) ~= "table" then return false end

    local declared
    for _, column in ipairs(catalog[sectionKey] or {}) do
        if column.id == columnId then declared = column break end
    end
    if not declared then return false end

    -- Read the override with explicit branches: `a and b or nil` would turn a
    -- stored `false` back into nil and silently re-show a hidden column.
    local entry = familyStore(root, family, false)
    local overrides
    if entry then
        overrides = entry[section]
        if type(overrides) == "table" then
            local override = overrides[columnId]
            if type(override) == "boolean" then return override end
        end
    end
    if declared.defaultVisible == true then return true end
    -- Read-only legacy compatibility, mirroring OwnCharactersView.visibleColumns:
    -- before the cooldown columns were merged each cooldown had its own override.
    -- A legacy "on" keeps the merged list shown, so the checkbox must read ticked.
    local source = type(declared.source) == "table" and declared.source or nil
    if source and source.kind == "profession-cooldown-list" and type(overrides) == "table" then
        for _, cooldown in ipairs(type(source.entries) == "table" and source.entries or {}) do
            if type(cooldown) == "table" and overrides[cooldown.key] == true then return true end
        end
    end
    return false
end

function M.setVisible(root, family, section, columnId, visible)
    if not SECTIONS[section] or type(columnId) ~= "string" then return end
    if type(visible) ~= "boolean" then return end
    local entry = familyStore(root, family, true)
    if not entry then return end
    entry[section][columnId] = visible
end

-- Clears this family's overrides only, restoring catalog defaults without
-- touching another client's layout or any character snapshot.
function M.resetFamily(root, family)
    local columns = store(root, false)
    if not columns or not isFamily(family) then return end
    columns[family] = nil
end

-- Returns the override table in the shape the projection expects.
function M.visibilityFor(root, family)
    local entry = familyStore(root, family, false)
    local visibility = { raid = {}, resource = {} }
    if not entry then return visibility end
    for section in pairs(SECTIONS) do
        for columnId, value in pairs(entry[section] or {}) do
            if type(value) == "boolean" and type(columnId) == "string" then
                visibility[section][columnId] = value
            end
        end
    end
    return visibility
end

-- Display preference only: true limits the overview to max-level characters.
-- Only Forever defaults to showing leveling characters. Explicit booleans
-- take priority on every client, with the new key winning over the legacy
-- roleOverviewShowNonMaxLevel key. Reading never rewrites either preference
-- or touches a stored character snapshot.
function M.maxLevelOnly(root)
    local settings = type(root) == "table" and root.settings or nil
    if type(settings) == "table" then
        if type(settings.roleOverviewMaxLevelOnly) == "boolean" then
            return settings.roleOverviewMaxLevelOnly
        end
        if type(settings.roleOverviewShowNonMaxLevel) == "boolean" then
            return not settings.roleOverviewShowNonMaxLevel
        end
    end
    return BG.IsForever ~= true
end

function M.setMaxLevelOnly(root, value)
    if type(root) ~= "table" or type(value) ~= "boolean" then return end
    root.settings = type(root.settings) == "table" and root.settings or {}
    root.settings.roleOverviewMaxLevelOnly = value
end

-- Whole-row filtering is retained only for a prior explicit user choice.
function M.explicitMaxLevelOnly(root)
    local s = type(root) == "table" and root.settings
    if type(s) == "table" and (type(s.roleOverviewMaxLevelOnly) == "boolean"
        or type(s.roleOverviewShowNonMaxLevel) == "boolean") then return M.maxLevelOnly(root) end
    return false
end

function M.raidMaxLevelOnly(root)
    local s = type(root) == "table" and root.settings
    if type(s) == "table" and type(s.roleOverviewRaidMaxLevelOnly) == "boolean" then
        return s.roleOverviewRaidMaxLevelOnly
    end
    return true
end

function M.setRaidMaxLevelOnly(root, value)
    if type(root) ~= "table" or type(value) ~= "boolean" then return end
    root.settings = type(root.settings) == "table" and root.settings or {}
    root.settings.roleOverviewRaidMaxLevelOnly = value
end

local function normalizeScale(value)
    if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then return nil end
    return math.floor(math.max(0.5, math.min(1.5, value)) * 100 + 0.5) / 100
end

-- A local display preference only; absent/invalid values never migrate storage.
function M.scale(root)
    local settings = type(root) == "table" and root.settings or nil
    return normalizeScale(type(settings) == "table" and settings.roleOverviewScale) or 1
end

function M.setScale(root, value)
    local scale = normalizeScale(value)
    if type(root) ~= "table" or not scale then return false end
    root.settings = type(root.settings) == "table" and root.settings or {}
    root.settings.roleOverviewScale = scale
    return true
end

-- Returns a predicate saying whether this client can actually read a column.
-- Both the settings page and the projection use it, so a field with no
-- verified reader is neither offered as a checkbox nor rendered with a guess.
--
-- `snapshots` (optional) are this client's stored character snapshots. A
-- profession cooldown list stays offered while any stored snapshot already
-- holds one of its cooldowns, exactly as the overview keeps showing it, so the
-- checkbox does not depend on which character happens to be logged in.
local function hasStoredCooldown(column, snapshots)
    local source = type(column.source) == "table" and column.source or nil
    if not source or source.kind ~= "profession-cooldown-list" or type(source.entries) ~= "table" then
        return false
    end
    for _, snapshot in pairs(type(snapshots) == "table" and snapshots or {}) do
        local map = type(snapshot) == "table" and snapshot.professionCooldowns or nil
        if type(map) == "table" then
            for _, entry in ipairs(source.entries) do
                if type(entry) == "table" and type(map[entry.key]) == "table" then return true end
            end
        end
    end
    return false
end

function M.availableColumns(family, catalog, api, snapshots)
    local adapters = BG.BGNext.OwnCharactersAdapters
    api = api or _G

    local index = {}
    for section, sectionKey in pairs(SECTIONS) do
        index[section] = {}
        if type(catalog) == "table" then
            for _, column in ipairs(catalog[sectionKey] or {}) do
                index[section][column.id] = column
            end
        end
    end

    return function(section, columnId)
        local column = index[section] and index[section][columnId] or nil
        if not column then return false end

        if hasStoredCooldown(column, snapshots) then return true end
        return adapters ~= nil and adapters.canReadColumn(family, api, column) == true
    end
end

-- Resolves the label shown for a column. Raid columns prefer Blizzard's own
-- localized zone name so BGNext does not ship a hand-written raid name where
-- the client can supply the real one.
function M.columnLabel(column)
    if type(column) ~= "table" then return "" end
    if column.zoneId and type(GetRealZoneText) == "function" then
        local zoneName = GetRealZoneText(column.zoneId)
        if type(zoneName) == "string" and zoneName ~= "" then return zoneName end
    end
    -- A compact header may need a clearer settings label ("副专业：烹饪").
    if type(column.settingsTitle) == "string" and column.settingsTitle ~= "" then
        return L[column.settingsTitle]
    end
    return L[column.title or ""]
end

local PANEL_SECTIONS = {
    { section = "raid", key = "raidColumns", title = "团本完成列" },
    { section = "resource", key = "resourceColumns", title = "货币与资源列" },
}

-- The confirmation text for a destructive clear, naming the exact scope so a
-- user never wipes another client's records by surprise.
function M.clearDialogText(kind)
    if kind == "family" then
        return L["确认清空当前版本的角色数据？此操作不可撤销。"]
    end
    return L["确认清空全部版本的角色数据？此操作不可撤销。"]
end

function M.characterOrderRows(root, family, model)
    local snapshots = type(model) == "table" and type(model.listOrdered) == "function"
        and model.listOrdered(root, family) or {}
    local counts, rows = {}, {}
    for _, snapshot in ipairs(snapshots) do
        if type(snapshot) == "table" and type(snapshot.realmId) == "number"
            and type(snapshot.player) == "string" and snapshot.player ~= "" then
            counts[snapshot.player] = (counts[snapshot.player] or 0) + 1
        end
    end
    for index, snapshot in ipairs(snapshots) do
        if type(snapshot) == "table" and type(snapshot.realmId) == "number"
            and type(snapshot.player) == "string" and snapshot.player ~= "" then
            local realm = type(snapshot.realmName) == "string" and snapshot.realmName ~= ""
                and snapshot.realmName or tostring(snapshot.realmId)
            rows[#rows + 1] = {
                realmId = snapshot.realmId, realmName = realm, player = snapshot.player,
                visible = not (model.isCharacterHidden and model.isCharacterHidden(root, family, snapshot.realmId, snapshot.player)),
                label = counts[snapshot.player] > 1 and (realm .. "-" .. snapshot.player) or snapshot.player,
                canMoveUp = index > 1, canMoveDown = index < #snapshots,
            }
        end
    end
    return rows
end

function M.characterOrderLayout(rowCount, orderTop)
    local count = math.max(tonumber(rowCount) or 0, 1)
    local top = tonumber(orderTop) or 0
    local restoreY = top - count * 52 - 4
    local lowerY = restoreY - 101
    return { restoreY = restoreY, lowerY = lowerY, height = math.abs(lowerY) + 160 }
end

-- Shows the confirmation dialog and, on accept, runs the matching clear on the
-- runtime. The runtime's clear functions are already tested; this is only the
-- in-game confirmation wrapper.
function M.confirmClear(kind, family)
    if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function" then return end
    local dialogName = kind == "family" and "BGNextRoleOverviewClearFamily" or "BGNextRoleOverviewClearAll"
    StaticPopupDialogs[dialogName] = {
        text = M.clearDialogText(kind),
        button1 = L["清空"],
        button2 = L["取消"],
        OnAccept = function()
            local runtime = BG.BGNext and BG.BGNext.OwnCharactersRuntime
            if not runtime then return end
            if kind == "family" then
                if type(runtime.clearFamily) == "function" then runtime.clearFamily(nil, family) end
            else
                if type(runtime.clearAll) == "function" then runtime.clearAll(nil) end
            end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    StaticPopup_Show(dialogName)
end

function M.Open(section)
    M.requestedSection = section == "resource" and "resource" or "raid"
    if type(BG.OpenOption) == "function" then BG.OpenOption() end
    if BG.ButtonOptions_roleOverview and type(BG.ButtonOptions_roleOverview.Click) == "function" then
        BG.ButtonOptions_roleOverview:Click()
        return true
    end
    return false
end

-- Builds the "角色总览" settings page. The available columns differ per client
-- family, so the page is generated from the catalog rather than hard-coded.
-- Runs only inside the game; the pure helpers above stay testable without it.
function M.BuildPanel(parent)
    if type(parent) ~= "table" then return end
    if type(CreateFrame) ~= "function" or type(BG.Init2) ~= "function" then return end

    BG.Init2(function()
        local Style = BG.BGNext.UIStyle
        local adapters = BG.BGNext.OwnCharactersAdapters
        local catalogs = BG.BGNext.OwnCharactersCatalog
        if not adapters or not catalogs then return end

        local family = adapters.detect(BG)
        local catalog = family and catalogs.forFamily(family) or nil
        if not catalog then return end

        local root = BG.BGNext.DB
        local Model = BG.BGNext.OwnCharacters
        local isAvailable = M.availableColumns(family, catalog, nil,
            Model and type(Model.list) == "function" and Model.list(root, family) or nil)
        local y = -10

        local function refresh()
            if BG.BGNext.OwnCharactersUI and BG.BGNext.OwnCharactersUI.Refresh then
                BG.BGNext.OwnCharactersUI.Refresh()
            end
        end

        local scaleLabel = parent:CreateFontString(nil, "ARTWORK")
        scaleLabel:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
        scaleLabel:SetPoint("TOPLEFT", parent, 15, y)
        local template = BG.IsWLK_80 and "TextToSpeechSliderTemplate" or "OptionsSliderTemplate"
        local scaleSlider = CreateFrame("Slider", nil, parent, template)
        scaleSlider:SetPoint("TOPLEFT", parent, 25, y - 30)
        scaleSlider:SetWidth(200)
        scaleSlider:SetMinMaxValues(50, 150)
        scaleSlider:SetValueStep(1)
        scaleSlider:SetObeyStepOnDrag(true)
        scaleSlider.Low:SetText("50%")
        scaleSlider.High:SetText("150%")
        scaleSlider.Text:SetText("")
        local syncingScale = false
        local function syncScale()
            syncingScale = true
            local percent = math.floor(M.scale(root) * 100 + 0.5)
            scaleSlider:SetValue(percent)
            scaleLabel:SetText(string.format(L["角色总览缩放：%d%%"], percent))
            syncingScale = false
        end
        scaleSlider:SetScript("OnValueChanged", function(_, percent)
            if syncingScale then return end
            if M.setScale(root, percent / 100) then
                syncScale()
                local entry = BG.BGNext.RoleOverviewEntry
                if entry and entry.RefreshScale then entry.RefreshScale() end
            end
        end)
        scaleSlider:SetScript("OnShow", syncScale)
        syncScale()
        if Style then
            Style.applySlider(scaleSlider)
            Style.applyLabel(scaleLabel, {role = "heading", color = "text", plain = true})
        end
        local resetScale = BG.CreateButton(parent)
        resetScale:SetSize(130, 25)
        resetScale:SetPoint("TOPLEFT", parent, 250, y - 27)
        resetScale:SetText(L["恢复默认缩放"])
        resetScale:SetScript("OnClick", function() scaleSlider:SetValue(100) end)
        local scaleHint = parent:CreateFontString(nil, "ARTWORK")
        scaleHint:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
        scaleHint:SetPoint("TOPLEFT", parent, 20, y - 65)
        scaleHint:SetSize(360, 40)
        scaleHint:SetJustifyH("LEFT")
        scaleHint:SetWordWrap(true)
        scaleHint:SetText(L["仅调整角色总览和悬停预览；超出屏幕时自动限制大小。"])
        if Style then Style.applyLabel(scaleHint, {role = "body", color = "textMuted", plain = true}) end
        y = y - 115

        local rebuildOrderRows
        local sortHeading = parent:CreateFontString(nil, "ARTWORK")
        sortHeading:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
        sortHeading:SetPoint("TOPLEFT", parent, 15, y)
        sortHeading:SetText(L["角色自动排序"])
        if Style then
            Style.applyLabel(sortHeading, {role = "sectionTitle", color = "accent", plain = true})
            Style.applySectionRule(sortHeading)
        end
        y = y - 25
        local sortButtons = {}
        local function syncSortButtons()
            for index, option in ipairs(M.sortOptions) do
                local selected = M.sortMode(root) == option.id
                local button = sortButtons[index]
                button:SetText(L[option.title])
                if selected then button:LockHighlight() else button:UnlockHighlight() end
                -- Preview: the current order is gold instead of the native glow.
                if Style and Style.setButtonSelected then Style.setButtonSelected(button, selected) end
            end
        end
        for index, option in ipairs(M.sortOptions) do
            local mode = option.id
            local button = BG.CreateButton(parent)
            sortButtons[index] = button
            button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            button:SetSize(180, 25)
            button:SetPoint("TOPLEFT", parent, 20 + ((index - 1) % 2) * 185,
                y - math.floor((index - 1) / 2) * 30)
            button:SetScript("OnClick", function()
                M.setSortMode(root, mode)
                syncSortButtons()
                if rebuildOrderRows then rebuildOrderRows() end
                refresh()
            end)
        end
        syncSortButtons()
        if parent.HookScript then parent:HookScript("OnShow", syncSortButtons) end
        y = y - 100

        for _, group in ipairs(PANEL_SECTIONS) do
            local heading = parent:CreateFontString(nil, "ARTWORK")
            heading:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
            heading:SetPoint("TOPLEFT", parent, 15, y)
            heading:SetText(BG.STC_g1(L[group.title]))
            if Style then
                Style.applyLabel(heading, {role = "sectionTitle", color = "accent", stripMarkup = true, plain = true})
                Style.applySectionRule(heading)
            end
            y = y - 25

            for _, column in ipairs(catalog[group.key] or {}) do
                if isAvailable(group.section, column.id) then
                    local check = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
                    check:SetSize(30, 30)
                    check:SetPoint("TOPLEFT", parent, 20, y)
                    check.Text:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                    check.Text:SetText(M.columnLabel(column))
                    check.Text:SetWordWrap(false)
                    check.Text:SetWidth(min(check.Text:GetStringWidth() + 20, 220))
                    check:SetHitRectInsets(0, -check.Text:GetWidth(), 0, 0)
                    check:SetChecked(M.isVisible(root, family, group.section, column.id, catalog))
                    check:SetScript("OnClick", function(self)
                        M.setVisible(root, family, group.section, column.id, self:GetChecked() and true or false)
                        refresh()
                        if BG.PlaySound then BG.PlaySound(1) end
                    end)
                    check:SetScript("OnShow", function(self)
                        self:SetChecked(M.isVisible(root, family, group.section, column.id, catalog))
                    end)
                    if Style then Style.applyToggle(check, {keepCenter = true}) end
                    y = y - 26
                end
            end
            y = y - 12
        end

        -- Restores catalog defaults for this client only. It clears display
        -- preferences; no character snapshot is touched.
        local reset = BG.CreateButton(parent)
        reset:SetSize(190, 25)
        reset:SetPoint("TOPLEFT", parent, 20, y)
        reset:SetText(L["恢复当前版本默认列"])
        reset:SetScript("OnClick", function()
            M.resetFamily(root, family)
            refresh()
            if BG.PlaySound then BG.PlaySound(1) end
            if parent.Hide and parent.Show then
                parent:Hide()
                parent:Show()
            end
        end)

        y = y - 40

        local orderHeading = parent:CreateFontString(nil, "ARTWORK")
        orderHeading:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
        orderHeading:SetPoint("TOPLEFT", parent, 15, y)
        orderHeading:SetText(BG.STC_g1(L["角色顺序"]))
        if Style then
            Style.applyLabel(orderHeading, {role = "sectionTitle", color = "accent", stripMarkup = true, plain = true})
            Style.applySectionRule(orderHeading)
        end
        y = y - 25
        local orderTop, orderControls = y, {}
        local layoutLowerControls
        local emptyOrder = parent:CreateFontString(nil, "ARTWORK")
        emptyOrder:SetFont(BIAOGE_TEXT_FONT, 14, "OUTLINE")
        emptyOrder:SetPoint("TOPLEFT", parent, 20, orderTop)
        emptyOrder:SetText(L["暂无角色数据"])
        local restoreOrder = BG.CreateButton(parent)
        restoreOrder:SetSize(190, 25)
        local hiddenCount = parent:CreateFontString(nil, "ARTWORK")
        hiddenCount:SetFont(BIAOGE_TEXT_FONT, 14, "OUTLINE")
        local showAll = BG.CreateButton(parent)
        showAll:SetText(L["显示全部已隐藏角色"])
        showAll:SetSize(math.max(200, showAll:GetTextWidth() + 24), 25)
        rebuildOrderRows = function()
            local rows = M.characterOrderRows(root, family, Model)
            for _, control in ipairs(orderControls) do control.label:Hide(); control.up:Hide(); control.down:Hide(); control.delete:Hide(); control.visible:Hide() end
            emptyOrder:SetShown(#rows == 0)
            for index, row in ipairs(rows) do
                local control = orderControls[index]
                if not control then
                    control = { label = parent:CreateFontString(nil, "ARTWORK"), up = BG.CreateButton(parent), down = BG.CreateButton(parent), delete = BG.CreateButton(parent),
                        visible = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate") }
                    control.label:SetFont(BIAOGE_TEXT_FONT, 14, "OUTLINE")
                    control.label:SetWidth(150); control.label:SetWordWrap(false)
                    control.up:SetSize(60, 22); control.down:SetSize(60, 22); control.delete:SetSize(60, 22)
                    control.visible:SetSize(24, 24)
                    control.visible.Text:SetFont(BIAOGE_TEXT_FONT, 14, "OUTLINE")
                    control.visible.Text:SetWordWrap(false)
                    orderControls[index] = control
                end
                local rowY = orderTop - (index - 1) * 52
                control.label:ClearAllPoints(); control.label:SetPoint("TOPLEFT", parent, 20, rowY)
                control.label:SetText(row.label)
                control.visible.Text:SetText(L["在总览中显示"] .. (row.visible and "" or L["（已隐藏）"]))
                control.visible.Text:SetWidth(control.visible.Text:GetStringWidth() + 8)
                control.visible:SetHitRectInsets(0, -control.visible.Text:GetWidth(), 0, 0)
                control.visible:ClearAllPoints(); control.visible:SetPoint("TOPLEFT", parent, 20, rowY - 20)
                control.visible:SetChecked(row.visible)
                control.visible:SetScript("OnClick", function(self)
                    if Model and Model.setCharacterVisible(root, family, row.realmId, row.player, self:GetChecked() and true or false) then
                        rebuildOrderRows(); refresh()
                    end
                end)
                if Style then Style.applyToggle(control.visible, {keepCenter = true, reanchored = true}) end
                control.up:ClearAllPoints(); control.up:SetPoint("TOPLEFT", parent, 180, rowY + 3)
                control.down:ClearAllPoints(); control.down:SetPoint("LEFT", control.up, "RIGHT", 5, 0)
                control.delete:ClearAllPoints(); control.delete:SetPoint("LEFT", control.down, "RIGHT", 5, 0)
                control.up:SetText(L["上移"]); control.down:SetText(L["下移"])
                control.delete:SetText(L["删除"])
                control.up:SetEnabled(row.canMoveUp and M.sortMode(root) == "default")
                control.down:SetEnabled(row.canMoveDown and M.sortMode(root) == "default")
                control.up:SetScript("OnClick", function()
                    if Model and Model.moveCharacter(root, family, row.realmId, row.player, -1) then rebuildOrderRows(); refresh(); if BG.PlaySound then BG.PlaySound(1) end end
                end)
                control.down:SetScript("OnClick", function()
                    if Model and Model.moveCharacter(root, family, row.realmId, row.player, 1) then rebuildOrderRows(); refresh(); if BG.PlaySound then BG.PlaySound(1) end end
                end)
                control.delete:SetScript("OnClick", function()
                    local entry = BG.BGNext.RoleOverviewEntry
                    if entry and type(entry.confirmDelete) == "function" then
                        entry.confirmDelete({ family = family, realmId = row.realmId, player = row.player }, row, rebuildOrderRows)
                    end
                end)
                control.label:Show(); control.up:Show(); control.down:Show(); control.delete:Show(); control.visible:Show()
            end
            local layout = M.characterOrderLayout(#rows, orderTop)
            restoreOrder:ClearAllPoints(); restoreOrder:SetPoint("TOPLEFT", parent, 20, layout.restoreY)
            restoreOrder:SetShown(#rows > 0)
            local count = Model and Model.hiddenCharacterCount(root, family) or 0
            hiddenCount:ClearAllPoints(); hiddenCount:SetPoint("TOPLEFT", parent, 20, layout.restoreY - 30)
            hiddenCount:SetText(string.format(L["已隐藏 %d 个角色"], count))
            showAll:ClearAllPoints(); showAll:SetPoint("TOPLEFT", parent, 20, layout.restoreY - 55)
            showAll:SetEnabled(count > 0)
            if layoutLowerControls then layoutLowerControls(layout) end
        end
        showAll:SetScript("OnClick", function()
            if Model then Model.showAllCharacters(root, family) end
            rebuildOrderRows(); refresh()
        end)
        restoreOrder:SetText(L["恢复默认排序"])
        restoreOrder:SetScript("OnClick", function()
            M.setSortMode(root, "default")
            if Model then Model.resetCharacterOrder(root, family) end
            syncSortButtons(); rebuildOrderRows(); refresh()
            if BG.PlaySound then BG.PlaySound(1) end
        end)
        rebuildOrderRows()
        if type(parent.HookScript) == "function" then parent:HookScript("OnShow", rebuildOrderRows) end
        y = M.characterOrderLayout(#M.characterOrderRows(root, family, Model), orderTop).lowerY

        -- This changes only the visible projection. Collection and saved
        -- snapshots continue unchanged, so filtered alts reappear immediately
        -- when the box is cleared or after reaching the current client's max level.
        local showNonMaxCheck = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
        showNonMaxCheck:SetSize(30, 30)
        showNonMaxCheck:SetPoint("TOPLEFT", parent, 20, y)
        showNonMaxCheck.Text:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
        showNonMaxCheck.Text:SetText(L["只看满级角色（两个区域）"])
        showNonMaxCheck.Text:SetWordWrap(false)
        showNonMaxCheck.Text:SetWidth(math.max(180, showNonMaxCheck.Text:GetStringWidth() + 8))
        showNonMaxCheck:SetHitRectInsets(0, -showNonMaxCheck.Text:GetWidth(), 0, 0)
        local function updateMaxLevelOnly()
            showNonMaxCheck:SetChecked(M.explicitMaxLevelOnly(root))
        end
        updateMaxLevelOnly()
        showNonMaxCheck:SetScript("OnClick", function(self)
            M.setMaxLevelOnly(root, self:GetChecked() and true or false)
            refresh()
        end)
        showNonMaxCheck:SetScript("OnShow", updateMaxLevelOnly)
        y = y - 40

        local raidCheck = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
        raidCheck:SetPoint("TOPLEFT", parent, 20, y)
        raidCheck.Text:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
        raidCheck.Text:SetText(L["团本区显示未满级角色"])
        raidCheck.Text:SetWordWrap(false)
        raidCheck.Text:SetWidth(math.max(260, raidCheck.Text:GetStringWidth() + 8))
        raidCheck:SetHitRectInsets(0, -raidCheck.Text:GetWidth(), 0, 0)
        local function updateRaidCheck() raidCheck:SetChecked(not M.raidMaxLevelOnly(root)) end
        updateRaidCheck()
        raidCheck:SetScript("OnShow", updateRaidCheck)
        raidCheck:SetScript("OnClick", function(self)
            M.setRaidMaxLevelOnly(root, not self:GetChecked())
            refresh()
        end)
        y = y - 40

        -- Disabling the module stops collection and refresh; no data is
        -- deleted, and re-checking restores collection.
        local runtime = BG.BGNext and BG.BGNext.OwnCharactersRuntime
        local enabledCheck = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
        enabledCheck:SetSize(30, 30)
        enabledCheck:SetPoint("TOPLEFT", parent, 20, y)
        enabledCheck.Text:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
        enabledCheck.Text:SetText(L["启用角色总览"])
        enabledCheck.Text:SetWordWrap(false)
        enabledCheck.Text:SetWidth(160)
        enabledCheck:SetHitRectInsets(0, -enabledCheck.Text:GetWidth(), 0, 0)
        local function updateEnabled()
            if runtime and type(runtime.isEnabled) == "function" then
                enabledCheck:SetChecked(runtime.isEnabled())
            end
        end
        updateEnabled()
        enabledCheck:SetScript("OnClick", function(self)
            if runtime and type(runtime.setEnabled) == "function" then
                runtime.setEnabled(nil, self:GetChecked() and true or false)
                refresh()
            end
        end)
        enabledCheck:SetScript("OnShow", updateEnabled)
        y = y - 40

        -- Clear this client's character data only, then every client's, each
        -- behind its own confirmation dialog.
        local clearFamily = BG.CreateButton(parent)
        clearFamily:SetSize(200, 25)
        clearFamily:SetPoint("TOPLEFT", parent, 20, y)
        clearFamily:SetText(L["清空当前版本角色数据"])
        clearFamily:SetScript("OnClick", function() M.confirmClear("family", family) end)
        y = y - 30

        local clearAll = BG.CreateButton(parent)
        clearAll:SetSize(200, 25)
        clearAll:SetPoint("TOPLEFT", parent, 20, y)
        clearAll:SetText(L["清空全部角色数据"])
        clearAll:SetScript("OnClick", function() M.confirmClear("all", nil) end)
        y = y - 30

        layoutLowerControls = function(layout)
            showNonMaxCheck:ClearAllPoints(); showNonMaxCheck:SetPoint("TOPLEFT", parent, 20, layout.lowerY)
            raidCheck:ClearAllPoints(); raidCheck:SetPoint("TOPLEFT", parent, 20, layout.lowerY - 40)
            enabledCheck:ClearAllPoints(); enabledCheck:SetPoint("TOPLEFT", parent, 20, layout.lowerY - 80)
            clearFamily:ClearAllPoints(); clearFamily:SetPoint("TOPLEFT", parent, 20, layout.lowerY - 120)
            clearAll:ClearAllPoints(); clearAll:SetPoint("TOPLEFT", parent, 20, layout.lowerY - 150)
            parent:SetSize(400, layout.height + 80)
            if Style then
                Style.applyToggle(showNonMaxCheck, {keepCenter = true, reanchored = true})
                Style.applyToggle(raidCheck, {keepCenter = true, reanchored = true})
                Style.applyToggle(enabledCheck, {keepCenter = true, reanchored = true})
            end
        end
        layoutLowerControls(M.characterOrderLayout(#M.characterOrderRows(root, family, Model), orderTop))

    end)
end

BG.BGNext.RoleOverviewSettings = M
return M

if BG.IsBlackListPlayer then return end
local AddonName, ns = ...

local L = ns and ns.L or setmetatable({}, { __index = function(_, key) return tostring(key) end })

local ldb = LibStub:GetLibrary("LibDataBroker-1.1", true)
if not ldb then return end

local plugin = ldb:NewDataObject(AddonName, {
    text = "BGNext",
    type = "data source",
    icon = "Interface\\AddOns\\BGNext\\Media\\icon\\icon.tga",
})

-- The pure mapper and the sole owner of role-overview window state. This
-- module only adapts mouse input to their public entry points; it never
-- creates or pins a role-overview window itself.
local EntryInteractions = BG.BGNext.EntryInteractions
local EntryMenuLifecycle = BG.BGNext.EntryMenuLifecycle
local RoleOverviewEntry = BG.BGNext.RoleOverviewEntry
local ENTRY_MENU_DISMISS_DELAY = 0.25
local entryMenuLifecycle = EntryMenuLifecycle.new(ENTRY_MENU_DISMISS_DELAY)
local entryMenu
local entryMenuWatcher
local entryMenuButton
local stopEntryMenuWatch

local MENU_LEVEL = 100
local ROW_HEIGHT = 24
local TOP_PAD = 6
local BOTTOM_PAD = 6
local INSET = 4
local HEADER_HEIGHT = 22
local ROW_PAD_X = 10
local ICON_SIZE = 14
local ICON_GAP = 8
local CHECK_GAP = 8
local SEP_GAP = 4
local MIN_WIDTH = 150
local MENU_ICON = "Interface\\AddOns\\BGNext\\Media\\icon\\icon.tga"
local ROW_IDS = { "main", "role", "settings", "lock" }
local ROW_ICONS = {
    main = "Interface\\Icons\\INV_Misc_Coin_01",
    role = "Interface\\Icons\\INV_Misc_Note_01",
    settings = "Interface\\Icons\\INV_Misc_Gear_01",
    lock = "Interface\\Buttons\\LockButton-Locked-Up",
}
local entryMenuTitle
local entryMenuVersion
local entryMenuGroupDivider
local entryMenuRows = {}

local function setIconTint(icon, hover)
    if not icon or not icon.SetVertexColor then return end
    if hover then
        icon:SetVertexColor(1, 0.82, 0)
    else
        icon:SetVertexColor(0.9, 0.9, 0.9)
    end
end

-- Row colours for one hover state under the active theme. Preview hover is a
-- soft band with a 2px gold marker on the left edge, primary text and a gold
-- icon; classic keeps the gold text tint.
local activeMenu

local function applyRowColors(button, hovered)
    local label, icon = button.label, button.icon
    local theme = activeMenu
    if theme then
        local Style = theme.style
        if button.hoverBg then
            if hovered then button.hoverBg:Show() else button.hoverBg:Hide() end
        end
        if button.hoverMark then
            if hovered then button.hoverMark:Show() else button.hoverMark:Hide() end
        end
        label:SetTextColor(Style.rgba("text"))
        if icon.SetVertexColor then icon:SetVertexColor(Style.rgba(hovered and "accent" or "textDim")) end
        if button.check and button.check.SetVertexColor then
            button.check:SetVertexColor(Style.rgba("accent"))
        end
    else
        if button.hoverBg then button.hoverBg:Hide() end
        if button.hoverMark then button.hoverMark:Hide() end
        label:SetTextColor(1, hovered and 0.82 or 1, hovered and 0 or 1)
        setIconTint(icon, hovered)
        if button.check and button.check.SetVertexColor then button.check:SetVertexColor(0.2, 1, 0.2) end
    end
end

local function addonVersion()
    local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not getter then return nil end
    local version = getter(AddonName, "X-BGNext-Version")
    if type(version) == "string" and version ~= "" then return version end
    return nil
end

-- LibDBIcon owns the lock state (db.lock, where db is the BiaoGe table passed
-- to Register). The row exists only when the library exposes Lock and Unlock.
local function lockIcon()
    local icon = LibStub("LibDBIcon-1.0", true)
    if icon and type(icon.Lock) == "function" and type(icon.Unlock) == "function" then
        return icon
    end
    return nil
end

local function isLocked()
    return (BiaoGe and BiaoGe.lock) and true or false
end

local entryMenuDividers = {}

local function makeDivider(parent)
    local d = parent:CreateTexture(nil, "ARTWORK")
    d:SetHeight(1)
    d:SetColorTexture(1, 1, 1, 0.15)
    entryMenuDividers[#entryMenuDividers + 1] = d
    return d
end

-- The menu is square in both appearance themes. Classic keeps the original
-- dark ground, text and gold hover; the preview theme reads the shared tokens.
-- It is re-read on every open, so switching themes needs no extra hook.
local CLASSIC_MENU = {
    ground = { 0.05, 0.05, 0.07, 0.96 }, line = { 1, 1, 1, 0.14 },
}

local function previewMenu()
    local Style = BG.BGNext and BG.BGNext.UIStyle
    if not (Style and type(Style.isPreviewActive) == "function" and Style.isPreviewActive()) then
        return nil
    end
    local overlays = BG.BGNext.UITheme.tokens.preview.overlays
    return {
        style = Style,
        ground = { Style.rgba("panel", Style.alpha("popup")) },
        line = { Style.rgba("white", overlays.edge) },
        divider = { Style.rgba("white", overlays.hairline) },
        band = { Style.rgba("white", overlays.selected) },
    }
end

local function showRegion(region, shown)
    if shown then region:Show() else region:Hide() end
end

-- The menu is a plain, non-secure frame styled like the native tooltip. It is
-- created at PLAYER_LOGIN so fonts and templates exist; the minimap broker
-- cannot be clicked earlier. Strata, toplevel and a high frame level keep it
-- above minimap flyout panels that collect LibDBIcon buttons (DIALOG strata).
local function ensureEntryMenu()
    if entryMenu then return end
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    entryMenu = CreateFrame("Frame", "BGNextEntryMenu", UIParent, template)
    entryMenu:SetSize(MIN_WIDTH, 40)
    entryMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    if entryMenu.SetToplevel then entryMenu:SetToplevel(true) end
    entryMenu:SetClampedToScreen(true)
    entryMenu:EnableMouse(true)
    local Style = BG.BGNext and BG.BGNext.UIStyle
    if not (Style and Style.applySquareBox
        and Style.applySquareBox(entryMenu, CLASSIC_MENU.ground, CLASSIC_MENU.line)) then
        -- Never leave the menu transparent over the game world.
        local fallback = entryMenu:CreateTexture(nil, "BACKGROUND")
        fallback:SetAllPoints(entryMenu)
        fallback:SetColorTexture(unpack(CLASSIC_MENU.ground))
    end
    local headerIcon = entryMenu:CreateTexture(nil, "ARTWORK")
    headerIcon:SetSize(ICON_SIZE, ICON_SIZE)
    headerIcon:SetPoint("TOPLEFT", entryMenu, "TOPLEFT", INSET + ROW_PAD_X,
        -(TOP_PAD + (HEADER_HEIGHT - ICON_SIZE) / 2))
    headerIcon:SetTexture(MENU_ICON)
    entryMenuTitle = entryMenu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    entryMenuTitle:SetPoint("LEFT", headerIcon, "RIGHT", 6, 0)
    entryMenuTitle:SetTextColor(1, 0.82, 0)
    entryMenuTitle:SetText("BGNext")
    local version = addonVersion()
    if version then
        entryMenuVersion = entryMenu:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        entryMenuVersion:SetPoint("TOPRIGHT", entryMenu, "TOPRIGHT", -(INSET + ROW_PAD_X), -(TOP_PAD + 5))
        entryMenuVersion:SetText(version)
        if entryMenuVersion.GetTextColor then entryMenuVersion.classicColor = { entryMenuVersion:GetTextColor() } end
    end
    local headerDivider = makeDivider(entryMenu)
    local headerDividerY = -(TOP_PAD + HEADER_HEIGHT + SEP_GAP)
    headerDivider:SetPoint("TOPLEFT", entryMenu, "TOPLEFT", INSET, headerDividerY)
    headerDivider:SetPoint("TOPRIGHT", entryMenu, "TOPRIGHT", -INSET, headerDividerY)
    entryMenuGroupDivider = makeDivider(entryMenu)
    entryMenuGroupDivider:Hide()
    entryMenu:Hide()
    if UISpecialFrames then
        local present
        for _, name in ipairs(UISpecialFrames) do
            if name == "BGNextEntryMenu" then present = true break end
        end
        if not present then table.insert(UISpecialFrames, "BGNextEntryMenu") end
    end
    entryMenuWatcher = CreateFrame("Frame")
    for _, id in ipairs(ROW_IDS) do
        local button = CreateFrame("Button", nil, entryMenu)
        button.rowId = id
        button:SetHeight(ROW_HEIGHT)
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetJustifyH("LEFT")
        button.label = label
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon:SetPoint("LEFT", button, "LEFT", ROW_PAD_X, 0)
        icon:SetTexture(ROW_ICONS[id])
        if id ~= "lock" and icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        if icon.SetDesaturated then icon:SetDesaturated(true) end
        setIconTint(icon, false)
        button.icon = icon
        label:SetPoint("LEFT", icon, "RIGHT", ICON_GAP, 0)
        if id == "lock" then
            local check = button:CreateTexture(nil, "OVERLAY")
            check:SetSize(ICON_SIZE, ICON_SIZE)
            check:SetPoint("RIGHT", button, "RIGHT", -ROW_PAD_X, 0)
            check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            check:SetVertexColor(0.2, 1, 0.2)
            check:Hide()
            button.check = check
        end
        if button.SetHighlightTexture then
            button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            local hl = button.GetHighlightTexture and button:GetHighlightTexture()
            if hl then
                if hl.SetAllPoints then hl:SetAllPoints(button) end
                if hl.SetBlendMode then hl:SetBlendMode("ADD") end
            end
        end
        button:SetScript("OnEnter", function()
            applyRowColors(button, true)
        end)
        button:SetScript("OnLeave", function()
            applyRowColors(button, false)
        end)
        button:Hide()
        entryMenuRows[id] = button
    end
    entryMenu:SetScript("OnHide", function() stopEntryMenuWatch() end)
end

stopEntryMenuWatch = function()
    entryMenuLifecycle:close()
    if entryMenuWatcher then entryMenuWatcher:SetScript("OnUpdate", nil) end
end

local function entryMenuPointerInside()
    if entryMenuButton and entryMenuButton:IsMouseOver() then return true end
    return entryMenu:IsMouseOver()
end

local function startEntryMenuWatch()
    entryMenuLifecycle:open()
    entryMenuWatcher:SetScript("OnUpdate", function(_, elapsed)
        local ownerVisible = entryMenu:IsShown()
        if entryMenuLifecycle:update(elapsed, ownerVisible, entryMenuPointerInside()) then
            entryMenu:Hide()
        elseif not ownerVisible then
            stopEntryMenuWatch()
        end
    end)
end

local function toggleMain()
    if BG.MainFrame then
        BG.MainFrame:SetShown(not BG.MainFrame:IsVisible())
    end
end

local function openSettings()
    if BG.OpenOption then BG.OpenOption() end
    if BG.MainFrame and BG.MainFrame.Hide then BG.MainFrame:Hide() end
end

local function menuText(item)
    if item.id == "main" then
        return item.verb == "close" and L["关闭金团表格"] or L["打开金团表格"]
    end
    if item.id == "role" then
        return item.verb == "close" and L["关闭角色总览"] or L["打开角色总览"]
    end
    if item.id == "settings" then return L["设置"] end
    if item.id == "lock" then return L["锁定小地图图标"] end
    return ""
end

local function menuAction(item)
    if item.id == "main" then return toggleMain end
    if item.id == "role" then
        return function() RoleOverviewEntry.togglePinned() end
    end
    if item.id == "settings" then return openSettings end
    return nil
end

local function anchorEntryMenu(anchor)
    entryMenu:ClearAllPoints()
    if anchor and anchor.GetCenter and UIParent.GetWidth and UIParent.GetHeight then
        local cx, cy = anchor:GetCenter()
        if cx and cy then
            local ratio = 1
            if anchor.GetEffectiveScale and UIParent.GetEffectiveScale then
                local ps = UIParent:GetEffectiveScale()
                local bs = anchor:GetEffectiveScale()
                if ps and bs and ps > 0 then ratio = bs / ps end
            end
            cx, cy = cx * ratio, cy * ratio
            local right = cx > UIParent:GetWidth() / 2
            local bottom = cy < UIParent:GetHeight() / 2
            local menuPoint = (bottom and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT")
            local anchorPoint = (bottom and "BOTTOM" or "TOP") .. (right and "LEFT" or "RIGHT")
            entryMenu:SetPoint(menuPoint, anchor, anchorPoint, right and -2 or 2, 0)
            return
        end
    end
    local scale = UIParent:GetEffectiveScale()
    local x, y = GetCursorPosition()
    entryMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

local function applyEntryMenuTheme()
    activeMenu = previewMenu()
    local Style = BG.BGNext and BG.BGNext.UIStyle
    local theme = activeMenu
    local ground = theme and theme.ground or CLASSIC_MENU.ground
    local line = theme and theme.line or CLASSIC_MENU.line
    if Style and Style.applySquareBox then
        Style.applySquareBox(entryMenu, ground, line)
    end
    if theme then
        entryMenuTitle:SetTextColor(theme.style.rgba("text"))
        if entryMenuVersion then entryMenuVersion:SetTextColor(theme.style.rgba("textMuted")) end
    else
        entryMenuTitle:SetTextColor(1, 0.82, 0)
        local c = entryMenuVersion and entryMenuVersion.classicColor
        if c and #c >= 3 then entryMenuVersion:SetTextColor(unpack(c)) end
    end
    for _, divider in ipairs(entryMenuDividers) do
        divider:SetColorTexture(unpack(theme and theme.divider or { 1, 1, 1, 0.15 }))
    end
    for _, button in pairs(entryMenuRows) do
        if theme and not button.hoverBg then
            -- Created once, on the first preview open; classic never allocates it.
            local hoverBg = button:CreateTexture(nil, "HIGHLIGHT")
            hoverBg:SetAllPoints(button)
            hoverBg:Hide()
            button.hoverBg = hoverBg
            local hoverMark = button:CreateTexture(nil, "HIGHLIGHT")
            hoverMark:SetWidth(2)
            hoverMark:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
            hoverMark:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
            hoverMark:Hide()
            button.hoverMark = hoverMark
        end
        if theme then
            button.hoverBg:SetColorTexture(unpack(theme.band))
            button.hoverMark:SetColorTexture(theme.style.rgba("accent"))
        end
        local classicHighlight = button.GetHighlightTexture and button:GetHighlightTexture()
        if classicHighlight and classicHighlight.SetAlpha then classicHighlight:SetAlpha(theme and 0 or 1) end
        applyRowColors(button, false)
    end
end

-- Projects the menu fresh from live state each time it opens, so the labels,
-- actions and lock checkmark never go stale. The role item is present only when
-- the current client can open the role overview; the lock item only when the
-- minimap library exposes Lock/Unlock.
local function openEntryMenu(clicked)
    ensureEntryMenu()
    if entryMenu:IsShown() then
        entryMenu:Hide()
        return
    end
    local state = {
        mainShown = BG.MainFrame and BG.MainFrame:IsVisible() or false,
        roleShown = RoleOverviewEntry.isPinned(),
        roleAvailable = RoleOverviewEntry.canOpen(),
        lockAvailable = lockIcon() ~= nil,
        locked = isLocked(),
    }
    local groups = EntryInteractions.menuGroups(state)
    applyEntryMenuTheme()
    entryMenu:SetFrameLevel(MENU_LEVEL)
    if entryMenu.Raise then entryMenu:Raise() end
    for _, button in pairs(entryMenuRows) do button:Hide() end
    entryMenuGroupDivider:Hide()
    local maxText, hasToggle = 0, false
    local y = TOP_PAD + HEADER_HEIGHT + SEP_GAP + 1 + SEP_GAP
    for g, group in ipairs(groups) do
        if g > 1 then
            y = y + SEP_GAP
            entryMenuGroupDivider:ClearAllPoints()
            entryMenuGroupDivider:SetPoint("TOPLEFT", entryMenu, "TOPLEFT", INSET, -y)
            entryMenuGroupDivider:SetPoint("TOPRIGHT", entryMenu, "TOPRIGHT", -INSET, -y)
            entryMenuGroupDivider:Show()
            y = y + 1 + SEP_GAP
        end
        for _, item in ipairs(group) do
            local menuItem = item
            local button = entryMenuRows[menuItem.id]
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", entryMenu, "TOPLEFT", INSET, -y)
            button:SetPoint("TOPRIGHT", entryMenu, "TOPRIGHT", -INSET, -y)
            y = y + ROW_HEIGHT
            button:SetFrameLevel(MENU_LEVEL + 1)
            button.label:SetText(menuText(menuItem))
            local w = button.label:GetStringWidth()
            if w > maxText then maxText = w end
            if menuItem.toggle then
                hasToggle = true
                if button.check then showRegion(button.check, menuItem.checked) end
            end
            button:SetScript("OnClick", function()
                if menuItem.id == "lock" then
                    -- A toggle: flip through the library, refresh the check in
                    -- place and keep the menu (and its watcher) open.
                    local icon = lockIcon()
                    if not icon then return end
                    if isLocked() then
                        icon:Unlock(AddonName)
                    else
                        icon:Lock(AddonName)
                    end
                    if button.check then showRegion(button.check, isLocked()) end
                    return
                end
                entryMenu:Hide()
                local action = menuAction(menuItem)
                if action then action() end
            end)
            button:Show()
        end
    end
    local rowWidth = ROW_PAD_X + ICON_SIZE + ICON_GAP + maxText
        + (hasToggle and (CHECK_GAP + ICON_SIZE + ROW_PAD_X) or ROW_PAD_X)
    local titleWidth = ROW_PAD_X + ICON_SIZE + 6 + entryMenuTitle:GetStringWidth() + ROW_PAD_X
    if entryMenuVersion then titleWidth = titleWidth + 12 + entryMenuVersion:GetStringWidth() end
    entryMenu:SetWidth(math.max(MIN_WIDTH, rowWidth + INSET * 2, titleWidth + INSET * 2))
    entryMenu:SetHeight(y + BOTTOM_PAD)
    local anchor = clicked
    if not (anchor and anchor.GetCenter) then anchor = entryMenuButton end
    anchorEntryMenu(anchor)
    entryMenu:Show()
    startEntryMenuWatch()
end

function plugin:OnClick(button)
    local action = EntryInteractions.minimapAction(button)
    if action == "toggle-main" then
        toggleMain()
    elseif action == "menu" then
        openEntryMenu(self)
    elseif action == "toggle-role" then
        RoleOverviewEntry.togglePinned()
    end
    BG.PlaySound(1)
end

-- Hovering the minimap button previews the shared role overview through the
-- entry's own delayed-enter/leave lifecycle, so the preview, timer, pin state
-- and window stay in one place. Unavailable or disabled clients no-op inside
-- the entry.
function plugin:OnEnter()
    RoleOverviewEntry.hoverEnter(self, "minimap")
end

function plugin:OnLeave()
    RoleOverviewEntry.hoverLeave()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
    ensureEntryMenu()
    local icon = LibStub("LibDBIcon-1.0", true)
    if not icon then return end
    icon:Register(AddonName, plugin, BiaoGe)
    entryMenuButton = icon:GetMinimapButton(AddonName)

    if BiaoGe.miniMoney then
        BiaoGe.miniMoney = nil
    end

    C_Timer.After(0.2, function()
        if BiaoGe.options["miniMap"] == 0 then
            icon:Hide(AddonName)
        end
    end)
end)

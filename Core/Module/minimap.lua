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
local entryMenuButtons = {}
local entryMenuButton
local stopEntryMenuWatch

local MENU_LEVEL = 100
local ROW_HEIGHT = 18
local PAD_X = 12
local PAD_Y = 8
local HEADER_HEIGHT = 20
local MENU_ICON = "Interface\\AddOns\\BGNext\\Media\\icon\\icon.tga"
local entryMenuTitle

-- The menu is a plain, non-secure frame styled like the native tooltip. It is
-- created at PLAYER_LOGIN so fonts and templates exist; the minimap broker
-- cannot be clicked earlier. Strata, toplevel and a high frame level keep it
-- above minimap flyout panels that collect LibDBIcon buttons (DIALOG strata).
local function ensureEntryMenu()
    if entryMenu then return end
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    entryMenu = CreateFrame("Frame", "BGNextEntryMenu", UIParent, template)
    entryMenu:SetSize(120, 40)
    entryMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    if entryMenu.SetToplevel then entryMenu:SetToplevel(true) end
    entryMenu:SetClampedToScreen(true)
    entryMenu:EnableMouse(true)
    if entryMenu.SetBackdrop then
        entryMenu:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        if entryMenu.SetBackdropColor then entryMenu:SetBackdropColor(0, 0, 0, 0.9) end
        if entryMenu.SetBackdropBorderColor then
            local c = TOOLTIP_DEFAULT_COLOR
            entryMenu:SetBackdropBorderColor(c and c.r or 1, c and c.g or 1, c and c.b or 1, 1)
        end
    end
    local headerIcon = entryMenu:CreateTexture(nil, "ARTWORK")
    headerIcon:SetSize(14, 14)
    headerIcon:SetPoint("TOPLEFT", entryMenu, "TOPLEFT", PAD_X, -PAD_Y)
    headerIcon:SetTexture(MENU_ICON)
    entryMenuTitle = entryMenu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    entryMenuTitle:SetPoint("LEFT", headerIcon, "RIGHT", 4, 0)
    entryMenuTitle:SetText("BGNext")
    local divider = entryMenu:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", entryMenu, "TOPLEFT", PAD_X - 4, -(PAD_Y + HEADER_HEIGHT - 4))
    divider:SetPoint("TOPRIGHT", entryMenu, "TOPRIGHT", -(PAD_X - 4), -(PAD_Y + HEADER_HEIGHT - 4))
    divider:SetColorTexture(1, 1, 1, 0.25)
    entryMenu:Hide()
    if UISpecialFrames then
        local present
        for _, name in ipairs(UISpecialFrames) do
            if name == "BGNextEntryMenu" then present = true break end
        end
        if not present then table.insert(UISpecialFrames, "BGNextEntryMenu") end
    end
    entryMenuWatcher = CreateFrame("Frame")
    for i = 1, 3 do
        local button = CreateFrame("Button", nil, entryMenu)
        local rowY = -(PAD_Y + HEADER_HEIGHT + (i - 1) * ROW_HEIGHT)
        button:SetHeight(ROW_HEIGHT)
        button:SetPoint("TOPLEFT", entryMenu, "TOPLEFT", 4, rowY)
        button:SetPoint("TOPRIGHT", entryMenu, "TOPRIGHT", -4, rowY)
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", button, "LEFT", PAD_X - 4, 0)
        label:SetJustifyH("LEFT")
        button.label = label
        if button.SetHighlightTexture then
            button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            local hl = button.GetHighlightTexture and button:GetHighlightTexture()
            if hl and hl.SetBlendMode then hl:SetBlendMode("ADD") end
        end
        button:SetScript("OnEnter", function() label:SetTextColor(1, 0.82, 0) end)
        button:SetScript("OnLeave", function() label:SetTextColor(1, 1, 1) end)
        button:Hide()
        entryMenuButtons[i] = button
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

-- Projects the menu fresh from live visibility each time it opens, so the
-- labels and actions never go stale. The role item is present only when the
-- current client can actually open the role overview.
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
    }
    local menu = EntryInteractions.menuModel(state)
    entryMenu:SetFrameLevel(MENU_LEVEL)
    if entryMenu.Raise then entryMenu:Raise() end
    for _, button in ipairs(entryMenuButtons) do button:Hide() end
    local textWidth = entryMenuTitle:GetStringWidth() + 18
    for i, item in ipairs(menu) do
        local menuItem = item
        local button = entryMenuButtons[i]
        button:SetFrameLevel(MENU_LEVEL + 1)
        button.label:SetText(menuText(menuItem))
        button.label:SetTextColor(1, 1, 1)
        local w = button.label:GetStringWidth()
        if w > textWidth then textWidth = w end
        button:SetScript("OnClick", function()
            entryMenu:Hide()
            local action = menuAction(menuItem)
            if action then action() end
        end)
        button:Show()
    end
    entryMenu:SetWidth(math.max(120, textWidth + PAD_X * 2))
    entryMenu:SetHeight(PAD_Y * 2 + HEADER_HEIGHT + #menu * ROW_HEIGHT)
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

-- BGNext role-overview entry, pinning, commands and deletion.
--
-- Owns the interaction decisions as pure functions (testable in plain Lua)
-- and, inside the game only, the bottom-right entry on the BGLite main frame,
-- the hover preview, the pin/drag window and the /bgn role, /bgnext role
-- commands.
--
-- It never reads another player, never inspects, never registers a chat,
-- combat-log or group-roster event, and never sends a message.

local AddonName, ns = ...
local L = ns and ns.L or setmetatable({}, { __index = function(_, key) return tostring(key) end })

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local Model = BG.BGNext.OwnCharacters

local M = {}

--------------------------------------------------------------------------
-- Pure interaction decisions
--------------------------------------------------------------------------

-- Maps an interaction to an intent. `state` carries the current pinned flag
-- and any modifier keys, never storage.
function M.intent(action, state)
    state = type(state) == "table" and state or {}
    if action == "hover" then
        return state.pinned and "keep" or "preview"
    end
    if action == "leave" then
        return state.pinned and "keep" or "hide"
    end
    if action == "middle-click" or action == "left-click" then
        if action == "left-click" and not state.ctrl then return nil end
        return state.pinned and "unpin" or "pin"
    end
    if action == "slash-role" then return "toggle-pinned" end
    if action == "close" or action == "escape" then return "unpin" end
    if action == "refresh" then return "refresh" end
    if action == "settings" then return "settings" end
    return nil
end

-- Maps a footer-button mouse button to an intent. Ordinary left click and the
-- retained middle/Ctrl-left aliases all toggle the pinned window; right click
-- opens settings. The controlDown flag is informational only.
function M.buttonAction(button, controlDown)
    if button == "RightButton" then return "settings" end
    if button == "LeftButton" or button == "MiddleButton" then return "toggle" end
    return nil
end

-- Hover preview waits a deliberate delay so a quick pass over the entry never
-- flashes the window.
function M.previewDelay()
    return 0.2
end

-- A scheduled hover reveal fires only while its token is still current. The
-- entry advances the token on leave, pinning, disabling and main-frame hiding,
-- so a stale token (captured before one of those) must never reveal a preview.
function M.hoverTokenCurrent(captured, live)
    return captured == live
end

-- The documented subcommand for /bgn and /bgnext.
function M.parseCommand(message)
    if type(message) ~= "string" then return nil end
    local word = message:match("^%s*(%S+)")
    if not word then return nil end
    word = word:lower()
    if word == "role" or word == "角色总览" then return "role" end
    return nil
end

-- Decides whether a slash argument is the role command and, when it is, hands
-- off to the entry's own toggle so the original BGNEXT handler can skip
-- toggling the main table. Returns true when the command was consumed.
function M.dispatchSlash(message, entry)
    entry = type(entry) == "table" and entry or M
    if M.parseCommand(message) == "role" then
        if type(entry.togglePinned) == "function" then entry.togglePinned() end
        return true
    end
    return false
end

function M.showAllRealms(state)
    state = type(state) == "table" and state or {}
    return state.shift == true
end

function M.entryPresentation(classFile)
    local classKey = type(classFile) == "string" and classFile:lower() or "warrior"
    return {
        point = "BOTTOMRIGHT",
        relativePoint = "BOTTOMRIGHT",
        x = -10,
        y = 8,
        height = 20,
        text = "|A:GarrMission_ClassIcon-" .. classKey .. ":0:0|a" .. L["角色总览"],
    }
end

function M.windowPresentation(mode, source)
    if mode == "preview" then
        if source == "minimap" then
            return {
                strata = "FULLSCREEN_DIALOG",
                point = "TOPRIGHT",
                relativePoint = "BOTTOMRIGHT",
                x = 0,
                y = 0,
            }
        end
        return {
            strata = "FULLSCREEN_DIALOG",
            point = "BOTTOMRIGHT",
            relativePoint = "TOPRIGHT",
            x = 0,
            y = 0,
        }
    end
    return {
        strata = "HIGH",
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
    }
end

function M.prepareNewWindow(target)
    if not target or type(target.Hide) ~= "function" then return false end
    target:Hide()
    return true
end

-- Coordinates and dimensions are in UIParent units, including host scale.
-- Prefer the usual vertical side, then its opposite, then horizontal space.
-- If no side fits, shrink within the largest available side, never over host.
function M.previewPlacement(rect, width, height, w, h, kind)
    local x, y, sw, sh = unpack(rect)
    local above, below = height - y - sh, y
    local sides = kind == "minimap" and { "below", "above", "right", "left" }
        or { "above", "below", "right", "left" }
    local available = {
        above = { width, math.max(0, above) }, below = { width, math.max(0, below) },
        right = { math.max(0, width - x - sw), height }, left = { math.max(0, x), height },
    }
    local side, factor = sides[1], -1
    for _, candidate in ipairs(sides) do
        local a = available[candidate]
        local fit = math.min(1, a[1] / w, a[2] / h)
        if fit > factor then side, factor = candidate, fit end
        if fit == 1 then break end
    end
    local pw, ph = w * factor, h * factor
    local px = math.max(0, math.min(width - pw, x + sw - pw))
    local py = math.max(0, math.min(height - ph, y + sh - ph))
    if side == "above" then py = y + sh
    elseif side == "below" then py = y - ph
    elseif side == "right" then px = x + sw
    else px = x - pw end
    return { x = px, y = py, factor = factor }
end

function M.previewShouldRemain(isPinned, entryVisible, entryHovered)
    if isPinned == true then return true end
    return entryVisible == true and entryHovered == true
end

-- The runtime owns both the initial redraw and the low-frequency maintenance
-- ticker for visible windows. Fall back to one direct redraw only when runtime
-- wiring is unavailable (for example during a partial load), never both.
function M.syncVisibility(runtime, ui, visible)
    if visible ~= true and ui and ui.HideEquipment then ui.HideEquipment() end
    if runtime and type(runtime.setVisible) == "function" then
        runtime.setVisible(nil, visible == true)
        return "runtime"
    end
    if visible == true and ui and type(ui.Refresh) == "function" then
        ui.Refresh()
        return "ui"
    end
    return nil
end

-- A delete request is always keyed by family, realm and name together so a
-- same-name character on another realm can never be removed by mistake.
function M.deleteRequest(row, family)
    if type(row) ~= "table" then return nil end
    if type(family) ~= "string" or type(row.player) ~= "string" or row.realmId == nil then
        return nil
    end
    return { family = family, realmId = row.realmId, player = row.player }
end

function M.applyDelete(root, request, confirmed)
    if confirmed ~= true then return false end
    if type(request) ~= "table" then return false end
    if not Model then return false end
    return Model.delete(root, request.family, request.realmId, request.player)
end

-- The confirmation text shown before a row delete. Names the exact character
-- and realm so a same-name cross-realm character can never be removed by
-- surprise. Returns a plain string free of format placeholders.
function M.deleteDialogText(request, row)
    if type(request) ~= "table" then return "" end
    local name = request.player or ""
    local realm = (type(row) == "table" and type(row.realmName) == "string" and row.realmName ~= "")
        and row.realmName or tostring(request.realmId or "")
    return string.format(L["确认删除角色 %s（%s）的记录？此操作不可撤销。"], name, realm)
end

-- Refresh re-reads the logged-in character and rebuilds the view. It does not
-- scan other players and sends nothing.
function M.refreshPlan()
    return { rereadCurrentCharacter = true, scanOtherPlayers = false, sendsMessage = false }
end

-- The left-to-right control order the window displays. The close control is
-- last so it sits at the far-right corner where users expect to dismiss.
function M.controlOrder()
    return { "settings", "refresh", "close" }
end

local VALID_ANCHORS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true,
    LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}
local ANCHOR_X = { TOPLEFT = 0, LEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5,
    BOTTOM = 0.5, TOPRIGHT = 1, RIGHT = 1, BOTTOMRIGHT = 1 }
local ANCHOR_Y = { BOTTOMLEFT = 0, BOTTOM = 0, BOTTOMRIGHT = 0, LEFT = 0.5, CENTER = 0.5,
    RIGHT = 0.5, TOPLEFT = 1, TOP = 1, TOPRIGHT = 1 }

-- Keeps only the serializable parts of a window anchor. GetPoint returns
-- (point, relativeTo, relativePoint, x, y); the middle frame can never go into
-- SavedVariables, so it is dropped and everything else is validated.
function M.sanitizePoint(point, relativeTo, relativePoint, x, y)
    if type(point) ~= "string" or not VALID_ANCHORS[point] then return nil end
    if type(relativePoint) ~= "string" or not VALID_ANCHORS[relativePoint] then return nil end
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    if x ~= x or y ~= y then return nil end
    return { point = point, relativePoint = relativePoint, x = x, y = y }
end

-- Reapplies a saved anchor only when every value is the expected type and the
-- position is somewhere a user could see it. Anything else yields nil so the
-- caller falls back to a sane default instead of restoring a bad position.
function M.restorePoint(saved, viewport)
    if type(saved) ~= "table" then return nil end
    if type(saved.point) ~= "string" or not VALID_ANCHORS[saved.point] then return nil end
    if type(saved.relativePoint) ~= "string" or not VALID_ANCHORS[saved.relativePoint] then return nil end
    if type(saved.x) ~= "number" or type(saved.y) ~= "number" then return nil end
    if saved.x ~= saved.x or saved.y ~= saved.y then return nil end
    if type(viewport) == "table" then
        local width, height = viewport.width, viewport.height
        local windowWidth, windowHeight = viewport.windowWidth or 0, viewport.windowHeight or 0
        if type(width) ~= "number" or type(height) ~= "number"
            or type(windowWidth) ~= "number" or type(windowHeight) ~= "number" then return nil end
        local targetX = width * ANCHOR_X[saved.relativePoint] + saved.x
        local targetY = height * ANCHOR_Y[saved.relativePoint] + saved.y
        local left = targetX - windowWidth * ANCHOR_X[saved.point]
        local bottom = targetY - windowHeight * ANCHOR_Y[saved.point]
        if left < 0 or bottom < 0 or left + windowWidth > width or bottom + windowHeight > height then
            return nil
        end
    elseif math.abs(saved.x) > 100000 or math.abs(saved.y) > 100000 then
        return nil
    end
    return { point = saved.point, relativePoint = saved.relativePoint, x = saved.x, y = saved.y }
end

--------------------------------------------------------------------------
-- Runtime wiring (inside the game only)
--------------------------------------------------------------------------

local pinned = false
local dragging = false
local state = { pinned = pinned }
local window
local entryButton
local hoverSource
local hoverKind
local hoverToken = 0

-- Advances the hover token and returns the new value. Any timer that captured
-- an earlier value becomes stale and must not reveal the preview.
local function advanceHoverToken()
    hoverToken = hoverToken + 1
    return hoverToken
end

local function placeWindow(mode)
    if not window then return end
    local ui = BG.BGNext.OwnCharactersUI
    if ui and type(ui.SetMode) == "function" then ui.SetMode(mode) end
    local presentation = M.windowPresentation(mode, hoverKind)
    local settings = BG.BGNext.RoleOverviewSettings
    local preferred = settings and settings.scale(BG.BGNext.DB) or 1
    local fit = BG.BGNext.MainFrameScale
    local scale = fit and fit.compute(preferred, window:GetWidth(), window:GetHeight(),
        UIParent:GetWidth(), UIParent:GetHeight()) or preferred
    window:SetScale(scale)
    window:SetFrameStrata(presentation.strata)
    if window.SetFrameLevel then window:SetFrameLevel(100) end
    if window.SetToplevel then window:SetToplevel(true) end
    window:ClearAllPoints()

    if mode == "preview" and hoverSource then
        if type(hoverSource.GetRect) == "function" then
            local x, y, w, h = hoverSource:GetRect()
            if type(x) == "number" and type(y) == "number" and type(w) == "number" and type(h) == "number" then
                local ratio = hoverSource:GetEffectiveScale() / UIParent:GetEffectiveScale()
                local p = M.previewPlacement({ x * ratio, y * ratio, w * ratio, h * ratio },
                    UIParent:GetWidth(), UIParent:GetHeight(), window:GetWidth() * scale,
                    window:GetHeight() * scale, hoverKind)
                scale = scale * p.factor
                if scale > 0 then
                    window:SetScale(scale)
                    window:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", p.x / scale, p.y / scale)
                    return
                end
            end
        end
        window:SetPoint(presentation.point, hoverSource, presentation.relativePoint,
            presentation.x, presentation.y)
        return
    end

    local root = BG.BGNext.DB
    local saved = root and type(root.settings) == "table" and root.settings.roleOverviewPoint
    local anchor = M.restorePoint(saved, {
        width = UIParent:GetWidth(),
        height = UIParent:GetHeight(),
        windowWidth = window:GetWidth() * scale,
        windowHeight = window:GetHeight() * scale,
    })
    if anchor then
        local ok = pcall(window.SetPoint, window, anchor.point, UIParent, anchor.relativePoint,
            anchor.x / scale, anchor.y / scale)
        if ok then return end
    end
    window:SetPoint(presentation.point, UIParent, presentation.relativePoint,
        presentation.x, presentation.y)
end

-- Called after a redraw or preference change; never opens a hidden window.
function M.RefreshScale()
    if window and not dragging then placeWindow(state.previewVisible and "preview" or "pinned") end
end

function M.canOpen(runtime)
    runtime = runtime or BG.BGNext.OwnCharactersRuntime
    if runtime and type(runtime.isEnabled) == "function" then
        if runtime.isEnabled() ~= true then return false end
        if type(runtime.isAvailable) == "function" then
            return runtime.isAvailable() == true
        end
        return true
    end
    return true
end

local function provider()
    if not M.canOpen() then return nil end
    local family = BG.BGNext.OwnCharactersAdapters and BG.BGNext.OwnCharactersAdapters.detect(BG)
    local catalog = family and BG.BGNext.OwnCharactersCatalog and BG.BGNext.OwnCharactersCatalog.forFamily(family)
    local root = BG.BGNext.DB
    if not family or not catalog or not root then return nil end

    local view = BG.BGNext.OwnCharactersView
    local settings = BG.BGNext.RoleOverviewSettings
    local snapshots = Model and Model.list(root, family) or {}

    return view.project({
        family = family,
        catalog = catalog,
        snapshots = snapshots,
        hiddenCharacters = Model and Model.hiddenCharacters(root, family) or nil,
        characterOrder = Model and Model.customCharacterOrder(root, family) or nil,
        sortMode = settings and settings.sortMode(root) or "default",
        maxLevel = BG.BGNext.OwnCharactersAdapters.readMaxLevel(_G),
        maxLevelOnly = settings and settings.explicitMaxLevelOnly(root) or false,
        raidMaxLevelOnly = not settings or settings.raidMaxLevelOnly(root),
        currentRealmId = BG.realmID or (type(GetRealmID) == "function" and GetRealmID()),
        currentPlayer = BG.BGNext.OwnCharactersAdapters.readPlayerName(_G, family),
        showAllRealms = state.shift,
        now = type(time) == "function" and time() or nil,
        visibility = settings and settings.visibilityFor(root, family) or {},
        available = settings and settings.availableColumns(family, catalog) or nil,
    })
end

local function ensureWindow()
    if window then return window end
    window = CreateFrame("Frame", "BGNextRoleOverviewFrame", UIParent, "BackdropTemplate")
    M.prepareNewWindow(window)
    BG.BGNext.ClientCompat.registerEscClose("BGNextRoleOverviewFrame")
    window:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeSize = 1,
    })
    window:SetBackdropColor(0, 0, 0, 0.85)
    window:SetBackdropBorderColor(0, 0, 0, 1)
    -- Preview look only (classic keeps the black backdrop above).
    local Style = BG.BGNext.UIStyle
    if Style and Style.applyPanel then
        Style.applyPanel(window, { surface = "window", alphaRole = "window" })
    end
    window:SetSize(480, 200)
    window:SetMovable(true)
    if window.SetClampedToScreen then window:SetClampedToScreen(true) end
    window:EnableMouse(true)
    window:SetScript("OnEnter", function() advanceHoverToken() end)
    window:SetScript("OnLeave", function() M.hoverLeave() end)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnHide", function()
        if dragging then window:StopMovingOrSizing(); dragging = false end
        local wasManaged = pinned or state.previewVisible == true
        pinned = false
        state.pinned = false
        state.previewVisible = false
        if wasManaged then
            local runtime = BG.BGNext.OwnCharactersRuntime
            M.syncVisibility(runtime, BG.BGNext.OwnCharactersUI, false)
        end
    end)
    window:SetScript("OnDragStart", function(self) dragging = true; self:StartMoving() end)
    window:RegisterEvent("DISPLAY_SIZE_CHANGED")
    window:RegisterEvent("UI_SCALE_CHANGED")
    window:SetScript("OnEvent", function() M.RefreshScale() end)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        dragging = false
        local root = BG.BGNext.DB
        if root then
            root.settings = type(root.settings) == "table" and root.settings or {}
            local centerX, centerY = self:GetCenter()
            local parentX, parentY = UIParent:GetCenter()
            if type(centerX) == "number" and type(centerY) == "number"
                and type(parentX) == "number" and type(parentY) == "number" then
                local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
                local x = centerX * scale - parentX
                local y = centerY * scale - parentY
                root.settings.roleOverviewPoint = M.sanitizePoint("CENTER", UIParent, "CENTER", x, y)
            end
        end
        M.RefreshScale()
    end)

    -- Restore the saved anchor when it is still valid; otherwise reset to a
    -- sensible default so a corrupt or off-screen position never strands the
    -- window where the user cannot reach it.
    placeWindow("pinned")

    local ui = BG.BGNext.OwnCharactersUI
    if ui then
        ui.SetFrame(window)
        ui.SetProvider(provider)
        ui.SetRowHandler(M.onRowRightClick)
        if ui.SetRowLeftHandler then ui.SetRowLeftHandler(M.onRowLeftClick) end
        ui.SetSettingsHandler(function(section)
            local settings = BG.BGNext.RoleOverviewSettings
            if settings and type(settings.Open) == "function" then settings.Open(section) end
        end)
    end

    -- Listed in the left-to-right order from M.controlOrder, then placed
    -- right-to-left so the close control lands at the far-right corner.
    local textures = ui and ui.textures or {}
    local order = M.controlOrder()
    local last
    for index = #order, 1, -1 do
        local id = order[index]
        local button = CreateFrame("Button", nil, window)
        button:SetSize(16, 16)
        if id == "close" then
            button:SetNormalFontObject(BG.FontWhite15)
            button:SetText("X")
        else
            button:SetNormalTexture(textures[id])
        end
        button:SetAlpha(0.72)
        if Style and Style.applyControlGlyph then Style.applyControlGlyph(button) end
        button:SetScript("OnEnter", function(self)
            self:SetAlpha(1)
            if Style and Style.setControlGlyphHover then Style.setControlGlyphHover(self, true) end
        end)
        button:SetScript("OnLeave", function(self)
            self:SetAlpha(0.72)
            if Style and Style.setControlGlyphHover then Style.setControlGlyphHover(self, false) end
        end)
        if last then
            button:SetPoint("TOPRIGHT", last, "TOPLEFT", -3, 0)
        else
            button:SetPoint("TOPRIGHT", window, "TOPRIGHT", -3, -3)
        end
        last = button
        button.action = id
        button:SetScript("OnClick", function(self)
            if self.action == "settings" then
                if BG.OpenOption then BG.OpenOption() end
                -- Switch straight to the 角色总览 settings page rather than
                -- dropping the user at whatever tab was open last.
                if BG.ButtonOptions_roleOverview then
                    BG.ButtonOptions_roleOverview:Click()
                end
            elseif self.action == "refresh" then
                local runtime = BG.BGNext.OwnCharactersRuntime
                if runtime and type(runtime.refresh) == "function" then
                    runtime.refresh()
                elseif ui and ui.Refresh then
                    ui.Refresh()
                end
            else
                M.setPinned(false)
            end
        end)
    end

    return window
end

function M.setPinned(value)
    pinned = value and true or false
    state.pinned = pinned
    state.previewVisible = false
    -- Pinning (and unpinning through disable) cancels any pending hover reveal.
    advanceHoverToken()
    if pinned and not window then ensureWindow() end
    if window then
        window:SetScript("OnUpdate", nil)
        if pinned then placeWindow("pinned") end
        window:SetShown(pinned)
    end
    local runtime = BG.BGNext.OwnCharactersRuntime
    M.syncVisibility(runtime, BG.BGNext.OwnCharactersUI, pinned)
end

function M.isPinned()
    return pinned
end

function M.togglePinned()
    if not M.canOpen() then
        M.setPinned(false)
        return
    end
    M.setPinned(not pinned)
end

-- Shared hover enter/leave for both the bottom-right entry and the minimap
-- button. Only one hover is active at a time: entering a source advances the
-- shared token, so any pending reveal from a previous source is cancelled. The
-- reveal fires through the one-shot delayed timer owned here, never a ticker.
function M.hoverEnter(source, kind)
    if not M.canOpen() then return end
    hoverSource = source
    hoverKind = kind
    local token = advanceHoverToken()
    C_Timer.After(M.previewDelay(), function()
        if not M.hoverTokenCurrent(token, hoverToken) then return end
        M.showPreview()
    end)
end

function M.hoverLeave()
    local token = advanceHoverToken()
    if not state.previewVisible then
        hoverSource, hoverKind = nil, nil
        return
    end
    C_Timer.After(0.2, function()
        if not M.hoverTokenCurrent(token, hoverToken) then return end
        local visible = hoverSource and (type(hoverSource.IsVisible) ~= "function" or hoverSource:IsVisible())
        local sourceHovered = visible and type(hoverSource.IsMouseOver) == "function" and hoverSource:IsMouseOver()
        local previewHovered = visible and window and window:IsVisible() and window:IsMouseOver()
        if sourceHovered or previewHovered then return end
        M.hidePreview()
        hoverSource, hoverKind = nil, nil
    end)
end

function M.showPreview()
    if not M.canOpen() then return end
    local source = hoverSource
    local sourceVisible = source and (type(source.IsVisible) ~= "function" or source:IsVisible())
    local sourceHovered = source and (type(source.IsMouseOver) ~= "function" or source:IsMouseOver())
    if not M.previewShouldRemain(pinned, sourceVisible == true, sourceHovered == true) then return end
    ensureWindow()
    if not pinned then
        state.previewVisible = true
        placeWindow("preview")
        window:SetShown(true)
        local runtime = BG.BGNext.OwnCharactersRuntime
        M.syncVisibility(runtime, BG.BGNext.OwnCharactersUI, true)
        local elapsed, outside = 0, 0
        window:SetScript("OnUpdate", function(_, delta)
            elapsed = elapsed + (type(delta) == "number" and delta or 0)
            if elapsed < 0.1 then return end
            local tick = elapsed
            elapsed = 0
            local s = hoverSource
            local visible = s and (type(s.IsVisible) ~= "function" or s:IsVisible())
            local hovered = s and (type(s.IsMouseOver) ~= "function" or s:IsMouseOver())
            hovered = hovered or (window:IsVisible() and window:IsMouseOver())
            if visible and hovered then outside = 0 else outside = outside + tick end
            if not visible or outside >= 0.2 then
                M.hidePreview()
            end
        end)
    end
end

function M.setAvailable(value)
    local available = value and true or false
    if entryButton then entryButton:SetShown(available) end
    if not available then M.setPinned(false) end
end

function M.hidePreview()
    if not pinned then
        state.previewVisible = false
        if window then
            window:SetScript("OnUpdate", nil)
            window:Hide()
        end
        local runtime = BG.BGNext.OwnCharactersRuntime
        M.syncVisibility(runtime, BG.BGNext.OwnCharactersUI, false)
    end
end

-- Left-click resolves an existing own-character snapshot; it never collects.
function M.onRowLeftClick(section, row)
    if type(section) ~= "string" or type(row) ~= "table" then return end
    local N = BG.BGNext
    local family = N.OwnCharactersAdapters and N.OwnCharactersAdapters.detect(BG)
    local snapshot = family and Model and Model.get(N.DB, family, row.realmId, row.player)
    if snapshot and N.OwnCharactersUI and N.OwnCharactersUI.ShowEquipment then
        local realmId, player = row.realmId, row.player
        N.OwnCharactersUI.SetEquipmentProvider(function()
            if N.OwnCharactersAdapters.detect(BG) ~= family then return nil end
            return Model.get(N.DB, family, realmId, player)
        end)
        N.OwnCharactersUI.ShowEquipment(snapshot)
    end
end

-- Right-click keeps the exact-character deletion confirmation.
function M.onRowRightClick(section, row)
    if type(section) ~= "string" or type(row) ~= "table" then return end
    local family = BG.BGNext.OwnCharactersAdapters and BG.BGNext.OwnCharactersAdapters.detect(BG)
    local request = M.deleteRequest(row, family)
    if not request then return end
    M.confirmDelete(request, row)
end

function M.confirmDelete(request, row, onDeleted)
    if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function" then return end
    StaticPopupDialogs["BGNextRoleOverviewDelete"] = {
        text = M.deleteDialogText(request, row),
        button1 = L["删除"],
        button2 = L["取消"],
        OnAccept = function()
            local root = BG.BGNext.DB
            if M.applyDelete(root, request, true) then
                if type(onDeleted) == "function" then onDeleted() end
                if BG.BGNext.OwnCharactersUI and BG.BGNext.OwnCharactersUI.Refresh then
                    BG.BGNext.OwnCharactersUI.Refresh()
                end
            end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    StaticPopup_Show("BGNextRoleOverviewDelete")
end

-- Builds the bottom-right "角色总览" entry next to the existing bottom button
-- chain. Uses only BGLite's own helpers and Blizzard textures.
function M.installEntry(mainFrame)
    if type(mainFrame) ~= "table" then return end
    if type(BG.CreateButton) ~= "function" then return end
    if not M.canOpen() then return end

    if entryButton then return entryButton end
    local classFile
    if type(UnitClass) == "function" then
        local _, detected = UnitClass("player")
        classFile = detected
    end
    local presentation = M.entryPresentation(classFile)
    local button = BG.CreateButton(mainFrame)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    button:SetSize(100, presentation.height)
    button:SetPoint(presentation.point, mainFrame, presentation.relativePoint,
        presentation.x, presentation.y)
    button:SetText(presentation.text)
    if button.GetFontString and button:GetFontString() then
        button:SetWidth(math.max(100, button:GetFontString():GetStringWidth() + 16))
    end
    BG.ButtonRoleOverview = button
    entryButton = button
    M.setAvailable(M.canOpen())

    if type(mainFrame.HookScript) == "function" then
        mainFrame:HookScript("OnHide", function()
            advanceHoverToken()
            M.hidePreview()
        end)
    end

    button:SetScript("OnEnter", function()
        M.hoverEnter(button)
    end)
    button:SetScript("OnLeave", function()
        M.hoverLeave()
    end)
    button:SetScript("OnClick", function(_, mouseButton)
        local intent = M.buttonAction(mouseButton, IsControlKeyDown())
        if intent == "settings" then
            local settings = BG.BGNext.RoleOverviewSettings
            if settings and type(settings.Open) == "function" then settings.Open("raid") end
        elseif intent == "toggle" then
            M.togglePinned()
        end
    end)

    -- Hold Shift to widen the preview to every local realm.
    local modifier = CreateFrame("Frame")
    modifier:RegisterEvent("MODIFIER_STATE_CHANGED")
    modifier:SetScript("OnEvent", function(_, _, key)
        if key == "LSHIFT" or key == "RSHIFT" then
            state.shift = IsShiftKeyDown()
            if window and window:IsVisible() and BG.BGNext.OwnCharactersUI and BG.BGNext.OwnCharactersUI.Refresh then
                BG.BGNext.OwnCharactersUI.Refresh()
            end
        end
    end)

    return button
end

BG.BGNext.RoleOverviewEntry = M
return M

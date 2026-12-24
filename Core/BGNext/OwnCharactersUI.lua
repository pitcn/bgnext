-- BGNext own-character overview renderer.
--
-- Draws the approved two-section horizontal table: characters are rows, raids
-- and resources are columns. It is handed a finished projection and never
-- reaches into storage, so client differences and retention rules stay out of
-- the drawing code.
--
-- The main table is row-per-character, column-per-category. A manual local
-- equipment detail window is separate from that table's layout and pools.

local AddonName, ns = ...
local L = ns and ns.L or setmetatable({}, { __index = function(_, key) return tostring(key) end })

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local View = BG.BGNext.OwnCharactersView

local M = {}

-- Detail lines of the hover tooltips follow the shared tooltip vocabulary in the
-- preview theme. Returns false in classic so the caller issues its original
-- AddLine call unchanged.
local function previewTipLine(tooltip, role, text, wrap)
    local Style = BG.BGNext and BG.BGNext.UIStyle
    if not (Style and type(Style.isPreviewActive) == "function" and Style.isPreviewActive()
        and type(Style.tooltipLine) == "function") then
        return false
    end
    Style.tooltipLine(tooltip, role, text, wrap)
    return true
end

-- Geometry is shared with the projection so the computed window size and the
-- drawn contents can never drift apart. These are the constants in-game
-- screenshot calibration adjusts.
M.metrics = View and View.metrics or {
    rowHeight = 20,
    headerHeight = 22,
    sectionTitleHeight = 24,
    totalsRowHeight = 20,
    iconSize = 19,
    iconGap = 1,
    columnGap = 8,
    sectionControlWidth = 18,
    nameColumnWidth = 156,
    levelWidth = 28,
    levelGap = 4,
    nameTrailingPad = 4,
    sectionGap = 10,
    padding = 8,
    columnWidths = { narrow = 44, normal = 64, wide = 110 },
}

M.colors = {
    -- Alternating character rows.
    stripeDark = { r = 0.02, g = 0.04, b = 0.07, a = 0.55 },
    stripeLight = { r = 0.07, g = 0.10, b = 0.14, a = 0.55 },
    -- Brand-cyan section titles and semantic green completion marker.
    title = { r = 0, g = 0.90, b = 1, a = 1 },
    complete = { r = 0.1, g = 0.9, b = 0.1, a = 1 },
    -- Neutral hierarchy; arbitrary catalog colours do not become chrome.
    header = { r = 0.91, g = 0.91, b = 0.91, a = 1 },
    hint = { r = 0.56, g = 0.65, b = 0.73, a = 1 },
    line = { r = 0.14, g = 0.27, b = 0.37, a = 0.65 },
    text = { r = 0.91, g = 0.95, b = 0.97, a = 1 },
}

-- Preview theme: the same colour keys are re-pointed at the shared tokens on
-- every Draw and restored to the values above under the classic theme. Only
-- colours change; metrics, pools and layout are untouched.
local classicColors = {}
for key, color in pairs(M.colors) do
    classicColors[key] = { r = color.r, g = color.g, b = color.b, a = color.a }
end
local previewColorKeys = {
    title = "text", complete = "success", header = "textMuted", hint = "textMuted", text = "textDim",
}

local function syncPalette()
    local Style = BG.BGNext and BG.BGNext.UIStyle
    local preview = Style and type(Style.isPreviewActive) == "function" and Style.isPreviewActive()
    for key, color in pairs(M.colors) do
        local source = classicColors[key]
        if source then
            local r, g, b, a = source.r, source.g, source.b, source.a
            if preview then
                if key == "stripeDark" then
                    r, g, b, a = Style.rgba("white", 0)
                elseif key == "stripeLight" then
                    r, g, b, a = Style.rgba("white", Style.overlay("hover"))
                elseif key == "line" then
                    r, g, b, a = Style.rgba("white", Style.overlay("hairline"))
                elseif previewColorKeys[key] then
                    r, g, b, a = Style.rgba(previewColorKeys[key], 1)
                end
            end
            color.r, color.g, color.b, color.a = r, g, b, a
        end
    end
end

M.controls = { "settings", "refresh", "close" }

function M.headerControls(mode, hideable)
    return {
        canAdd = mode == "pinned",
    }
end

function M.rowCenterY(rowTop)
    return rowTop - M.metrics.rowHeight / 2
end

function M.fitTextWidth(region, value, maximumWidth)
    if not region or type(region.SetWidth) ~= "function"
        or type(region.SetText) ~= "function" or type(region.GetStringWidth) ~= "function" then
        return 0
    end
    local limit = type(maximumWidth) == "number" and math.max(0, maximumWidth) or 0
    region:SetWidth(limit)
    region:SetText(value or "")
    local measured = region:GetStringWidth()
    if type(measured) ~= "number" then measured = 0 end
    measured = math.min(limit, math.max(0, measured))
    region:SetWidth(measured)
    return measured
end

-- The difficulty abbreviation lives in the width remaining after the completion
-- checkmark and its 2px inset, so a three-character "LFR" label fits without
-- clipping or wrapping.
function M.difficultyLabelWidth(columnWidth)
    return math.max(0, (type(columnWidth) == "number" and columnWidth or 0)
        - M.metrics.iconSize - 2)
end

M.textures = {
    complete = "Interface\\RaidFrame\\ReadyCheck-Ready",
    settings = "Interface\\GossipFrame\\BinderGossipIcon",
    refresh = "Interface\\Buttons\\UI-RefreshButton",
    background = "Interface\\Buttons\\WHITE8x8",
}

local FALLBACK_CLASS_COLOR = { r = 0.8, g = 0.8, b = 0.8 }

-- Blizzard ships the class colour table; BGNext only falls back when the
-- client does not expose it (or the class is unknown).
function M.classColor(classToken)
    local source = _G and (_G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS)
    local color = source and classToken and source[classToken] or nil
    if color and type(color.r) == "number" then
        return { r = color.r, g = color.g, b = color.b }
    end
    return { r = FALLBACK_CLASS_COLOR.r, g = FALLBACK_CLASS_COLOR.g, b = FALLBACK_CLASS_COLOR.b }
end

function M.hexColor(value)
    if type(value) ~= "string" or not value:match("^%x%x%x%x%x%x$") then
        return { r = M.colors.text.r, g = M.colors.text.g, b = M.colors.text.b }
    end
    return {
        r = tonumber(value:sub(1, 2), 16) / 255,
        g = tonumber(value:sub(3, 4), 16) / 255,
        b = tonumber(value:sub(5, 6), 16) / 255,
    }
end

local function rowLevelValue(section, row)
    if type(row) ~= "table" then return nil end
    local value
    if section == "raid" then value = row.itemLevel else value = row.level end
    if type(value) == "number" and value == value and value > -math.huge and value < math.huge then
        return math.floor(value)
    end
end

-- The plain number shown at the right end of the name column: item level in
-- the raid section, character level elsewhere. nil when it is not known.
function M.rowLevelText(section, row)
    local value = rowLevelValue(section, row)
    return value and tostring(value) or nil
end

-- Width left for the name once the level (when present) and the trailing pad
-- are reserved; only the name is ever truncated.
function M.nameTextWidth(hasLevel)
    local metrics = M.metrics
    local width = metrics.nameColumnWidth - metrics.nameTrailingPad
    if hasLevel then width = width - metrics.levelWidth - metrics.levelGap end
    return math.max(0, width)
end

-- Hover content for the name area: the full untruncated name plus the realm
-- and the level shown in the row. Built only from the row being drawn.
function M.nameTooltipLines(section, row)
    local info = { title = "", lines = {} }
    if type(row) ~= "table" then return info end
    if type(row.player) == "string" and row.player ~= "" then
        info.title = row.player
    elseif type(row.display) == "string" then
        info.title = row.display
    end
    if type(row.realmName) == "string" and row.realmName ~= "" then
        info.lines[#info.lines + 1] = string.format(L["服务器：%s"], row.realmName)
    end
    local value = rowLevelValue(section, row)
    if value then
        info.lines[#info.lines + 1] = string.format(
            section == "raid" and L["装等：%d"] or L["等级：%d"], value)
    end
    return info
end

local function liveCurrencyInfo(currencyId)
    if type(C_CurrencyInfo) == "table" and type(C_CurrencyInfo.GetCurrencyInfo) == "function" then
        return C_CurrencyInfo.GetCurrencyInfo(currencyId)
    end
end

-- Resolves a spell's localized name from whichever spell API the client ships.
-- Returns a string name, or nil when the API is absent or the spell is unknown.
local function liveSpellInfo(spellId)
    if type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function" then
        local info = C_Spell.GetSpellInfo(spellId)
        if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            return info.name
        end
        return nil
    end
    if type(GetSpellInfo) == "function" then
        local name = GetSpellInfo(spellId)
        if type(name) == "string" and name ~= "" then return name end
    end
    return nil
end

function M.columnHeader(column, currencyInfo, spellInfo)
    if type(column) ~= "table" then return { text = "", tooltip = "" } end
    local rawLabel = type(column.title) == "string" and column.title or ""
    local label = L[rawLabel]
    local tooltip = type(column.fullTitle) == "string" and column.fullTitle ~= ""
        and L[column.fullTitle] or label
    local descriptor = { text = label, tooltip = tooltip }
    local source = type(column.source) == "table" and column.source or nil
    if source and source.spellIds then return descriptor end
    -- A profession cooldown heading keeps its compact catalog title and, when
    -- the client can name the spell, surfaces Blizzard's own localized name as
    -- the tooltip rather than a hand-written translation.
    if source and source.kind == "profession-cooldown" and type(source.spellId) == "number" then
        local resolver = type(spellInfo) == "function" and spellInfo or liveSpellInfo
        local ok, name = pcall(resolver, source.spellId)
        if ok and type(name) == "string" and name ~= "" then
            descriptor.tooltip = name
        end
        return descriptor
    end
    if not source or source.kind ~= "currency" or source.showHeaderIcon ~= true
        or type(source.currencyId) ~= "number" then
        return descriptor
    end
    local resolver = type(currencyInfo) == "function" and currencyInfo or liveCurrencyInfo
    local ok, info = pcall(resolver, source.currencyId)
    local icon = ok and type(info) == "table" and info.iconFileID or nil
    if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
        descriptor.tooltip = info.name
    end
    if type(icon) ~= "number" and type(icon) ~= "string" then return descriptor end
    descriptor.text = "|T" .. tostring(icon) .. ":20:20|t"
    descriptor.iconFileID = icon
    return descriptor
end

-- Builds the localized tooltip lines for a currency value cell. The name comes
-- from Blizzard's currency API (injected as `currencyInfo` for tests, defaulting
-- to the live API); every cap line appears only when the cell actually carries
-- it, so a missing limit never renders a fabricated zero. Returns nil when the
-- cell has no confirmed currency id — item-backed "currency" columns carry no
-- id and therefore no currency tooltip.
function M.currencyTooltip(cell, currencyInfo)
    if type(cell) ~= "table" or type(cell.currencyId) ~= "number" then return nil end
    local resolver = type(currencyInfo) == "function" and currencyInfo or liveCurrencyInfo
    local ok, info = pcall(resolver, cell.currencyId)
    local name = nil
    if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
        name = info.name
    end
    local lines = {}
    if type(cell.value) == "number" then
        lines[#lines + 1] = L["当前数量"] .. " " .. tostring(cell.value)
    end
    if type(cell.maxQuantity) == "number" then
        lines[#lines + 1] = L["总上限"] .. " " .. tostring(cell.maxQuantity)
    end
    if type(cell.quantityEarnedThisWeek) == "number" then
        lines[#lines + 1] = L["本周获得"] .. " " .. tostring(cell.quantityEarnedThisWeek)
    end
    if type(cell.maxWeeklyQuantity) == "number" and cell.maxWeeklyQuantity > 0 then
        lines[#lines + 1] = L["每周上限"] .. " " .. tostring(cell.maxWeeklyQuantity)
    end
    if #lines == 0 then return nil end
    return { name = name, lines = lines }
end

-- Tooltip text for a secondary-skill cell: current level and, only when it was
-- recorded, the cap. Returns nil for any other cell.
function M.secondarySkillTooltip(cell)
    if type(cell) ~= "table" or type(cell.skill) ~= "number" or type(cell.skillTitle) ~= "string" then
        return nil
    end
    local lines = { L["当前等级"] .. " " .. tostring(cell.skill) }
    if type(cell.maxSkill) == "number" then
        lines[#lines + 1] = L["等级上限"] .. " " .. tostring(cell.maxSkill)
    end
    return { title = L[cell.skillTitle], lines = lines }
end

-- Populates a Blizzard tooltip with a currency cell: the official name as the
-- title, then one line per present field. Returns false when there is nothing
-- to show or the tooltip cannot take text.
function M.showCurrencyTooltip(tooltip, cell, currencyInfo)
    local info = M.currencyTooltip(cell, currencyInfo)
    if not info or not tooltip or type(tooltip.SetText) ~= "function" then return false end
    tooltip:SetText(info.name or L["货币"])
    if type(tooltip.AddLine) == "function" then
        for _, line in ipairs(info.lines) do
            if not previewTipLine(tooltip, "body", line) then tooltip:AddLine(line) end
        end
    end
    return true
end

-- Builds the localized tooltip lines for a raid cell that carries per-difficulty
-- detail. Each line names its difficulty and shows only the real Blizzard count
-- pair; a difficulty without a usable count is skipped rather than rendered as a
-- fabricated 0/N. When a difficulty carries its own per-boss list, each boss is
-- listed under that difficulty with its own killed flag. A cell without a
-- breakdown surfaces nothing.
function M.raidTooltip(cell)
    if type(cell) ~= "table" then return nil end
    local difficulties = type(cell.difficulties) == "table" and cell.difficulties or nil
    local lines = {}
    if difficulties then
        for _, difficulty in ipairs(difficulties) do
            local parts = type(difficulty.completedParts) == "number" and difficulty.completedParts or nil
            local total = type(difficulty.totalParts) == "number" and difficulty.totalParts or nil
            if total ~= nil then
                local label = (type(difficulty.difficultyLabel) == "string" and difficulty.difficultyLabel ~= "")
                    and difficulty.difficultyLabel or tostring(difficulty.difficulty or "")
                if parts ~= nil then
                    lines[#lines + 1] = label .. " " .. tostring(parts) .. "/" .. tostring(total)
                else
                    -- A degraded difficulty keeps its reliable total but no
                    -- killed count, so the numerator renders as unknown rather
                    -- than a fabricated kill count.
                    lines[#lines + 1] = label .. " " .. L["未知"] .. "/" .. tostring(total)
                end
                local bosses = type(difficulty.encounters) == "table" and difficulty.encounters or nil
                if bosses then
                    for _, boss in ipairs(bosses) do
                        if type(boss) == "table" then
                            local name, killed = boss.name, boss.killed
                            if type(name) == "string" and name ~= "" and type(killed) == "boolean" then
                                lines[#lines + 1] = "    " .. name .. " " .. (killed and "✓" or "✗")
                            end
                        end
                    end
                end
            end
        end
    end
    if #lines == 0 then return nil end
    return { lines = lines }
end

-- Populates a Blizzard tooltip with a raid cell's per-boss or per-difficulty
-- detail. Returns false when there is nothing to show or the tooltip cannot
-- take text.
function M.showRaidTooltip(tooltip, cell)
    local info = M.raidTooltip(cell)
    if not info or not tooltip or type(tooltip.SetText) ~= "function" then return false end
    tooltip:SetText(info.name or "")
    if type(tooltip.AddLine) == "function" then
        for _, line in ipairs(info.lines) do
            if not previewTipLine(tooltip, "body", line) then tooltip:AddLine(line) end
        end
    end
    return true
end

-- Picks the source for Blizzard's official item tooltip. A collected item link
-- is preferred (it preserves the exact item), otherwise the item id. Returning
-- nil means there is nothing safe to show.
function M.tooltipTarget(item)
    if type(item) ~= "table" then return nil end
    if type(item.link) == "string" and item.link ~= "" then
        return { kind = "link", value = item.link }
    end
    if type(item.itemId) == "number" and item.itemId > 0 then
        return { kind = "item", value = item.itemId }
    end
    return nil
end

--------------------------------------------------------------------------
-- Profession cooldown list cell (pure helpers; drawing is further below).
--------------------------------------------------------------------------

local COOLDOWN_SLOT = M.metrics.cooldownSlot or {
    padding = 4, icon = 16, iconGap = 2, status = 44, spacing = 6, maxSlots = 4, crowdedVisible = 3,
}

-- Position of the Nth slot inside a cooldown cell, relative to the column's
-- left edge. Every row uses the same grid, so slots line up between rows.
function M.cooldownSlot(index)
    local slot = COOLDOWN_SLOT
    local width = slot.icon + slot.iconGap + slot.status
    local x = slot.padding + ((tonumber(index) or 1) - 1) * (width + slot.spacing)
    return {
        x = x,
        width = width,
        iconSize = slot.icon,
        statusX = x + slot.icon + slot.iconGap,
        statusWidth = slot.status,
    }
end

local function firstCodepoint(text)
    if type(text) ~= "string" or text == "" then return "?" end
    local byte = string.byte(text, 1)
    local size = 1
    if byte >= 240 then size = 4
    elseif byte >= 224 then size = 3
    elseif byte >= 192 then size = 2 end
    return string.sub(text, 1, size)
end

local function usableIcon(value)
    -- 0 is what some clients return when the item is not cached; treat it as a miss.
    if type(value) == "number" and value > 0 then return value end
    if type(value) == "string" and value ~= "" then return value end
end

local function liveIconApi()
    local env = _G or {}
    local items, spells = env.C_Item, env.C_Spell
    return {
        itemIconById = type(items) == "table" and items.GetItemIconByID or nil,
        itemIcon = env.GetItemIcon,
        spellTexture = env.GetSpellTexture,
        cSpellTexture = type(spells) == "table" and spells.GetSpellTexture or nil,
    }
end

-- Icon for one cooldown, never bundled: the produced item's icon when the
-- entry names one, then the pre-recorded Item DB2 file ID (works without the
-- item being cached), then the spell texture (the global was removed on
-- newer clients, so the C_Spell form is kept), and finally a placeholder
-- made of the cooldown name's first character. Every API call is protected
-- so a missing or failing lookup only moves on to the next source.
function M.resolveCooldownIcon(entry, api)
    if type(entry) ~= "table" then return { placeholder = "?" } end
    api = type(api) == "table" and api or liveIconApi()
    local function try(fn, id)
        if type(fn) ~= "function" or type(id) ~= "number" then return nil end
        local ok, value = pcall(fn, id)
        if ok then return usableIcon(value) end
    end
    local texture = try(api.itemIconById, entry.iconItemId) or try(api.itemIcon, entry.iconItemId)
        or usableIcon(entry.iconFileDataId)
        or try(api.spellTexture, entry.spellId) or try(api.cSpellTexture, entry.spellId)
    if texture ~= nil then return { texture = texture } end
    return { placeholder = firstCodepoint(L[entry.title or ""]) }
end

local function liveEntryName(entry)
    -- A shared cooldown (several recipes, one timer) must not borrow one
    -- recipe's name, so only single-spell entries use the game's own name.
    if type(entry) ~= "table" or entry.shared == true then return nil end
    local ok, name = pcall(liveSpellInfo, entry.spellId)
    if ok then return name end
end

-- Tooltip content for a cooldown cell: every owned cooldown (including those
-- hidden behind "+N"), the exact ready time, and the explanatory notes.
function M.cooldownTooltip(cell, opts)
    if type(cell) ~= "table" then return nil end
    opts = type(opts) == "table" and opts or {}
    local info = { title = L["专业冷却"], lines = {}, notes = {} }
    local all = type(cell.all) == "table" and cell.all or {}
    if #all == 0 then
        info.notes[1] = L["未记录到该角色已学会的专业冷却；登录该角色后会自动刷新。"]
        return info
    end
    local formatDate = opts.date or (_G and _G.date) or (os and os.date)
    local resolveName = type(opts.name) == "function" and opts.name or liveEntryName
    local seen = {}
    for _, entry in ipairs(all) do
        local ok, name = pcall(resolveName, entry)
        local left = (ok and type(name) == "string" and name ~= "") and name or L[entry.title or ""]
        local line = { left = left }
        if entry.state == "cooldown" and type(entry.endsAt) == "number" and type(formatDate) == "function" then
            line.right = string.format(L["%s 就绪（剩余 %s）"],
                formatDate("%m-%d %H:%M", entry.endsAt), entry.remainingText or entry.text or "")
            line.ready = false
        else
            line.right = L["已就绪"]
            line.ready = true
        end
        info.lines[#info.lines + 1] = line
        if type(entry.note) == "string" and not seen[entry.note] then
            seen[entry.note] = true
            info.notes[#info.notes + 1] = L[entry.note]
        end
    end
    info.notes[#info.notes + 1] = L["仅显示该角色最近一次登录时读取到的状态。"]
    return info
end

local function columnWidth(column)
    if type(column.width) == "number" then return column.width end
    if column.width == "dynamic-items" then
        local slots = column.slots or 0
        if slots <= 0 then slots = 1 end
        return slots * (M.metrics.iconSize + M.metrics.iconGap)
    end
    if column.width == "dynamic-cooldowns" then
        return View and View.cooldownSlotsWidth and View.cooldownSlotsWidth(column.slots) or 70
    end
    return M.metrics.columnWidths[column.width] or M.metrics.columnWidths.normal
end

-- Places one section: a green title, a header row, then one row per
-- character, and for the resource section a totals row underneath.
local function layoutSection(source, key, top)
    local metrics = M.metrics
    local section = {
        key = key,
        title = source.title,
        hint = source.hint,
        countdown = source.resetCountdown,
        nameHeader = source.nameHeader,
        isEmpty = source.isEmpty,
        hiddenByLevelCount = source.hiddenByLevelCount,
        titleY = top,
        headerY = top - metrics.sectionTitleHeight,
        columns = {},
        rows = {},
        width = source.width,
        addX = source.width - metrics.padding * 2 - metrics.sectionControlWidth + 2,
    }

    local x = metrics.nameColumnWidth
    for _, column in ipairs(source.columns or {}) do
        local width = columnWidth(column)
        section.columns[#section.columns + 1] = {
            id = column.id,
            title = column.title,
            fullTitle = column.fullTitle,
            color = column.color,
            source = column.source,
            zoneId = column.zoneId,
            kind = column.kind,
            slots = column.slots,
            total = column.total,
            x = type(column.x) == "number" and column.x or x,
            width = width,
        }
        x = (type(column.x) == "number" and column.x or x) + width + (metrics.columnGap or 0)
    end

    local rowTop = section.headerY - metrics.headerHeight
    for index, row in ipairs(source.rows or {}) do
        section.rows[#section.rows + 1] = {
            key = row.key,
            player = row.player,
            realmId = row.realmId,
            display = row.display,
            prefix = row.prefix,
            class = row.class,
            level = row.level,
            itemLevel = row.itemLevel,
            stripe = row.stripe,
            cells = row.cells,
            y = rowTop - (index - 1) * metrics.rowHeight,
        }
    end

    local bottom = rowTop - #section.rows * metrics.rowHeight
    if source.isEmpty then bottom = bottom - metrics.rowHeight * 2 end
    if key == "resource" then
        section.totalsY = bottom
        section.totals = source.totals
        bottom = bottom - metrics.totalsRowHeight
    end
    section.bottom = bottom
    return section
end

-- Turns a projection into absolute positions. Pure: no frames, no storage.
function M.layout(projection)
    if type(projection) ~= "table" then return nil end
    if type(projection.raid) ~= "table" or type(projection.resource) ~= "table" then return nil end

    local metrics = M.metrics
    local top = -metrics.padding

    local raid = layoutSection(projection.raid, "raid", top)
    local resource = layoutSection(projection.resource, "resource", raid.bottom - metrics.sectionGap)

    local emptyText = L["尚无本地角色记录，登录角色后自动记录。"]
    local hidden = projection.hiddenByLevelCount
    if projection.unsupported == true then
        emptyText = L["该版本角色总览适配中。"]
    elseif projection.isEmpty == true and (projection.hiddenCharacterCount or 0) > 0 then
        emptyText = L["角色已隐藏或被等级筛选。请到“设置 → 角色总览”重新勾选显示，或显示全部已隐藏角色。"]
    elseif projection.isEmpty == true and type(hidden) == "number" and hidden > 0 then
        emptyText = string.format(L["已记录 %d 个未满级角色，当前被“只看满级角色”过滤。可在“设置 → 角色总览”取消勾选“只看满级角色”。"], hidden)
    end

    local recovery = projection.isEmpty == true and (projection.hiddenCharacterCount or 0) > 0
    return {
        width = recovery and math.max(projection.width, 400) or projection.width,
        height = recovery and math.max(projection.height, 96) or projection.height,
        recovery = recovery,
        isEmpty = projection.isEmpty == true,
        emptyText = emptyText,
        characterCount = projection.characterCount,
        sections = { raid, resource },
    }
end

--------------------------------------------------------------------------
-- Frame rendering. Everything below runs only inside the game; the helpers
-- above stay exercisable in plain Lua.
--------------------------------------------------------------------------

local frame
local drawRevision = 0
local provider
local rowHandler
local rowLeftHandler
local equipmentProvider
local settingsHandler
local renderMode = "pinned"
local pool = {
    rows = {}, texts = {}, textures = {}, buttons = {}, itemButtons = {},
    headerButtons = {}, addButtons = {}, valueButtons = {}, nameButtons = {},
}

-- The entry module supplies the projection. Keeping it a callback is what
-- lets this file stay free of storage access.
function M.SetProvider(fn)
    provider = type(fn) == "function" and fn or nil
end

-- The entry module supplies the per-row right-click handler (section, row).
-- Stored as a callback so this renderer never learns how deletion works.
function M.SetRowHandler(fn)
    rowHandler = type(fn) == "function" and fn or nil
end

function M.SetRowLeftHandler(fn)
    rowLeftHandler = type(fn) == "function" and fn or nil
end

function M.SetEquipmentProvider(fn)
    equipmentProvider = type(fn) == "function" and fn or nil
end

function M.HideEquipment()
    local detail = M.GetEquipmentFrame and M.GetEquipmentFrame()
    if detail then detail:Hide() end
    equipmentProvider = nil
end

local function rowMouseDown(self, button)
    if button == "RightButton" and rowHandler then rowHandler(self.__section, self.__row)
    elseif button == "LeftButton" and rowLeftHandler then rowLeftHandler(self.__section, self.__row) end
end

function M.SetSettingsHandler(fn)
    settingsHandler = type(fn) == "function" and fn or nil
end

function M.SetMode(mode)
    renderMode = mode == "preview" and "preview" or "pinned"
end

function M.GetFrame()
    return frame
end

local function acquireText(parent, index)
    local item = pool.texts[index]
    if not item then
        item = parent:CreateFontString(nil, "ARTWORK")
        pool.texts[index] = item
    end
    item:SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
    item:ClearAllPoints()
    item:SetWordWrap(false)
    item:SetJustifyH("LEFT")
    item:SetJustifyV("MIDDLE")
    item:SetTextColor(M.colors.text.r, M.colors.text.g, M.colors.text.b)
    item:Show()
    return item
end

local function acquireTexture(parent, index)
    local item = pool.textures[index]
    if not item then
        item = parent:CreateTexture(nil, "ARTWORK")
        pool.textures[index] = item
    end
    item:ClearAllPoints()
    -- Pooled textures are reused by different cell types; never inherit a tint
    -- or desaturation left by a previous use.
    if type(item.SetVertexColor) == "function" then item:SetVertexColor(1, 1, 1, 1) end
    if type(item.SetDesaturated) == "function" then item:SetDesaturated(false) end
    item:Show()
    return item
end

-- Preview-only full-row hover: one shared wash (the "selected" overlay, so it
-- reads over both the light and the transparent stripe) follows the pointer.
-- Classic never creates it. Every button that sits over a row forwards here.
local hoverWash, hoverOwner, hoverWidth

local function setRowHover(row)
    local Style = BG.BGNext and BG.BGNext.UIStyle
    local active = Style and type(Style.isPreviewActive) == "function" and Style.isPreviewActive()
    if not row or not active or not frame or type(frame.CreateTexture) ~= "function" then
        if hoverWash then hoverWash:Hide() end
        return
    end
    if not hoverWash or hoverOwner ~= frame then
        hoverWash, hoverOwner = frame:CreateTexture(nil, "BACKGROUND", nil, 7), frame
    end
    hoverWash:SetColorTexture(Style.rgba("white", Style.overlay("selected")))
    hoverWash:ClearAllPoints()
    hoverWash:SetPoint("TOPLEFT", frame, M.metrics.padding, row.y)
    hoverWash:SetSize(hoverWidth or 0, M.metrics.rowHeight)
    hoverWash:Show()
end

local function withRowHover(onEnter, onLeave)
    return function(self, ...)
        if onEnter then onEnter(self, ...) end
        setRowHover(self.__row)
    end, function(self, ...)
        if onLeave then onLeave(self, ...) end
        setRowHover(nil)
    end
end

local function acquireRowButton(parent, index)
    local item = pool.buttons[index]
    if not item then
        item = CreateFrame("Button", nil, parent)
        item:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        item:SetScript("OnEnter", (withRowHover()))
        local _, leave = withRowHover()
        item:SetScript("OnLeave", leave)
        item:SetScript("OnMouseDown", rowMouseDown)
        pool.buttons[index] = item
    end
    item:ClearAllPoints()
    item:SetFrameLevel(parent:GetFrameLevel() + 1)
    item:Show()
    return item
end

-- Shows Blizzard's own tooltip for an item, never a hand-written summary. The
-- link is used when the collector captured one; otherwise the item id.
function M.showItemTooltip(tooltip, item, itemApi)
    local target = M.tooltipTarget(item)
    if not target or not tooltip then return false end
    if target.kind == "link" then
        if type(tooltip.SetHyperlink) ~= "function" then return false end
        tooltip:SetHyperlink(target.value)
    else
        local api = itemApi or C_Item
        if type(api) == "table" and type(api.RequestLoadItemDataByID) == "function" then
            api.RequestLoadItemDataByID(target.value)
        end
        if type(tooltip.SetItemByID) == "function" then
            tooltip:SetItemByID(target.value)
        elseif type(tooltip.SetHyperlink) == "function" then
            tooltip:SetHyperlink("item:" .. tostring(target.value))
        else
            return false
        end
    end
    return true
end

local function showItemTooltip(self)
    if not GameTooltip or type(GameTooltip.SetOwner) ~= "function" then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if M.showItemTooltip(GameTooltip, self.__item, C_Item)
        and type(GameTooltip.Show) == "function" then
        GameTooltip:Show()
    end
end

local function hideItemTooltip()
    if GameTooltip and type(GameTooltip.Hide) == "function" then GameTooltip:Hide() end
end

local function showHeaderTooltip(self)
    if type(self.__tooltip) ~= "string" or self.__tooltip == ""
        or not GameTooltip or type(GameTooltip.SetOwner) ~= "function" then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(self.__tooltip)
    GameTooltip:Show()
end

local function hideHeaderTooltip(self)
    hideItemTooltip()
end

local function showValueTooltip(self)
    if not GameTooltip or type(GameTooltip.SetOwner) ~= "function" then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.__cell and self.__cell.columnId == "professionCd" then
        local info = M.cooldownTooltip(self.__cell)
        if info then
            GameTooltip:SetText(info.title)
            for _, line in ipairs(info.lines) do
                if line.ready then
                    GameTooltip:AddDoubleLine(line.left, line.right, 1, 1, 1,
                        M.colors.complete.r, M.colors.complete.g, M.colors.complete.b)
                else
                    GameTooltip:AddDoubleLine(line.left, line.right, 1, 1, 1, 1, 1, 1)
                end
            end
            for _, note in ipairs(info.notes) do
                GameTooltip:AddLine(note, M.colors.hint.r, M.colors.hint.g, M.colors.hint.b, true)
            end
            GameTooltip:Show()
        end
        return
    end
    local shown = M.showRaidTooltip(GameTooltip, self.__cell)
    if not shown then shown = M.showCurrencyTooltip(GameTooltip, self.__cell) end
    if not shown then
        local info = M.secondarySkillTooltip(self.__cell)
        if info then
            GameTooltip:SetText(info.title)
            for _, line in ipairs(info.lines) do
                if not previewTipLine(GameTooltip, "body", line, true) then GameTooltip:AddLine(line, 1, 1, 1, true) end
            end
            shown = true
        end
    end
    if not shown and self.__cell and self.__cell.activity then
        GameTooltip:SetText(L["角色活动进度"])
        if self.__cell.professionDaily then
            if not previewTipLine(GameTooltip, "body", L["以今日交付日常任务为准；未学习对应专业时显示不适用。"], true) then GameTooltip:AddLine(L["以今日交付日常任务为准；未学习对应专业时显示不适用。"], 1, 1, 1, true) end
        end
        if self.__cell.weeklyQuest then
            if not previewTipLine(GameTooltip, "body", L["以本周交付任务为准；缺少可靠的任务或周重置接口时显示未知。"], true) then GameTooltip:AddLine(L["以本周交付任务为准；缺少可靠的任务或周重置接口时显示未知。"], 1, 1, 1, true) end
        end
        if self.__cell.reason == "farm-observation-required" then
            if not previewTipLine(GameTooltip, "body", L["仅在当前角色于日歌农场实际收获作物后标记完成；未捕获到收获时显示未知。"], true) then GameTooltip:AddLine(L["仅在当前角色于日歌农场实际收获作物后标记完成；未捕获到收获时显示未知。"], 1, 1, 1, true) end
        elseif self.__cell.state == "unknown" then
            if not previewTipLine(GameTooltip, "body", L["记录已过期或暂时无法读取，请登录该角色刷新。"], true) then GameTooltip:AddLine(L["记录已过期或暂时无法读取，请登录该角色刷新。"], 1, 1, 1, true) end
        else
            if not previewTipLine(GameTooltip, "body", L["仅显示该角色最近一次登录时读取到的状态。"], true) then GameTooltip:AddLine(L["仅显示该角色最近一次登录时读取到的状态。"], 1, 1, 1, true) end
        end
        shown = true
    end
    if shown and type(GameTooltip.Show) == "function" then
        GameTooltip:Show()
    end
end

local function acquireHeaderButton(parent, index)
    local item = pool.headerButtons[index]
    if not item then
        item = CreateFrame("Button", nil, parent)
        item:SetScript("OnEnter", showHeaderTooltip)
        item:SetScript("OnLeave", hideHeaderTooltip)
        pool.headerButtons[index] = item
    end
    item:ClearAllPoints()
    item:SetFrameLevel(parent:GetFrameLevel() + 2)
    item:Show()
    return item
end


local function acquireAddButton(parent, index)
    local item = pool.addButtons[index]
    if not item then
        item = CreateFrame("Button", nil, parent)
        item:SetNormalFontObject(BG.FontWhite15)
        item:SetText("+")
        item:SetScript("OnClick", function(self)
            if settingsHandler then settingsHandler(self.__section) end
        end)
        pool.addButtons[index] = item
    end
    item:ClearAllPoints()
    item:SetFrameLevel(parent:GetFrameLevel() + 2)
    item:Show()
    return item
end

local function acquireItemButton(parent, index)
    local item = pool.itemButtons[index]
    if not item then
        item = CreateFrame("Button", nil, parent)
        local enter, leave = withRowHover(showItemTooltip, hideItemTooltip)
        item:SetScript("OnEnter", enter)
        item:SetScript("OnLeave", leave)
        item:SetScript("OnMouseDown", rowMouseDown)
        pool.itemButtons[index] = item
    end
    item:ClearAllPoints()
    item:SetFrameLevel(parent:GetFrameLevel() + 3)
    -- A reused button must never show the previous cell's number.
    if item.__levelText then
        item.__levelText:SetText("")
        item.__levelText:Hide()
    end
    item:Show()
    return item
end

-- Validate at the rendering boundary: snapshots and cache APIs may have no
-- icon yet. Do not let a boolean, nil or an invalid file ID reach the setter.
local function usableItemIcon(value)
    if type(value) == "number" and value > 0 and value < math.huge
        and value == math.floor(value) then return value end
    if type(value) == "string" and value:find("%S") then return value end
end

local function resolveItemIcon(item)
    local texture = usableItemIcon(item.icon)
    if texture then return texture end
    local keys = {}
    if type(item.itemId) == "number" and item.itemId > 0 and item.itemId < math.huge
        and item.itemId == math.floor(item.itemId) then
        keys[#keys + 1] = item.itemId
    end
    if type(item.link) == "string" then
        local link = item.link:gsub("^|c%x%x%x%x%x%x%x%x", "")
        local id = tonumber(link:match("^item:(%d+)$") or link:match("^item:(%d+):")
            or link:match("^|Hitem:(%d+)[:|]"))
        if id and id > 0 and id < math.huge then keys[#keys + 1] = item.link end
    end
    for _, key in ipairs(keys) do
        local function try(fn)
            if type(fn) ~= "function" then return nil end
            local ok, value = pcall(fn, key)
            if ok then return usableItemIcon(value) end
        end
        texture = try(type(C_Item) == "table" and C_Item.GetItemIconByID) or try(GetItemIcon)
        if texture then return texture end
    end
end

local function clearItemButton(button)
    local texture = button:GetNormalTexture()
    if texture then texture:SetTexture(nil) end
    button.__item, button.__section, button.__row = nil, nil, nil
end

-- The number belongs to the icon button itself (OVERLAY layer), so it draws
-- above the button's own icon texture instead of behind it.
local function itemLevelText(button)
    local text = button.__levelText
    if not text then
        text = button:CreateFontString(nil, "OVERLAY")
        button.__levelText = text
        text:SetWordWrap(false)
        text:SetJustifyH("RIGHT")
        text:SetJustifyV("BOTTOM")
    end
    text:SetFont(BIAOGE_TEXT_FONT, 11, "OUTLINE")
    text:ClearAllPoints()
    text:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
    text:SetSize(M.metrics.iconSize + 6, M.metrics.iconSize)
    text:SetTextColor(1, 1, 1)
    return text
end

local function showNameTooltip(self)
    if not GameTooltip or type(GameTooltip.SetOwner) ~= "function" then return end
    local info = M.nameTooltipLines(self.__section, self.__row)
    if info.title == "" and #info.lines == 0 then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(info.title)
    for _, line in ipairs(info.lines) do
        if not previewTipLine(GameTooltip, "body", line) then GameTooltip:AddLine(line, 1, 1, 1) end
    end
    GameTooltip:Show()
end

-- Transparent hit area over the name so the full name, realm and level can be
-- read on hover. Sits above the row button and still forwards right-clicks.
local function acquireNameButton(parent, index)
    local item = pool.nameButtons[index]
    if not item then
        item = CreateFrame("Button", nil, parent)
        item.__nameButton = true
        local enter, leave = withRowHover(showNameTooltip, hideItemTooltip)
        item:SetScript("OnEnter", enter)
        item:SetScript("OnLeave", leave)
        item:SetScript("OnMouseDown", rowMouseDown)
        pool.nameButtons[index] = item
    end
    item:ClearAllPoints()
    item:SetFrameLevel(parent:GetFrameLevel() + 2)
    item:Show()
    return item
end

local function acquireValueButton(parent, index)
    local item = pool.valueButtons[index]
    if not item then
        item = CreateFrame("Button", nil, parent)
        local enter, leave = withRowHover(showValueTooltip, hideItemTooltip)
        item:SetScript("OnEnter", enter)
        item:SetScript("OnLeave", leave)
        item:SetScript("OnMouseDown", rowMouseDown)
        pool.valueButtons[index] = item
    end
    item:ClearAllPoints()
    item:SetFrameLevel(parent:GetFrameLevel() + 3)
    item:Show()
    return item
end

local function resetPool()
    for _, item in ipairs(pool.texts) do item:Hide() end
    for _, item in ipairs(pool.textures) do item:Hide() end
    for _, item in ipairs(pool.buttons) do item:Hide() end
    for _, item in ipairs(pool.itemButtons) do
        clearItemButton(item)
        if item.__levelText then
            item.__levelText:SetText("")
            item.__levelText:Hide()
        end
        item:Hide()
    end
    for _, item in ipairs(pool.nameButtons) do item:Hide() end
    for _, item in ipairs(pool.headerButtons) do item:Hide() end
    for _, item in ipairs(pool.addButtons) do item:Hide() end
    for _, item in ipairs(pool.valueButtons) do item:Hide() end
    if hoverWash then hoverWash:Hide() end
end

local function cellText(cell, column)
    if cell.state == "empty" then return "" end
    if column.kind == "money" and type(cell.value) == "number" then
        return cell.text .. "g"
    end
    return cell.text or ""
end

-- Resolve display metadata from Blizzard's local item cache only. Owned-item
-- snapshots remain counts; no extra equipment data is persisted for bag items.
local function cachedItemLevel(item)
    local getInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
    if type(getInfo) ~= "function" then return nil end
    local keys = {}
    if type(item.link) == "string" and item.link ~= "" then keys[#keys + 1] = item.link end
    if type(item.itemId) == "number" then
        keys[#keys + 1] = item.itemId
        keys[#keys + 1] = "item:" .. tostring(item.itemId)
    end
    for _, key in ipairs(keys) do
        local ok, _, _, _, level = pcall(getInfo, key)
        if ok and type(level) == "number" and level > 0 and level < math.huge then
            return tostring(math.floor(level))
        end
    end
end

-- Draws the item-level number (or "?" while unknown) on the icon button's own
-- font string. Display only: the stored snapshot is never written to.
local function drawItemLevel(button, item)
    local overlay = itemLevelText(button)
    overlay:Show()
    local text = cachedItemLevel(item)
    overlay:SetText(text or "?")
    if text or type(item.itemId) ~= "number" or not Item or type(Item.CreateFromItemID) ~= "function" then return end
    local ok, object = pcall(Item.CreateFromItemID, Item, item.itemId)
    if not ok or type(object) ~= "table" or type(object.ContinueOnItemLoad) ~= "function" then return end
    local owner, revision = frame, drawRevision
    pcall(object.ContinueOnItemLoad, object, function()
        if frame ~= owner or drawRevision ~= revision or not M.IsVisible() then return end
        local loaded = cachedItemLevel(item)
        if loaded then overlay:SetText(loaded) end
    end)
end

-- Rebuilds the whole table from a layout. Reuses pooled regions so repeated
-- refreshes do not leak frames.
function M.Draw(layout)
    if not frame or type(layout) ~= "table" then return end
    drawRevision = drawRevision + 1
    syncPalette()
    resetPool()

    frame:SetSize(layout.width, layout.height)
    hoverWidth = layout.width - M.metrics.padding * 2
    local entry = BG.BGNext.RoleOverviewEntry
    if entry and type(entry.RefreshScale) == "function" then entry.RefreshScale() end

    local textIndex, textureIndex, buttonIndex, itemButtonIndex, headerButtonIndex, addButtonIndex, valueButtonIndex, nameButtonIndex = 0, 0, 0, 0, 0, 0, 0, 0
    local function nextText()
        textIndex = textIndex + 1
        return acquireText(frame, textIndex)
    end
    local function nextTexture()
        textureIndex = textureIndex + 1
        return acquireTexture(frame, textureIndex)
    end
    local function nextButton()
        buttonIndex = buttonIndex + 1
        return acquireRowButton(frame, buttonIndex)
    end
    local function nextItemButton()
        itemButtonIndex = itemButtonIndex + 1
        return acquireItemButton(frame, itemButtonIndex)
    end
    local function nextHeaderButton()
        headerButtonIndex = headerButtonIndex + 1
        return acquireHeaderButton(frame, headerButtonIndex)
    end
    local function nextAddButton()
        addButtonIndex = addButtonIndex + 1
        return acquireAddButton(frame, addButtonIndex)
    end
    local function nextNameButton()
        nameButtonIndex = nameButtonIndex + 1
        return acquireNameButton(frame, nameButtonIndex)
    end
    local function nextValueButton()
        valueButtonIndex = valueButtonIndex + 1
        return acquireValueButton(frame, valueButtonIndex)
    end

    -- One profession cooldown cell: fixed slots of 16px icon + 44px status area
    -- (green check when ready, compact time and a grey icon while cooling), at
    -- most four slots with "+N" for the rest, or a grey dash when empty. One
    -- transparent button over the whole cell carries the tooltip.
    local function drawCooldownCell(section, column, cell, row)
        local metrics = M.metrics
        local centerY = M.rowCenterY(row.y)
        local columnLeft = metrics.padding + column.x
        if cell.state ~= "cooldowns" then
            local dash = nextText()
            dash:SetPoint("CENTER", frame, "TOPLEFT", columnLeft + column.width / 2, centerY)
            dash:SetSize(column.width, metrics.rowHeight)
            dash:SetJustifyH("CENTER")
            dash:SetTextColor(M.colors.hint.r, M.colors.hint.g, M.colors.hint.b)
            dash:SetText("—")
        else
            for index, entry in ipairs(cell.entries or {}) do
                local slot = M.cooldownSlot(index)
                local left = columnLeft + slot.x
                local cooling = entry.state == "cooldown"
                local resolved = M.resolveCooldownIcon(entry)
                if resolved.texture ~= nil then
                    local icon = nextTexture()
                    icon:SetTexture(resolved.texture)
                    icon:SetSize(slot.iconSize, slot.iconSize)
                    icon:SetPoint("LEFT", frame, "TOPLEFT", left, centerY)
                    if cooling and type(icon.SetDesaturated) == "function" then icon:SetDesaturated(true) end
                else
                    local backdrop = nextTexture()
                    backdrop:SetTexture(M.textures.background)
                    backdrop:SetVertexColor(0.25, 0.25, 0.25, 1)
                    backdrop:SetSize(slot.iconSize, slot.iconSize)
                    backdrop:SetPoint("LEFT", frame, "TOPLEFT", left, centerY)
                    local glyph = nextText()
                    glyph:SetPoint("CENTER", backdrop, "CENTER", 0, 0)
                    glyph:SetSize(slot.iconSize, slot.iconSize)
                    glyph:SetJustifyH("CENTER")
                    glyph:SetTextColor(M.colors.text.r, M.colors.text.g, M.colors.text.b)
                    glyph:SetText(resolved.placeholder)
                end
                local statusLeft = columnLeft + slot.statusX
                if cooling then
                    local remaining = nextText()
                    remaining:SetPoint("LEFT", frame, "TOPLEFT", statusLeft, centerY)
                    remaining:SetSize(slot.statusWidth, metrics.rowHeight)
                    remaining:SetJustifyH("LEFT")
                    remaining:SetTextColor(1, 1, 1)
                    remaining:SetText(entry.text or "")
                else
                    local check = nextTexture()
                    check:SetTexture(M.textures.complete)
                    check:SetVertexColor(M.colors.complete.r, M.colors.complete.g, M.colors.complete.b)
                    check:SetSize(14, 14)
                    check:SetPoint("CENTER", frame, "TOPLEFT", statusLeft + slot.statusWidth / 2, centerY)
                end
            end
            if (cell.overflow or 0) > 0 then
                local slot = M.cooldownSlot(#cell.entries + 1)
                local more = nextText()
                more:SetPoint("LEFT", frame, "TOPLEFT", columnLeft + slot.x, centerY)
                more:SetSize(slot.width, metrics.rowHeight)
                more:SetJustifyH("LEFT")
                more:SetTextColor(M.colors.hint.r, M.colors.hint.g, M.colors.hint.b)
                more:SetText("+" .. tostring(cell.overflow))
            end
        end
        local hover = nextValueButton()
        hover:SetPoint("TOPLEFT", frame, "TOPLEFT", columnLeft, row.y)
        hover:SetSize(column.width, metrics.rowHeight)
        hover.__cell = cell
        hover.__section = section.key
        hover.__row = row
    end

    if layout.isEmpty then
        local message = nextText()
        message:SetPoint("TOPLEFT", frame, M.metrics.padding, layout.sections[1].titleY)
        message:SetSize(layout.width - M.metrics.padding * 2,
            layout.recovery and layout.height - M.metrics.padding * 2 or M.metrics.sectionTitleHeight)
        message:SetWordWrap(layout.recovery == true)
        message:SetTextColor(M.colors.hint.r, M.colors.hint.g, M.colors.hint.b)
        message:SetText(layout.emptyText)
        return
    end

    for _, section in ipairs(layout.sections) do
        local title = nextText()
        title:SetPoint("TOPLEFT", frame, M.metrics.padding, section.titleY)
        title:SetTextColor(M.colors.title.r, M.colors.title.g, M.colors.title.b)
        local titleWidth = M.fitTextWidth(title, L[section.title], layout.width - M.metrics.padding * 2)
        title:SetHeight(M.metrics.sectionTitleHeight)

        local hint = nextText()
        hint:SetPoint("LEFT", title, "RIGHT", 8, 0)
        hint:SetSize(math.max(0, layout.width - M.metrics.padding * 2 - titleWidth - 8),
            M.metrics.sectionTitleHeight)
        hint:SetTextColor(M.colors.hint.r, M.colors.hint.g, M.colors.hint.b)
        local hintText = L[section.hint]
        if section.key == "raid" then
            hintText = section.countdown and (hintText .. section.countdown .. "）") or ""
        end
        hint:SetText(hintText)

        local nameHeader = nextText()
        nameHeader:SetPoint("TOPLEFT", frame, M.metrics.padding, section.headerY)
        nameHeader:SetSize(M.metrics.nameColumnWidth, M.metrics.headerHeight)
        nameHeader:SetTextColor(M.colors.hint.r, M.colors.hint.g, M.colors.hint.b)
        nameHeader:SetText(section.nameHeader)

        local sectionControls = M.headerControls(renderMode, true)
        if sectionControls.canAdd then
            local add = nextAddButton()
            add:SetPoint("TOPLEFT", frame, M.metrics.padding + section.addX, section.headerY)
            add:SetSize(M.metrics.sectionControlWidth - 2, M.metrics.headerHeight)
            add.__section = section.key
        end

        for _, column in ipairs(section.columns) do
            local descriptor = M.columnHeader(column)
            local header = nextText()
            header:SetPoint("TOPLEFT", frame, M.metrics.padding + column.x, section.headerY)
            header:SetSize(column.width, M.metrics.headerHeight)
            header:SetJustifyH("CENTER")
            header:SetTextColor(M.colors.header.r, M.colors.header.g, M.colors.header.b)
            header:SetText(descriptor.text)

            local hit = nextHeaderButton()
            hit:SetPoint("TOPLEFT", frame, M.metrics.padding + column.x, section.headerY)
            hit:SetSize(column.width, M.metrics.headerHeight)
            hit.__tooltip = descriptor.tooltip
            hit.__section = section.key
            hit.__columnId = column.id
        end

        if section.isEmpty and section.key == "raid" then
            local empty = nextText()
            empty:SetPoint("TOPLEFT", frame, M.metrics.padding, section.headerY - M.metrics.headerHeight)
            empty:SetSize(layout.width - M.metrics.padding * 2, M.metrics.rowHeight * 2)
            empty:SetWordWrap(true)
            empty:SetTextColor(M.colors.hint.r, M.colors.hint.g, M.colors.hint.b)
            empty:SetText(L["暂无团本角色，可在设置中显示小号团本进度。"])
        end
        for _, row in ipairs(section.rows) do
            local stripe = nextTexture()
            local color = M.colors[row.stripe == "dark" and "stripeDark" or "stripeLight"]
            stripe:SetTexture(M.textures.background)
            stripe:SetVertexColor(color.r, color.g, color.b, color.a)
            stripe:SetPoint("TOPLEFT", frame, M.metrics.padding, row.y)
            stripe:SetSize(layout.width - M.metrics.padding * 2, M.metrics.rowHeight)

            -- Invisible full-row hit area. Textures and font strings do not
            -- capture the mouse, so this button receives every click over the
            -- row and forwards only right-clicks to the entry's handler.
            if rowHandler then
                local hit = nextButton()
                hit:SetPoint("TOPLEFT", frame, M.metrics.padding, row.y)
                hit:SetSize(layout.width - M.metrics.padding * 2, M.metrics.rowHeight)
                hit.__section = section.key
                hit.__row = row
            end

            local levelText = M.rowLevelText(section.key, row)
            local centerY = M.rowCenterY(row.y)
            if levelText then
                -- The number is its own right-aligned string so a long name is
                -- truncated on its own and never hides the level.
                local level = nextText()
                level:SetFont(BIAOGE_TEXT_FONT, 11, "OUTLINE")
                level:SetPoint("RIGHT", frame, "TOPLEFT",
                    M.metrics.padding + M.metrics.nameColumnWidth - M.metrics.nameTrailingPad, centerY)
                level:SetSize(M.metrics.levelWidth, M.metrics.rowHeight)
                level:SetJustifyH("RIGHT")
                level:SetTextColor(M.colors.hint.r, M.colors.hint.g, M.colors.hint.b)
                level:SetText(levelText)
            end

            local name = nextText()
            name:SetPoint("LEFT", frame, "TOPLEFT", M.metrics.padding, centerY)
            name:SetSize(M.nameTextWidth(levelText ~= nil), M.metrics.rowHeight)
            name:SetWordWrap(false)
            local classColor = M.classColor(row.class)
            name:SetTextColor(classColor.r, classColor.g, classColor.b)
            name:SetText(row.display or "")

            local nameHit = nextNameButton()
            nameHit:SetPoint("TOPLEFT", frame, "TOPLEFT", M.metrics.padding, row.y)
            nameHit:SetSize(M.metrics.nameColumnWidth, M.metrics.rowHeight)
            nameHit.__section = section.key
            nameHit.__row = row

            for index, column in ipairs(section.columns) do
                local cell = row.cells[index]
                if cell then
                    if column.kind == "cooldown-list" then
                        drawCooldownCell(section, column, cell, row)
                    elseif cell.state == "complete" then
                        local check = nextTexture()
                        check:SetTexture(M.textures.complete)
                        check:SetVertexColor(M.colors.complete.r, M.colors.complete.g, M.colors.complete.b)
                        check:SetSize(M.metrics.iconSize, M.metrics.iconSize)
                        check:SetPoint("LEFT", frame, "TOPLEFT", M.metrics.padding + column.x,
                            M.rowCenterY(row.y))
                        if cell.difficultyLabel then
                            local label = nextText()
                            label:SetPoint("LEFT", check, "RIGHT", 2, 0)
                            label:SetSize(M.difficultyLabelWidth(column.width), M.metrics.iconSize)
                            label:SetJustifyH("LEFT")
                            label:SetTextColor(M.colors.complete.r, M.colors.complete.g, M.colors.complete.b)
                            label:SetText(cell.difficultyLabel)
                        end
                        if cell.difficulties or cell.activity then
                            local valueButton = nextValueButton()
                            valueButton:SetPoint("CENTER", frame, "TOPLEFT",
                                M.metrics.padding + column.x + column.width / 2, M.rowCenterY(row.y))
                            valueButton:SetSize(column.width, M.metrics.rowHeight)
                            valueButton.__cell = cell
                            valueButton.__section = section.key
                            valueButton.__row = row
                        end
                    elseif cell.state == "items" then
                        for slot, item in ipairs(cell.items) do
                            local icon = nextItemButton()
                            local texture = resolveItemIcon(item)
                            if texture then icon:SetNormalTexture(texture) end
                            icon:SetSize(M.metrics.iconSize, M.metrics.iconSize)
                            icon:SetPoint("LEFT", frame, "TOPLEFT",
                                M.metrics.padding + column.x + (slot - 1) * (M.metrics.iconSize + M.metrics.iconGap),
                                M.rowCenterY(row.y))
                            icon.__item = item
                            icon.__section = section.key
                            icon.__row = row
                            -- Owned legendaries and equipped weapons/trinkets
                            -- (items with a slot) always show a level or "?";
                            -- other cells show a stored level or a stack count.
                            local levelItem = column.id == "legendaryItems" or type(item.slot) == "number"
                            if levelItem then
                                if type(item.itemLevel) == "number" and item.itemLevel > 0
                                    and item.itemLevel < math.huge then
                                    local overlay = itemLevelText(icon)
                                    overlay:Show()
                                    overlay:SetText(tostring(math.floor(item.itemLevel)))
                                else
                                    drawItemLevel(icon, item)
                                end
                            elseif item.itemLevel or (type(item.count) == "number" and item.count > 1) then
                                local overlay = itemLevelText(icon)
                                overlay:Show()
                                overlay:SetText(tostring(math.floor(item.itemLevel or item.count)))
                            end
                        end
                    elseif cell.state == "professions" then
                        local offset = 0
                        for _, profession in ipairs(cell.entries or {}) do
                            local skill = nextText()
                            skill:SetPoint("LEFT", frame, "TOPLEFT", M.metrics.padding + column.x + offset,
                                M.rowCenterY(row.y))
                            skill:SetSize(28, M.metrics.rowHeight)
                            skill:SetJustifyH("RIGHT")
                            skill:SetText(tostring(math.floor(profession.skill or 0)))
                            offset = offset + 28
                            local icon = nextTexture()
                            icon:SetTexture(profession.icon)
                            icon:SetSize(M.metrics.iconSize, M.metrics.iconSize)
                            icon:SetPoint("LEFT", frame, "TOPLEFT", M.metrics.padding + column.x + offset,
                                M.rowCenterY(row.y))
                            offset = offset + M.metrics.iconSize + M.metrics.iconGap
                        end
                    else
                        local text = cellText(cell, column)
                        if text ~= "" then
                            local value = nextText()
                            value:SetPoint("CENTER", frame, "TOPLEFT",
                                M.metrics.padding + column.x + column.width / 2, M.rowCenterY(row.y))
                            value:SetSize(column.width, M.metrics.rowHeight)
                            value:SetJustifyH("CENTER")
                            value:SetTextColor(M.colors.text.r, M.colors.text.g, M.colors.text.b)
                            value:SetText(text)
                        end
                        -- A currency value with a confirmed id gets a hover
                        -- surface so its caps can surface as a tooltip without
                        -- crowding the cell body.
                        if type(cell.currencyId) == "number" or cell.difficulties or cell.activity
                            or type(cell.skillTitle) == "string" then
                            local valueButton = nextValueButton()
                            valueButton:SetPoint("CENTER", frame, "TOPLEFT",
                                M.metrics.padding + column.x + column.width / 2, M.rowCenterY(row.y))
                            valueButton:SetSize(column.width, M.metrics.rowHeight)
                            valueButton.__cell = cell
                            valueButton.__section = section.key
                            valueButton.__row = row
                        end
                    end
                end
            end
        end

        -- Totals only where the column declared one; status and item columns
        -- deliberately show nothing rather than a meaningless sum.
        if section.totalsY and section.totals then
            local label = nextText()
            label:SetPoint("LEFT", frame, "TOPLEFT", M.metrics.padding,
                M.rowCenterY(section.totalsY))
            label:SetSize(M.metrics.nameColumnWidth, M.metrics.totalsRowHeight)
            label:SetTextColor(M.colors.hint.r, M.colors.hint.g, M.colors.hint.b)
            label:SetText(L["合计（当前显示）"])
            for _, column in ipairs(section.columns) do
                local total = section.totals[column.id]
                if type(total) == "number" then
                    local value = nextText()
                    value:SetPoint("CENTER", frame, "TOPLEFT",
                        M.metrics.padding + column.x + column.width / 2, M.rowCenterY(section.totalsY))
                    value:SetSize(column.width, M.metrics.totalsRowHeight)
                    value:SetJustifyH("CENTER")
                    value:SetTextColor(M.colors.text.r, M.colors.text.g, M.colors.text.b)
                    value:SetText(column.kind == "money"
                        and tostring(math.floor(total / 10000)) .. "g"
                        or tostring(total))
                end
            end
        end
    end
end

function M.SetFrame(target)
    drawRevision = drawRevision + 1
    frame = target
end

function M.IsVisible()
    if not frame then return false end
    if type(frame.IsShown) == "function" then return frame:IsShown() == true end
    if type(frame.IsVisible) == "function" then return frame:IsVisible() == true end
    return false
end

-- Rebuilds from the current provider. Safe to call after a settings change,
-- a Shift toggle, a refresh click or a new snapshot.
function M.Refresh()
    local detail = M.GetEquipmentFrame and M.GetEquipmentFrame()
    if detail and detail:IsShown() and equipmentProvider then
        local snapshot = equipmentProvider()
        if snapshot then M.ShowEquipment(snapshot) else M.HideEquipment() end
    end
    if not frame or not provider then return end
    local projection = provider()
    local layout = M.layout(projection)
    if layout then M.Draw(layout) end
end

-- A manually opened view of one already-collected local snapshot. No unit,
-- inventory, inspect, name lookup or cross-character collection occurs here.
local equipmentFrame
function M.equipmentDetails(snapshot)
    snapshot = type(snapshot) == "table" and snapshot or {}
    local names = { L["头部"], L["颈部"], L["肩部"], L["衬衣"], L["胸部"], L["腰部"],
        L["腿部"], L["脚部"], L["腕部"], L["手部"], L["手指"] .. " 1", L["手指"] .. " 2",
        L["饰品"] .. " 1", L["饰品"] .. " 2", L["背部"], L["主手"], L["副手"], L["远程"], L["战袍"] }
    local result = {
        title = string.format(L["%s 的本地装备（装等：%s）"], snapshot.player or "?",
            type(snapshot.itemLevel) == "number" and string.format("%.1f", snapshot.itemLevel) or "?"),
        slots = {},
    }
    local equipment = snapshot.equipment
    if type(equipment) ~= "table" or next(equipment) == nil then
        result.message = L["尚无本地装备快照，请登录该角色后刷新。"]
    end
    for slot = 1, 19 do
        local item = type(equipment) == "table" and equipment[slot] or nil
        local text = L["尚未读取"]
        if type(item) == "table" then
            if item.empty then text = L["空槽"]
            elseif item.link then text = item.link
            elseif item.itemId then text = "item:" .. tostring(item.itemId) end
        end
        result.slots[slot] = { name = names[slot], text = text, item = item }
    end
    return result
end

function M.GetEquipmentFrame() return equipmentFrame end

function M.ShowEquipment(snapshot)
    local detail = M.equipmentDetails(snapshot)
    if not equipmentFrame then
        local w = CreateFrame("Frame", "BGNextOwnEquipmentFrame", UIParent, "BackdropTemplate")
        equipmentFrame = w
        w:SetPoint("CENTER")
        w:SetFrameStrata("DIALOG")
        w:SetClampedToScreen(true)
        w:SetMovable(true)
        w:EnableMouse(true)
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnDragStart", function(self) self:StartMoving() end)
        w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        BG.BGNext.ClientCompat.registerEscClose("BGNextOwnEquipmentFrame")
        w.title = w:CreateFontString(nil, "OVERLAY")
        w.title:SetFont(BIAOGE_TEXT_FONT, 14)
        w.title:SetPoint("TOPLEFT", 12, -12)
        w.title:SetJustifyH("LEFT")
        w.title:SetWordWrap(false)
        w.message = w:CreateFontString(nil, "OVERLAY")
        w.message:SetFont(BIAOGE_TEXT_FONT, 13)
        w.message:SetPoint("TOPLEFT", 12, -45)
        w.message:SetJustifyH("LEFT")
        w.message:SetWordWrap(true)
        w.close = CreateFrame("Button", nil, w)
        w.close:SetNormalFontObject(BG.FontWhite15)
        w.close:SetText(L["关闭"])
        w.close:SetSize(80, 24)
        w.close:SetPoint("TOPRIGHT", -8, -6)
        w.close:SetScript("OnClick", function() w:Hide() end)
        w.slots = {}
        for slot = 1, 19 do
            local bt = CreateFrame("Button", nil, w)
            bt:SetPoint("TOPLEFT", 12, -40 - (slot - 1) * 23)
            bt.label = bt:CreateFontString(nil, "OVERLAY")
            bt.label:SetFont(BIAOGE_TEXT_FONT, 13)
            bt.label:SetPoint("LEFT")
            bt.label:SetJustifyH("LEFT")
            bt.label:SetWordWrap(false)
            bt:SetScript("OnEnter", function(self)
                if not GameTooltip or not self.__item then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if M.showItemTooltip(GameTooltip, self.__item) then GameTooltip:Show() end
            end)
            bt:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            w.slots[slot] = bt
        end
        w:SetScript("OnHide", function()
            equipmentProvider = nil
            for _, bt in ipairs(w.slots) do bt.__item = nil; bt.label:SetText("") end
            w.title:SetText(""); w.message:SetText("")
            if GameTooltip then GameTooltip:Hide() end
        end)
    end
    local w = equipmentFrame
    w:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    w:SetBackdropColor(0, 0, 0, 0.95)
    w:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    local Style = BG.BGNext.UIStyle
    if Style and Style.applyPanel then Style.applyPanel(w, { surface = "window", alphaRole = "window" }) end
    w.title:SetWidth(0)
    w.title:SetText(detail.title)
    local width = math.max(520, w.title:GetStringWidth() + 110)
    for slot, row in ipairs(detail.slots) do
        local bt = w.slots[slot]
        bt.__item = row.item
        bt.label:SetWidth(0)
        bt.label:SetText(row.name .. "  " .. row.text)
        width = math.max(width, bt.label:GetStringWidth() + 24)
        if detail.message then bt:Hide() else bt:Show() end
    end
    width = math.min(width, math.max(260, UIParent:GetWidth() - 32))
    local height = detail.message and 110 or 490
    w:SetSize(width, height)
    w:SetScale(math.min(1, (UIParent:GetHeight() - 32) / height))
    w.title:SetSize(width - 110, 24)
    w.message:SetSize(width - 24, 58)
    w.message:SetText(detail.message or "")
    for _, bt in ipairs(w.slots) do bt:SetSize(width - 24, 23); bt.label:SetSize(width - 24, 23) end
    w:Show()
    return w
end

-- A live theme switch repaints the window ground; redraw the contents too, but
-- only while the overview is open.
local Style = BG.BGNext.UIStyle
if Style and type(Style.onRefresh) == "function" then
    Style.onRefresh(function()
        if M.IsVisible() then M.Refresh() end
    end)
end

BG.BGNext.OwnCharactersUI = M
return M

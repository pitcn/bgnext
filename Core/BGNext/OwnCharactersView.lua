-- BGNext own-character projection.
--
-- Turns stored snapshots plus column settings into a pure table model:
-- characters are rows, catalog descriptors are columns. Loadable with plain
-- Lua 5.1 — it must never call CreateFrame, touch SavedVariables, read item or
-- time APIs, or mutate the snapshots it is given.
--
-- The renderer consumes this projection and nothing else, which is what keeps
-- client differences out of the drawing code.

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local AddonName, ns = ...
local L = ns and ns.L or setmetatable({}, { __index = function(_, key) return tostring(key) end })

local M = {}

-- Geometry constants. These are the calibration surface for in-game screenshot
-- review; the renderer must not invent its own sizes.
M.metrics = {
    rowHeight = 20,
    headerHeight = 22,
    sectionTitleHeight = 24,
    totalsRowHeight = 20,
    iconSize = 19,
    iconGap = 1,
    columnGap = 8,
    sectionControlWidth = 18,
    nameColumnWidth = 156,
    -- The level / item level is its own right-aligned string at the end of the
    -- name column so a long name is truncated instead of hiding it.
    levelWidth = 28,
    levelGap = 4,
    nameTrailingPad = 4,
    sectionGap = 10,
    padding = 8,
    columnWidths = { narrow = 44, normal = 64, wide = 110 },
    -- Profession cooldown list cell: a fixed grid of slots, each a 16px icon,
    -- a 2px gap and a 44px status area (ready check or compact time such as
    -- "3d23h" / "23h59m").
    cooldownSlot = {
        padding = 4,
        icon = 16,
        iconGap = 2,
        status = 44,
        spacing = 6,
        maxSlots = 4,
        crowdedVisible = 3,
    },
}

M.titles = {
    raid = "< 角色团本完成总览 >",
    resource = "< 角色货币总览 >",
}

M.hints = {
    raid = "（团本重置时间：",
    resource = "（鼠标中键固定显示，长按SHIFT显示全服务器角色）",
}

local EQUIPMENT_SLOTS = 19

local function isNonEmptyString(value)
    return type(value) == "string" and value ~= ""
end

-- Returns the first `count` UTF-8 codepoints of a string. Realm names are
-- Chinese on the target clients, so a byte-wise substring would split a
-- character in half.
local function utf8Prefix(text, count)
    if type(text) ~= "string" then return "" end
    local taken, index = 0, 1
    local length = #text
    while index <= length and taken < count do
        local byte = string.byte(text, index)
        local size = 1
        if byte >= 240 then size = 4
        elseif byte >= 224 then size = 3
        elseif byte >= 192 then size = 2 end
        index = index + size
        taken = taken + 1
    end
    return string.sub(text, 1, index - 1)
end

local SHORT_REALM_CODEPOINTS = 2
local MAX_REALM_CODEPOINTS = 24

local function realmLabel(snapshot)
    if isNonEmptyString(snapshot.realmName) then return snapshot.realmName end
    return tostring(snapshot.realmId)
end

-- Picks the shortest realm prefix that is still unique among the colliding
-- realms. Two anniversary realms such as "时光II" and "时光III" share their
-- leading characters, so a fixed-length prefix would render two same-name
-- characters identically.
local function shortRealmPrefixes(realmNames)
    for length = SHORT_REALM_CODEPOINTS, MAX_REALM_CODEPOINTS do
        local prefixes, seen, collision = {}, {}, false
        for _, name in ipairs(realmNames) do
            local prefix = utf8Prefix(name, length)
            if seen[prefix] then collision = true break end
            seen[prefix] = true
            prefixes[name] = prefix
        end
        if not collision then return prefixes end
    end
    local full = {}
    for _, name in ipairs(realmNames) do full[name] = name end
    return full
end

local function isValidSnapshot(snapshot)
    if type(snapshot) ~= "table" then return false end
    if not isNonEmptyString(snapshot.player) then return false end
    if snapshot.realmId == nil then return false end
    return true
end

-- Column visibility: an explicit setting wins, otherwise the catalog default.
-- An unavailable column is dropped regardless, so a field this client cannot
-- read is never rendered.
local function visibleColumns(columns, section, visibility, available, stored)
    local result = {}
    local overrides = (type(visibility) == "table" and type(visibility[section]) == "table")
        and visibility[section] or {}
    for _, column in ipairs(columns or {}) do
        if not available or available(section, column.id) ~= false or (stored and stored(column)) then
            local override = overrides[column.id]
            local shown = override
            if override == nil then
                shown = column.defaultVisible == true
                -- Read-only compatibility: before the cooldown columns were
                -- merged, each cooldown had its own visibility override (its id
                -- is the entry key). A legacy "on" keeps the merged list visible;
                -- nothing is written back and legacy "off" values are ignored.
                local source = type(column.source) == "table" and column.source or nil
                if not shown and source and source.kind == "profession-cooldown-list" then
                    for _, entry in ipairs(type(source.entries) == "table" and source.entries or {}) do
                        if type(entry) == "table" and overrides[entry.key] == true then
                            shown = true
                            break
                        end
                    end
                end
            end
            if shown then result[#result + 1] = column end
        end
    end
    return result
end

-- Approximate rendered width of a heading: wide (CJK) characters and Latin
-- characters are counted separately so the cooldown column never truncates it.
function M.headerTextWidth(text)
    if type(text) ~= "string" then return 0 end
    local width, index, length = 0, 1, #text
    while index <= length do
        local byte = string.byte(text, index)
        local size = 1
        if byte >= 240 then size = 4
        elseif byte >= 224 then size = 3
        elseif byte >= 192 then size = 2 end
        width = width + (size >= 3 and 12 or 7)
        index = index + size
    end
    return width
end

-- slots * 62 + (slots - 1) * 6 + 8, with slots clamped to 1..4.
function M.cooldownSlotsWidth(slots)
    local slot = M.metrics.cooldownSlot
    slots = math.max(1, math.min(slot.maxSlots, tonumber(slots) or 1))
    return slots * (slot.icon + slot.iconGap + slot.status)
        + (slots - 1) * slot.spacing + slot.padding * 2
end

local function columnWidth(column)
    if type(column.width) == "number" then return column.width end
    if column.width == "dynamic-items" then
        local slots = column.slots or EQUIPMENT_SLOTS
        return slots * M.metrics.iconSize
            + math.max(0, slots - 1) * M.metrics.iconGap + 8
    end
    if column.width == "dynamic-cooldowns" then
        return math.max(M.metrics.columnWidths.narrow,
            M.headerTextWidth(L[column.title or ""]), M.cooldownSlotsWidth(column.slots))
    end
    return M.metrics.columnWidths[column.width] or M.metrics.columnWidths.normal
end

local function sectionWidth(columns)
    local width = M.metrics.nameColumnWidth
    for index, column in ipairs(columns) do
        if index > 1 then width = width + M.metrics.columnGap end
        width = width + columnWidth(column)
    end
    return width + M.metrics.sectionControlWidth + M.metrics.padding * 2
end

function M.measureNumber(value)
    return math.max(24, #tostring(value or "") * 8 + 8)
end

local function totalText(column, totals)
    local total = totals and totals[column.id]
    if type(total) ~= "number" then return "" end
    if column.kind == "money" then return tostring(math.floor(total / 10000)) end
    return tostring(total)
end

local function measureColumns(columns, rows, totals)
    local x = M.metrics.nameColumnWidth
    for index, column in ipairs(columns) do
        local widthClass = column.width
        local width
        if widthClass == "dynamic-items" or widthClass == "dynamic-cooldowns" then
            width = math.max(M.metrics.columnWidths.narrow, columnWidth(column))
        elseif column.kind == "number" or column.kind == "money" then
            width = M.metrics.columnWidths.narrow
            for _, row in ipairs(rows or {}) do
                local cell = row.cells and row.cells[index]
                width = math.max(width, M.measureNumber(cell and cell.text or ""))
            end
            width = math.max(width, M.measureNumber(totalText(column, totals)))
        else
            width = columnWidth(column)
        end
        if index > 1 then x = x + M.metrics.columnGap end
        column.widthClass = widthClass
        column.width = width
        column.x = x
        x = x + width
    end
end

-- Retail difficulties order LFR < N < H < M; used to pick the representative
-- difficulty when several lockouts coexist and to keep the adapter and the
-- projection in agreement.
local function difficultyRank(label)
    if label == "M" then return 4 end
    if label == "H" then return 3 end
    if label == "N" then return 2 end
    if label == "LFR" then return 1 end
    return 0
end

-- The difficulty that drives the cell body: the highest carrying any progress,
-- otherwise the highest difficulty, so a fresh lockout still renders.
local function representativeDifficulty(difficulties)
    local best
    for _, entry in ipairs(difficulties or {}) do
        if not best then
            best = entry
        else
            local entryProgress = type(entry.completedParts) == "number" and entry.completedParts > 0
            local bestProgress = type(best.completedParts) == "number" and best.completedParts > 0
            if entryProgress and not bestProgress then
                best = entry
            elseif entryProgress == bestProgress
                and difficultyRank(entry.difficultyLabel) > difficultyRank(best.difficultyLabel) then
                best = entry
            end
        end
    end
    return best
end

-- A weekly raid state is meaningful only until its official reset. Past that
-- it renders blank; it is never demoted into a previous-week record. Each
-- retail difficulty carries its own reset, so an expired difficulty is dropped
-- while the still-active ones keep rendering.
local function activeDifficulties(state, now)
    local source = type(state.difficulties) == "table" and state.difficulties or nil
    if not source or #source == 0 then return nil end
    local active = {}
    for _, entry in ipairs(source) do
        local resetsAt = type(entry.resetsAt) == "number" and entry.resetsAt or nil
        if resetsAt == nil or type(now) ~= "number" or now < resetsAt then
            active[#active + 1] = entry
        end
    end
    if #active == 0 then return nil end
    return active
end

local function raidCell(column, snapshot, now)
    local cell = { columnId = column.id, state = "empty", text = "" }
    local states = type(snapshot.raidStates) == "table" and snapshot.raidStates or nil
    local state = states and states[column.id] or nil
    if type(state) ~= "table" then return cell end

    -- Retail carries a per-difficulty breakdown; the cell body and every hover
    -- line are derived only from the difficulties that have not yet reset.
    if type(state.difficulties) == "table" then
        local difficulties = activeDifficulties(state, now)
        if not difficulties then return cell end
        local representative = representativeDifficulty(difficulties)
        if type(representative.difficultyLabel) == "string" then
            cell.difficultyLabel = representative.difficultyLabel
        end
        cell.difficulties = difficulties
        local resetsAt
        for _, entry in ipairs(difficulties) do
            if type(entry.resetsAt) == "number" and (resetsAt == nil or entry.resetsAt < resetsAt) then
                resetsAt = entry.resetsAt
            end
        end
        if resetsAt then cell.resetsAt = resetsAt end

        local totalParts = type(representative.totalParts) == "number" and representative.totalParts or nil
        local completedParts = type(representative.completedParts) == "number" and representative.completedParts or nil
        local reliable = type(representative.encounters) == "table"
        if completedParts ~= nil and totalParts ~= nil and totalParts > 0 and completedParts >= totalParts then
            if reliable then
                cell.state = "complete"
                cell.text = ""
            else
                cell.state = "progress"
                cell.progress = completedParts
                cell.total = totalParts
                cell.text = string.format("%d/%d", completedParts, totalParts)
            end
        elseif completedParts ~= nil and totalParts ~= nil and totalParts > 1 and completedParts < totalParts then
            cell.state = "progress"
            cell.progress = completedParts
            cell.total = totalParts
            cell.text = string.format("%d/%d", completedParts, totalParts)
        elseif completedParts == nil and totalParts ~= nil and totalParts > 0 then
            -- A degraded difficulty keeps its reliable boss total but has no
            -- killed count, so the numerator renders as unknown rather than a
            -- fabricated 0/N or the farthest-reached encounter index.
            cell.state = "progress"
            cell.total = totalParts
            cell.text = L["未知"] .. "/" .. totalParts
        end
        return cell
    end

    -- Classic and flat-only states: the expiry check runs before any detail is
    -- copied so a reset cell never exposes its previous-week data.
    if type(state.resetsAt) == "number" and type(now) == "number" and now >= state.resetsAt then
        return cell
    end
    if type(state.resetsAt) == "number" then cell.resetsAt = state.resetsAt end
    if type(state.difficultyLabel) == "string" then cell.difficultyLabel = state.difficultyLabel end
    if type(state.totalParts) == "number" and state.totalParts > 1
        and type(state.completedParts) == "number" and state.completedParts < state.totalParts then
        cell.state = "progress"
        cell.progress = state.completedParts
        cell.total = state.totalParts
        cell.text = string.format("%d/%d", state.completedParts, state.totalParts)
        return cell
    end
    if type(state.progress) == "number" and type(state.total) == "number" and state.total > 0
        and state.progress < state.total then
        cell.state = "progress"
        cell.progress = state.progress
        cell.total = state.total
        cell.text = string.format("%d/%d", state.progress, state.total)
        return cell
    end
    if state.completed == true then
        cell.state = "complete"
        cell.text = ""
        return cell
    end
    if type(state.progress) == "number" and type(state.total) == "number" and state.total > 0 then
        cell.state = "complete"
        return cell
    end
    return cell
end

-- Renders the remaining time until a raid reset as a short, human-readable
-- string. Past or missing timestamps yield nil so the caller can fall back to
-- the static hint instead of showing a nonsense countdown.
function M.formatCountdown(now, resetsAt)
    if type(now) ~= "number" or type(resetsAt) ~= "number" then return nil end
    local remaining = resetsAt - now
    if remaining <= 0 then return nil end
    local days = math.floor(remaining / 86400)
    local hours = math.floor((remaining % 86400) / 3600)
    local minutes = math.floor((remaining % 3600) / 60)
    if days > 0 then
        return string.format("%d天%d小时", days, hours)
    end
    if hours > 0 then
        return string.format("%d小时%d分", hours, minutes)
    end
    if minutes > 0 then
        return string.format("%d分", minutes)
    end
    return L["不足1分钟"]
end

-- Compact remaining time for the cooldown list cell, always in ASCII units so
-- days and hours (or hours and minutes) can share the same narrow slot on
-- every locale: 3d23h, 3d, 5h20m, 5h, 20m, <1m. Units are floored and never
-- rounded up. The exact Chinese (or locale) ready time stays in the tooltip.
-- Past or missing timestamps yield nil.
function M.formatCompactCountdown(now, endsAt)
    if type(now) ~= "number" or type(endsAt) ~= "number" then return nil end
    local remaining = endsAt - now
    if remaining <= 0 then return nil end
    local days = math.floor(remaining / 86400)
    local hours = math.floor((remaining % 86400) / 3600)
    local minutes = math.floor((remaining % 3600) / 60)
    if days > 0 then
        if hours > 0 then
            return string.format("%dd%dh", days, hours)
        end
        return string.format("%dd", days)
    end
    if hours > 0 then
        if minutes > 0 then
            return string.format("%dh%dm", hours, minutes)
        end
        return string.format("%dh", hours)
    end
    if minutes > 0 then
        return string.format("%dm", minutes)
    end
    return "<1m"
end

-- Spell lookups used only to prove which profession a stored cooldown belongs
-- to. Every call is protected, and a missing API simply yields no evidence.
local function protectedFirst(fn, ...)
    local ok, first = pcall(fn, ...)
    if ok then return first end
end

function M.liveProfessionEvidence()
    local env = _G or {}
    return {
        texture = function(spellId)
            local texture
            if type(env.GetSpellTexture) == "function" then texture = protectedFirst(env.GetSpellTexture, spellId) end
            local spellApi = env.C_Spell
            if texture == nil and type(spellApi) == "table" and type(spellApi.GetSpellTexture) == "function" then
                texture = protectedFirst(spellApi.GetSpellTexture, spellId)
            end
            return texture
        end,
        name = function(spellId)
            local spellApi = env.C_Spell
            if type(spellApi) == "table" and type(spellApi.GetSpellInfo) == "function" then
                local info = protectedFirst(spellApi.GetSpellInfo, spellId)
                if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then return info.name end
            end
            if type(env.GetSpellInfo) == "function" then
                local name = protectedFirst(env.GetSpellInfo, spellId)
                if type(name) == "string" and name ~= "" then return name end
            end
        end,
    }
end

-- A stored cooldown is shown only when the character's stored professions
-- positively prove they own the profession (skill line, then icon, then name).
-- Anything else, including a missing profession list, is unknown and hidden:
-- an older build may have stored a "ready" record for a recipe never learned.
local function professionOwned(entry, snapshot, evidence)
    -- Talent cooldowns have no profession; the collector stores them only for a
    -- character that learned the spell, so a stored record is the proof.
    if entry.learnedSpellOnly == true then return true end
    local professions = type(snapshot.professions) == "table" and snapshot.professions or nil
    if not professions then return false end
    local ids = type(entry.professionSpellIds) == "table" and entry.professionSpellIds
        or (type(entry.professionSpellId) == "number" and { entry.professionSpellId } or {})
    for _, profession in pairs(professions) do
        if type(profession) == "table" then
            if type(entry.professionSkillLineId) == "number"
                and profession.skillLineId == entry.professionSkillLineId then
                return true
            end
            if profession.icon ~= nil and type(evidence.texture) == "function" then
                for _, id in ipairs(ids) do
                    local ok, texture = pcall(evidence.texture, id)
                    if ok and texture ~= nil and texture == profession.icon then return true end
                end
            end
            if isNonEmptyString(profession.name) and type(evidence.name) == "function" then
                for _, id in ipairs(ids) do
                    local ok, name = pcall(evidence.name, id)
                    if ok and name == profession.name then return true end
                end
            end
        end
    end
    return false
end

-- state, endsAt, compact text, precise text for one stored record; nil when the
-- record says neither ready nor a time.
local function cooldownRecordState(record, now)
    if type(record) ~= "table" then return nil end
    if record.ready == true then return "ready" end
    if type(record.endsAt) ~= "number" then return nil end
    local store = BG.BGNext.OwnCharacters
    local endsAt = record.endsAt
    if store and store.normalizeCooldownEnd and type(now) == "number" then
        endsAt = store.normalizeCooldownEnd(endsAt, now) or now
    end
    local compact = M.formatCompactCountdown(now, endsAt)
    if not compact then return "ready" end
    return "cooldown", endsAt, compact, M.formatCountdown(now, endsAt)
end

local function cooldownListCell(column, snapshot, now, evidence)
    local cell = { columnId = column.id, state = "empty", entries = {}, all = {}, overflow = 0, slots = 0 }
    local records = type(snapshot.professionCooldowns) == "table" and snapshot.professionCooldowns or nil
    local entries = type(column.source) == "table" and column.source.entries or nil
    if not records or type(entries) ~= "table" then return cell end
    for _, entry in ipairs(entries) do
        local record = records[entry.key]
        if type(record) == "table" and professionOwned(entry, snapshot, evidence) then
            local state, endsAt, compact, precise = cooldownRecordState(record, now)
            if state then
                cell.all[#cell.all + 1] = {
                    key = entry.key, title = entry.title, spellId = entry.spellId,
                    iconItemId = entry.iconItemId, note = entry.note,
                    shared = type(entry.spellIds) == "table",
                    state = state, endsAt = endsAt, text = compact, remainingText = precise,
                }
            end
        end
    end
    local slot = M.metrics.cooldownSlot
    local total = #cell.all
    if total == 0 then return cell end
    cell.state = "cooldowns"
    local visible = total > slot.maxSlots and slot.crowdedVisible or total
    for index = 1, visible do cell.entries[index] = cell.all[index] end
    cell.overflow = total - visible
    cell.slots = visible + (cell.overflow > 0 and 1 or 0)
    return cell
end

-- The nearest future reset across the laid-out rows. Weekly locks all reset at
-- the same maintenance, so a single countdown is meaningful; expired states
-- are ignored rather than shown as a negative countdown.
function M.nearestReset(rows, now)
    local nearest
    for _, row in ipairs(rows or {}) do
        for _, cell in ipairs(row.cells or {}) do
            local resetsAt = cell.resetsAt
            if type(resetsAt) == "number" and (type(now) ~= "number" or now < resetsAt) then
                if nearest == nil or resetsAt < nearest then nearest = resetsAt end
            end
        end
    end
    return nearest
end

local RANGED_SLOT = 18
local HUNTER_CLASS = "HUNTER"

local function equipmentCell(column, snapshot)
    local cell = { columnId = column.id, state = "empty", items = {} }
    local equipment = type(snapshot.equipment) == "table" and snapshot.equipment or nil
    if not equipment then return cell end
    local allowed
    if type(column.source) == "table" and type(column.source.slots) == "table" then
        allowed = {}
        for _, slot in ipairs(column.source.slots) do allowed[slot] = true end
    end
    local slots = {}
    for slot in pairs(equipment) do
        if type(slot) == "number" and (not allowed or allowed[slot]) then slots[#slots + 1] = slot end
    end
    table.sort(slots)
    -- A column that lists the ranged/relic slot explicitly (the weapons summary)
    -- shows it for hunters only. Display-only: stored equipment is unchanged,
    -- and a missing/unknown class token hides it as the safe fallback.
    local hideRanged = allowed ~= nil and allowed[RANGED_SLOT] == true
        and snapshot.class ~= HUNTER_CLASS
    for _, slot in ipairs(slots) do
        local item = equipment[slot]
        if type(item) == "table" and not item.empty and not (hideRanged and slot == RANGED_SLOT) then
            cell.items[#cell.items + 1] = {
                slot = slot,
                itemId = item.itemId,
                itemLevel = item.itemLevel,
                quality = item.quality,
                icon = item.icon,
                count = item.count,
                link = item.link,
            }
        end
    end
    if #cell.items > 0 then cell.state = "items" end
    return cell
end

local function trackedItemsCell(column, snapshot)
    local cell = { columnId = column.id, state = "empty", items = {} }
    local items = type(snapshot.items) == "table" and snapshot.items or nil
    local prefix = type(column.source) == "table" and column.source.prefix or nil
    if not items or type(prefix) ~= "string" then return cell end
    for key, count in pairs(items) do
        if type(key) == "string" and type(count) == "number" and count > 0
            and key:sub(1, #prefix) == prefix then
            local itemId = tonumber(key:sub(#prefix + 1))
            if itemId then
                cell.items[#cell.items + 1] = { itemId = itemId, count = count }
            end
        end
    end
    table.sort(cell.items, function(a, b) return a.itemId < b.itemId end)
    if #cell.items > 0 then cell.state = "items" end
    return cell
end

local function resourceCell(column, snapshot, now, context)
    local source = column.source or {}
    if source.kind == "equipment" then
        return equipmentCell(column, snapshot)
    end
    if source.kind == "tracked-items" then
        return trackedItemsCell(column, snapshot)
    end

    local cell = { columnId = column.id, state = "empty", text = "" }

    if source.kind == "rested-xp" then
        local cap, level = context.maxLevel, snapshot.level
        if type(cap) ~= "number" or cap ~= cap or cap <= 0 or cap >= math.huge
            or type(level) ~= "number" or level ~= level or level < 10 or level >= cap then return cell end
        local percent = snapshot.restXpPercent
        if type(percent) ~= "number" or percent ~= percent or percent < 0 or percent >= math.huge then return cell end
        local current = snapshot.realmId == context.currentRealmId and snapshot.player == context.currentPlayer
        -- Forever snapshots cannot establish this character's legacy talent.
        -- The ordinary cap limits projected growth only, never a measurement.
        local observedAt = snapshot.restXpObservedAt
        local estimate = not current and context.family ~= "forever" and percent <= 150
            and type(now) == "number" and now < math.huge and now >= 0
            and type(observedAt) == "number" and observedAt >= 0 and observedAt < math.huge
            and type(snapshot.restXpResting) == "boolean"
        if estimate then
            local rate = snapshot.restXpResting and 5 or 1.25
            percent = math.min(150, percent + math.max(0, now - observedAt) / 28800 * rate)
        end
        cell.state, cell.value, cell.estimated = "value", percent, estimate
        local text = string.format("%.2f", percent):gsub("0+$", ""):gsub("%.$", "") .. "%"
        if current then cell.text = text
        elseif estimate then cell.text = L["约"] .. text
        else cell.text = string.format(L["上次%s"], text) end
        return cell
    end

    if source.kind == "money" then
        if type(snapshot.money) == "number" then
            cell.state = "value"
            cell.value = snapshot.money
            cell.text = tostring(math.floor(snapshot.money / 10000))
        end
        return cell
    end

    if source.kind == "profession-cooldown-list" then
        local evidence = type(context) == "table" and context.professionEvidence or nil
        return cooldownListCell(column, snapshot, now, evidence or M.liveProfessionEvidence())
    end

    if source.kind == "activity" then
        cell.professionDaily = source.detector == "profession-daily"
        cell.weeklyQuest = source.detector == "weekly-quest"
        local key = source.key or column.id
        local activities = type(snapshot.activityStates) == "table" and snapshot.activityStates or nil
        local entry = activities and activities[key] or nil
        if type(entry) ~= "table" then
            if source.detector == "farm-loot" or source.detector == "profession-daily" or cell.weeklyQuest then
                cell.state = "unknown"
                cell.text = "?"
                if source.detector == "farm-loot" then cell.reason = "farm-observation-required" end
                cell.activity = true
            end
            return cell
        end
        cell.observedAt = entry.observedAt
        cell.resetsAt = entry.resetsAt
        cell.reason = entry.reason
        cell.activity = true
        if type(entry.resetsAt) == "number" and type(now) == "number" and now >= entry.resetsAt then
            cell.state = "unknown"
            cell.text = "?"
        elseif entry.status == "completed" then
            cell.state = "complete"
        elseif entry.status == "incomplete" then
            cell.state = "value"
            cell.text = L["未完成"]
        elseif entry.status == "locked" then
            cell.state = "value"
            cell.text = L["未解锁"]
        elseif entry.status == "not-applicable" then
            cell.state = "value"
            cell.text = L["不适用"]
        else
            cell.state = "unknown"
            cell.text = "?"
        end
        return cell
    end

    if source.kind == "currency" then
        local key = source.key or column.id
        local currencies = type(snapshot.currencies) == "table" and snapshot.currencies or nil
        local value = currencies and currencies[key] or nil
        if value == nil then
            local items = type(snapshot.items) == "table" and snapshot.items or nil
            value = items and items[key] or nil
        end
        if type(value) == "table" then
            local quantity = value.quantity
            if type(quantity) == "number" then
                cell.state = "value"
                cell.value = quantity
                cell.text = tostring(quantity)
            end
            if type(value.maxQuantity) == "number" then cell.maxQuantity = value.maxQuantity end
            if type(value.quantityEarnedThisWeek) == "number" then
                cell.quantityEarnedThisWeek = value.quantityEarnedThisWeek
            end
            if type(value.maxWeeklyQuantity) == "number" then
                cell.maxWeeklyQuantity = value.maxWeeklyQuantity
            end
        elseif type(value) == "number" then
            cell.state = "value"
            cell.value = value
            cell.text = tostring(value)
        end
        if type(source.currencyId) == "number" then cell.currencyId = source.currencyId end
        return cell
    end

    if source.kind == "secondary-skill" then
        local skills = type(snapshot.secondarySkills) == "table" and snapshot.secondarySkills or nil
        local entry = skills and skills[source.key] or nil
        local skill = type(entry) == "table" and entry.skill or nil
        if type(skill) == "number" and skill == skill and skill >= 0 and skill <= 1000 then
            skill = math.floor(skill)
            cell.state = "value"
            cell.value = skill
            cell.skill = skill
            cell.skillTitle = column.fullTitle
            cell.text = tostring(skill)
            local maxSkill = entry.maxSkill
            if type(maxSkill) == "number" and maxSkill == maxSkill and maxSkill >= 0 and maxSkill <= 1000 then
                cell.maxSkill = math.floor(maxSkill)
            end
        end
        return cell
    end

    if source.kind == "profession" then
        local professions = type(snapshot.professions) == "table" and snapshot.professions or nil
        local entry = professions and professions[source.index or 1] or nil
        if type(entry) == "table" then
            cell.state = "profession"
            cell.name = entry.name
            cell.skill = entry.skill
            cell.maxSkill = entry.maxSkill
            cell.icon = entry.icon
            cell.cooldownEndsAt = entry.cooldownEndsAt
            if isNonEmptyString(entry.name) then
                cell.text = type(entry.skill) == "number"
                    and string.format("%s %d", entry.name, entry.skill)
                    or entry.name
            end
        end
        return cell
    end

    if source.kind == "profession-summary" then
        local professions = type(snapshot.professions) == "table" and snapshot.professions or nil
        local entries = {}
        for index = 1, 2 do
            local entry = professions and professions[index] or nil
            if type(entry) == "table" and isNonEmptyString(entry.name) then
                entries[#entries + 1] = {
                    name = entry.name,
                    skill = entry.skill,
                    maxSkill = entry.maxSkill,
                    icon = entry.icon,
                }
            end
        end
        if #entries > 0 then
            cell.state = "professions"
            cell.entries = entries
        end
        return cell
    end

    return cell
end

local function levelVisible(snapshot, maxLevel, maxLevelOnly)
    if maxLevelOnly ~= true then return true end
    if type(maxLevel) ~= "number" or maxLevel <= 0 then return true end
    return type(snapshot.level) == "number" and snapshot.level >= maxLevel
end

-- Rows are ordered current realm first, then realm, then character name, so
-- the table does not reshuffle between logins.
local CLASS_ORDER = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5,
    DEATHKNIGHT = 6, SHAMAN = 7, MAGE = 8, WARLOCK = 9, MONK = 10, DRUID = 11,
    DEMONHUNTER = 12, EVOKER = 13 }

local function sortNumber(value)
    if type(value) == "number" and value == value and value > -math.huge and value < math.huge then
        return value
    end
    return -math.huge
end

local function buildRows(snapshots, currentRealmId, showAllRealms, characterOrder, maxLevel, maxLevelOnly, sortMode, hiddenCharacters)
    local rows = {}
    local ranks = {}
    local hiddenByLevel = 0
    local hiddenCount = 0
    for index, identity in ipairs(type(characterOrder) == "table" and characterOrder or {}) do
        if type(identity) == "table" and type(identity.realmId) == "number"
            and isNonEmptyString(identity.player) then
            local key = tostring(identity.realmId) .. "\031" .. identity.player
            if ranks[key] == nil then ranks[key] = index end
        end
    end
    for _, snapshot in ipairs(snapshots or {}) do
        if isValidSnapshot(snapshot) then
            local isCurrentRealm = snapshot.realmId == currentRealmId
            if showAllRealms or isCurrentRealm then
                local realm = type(hiddenCharacters) == "table" and hiddenCharacters[snapshot.realmId] or nil
                if type(realm) == "table" and realm[snapshot.player] == true then
                    hiddenCount = hiddenCount + 1
                elseif levelVisible(snapshot, maxLevel, maxLevelOnly) then
                    rows[#rows + 1] = {
                        snapshot = snapshot,
                        isCurrentRealm = isCurrentRealm,
                        rank = ranks[tostring(snapshot.realmId) .. "\031" .. snapshot.player],
                    }
                else
                    hiddenByLevel = hiddenByLevel + 1
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        local sa, sb = a.snapshot, b.snapshot
        if sortMode == "class" or sortMode == "itemLevel" or sortMode == "level"
            or sortMode == "name" or sortMode == "updatedAt" then
            if sortMode == "class" then
                local ca, cb = CLASS_ORDER[sa.class] or 99, CLASS_ORDER[sb.class] or 99
                if ca ~= cb then return ca < cb end
            end
            local key = sortMode == "class" and "itemLevel" or sortMode
            if key ~= "name" then
                local va, vb = sortNumber(sa[key]), sortNumber(sb[key])
                if va ~= vb then return va > vb end
            end
            if sa.player ~= sb.player then return sa.player < sb.player end
            return tostring(sa.realmId) < tostring(sb.realmId)
        end
        if a.rank and b.rank and a.rank ~= b.rank then return a.rank < b.rank end
        if a.rank ~= nil and b.rank == nil then return true end
        if a.rank == nil and b.rank ~= nil then return false end
        if a.isCurrentRealm ~= b.isCurrentRealm then return a.isCurrentRealm end
        local ra, rb = tostring(a.snapshot.realmId), tostring(b.snapshot.realmId)
        if ra ~= rb then return ra < rb end
        return tostring(a.snapshot.player) < tostring(b.snapshot.player)
    end)
    return rows, hiddenByLevel, hiddenCount
end

-- A short realm prefix appears only where a character name is ambiguous, so
-- two same-name cross-realm characters stay readable as two separate rows.
local function markAmbiguousNames(rows)
    local realmsByName = {}
    for _, row in ipairs(rows) do
        local name = row.snapshot.player
        realmsByName[name] = realmsByName[name] or { order = {}, seen = {} }
        local bucket = realmsByName[name]
        local label = realmLabel(row.snapshot)
        if not bucket.seen[label] then
            bucket.seen[label] = true
            bucket.order[#bucket.order + 1] = label
        end
    end

    local prefixesByName = {}
    for name, bucket in pairs(realmsByName) do
        if #bucket.order > 1 then
            prefixesByName[name] = shortRealmPrefixes(bucket.order)
        end
    end

    for _, row in ipairs(rows) do
        local prefixes = prefixesByName[row.snapshot.player]
        row.ambiguous = prefixes ~= nil
        row.realmPrefix = prefixes and prefixes[realmLabel(row.snapshot)] or ""
    end
end

local function baseRow(entry, family, index)
    local snapshot = entry.snapshot
    local prefix = entry.ambiguous and (entry.realmPrefix or "") or ""
    return {
        key = string.format("%s:%s:%s", tostring(family), tostring(snapshot.realmId), snapshot.player),
        player = snapshot.player,
        realmId = snapshot.realmId,
        realmName = snapshot.realmName,
        prefix = prefix,
        display = prefix ~= "" and (prefix .. "-" .. snapshot.player) or snapshot.player,
        class = snapshot.class,
        faction = snapshot.faction,
        level = snapshot.level,
        itemLevel = snapshot.itemLevel,
        stripe = (index % 2 == 1) and "dark" or "light",
        cells = {},
    }
end

function M.project(input)
    if type(input) ~= "table" then return nil end
    local catalog = input.catalog
    if type(catalog) ~= "table" then return nil end

    if catalog.status ~= "tested-in-game"
        and catalog.status ~= "pending-in-game-verification" then
        local width = 360
        local count = 0
        local raidHeight = M.metrics.sectionTitleHeight + M.metrics.headerHeight
        local resourceHeight = M.metrics.sectionTitleHeight + M.metrics.headerHeight + M.metrics.totalsRowHeight
        return {
            family = input.family,
            verificationStatus = catalog.status or "unverified",
            unsupported = true,
            isEmpty = true,
            characterCount = count,
            showAllRealms = input.showAllRealms == true,
            raid = {
                title = M.titles.raid, hint = M.hints.raid,
                nameHeader = "0个角色（装等）", characterCount = count,
                columns = {}, rows = {}, width = width,
            },
            resource = {
                title = M.titles.resource, hint = M.hints.resource,
                nameHeader = "0个角色（等级）", characterCount = count,
                columns = {}, rows = {}, totals = {}, width = width,
            },
            width = width,
            height = raidHeight + resourceHeight + M.metrics.sectionGap + M.metrics.padding * 2,
        }
    end

    local family = input.family
    local now = input.now
    local available = type(input.available) == "function" and input.available or nil

    local raidColumns = visibleColumns(catalog.raidColumns, "raid", input.visibility, available)
    -- A cooldown column this character cannot read stays visible while a stored
    -- local snapshot already holds that cooldown; nothing new is stored.
    local function hasStoredCooldown(column)
        local source = type(column.source) == "table" and column.source or nil
        if not source or source.kind ~= "profession-cooldown-list" or type(source.entries) ~= "table" then
            return false
        end
        for _, snapshot in pairs(type(input.snapshots) == "table" and input.snapshots or {}) do
            local map = type(snapshot) == "table" and snapshot.professionCooldowns or nil
            if type(map) == "table" then
                for _, entry in ipairs(source.entries) do
                    if type(entry) == "table" and type(map[entry.key]) == "table" then return true end
                end
            end
        end
        return false
    end
    local resourceColumns = visibleColumns(catalog.resourceColumns, "resource", input.visibility, available, hasStoredCooldown)

    local entries, hiddenByLevel, hiddenCount = buildRows(input.snapshots, input.currentRealmId, input.showAllRealms == true,
        input.characterOrder, input.maxLevel, input.maxLevelOnly, input.sortMode, input.hiddenCharacters)
    markAmbiguousNames(entries)

    local raidRows, resourceRows = {}, {}
    local totals = {}
    local iconColumns = {}
    local cooldownColumns = {}

    for index, entry in ipairs(entries) do
        local snapshot = entry.snapshot

        if levelVisible(snapshot, input.maxLevel, input.raidMaxLevelOnly ~= false) then
            local raidRow = baseRow(entry, family, #raidRows + 1)
            for _, column in ipairs(raidColumns) do
                raidRow.cells[#raidRow.cells + 1] = raidCell(column, snapshot, now)
            end
            raidRows[#raidRows + 1] = raidRow
        end

        local resourceRow = baseRow(entry, family, index)
        for position, column in ipairs(resourceColumns) do
            local cell = resourceCell(column, snapshot, now, input)
            resourceRow.cells[#resourceRow.cells + 1] = cell
            if column.total == true and type(cell.value) == "number" then
                totals[column.id] = (totals[column.id] or 0) + cell.value
            end
            if column.width == "dynamic-items" then
                local drawn = #(cell.items or {})
                if drawn > (column.slots or 0) then column.slots = drawn end
                iconColumns[position] = column
            end
            if column.width == "dynamic-cooldowns" then
                local drawn = cell.slots or 0
                if drawn > (column.slots or 0) then column.slots = drawn end
                cooldownColumns[position] = column
            end
        end
        resourceRows[#resourceRows + 1] = resourceRow
    end

    -- A cooldown column is as wide as the busiest row needs, capped at four
    -- slots; with nothing to draw it still reserves one slot.
    for _, column in pairs(cooldownColumns) do
        column.slots = math.max(1, math.min(M.metrics.cooldownSlot.maxSlots, column.slots or 0))
    end

    -- An icon column is only as wide as the icons it actually draws. Empty
    -- weapon/trinket columns reserve their configured slots; other summaries
    -- reserve one icon so the compact original table does not become a wall.
    for _, column in pairs(iconColumns) do
        if (column.slots or 0) <= 0 then
            local configured = type(column.source) == "table" and column.source.slots or nil
            column.slots = type(configured) == "table" and #configured or 1
        end
    end


    measureColumns(raidColumns, raidRows, nil)
    measureColumns(resourceColumns, resourceRows, totals)

    local count = #entries
    local resetCountdown = M.formatCountdown(now, M.nearestReset(raidRows, now))
    -- Both sections share one window, so the window is as wide as the wider
    -- section. Each section also reports its own width so the renderer can
    -- lay out its header and separators without re-deriving them.
    local raidWidth = sectionWidth(raidColumns)
    local resourceWidth = sectionWidth(resourceColumns)
    local width = math.max(raidWidth, resourceWidth)

    local metrics = M.metrics
    local raidCount = #raidRows
    local raidHeight = metrics.sectionTitleHeight + metrics.headerHeight + raidCount * metrics.rowHeight
    if raidCount == 0 then raidHeight = raidHeight + metrics.rowHeight * 2 end
    local resourceHeight = metrics.sectionTitleHeight + metrics.headerHeight
        + count * metrics.rowHeight + metrics.totalsRowHeight
    local height = raidHeight + resourceHeight + metrics.sectionGap + metrics.padding * 2

    return {
        family = family,
        verificationStatus = catalog.status,
        isEmpty = count == 0,
        characterCount = count,
        hiddenByLevelCount = hiddenByLevel,
        hiddenCharacterCount = hiddenCount,
        showAllRealms = input.showAllRealms == true,
        raid = {
            title = M.titles.raid,
            hint = M.hints.raid,
            resetCountdown = resetCountdown,
            nameHeader = string.format("%d个角色（装等）", raidCount),
            characterCount = raidCount,
            isEmpty = raidCount == 0,
            hiddenByLevelCount = count - raidCount,
            columns = raidColumns,
            rows = raidRows,
            width = raidWidth,
        },
        resource = {
            title = M.titles.resource,
            hint = M.hints.resource,
            nameHeader = string.format("%d个角色（等级）", count),
            characterCount = count,
            isEmpty = count == 0,
            columns = resourceColumns,
            rows = resourceRows,
            totals = totals,
            width = resourceWidth,
        },
        width = width,
        height = height,
    }
end

BG.BGNext.OwnCharactersView = M
return M

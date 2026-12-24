-- BGNext own-character snapshots.
--
-- Stores only the last-seen snapshot of a character the user was actually
-- logged into, under BiaoGe.BGNext.ownCharacters[clientFamily][realmId][player].
-- This module is pure data: it never creates frames, reads Blizzard APIs or
-- sends messages, and it never records another player, an account identifier,
-- a score or any historical series.

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local M = {}

-- Only these snapshot fields may reach SavedVariables. Anything else the
-- collector or a corrupted save happens to carry is dropped on write.
local SNAPSHOT_FIELDS = {
    player = "string",
    realmId = "number",
    realmName = "string",
    faction = "string",
    class = "string",
    level = "number",
    itemLevel = "number",
    money = "number",
    updatedAt = "number",
    equipment = "table",
    currencies = "table",
    items = "table",
    raidStates = "table",
    professions = "table",
    professionCooldowns = "table",
    secondarySkills = "table",
    activityStates = "table",
    restXpPercent = "number",
    restXpObservedAt = "number",
    restXpResting = "boolean",
}

local TEXTURE_TYPES = { string = true, number = true }

local EQUIPMENT_FIELDS = {
    itemId = "number", itemLevel = "number", quality = "number",
    icon = TEXTURE_TYPES, count = "number", link = "string", empty = "boolean",
}

local RAID_STATE_FIELDS = {
    completed = "boolean", progress = "number", total = "number",
    completedParts = "number", totalParts = "number",
    difficulty = "number", difficultyLabel = "string", resetsAt = "number",
    difficulties = "table",
}

-- A retail lockout's per-difficulty breakdown. Every difficulty keeps its own
-- killed/total boss counts and its own per-boss list, so Normal/Heroic/Mythic
-- stay isolated.
local DIFFICULTY_STATE_FIELDS = {
    difficulty = "number", difficultyLabel = "string",
    completedParts = "number", totalParts = "number", resetsAt = "number",
}

-- A difficulty's per-boss list is whitelisted down to {name, killed}. A boss must
-- carry both a non-empty localized name and a boolean killed flag; an entry that
-- lacks either is dropped entirely, and texture ids, encounter ids and unknown
-- returns never survive.
local function copyBossEncounters(source)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for index, record in ipairs(source) do
        if type(record) == "table" then
            local name, killed = record.name, record.killed
            if type(name) == "string" and name ~= "" and type(killed) == "boolean" then
                copy[#copy + 1] = { name = name, killed = killed }
            end
        end
    end
    return copy
end

local PROFESSION_FIELDS = {
    name = "string", skill = "number", maxSkill = "number",
    icon = TEXTURE_TYPES, cooldownEndsAt = "number", skillLineId = "number",
}

-- Optional secondary skills (cooking, fishing, first aid): only a skill level
-- and its cap, both finite integers in 0..1000. No name, icon, skill-line id or
-- any other identifier is stored, and unknown keys are dropped.
local SECONDARY_SKILL_KEYS = { cooking = true, fishing = true, firstAid = true }

local function skillNumber(value)
    if type(value) ~= "number" or value ~= value or value < 0 or value > 1000 then return nil end
    return math.floor(value)
end

local function sanitizeSecondarySkills(source)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for key in pairs(SECONDARY_SKILL_KEYS) do
        local record = source[key]
        local skill = type(record) == "table" and skillNumber(record.skill) or nil
        if skill then
            copy[key] = { skill = skill, maxSkill = skillNumber(record.maxSkill) }
        end
    end
    return copy
end

-- A currency may carry optional cap fields; only `quantity` is required so a
-- partial API result still records the real amount. Missing caps stay nil and
-- render without a fabricated maximum.
local CURRENCY_FIELDS = {
    quantity = "number",
    maxQuantity = "number",
    quantityEarnedThisWeek = "number",
    maxWeeklyQuantity = "number",
}

-- A profession cooldown is either ready or has a future reset timestamp.
local PROFESSION_COOLDOWN_FIELDS = {
    ready = "boolean",
    endsAt = "number",
}

local function isKey(value)
    return type(value) == "number" or (type(value) == "string" and value ~= "")
end

local ACTIVITY_STATUSES = {
    completed = true, incomplete = true, unknown = true,
    locked = true, ["not-applicable"] = true,
}

local ACTIVITY_REASONS = {
    ["farm-observation-required"] = true,
    ["no-matching-dungeon"] = true,
    ["unreadable-lfg-reward"] = true,
}

local function sanitizeActivityStates(source)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for key, record in pairs(source) do
        if isKey(key) and type(record) == "table" and ACTIVITY_STATUSES[record.status] then
            local entry = { status = record.status }
            if type(record.observedAt) == "number" then entry.observedAt = record.observedAt end
            if type(record.resetsAt) == "number" then entry.resetsAt = record.resetsAt end
            if ACTIVITY_REASONS[record.reason] then entry.reason = record.reason end
            copy[key] = entry
        end
    end
    return copy
end

local function accepts(expected, value)
    if type(expected) == "table" then return expected[type(value)] == true end
    return type(value) == expected
end

-- Copies only whitelisted fields of a nested record; unknown keys are dropped.
local function copyRecord(source, fields)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for key, expected in pairs(fields) do
        local value = source[key]
        if value ~= nil and accepts(expected, value) then
            copy[key] = value
        end
    end
    return copy
end

-- Maps of key -> whitelisted record.
local function copyRecordMap(source, fields)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for key, record in pairs(source) do
        if isKey(key) then
            local entry = copyRecord(record, fields)
            if entry and next(entry) ~= nil then
                copy[key] = entry
            end
        end
    end
    return copy
end

-- Arrays of whitelisted records, preserving order. Unknown keys and wrong-typed
-- values are dropped, so a corrupted save can never smuggle in extra fields.
local function copyArray(source, fields)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for index, record in ipairs(source) do
        local entry = copyRecord(record, fields)
        if entry and next(entry) ~= nil then
            copy[#copy + 1] = entry
        end
    end
    return copy
end

-- Maps of key -> plain count/amount. Non-numeric values are discarded rather
-- than carried through as opaque data.
local function copyNumberMap(source)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for key, value in pairs(source) do
        if isKey(key) and type(value) == "number" then
            copy[key] = value
        end
    end
    return copy
end

-- Maps of key -> currency amount. A currency is either a plain count (the
-- legacy Titan shape) or a record with an optional cap. A record is kept only
-- when its `quantity` is a number, so an unknown cap or a wrong-typed value can
-- never smuggle in a fabricated maximum.
local function copyCurrencyMap(source)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for key, value in pairs(source) do
        if isKey(key) then
            if type(value) == "number" then
                copy[key] = value
            elseif type(value) == "table" then
                local record = copyRecord(value, CURRENCY_FIELDS)
                if record and type(record.quantity) == "number" then
                    copy[key] = record
                end
            end
        end
    end
    return copy
end

-- Copies a retail difficulty's allowed fields plus its own whitelisted per-boss
-- list. No lockout ID, GUID, raw tuple, boss texture or unknown flag survives.
local function copyDifficulties(source)
    if type(source) ~= "table" then return nil end
    local copy = {}
    for index, record in ipairs(source) do
        local entry = copyRecord(record, DIFFICULTY_STATE_FIELDS)
        if entry and next(entry) ~= nil then
            entry.encounters = copyBossEncounters(record.encounters)
            copy[#copy + 1] = entry
        end
    end
    return copy
end

-- Raid states get a nested whitelist: the flat fields plus a sanitized
-- `difficulties` array. This replaces copyRecordMap so the array is copied
-- deeply rather than carried by reference, and each difficulty's own per-boss
-- list is whitelisted the same way. Per-boss completion is never reconstructed
-- from a kill count.
local function sanitizeRaidStates(source)
    if type(source) ~= "table" then return {} end
    local copy = {}
    for key, record in pairs(source) do
        if isKey(key) then
            local entry = copyRecord(record, RAID_STATE_FIELDS)
            if entry and next(entry) ~= nil then
                entry.difficulties = copyDifficulties(record.difficulties)
                copy[key] = entry
            end
        end
    end
    return copy
end

local function sanitizeEquipment(equipment)
    local clean = copyRecordMap(equipment, EQUIPMENT_FIELDS)
    for slot, item in pairs(clean or {}) do
        if item.empty == true then clean[slot] = { empty = true }
        else item.empty = nil end
    end
    return clean
end

local function sanitize(snapshot)
    if type(snapshot) ~= "table" then return nil end
    if not isKey(snapshot.realmId) then return nil end
    if type(snapshot.player) ~= "string" or snapshot.player == "" then return nil end

    local clean = {}
    for key, expected in pairs(SNAPSHOT_FIELDS) do
        local value = snapshot[key]
        if value ~= nil and accepts(expected, value) then
            clean[key] = value
        end
    end

    clean.equipment = sanitizeEquipment(snapshot.equipment)
    clean.raidStates = sanitizeRaidStates(snapshot.raidStates)
    clean.professions = copyRecordMap(snapshot.professions, PROFESSION_FIELDS)
    clean.currencies = copyCurrencyMap(snapshot.currencies)
    clean.items = copyNumberMap(snapshot.items)
    clean.professionCooldowns = copyRecordMap(snapshot.professionCooldowns, PROFESSION_COOLDOWN_FIELDS)
    clean.secondarySkills = sanitizeSecondarySkills(snapshot.secondarySkills)
    clean.activityStates = sanitizeActivityStates(snapshot.activityStates)
    return clean
end

function M.ensureRoot(root)
    if type(root) ~= "table" then return nil end
    root.ownCharacters = type(root.ownCharacters) == "table" and root.ownCharacters or {}
    return root.ownCharacters
end

local function familyTable(root, clientFamily, create)
    if type(root) ~= "table" or not isKey(clientFamily) then return nil end
    local store = type(root.ownCharacters) == "table" and root.ownCharacters or nil
    if not store then
        if not create then return nil end
        store = M.ensureRoot(root)
    end
    local family = store[clientFamily]
    if type(family) ~= "table" then
        if not create then return nil end
        family = {}
        store[clientFamily] = family
    end
    return family
end

local function realmTable(root, clientFamily, realmId, create)
    local family = familyTable(root, clientFamily, create)
    if not family or not isKey(realmId) then return nil end
    local realm = family[realmId]
    if type(realm) ~= "table" then
        if not create then return nil end
        realm = {}
        family[realmId] = realm
    end
    return realm
end

-- Keep unobserved slots and cached fields of the SAME item. A changed link is
-- a new observation and must not inherit the previous item's icon or level.
local function mergeEquipment(previous, observed)
    local merged = sanitizeEquipment(previous) or {}
    for slot, item in pairs(sanitizeEquipment(observed) or {}) do
        local old = merged[slot]
        if old and type(item.link) == "string" and old.link == item.link then
            for key, value in pairs(item) do old[key] = value end
        else
            merged[slot] = item
        end
    end
    return next(merged) and merged or nil
end

-- Self-heals records stored by older builds from a wrapped client cooldown
-- start (+2^32 ms ~ 49.7 days). No supported profession cooldown exceeds ~7
-- days, so an end more than 20 days ahead is shifted back by one wrap. Returns
-- the corrected end time, or nil when the cooldown has already finished.
M.CLOCK_WRAP_SECONDS = 4294967.296
local WRAPPED_COOLDOWN_THRESHOLD = 20 * 86400
function M.normalizeCooldownEnd(endsAt, now)
    if type(endsAt) ~= "number" or type(now) ~= "number" then return endsAt end
    if endsAt - now > WRAPPED_COOLDOWN_THRESHOLD then
        endsAt = endsAt - M.CLOCK_WRAP_SECONDS
        if endsAt <= now then return nil end
    end
    return endsAt
end

-- Replaces the stored snapshot for one own character. Returns the stored copy,
-- or nil when the input is not a usable own-character snapshot.
function M.upsert(root, clientFamily, snapshot)
    if not isKey(clientFamily) then return nil end
    local clean = sanitize(snapshot)
    if not clean then return nil end
    local realm = realmTable(root, clientFamily, clean.realmId, true)
    if not realm then return nil end
    local previous = realm[clean.player]
    if type(previous) == "table" then
        clean.equipment = mergeEquipment(previous.equipment, clean.equipment)
        -- A global-cooldown sample must not erase a still-running recipe cooldown.
        local incoming = type(snapshot.professionCooldowns) == "table" and snapshot.professionCooldowns or nil
        local old = type(previous.professionCooldowns) == "table" and previous.professionCooldowns or nil
        if incoming and old then
            for key, entry in pairs(incoming) do
                local kept = old[key]
                if type(entry) == "table" and entry.gcd == true and type(kept) == "table"
                    and type(kept.endsAt) == "number" and type(clean.updatedAt) == "number"
                    and kept.endsAt > clean.updatedAt then
                    clean.professionCooldowns = clean.professionCooldowns or {}
                    local keptEnd = M.normalizeCooldownEnd(kept.endsAt, clean.updatedAt)
                    if keptEnd then clean.professionCooldowns[key] = { endsAt = keptEnd } end
                end
            end
        end
    end
    realm[clean.player] = clean
    return clean
end

-- Repair only BGNext's own old short-name keys. Filter keys are identity hints
-- only: no filter rules, other-player data or legacy BiaoGe records are copied.
-- Forever only coalesces equivalent COMPLETE surname identities. A first name
-- cannot prove ownership, even when its cached class matches today's player.
-- Other clients abstain on a second possible owner (including unknown class).
function M.migrateShortNames(root, clientFamily, current, shortName)
    if type(current) ~= "table" then return end
    local realm = realmTable(root, clientFamily, current.realmId, false)
    if not realm then return end
    local filters = type(root.equipmentFilters) == "table" and root.equipmentFilters[current.realmId]
    local candidates = {}
    local function add(name, class)
        if type(name) ~= "string" then return end
        if clientFamily == "forever" then
            local function fullKey(value)
                if type(value) ~= "string" then return nil end
                local key = value:lower():gsub("%-", " ")
                if not key:find(" ", 1, true) then return nil end
                return key
            end
            local key = fullKey(name)
            if name ~= current.player and key and key == fullKey(current.player) then
                candidates[name] = { [current.player] = current.class or false }
            end
            return
        end
        local short = name:match("^([^%s%-]+)[%s%-]")
        if name == current.player then short = shortName or short end
        if not short or short == name then return end
        candidates[short] = candidates[short] or {}
        local known = candidates[short][name]
        candidates[short][name] = class or known or false
    end
    for name, record in pairs(realm) do
        add(name, type(record) == "table" and record.class or nil)
    end
    for name in pairs(type(filters) == "table" and filters or {}) do add(name) end
    add(current.player, current.class)
    for short, names in pairs(candidates) do
        local old = realm[short]
        if type(old) == "table" and old.player == short then
            local target, count = nil, 0
            for name, class in pairs(names) do
                if not old.class or not class or old.class == class then
                    target, count = name, count + 1
                end
            end
            if count == 1 then
                local moved = sanitize(old)
                if moved then
                    moved.player = target
                    local existing = sanitize(realm[target])
                    if type(existing) == "table" then
                        -- Preserve the newer observation, filling only absent
                        -- fields from its alias; equipment stays slot-merged.
                        local newer, older = existing, moved
                        if (moved.updatedAt or 0) > (existing.updatedAt or 0) then newer, older = moved, existing end
                        local combined = {}
                        for key, value in pairs(older) do combined[key] = value end
                        for key, value in pairs(newer) do combined[key] = value end
                        combined.player = target
                        combined.equipment = mergeEquipment(older.equipment, newer.equipment)
                        moved = sanitize(combined)
                    end
                    realm[target], realm[short] = moved, nil
                    local order = type(root.roleOverviewCharacterOrder) == "table"
                        and root.roleOverviewCharacterOrder[clientFamily]
                    for _, entry in ipairs(type(order) == "table" and order or {}) do
                        if type(entry) == "table" and entry.realmId == current.realmId and entry.player == short then
                            entry.player = target
                        end
                    end
                end
            end
        end
    end
end

local SECTION_FIELDS = {
    rested = { "restXpPercent", "restXpObservedAt", "restXpResting" },
    identity = { "realmName", "faction", "class", "level" },
    equipment = { "itemLevel", "equipment" },
    money = { "money" },
    raid = { "raidStates" },
    professions = { "professions" },
    secondarySkills = { "secondarySkills" },
    currencies = { "currencies" },
    items = { "items" },
    professionCooldowns = { "professionCooldowns" },
    activities = { "activityStates" },
    resources = { "currencies", "items", "professionCooldowns" },
}

-- Replaces only the fields belonging to dirty sections while preserving the
-- rest of the last-seen snapshot. The merged value still passes through the
-- same whitelist sanitizer as a full upsert.
function M.mergeSections(root, clientFamily, snapshot, sections)
    if type(snapshot) ~= "table" or type(sections) ~= "table" then return nil end
    if not isKey(snapshot.realmId) or type(snapshot.player) ~= "string" or snapshot.player == "" then return nil end

    local existing = M.get(root, clientFamily, snapshot.realmId, snapshot.player)
    local merged = {}
    for key, value in pairs(type(existing) == "table" and existing or {}) do merged[key] = value end
    merged.player = snapshot.player
    merged.realmId = snapshot.realmId
    merged.updatedAt = snapshot.updatedAt

    for section, fields in pairs(SECTION_FIELDS) do
        if sections[section] == true then
            for _, field in ipairs(fields) do merged[field] = snapshot[field] end
        end
    end
    return M.upsert(root, clientFamily, merged)
end

function M.get(root, clientFamily, realmId, player)
    local realm = realmTable(root, clientFamily, realmId, false)
    if not realm or type(player) ~= "string" then return nil end
    local stored = realm[player]
    return type(stored) == "table" and stored or nil
end

-- Returns snapshots ordered by realm then character so the table renders in a
-- stable order regardless of SavedVariables hash order.
function M.list(root, clientFamily)
    local family = familyTable(root, clientFamily, false)
    local rows = {}
    if not family then return rows end
    for realmId, realm in pairs(family) do
        if type(realm) == "table" then
            for player, snapshot in pairs(realm) do
                if type(snapshot) == "table" and type(player) == "string" then
                    rows[#rows + 1] = snapshot
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        local ra, rb = tostring(a.realmId), tostring(b.realmId)
        if ra ~= rb then return ra < rb end
        return tostring(a.player) < tostring(b.player)
    end)
    return rows
end

local function validIdentity(realmId, player)
    return type(realmId) == "number" and type(player) == "string" and player ~= ""
end

-- Matches the catalog families whose role overview is enabled or pending
-- verification; unverified Wrath/Cataclysm never receive order storage.
local ORDER_FAMILIES = { vanilla = true, forever = true, tbc = true, titan = true, mop = true, retail = true }
local function supportsCharacterOrder(clientFamily)
    return ORDER_FAMILIES[clientFamily] == true
end

local function identityKey(realmId, player)
    return tostring(realmId) .. "\031" .. player
end

-- Manual display preference only. Missing/malformed entries mean visible;
-- reads neither migrate nor infer intent from levels, ranks or old deletions.
function M.isCharacterHidden(root, clientFamily, realmId, player)
    local store = type(root) == "table" and root.roleOverviewHiddenCharacters or nil
    local family = type(store) == "table" and store[clientFamily] or nil
    local realm = type(family) == "table" and family[realmId] or nil
    return type(realm) == "table" and realm[player] == true or false
end

function M.setCharacterVisible(root, clientFamily, realmId, player, visible)
    if not supportsCharacterOrder(clientFamily) or not validIdentity(realmId, player)
        or type(visible) ~= "boolean" or not M.get(root, clientFamily, realmId, player) then return false end
    local store = type(root.roleOverviewHiddenCharacters) == "table" and root.roleOverviewHiddenCharacters or nil
    if visible then
        local family = store and store[clientFamily]
        local realm = type(family) == "table" and family[realmId] or nil
        if type(realm) == "table" then
            realm[player] = nil
            if next(realm) == nil then family[realmId] = nil end
            if next(family) == nil then store[clientFamily] = nil end
        end
    else
        if not store then store = {}; root.roleOverviewHiddenCharacters = store end
        if type(store[clientFamily]) ~= "table" then store[clientFamily] = {} end
        local family = store[clientFamily]
        if type(family[realmId]) ~= "table" then family[realmId] = {} end
        family[realmId][player] = true
    end
    return true
end

-- Supply a validated family-scoped map to the pure view. Stale preferences
-- are never counted as characters or used to discover any additional data.
function M.hiddenCharacters(root, clientFamily)
    local hidden = {}
    for _, snapshot in ipairs(M.list(root, clientFamily)) do
        if M.isCharacterHidden(root, clientFamily, snapshot.realmId, snapshot.player) then
            hidden[snapshot.realmId] = hidden[snapshot.realmId] or {}
            hidden[snapshot.realmId][snapshot.player] = true
        end
    end
    return hidden
end

function M.hiddenCharacterCount(root, clientFamily)
    local count = 0
    for _, realm in pairs(M.hiddenCharacters(root, clientFamily)) do
        for _ in pairs(realm) do count = count + 1 end
    end
    return count
end

function M.showAllCharacters(root, clientFamily)
    local store = type(root) == "table" and root.roleOverviewHiddenCharacters or nil
    if type(store) == "table" and isKey(clientFamily) then store[clientFamily] = nil end
end

-- Rebuilds order from current snapshots on every read. Corrupt, duplicate, and
-- stale saved entries are ignored; unranked current snapshots follow the legacy
-- deterministic list order.
function M.characterOrder(root, clientFamily)
    if not supportsCharacterOrder(clientFamily) then return {} end
    local snapshots = M.list(root, clientFamily)
    local available, ordered, seen = {}, {}, {}
    for _, snapshot in ipairs(snapshots) do
        if validIdentity(snapshot.realmId, snapshot.player) then
            available[identityKey(snapshot.realmId, snapshot.player)] = snapshot
        end
    end
    local storage = type(root) == "table" and root.roleOverviewCharacterOrder or nil
    local saved = type(storage) == "table" and storage[clientFamily] or nil
    if type(saved) == "table" then
        for _, entry in ipairs(saved) do
            local realmId = type(entry) == "table" and entry.realmId or nil
            local player = type(entry) == "table" and entry.player or nil
            local key = validIdentity(realmId, player) and identityKey(realmId, player) or nil
            if key and available[key] and not seen[key] then
                ordered[#ordered + 1] = { realmId = realmId, player = player }
                seen[key] = true
            end
        end
    end
    for _, snapshot in ipairs(snapshots) do
        if validIdentity(snapshot.realmId, snapshot.player) then
            local key = identityKey(snapshot.realmId, snapshot.player)
            if not seen[key] then
                ordered[#ordered + 1] = { realmId = snapshot.realmId, player = snapshot.player }
                seen[key] = true
            end
        end
    end
    return ordered
end

-- Explicit saved ranks only. The provider deliberately uses this rather than
-- the effective order so an absent/reset/corrupt setting retains view defaults.
function M.customCharacterOrder(root, clientFamily)
    if not supportsCharacterOrder(clientFamily) then return {} end
    local available, ordered, seen = {}, {}, {}
    for _, snapshot in ipairs(M.list(root, clientFamily)) do
        if validIdentity(snapshot.realmId, snapshot.player) then available[identityKey(snapshot.realmId, snapshot.player)] = true end
    end
    local storage = type(root) == "table" and root.roleOverviewCharacterOrder or nil
    local saved = type(storage) == "table" and storage[clientFamily] or nil
    for _, entry in ipairs(type(saved) == "table" and saved or {}) do
        local realmId = type(entry) == "table" and entry.realmId or nil
        local player = type(entry) == "table" and entry.player or nil
        local key = validIdentity(realmId, player) and identityKey(realmId, player) or nil
        if key and available[key] and not seen[key] then
            ordered[#ordered + 1] = { realmId = realmId, player = player }; seen[key] = true
        end
    end
    return ordered
end

function M.listOrdered(root, clientFamily)
    local snapshots, byIdentity, ordered = M.list(root, clientFamily), {}, {}
    for _, snapshot in ipairs(snapshots) do
        if validIdentity(snapshot.realmId, snapshot.player) then
            byIdentity[identityKey(snapshot.realmId, snapshot.player)] = snapshot
        end
    end
    for _, identity in ipairs(M.characterOrder(root, clientFamily)) do
        local snapshot = byIdentity[identityKey(identity.realmId, identity.player)]
        if snapshot then ordered[#ordered + 1] = snapshot end
    end
    return ordered
end

function M.moveCharacter(root, clientFamily, realmId, player, delta)
    if not supportsCharacterOrder(clientFamily) then return false end
    if delta ~= -1 and delta ~= 1 then return false end
    if not validIdentity(realmId, player) then return false end
    local order = M.characterOrder(root, clientFamily)
    local target = identityKey(realmId, player)
    local index
    for i, entry in ipairs(order) do
        if identityKey(entry.realmId, entry.player) == target then index = i break end
    end
    if not index or not order[index + delta] then return false end
    order[index], order[index + delta] = order[index + delta], order[index]
    root.roleOverviewCharacterOrder = type(root.roleOverviewCharacterOrder) == "table"
        and root.roleOverviewCharacterOrder or {}
    root.roleOverviewCharacterOrder[clientFamily] = order
    return true
end

function M.resetCharacterOrder(root, clientFamily)
    if type(root) ~= "table" or not isKey(clientFamily) or not supportsCharacterOrder(clientFamily) then return false end
    local storage = type(root.roleOverviewCharacterOrder) == "table" and root.roleOverviewCharacterOrder or nil
    if not storage or storage[clientFamily] == nil then return false end
    storage[clientFamily] = nil
    return true
end

local function difficultyRank(label)
    if label == "M" then return 4 end
    if label == "H" then return 3 end
    if label == "N" then return 2 end
    if label == "LFR" then return 1 end
    return 0
end

-- After pruning expired difficulties, the root flat fields must describe the
-- highest remaining difficulty carrying progress (or the highest difficulty when
-- none has kills yet), never a stale representative that already expired.
local function recomputeRaidState(state, entries)
    local best
    for _, entry in ipairs(entries) do
        if type(entry) == "table" then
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
    end
    if not best then return end
    state.difficulty = best.difficulty
    state.difficultyLabel = best.difficultyLabel
    state.completedParts = best.completedParts
    state.totalParts = best.totalParts
    state.progress = state.completedParts
    state.total = state.totalParts
    -- Completion requires the representative difficulty's reliable per-boss list
    -- to show every boss killed; the aggregate farthest index never proves that.
    if state.totalParts and state.totalParts > 0 and state.completedParts == state.totalParts
        and type(best.encounters) == "table" then
        state.completed = true
    else
        state.completed = nil
    end
end

-- Timed raid and own-activity states are valid only until their official reset. Expired entries are
-- deleted outright; they are never demoted into a previous-week record. A retail
-- state expires per difficulty: only the reset difficulties are pruned, and the
-- whole state is dropped once none of its difficulties remains.
function M.expireRaidStates(root, now)
    if type(now) ~= "number" then return end
    local store = type(root) == "table" and root.ownCharacters or nil
    if type(store) ~= "table" then return end
    for _, family in pairs(store) do
        if type(family) == "table" then
            for _, realm in pairs(family) do
                if type(realm) == "table" then
                    for _, snapshot in pairs(realm) do
                        local states = type(snapshot) == "table" and snapshot.raidStates or nil
                        if type(states) == "table" then
                            for id, state in pairs(states) do
                                if type(state) ~= "table" then
                                    states[id] = nil
                                elseif type(state.difficulties) == "table" then
                                    local kept = {}
                                    local resetsAt
                                    for _, entry in ipairs(state.difficulties) do
                                        local entryReset = type(entry) == "table"
                                            and type(entry.resetsAt) == "number" and entry.resetsAt or nil
                                        if entryReset == nil or now < entryReset then
                                            kept[#kept + 1] = entry
                                            if entryReset and (resetsAt == nil or entryReset < resetsAt) then
                                                resetsAt = entryReset
                                            end
                                        end
                                    end
                                    if #kept == 0 then
                                        states[id] = nil
                                    else
                                        state.difficulties = kept
                                        if resetsAt then state.resetsAt = resetsAt end
                                        recomputeRaidState(state, kept)
                                    end
                                else
                                    local resetsAt = type(state.resetsAt) == "number" and state.resetsAt or nil
                                    if resetsAt and now >= resetsAt then
                                        states[id] = nil
                                    end
                                end
                            end
                        end
                        local activities = type(snapshot) == "table" and snapshot.activityStates or nil
                        if type(activities) == "table" then
                            for id, state in pairs(activities) do
                                local resetsAt = type(state) == "table"
                                    and type(state.resetsAt) == "number" and state.resetsAt or nil
                                if type(state) ~= "table" or (resetsAt and now >= resetsAt) then
                                    activities[id] = nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Deletion requires the full family+realm+name key so that two same-name
-- characters on different realms can never be removed by one action.
function M.delete(root, clientFamily, realmId, player)
    local realm = realmTable(root, clientFamily, realmId, false)
    if not realm or type(player) ~= "string" then return false end
    if realm[player] == nil then return false end
    M.setCharacterVisible(root, clientFamily, realmId, player, true)
    realm[player] = nil
    local storage = type(root.roleOverviewCharacterOrder) == "table" and root.roleOverviewCharacterOrder or nil
    local order = storage and storage[clientFamily] or nil
    if type(order) == "table" then
        local kept = {}
        for _, entry in ipairs(order) do
            if type(entry) == "table" and not (entry.realmId == realmId and entry.player == player) then
                kept[#kept + 1] = entry
            end
        end
        storage[clientFamily] = kept
    end
    if next(realm) == nil then
        local family = familyTable(root, clientFamily, false)
        if family then family[realmId] = nil end
    end
    return true
end

function M.clearFamily(root, clientFamily)
    local store = type(root) == "table" and root.ownCharacters or nil
    if not isKey(clientFamily) then return end
    M.showAllCharacters(root, clientFamily)
    if type(store) == "table" then store[clientFamily] = nil end
    if type(root) == "table" and type(root.roleOverviewCharacterOrder) == "table" then
        root.roleOverviewCharacterOrder[clientFamily] = nil
    end
end

function M.clearAll(root)
    if type(root) ~= "table" then return end
    root.ownCharacters = {}
    root.roleOverviewCharacterOrder = {}
    root.roleOverviewHiddenCharacters = {}
end

BG.BGNext.OwnCharacters = M
return M

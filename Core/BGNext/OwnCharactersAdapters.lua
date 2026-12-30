-- BGNext own-character client adapters.
--
-- Isolates every client-version difference behind a read-only declaration so
-- the projection and renderer stay version-agnostic. This module never stores
-- data, never creates frames and never communicates.
--
-- Capabilities and currency IDs are declared only where they are actually
-- verifiable. A field with no verified reader resolves to nil, which hides its
-- column instead of showing a fabricated value.

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local M = {}

M.families = { "vanilla", "forever", "tbc", "wrath", "titan", "cata", "mop", "retail" }

-- Ordered because BGLite sets several flags at once: the anniversary client
-- sets both IsWLK and IsTitan, and SoD sets both IsVanilla and IsVanilla_Sod.
local FAMILY_ORDER = {
    { flag = "IsForever", family = "forever" },
    { flag = "IsRetail", family = "retail" },
    { flag = "IsMOP", family = "mop" },
    { flag = "IsCTM", family = "cata" },
    { flag = "IsTitan", family = "titan" },
    { flag = "IsWLK", family = "wrath" },
    { flag = "IsTBC", family = "tbc" },
    { flag = "IsVanilla", family = "vanilla" },
}

-- Declared per family. `false` means BGNext must not render that column group
-- on this client, even if a catalog entry exists.
local CAPABILITIES = {
    forever = { hasCurrencyApi = true, hasProfessionApi = true, hasItemLevelApi = true, hasHonorApi = true },
    vanilla = { hasCurrencyApi = false, hasProfessionApi = true, hasItemLevelApi = true, hasHonorApi = true },
    tbc     = { hasCurrencyApi = false, hasProfessionApi = true, hasItemLevelApi = true, hasHonorApi = true },
    wrath   = { hasCurrencyApi = true, hasProfessionApi = true, hasItemLevelApi = true, hasHonorApi = true },
    titan   = { hasCurrencyApi = true, hasProfessionApi = true, hasItemLevelApi = true, hasHonorApi = true },
    cata    = { hasCurrencyApi = true, hasProfessionApi = true, hasItemLevelApi = true, hasHonorApi = true },
    mop     = { hasCurrencyApi = true, hasProfessionApi = true, hasItemLevelApi = true, hasHonorApi = true },
    retail  = { hasCurrencyApi = true, hasProfessionApi = true, hasItemLevelApi = true, hasHonorApi = true },
}

-- Stable BGNext column key -> numeric currency ID, per family.
--
-- Only entries confirmed against versioned Blizzard data or a live client belong here. Keys that are not
-- listed are reported as unverified by isVerifiedColumn() and produce no value,
-- so their column stays hidden. Do not guess IDs to "fill in" a family: an
-- unverified column must render blank, never wrong.
local CURRENCY_IDS = {
    forever = {
        undermineReal = 3469,
        honorPoints = 1792,
        merchantsFavor = 3402,
    },
    vanilla = {},
    tbc = {
        arenaPoints = 1900,
    },
    wrath = {},
    titan = {
        titanEmber = 3403,
        titanShard = 3406,
        jewelcraftingToken = 61,
        cookingToken = 81,
        championSeal = 241,
        stoneKeeper = 161,
        arena = 1900,
        honor = 1901,
    },
    cata = {},
    mop = {
        valor = 396,
        justice = 395,
        roll = 776,
        conquest = 390,
        honor = 1901,
        ironpawToken = 402,
        darkmoonTicket = 515,
        elderCharm = 697,
        lesserCharm = 738,
        moguRune = 752,
        timelessCoin = 777,
    },
    retail = {},
}

-- Stable BGNext column key -> numeric item ID, per family. Like CURRENCY_IDS,
-- only a verified in-game ID belongs here; an unlisted key resolves to nil and
-- its column stays hidden.
local ITEM_IDS = {
    vanilla = {
        atieshFragment = 22726,
    },
    tbc = {
        badgeOfJustice = 29434,
    },
    wrath = {},
    titan = {},
    cata = {},
    mop = {},
    retail = {},
}

-- Public game item IDs used by the Titan legendary summary. Each inner
-- legendary group represents upgrade variants of one item family; only the
-- first owned variant is displayed so upgrades never appear as duplicates.
local TITAN_LEGENDARY_GROUPS = {
    { 255103, 260344, 257606, 260346, 264750, 264779, 264759, 264769,
      264751, 264780, 264760, 264770, 264752, 264781, 264761, 264771,
      264753, 264782, 264762, 264772, 264754, 264783, 264763, 264773,
      264755, 264784, 264764, 264774, 264789, 264785, 264765, 264775,
      264756, 264786, 264766, 264776, 264757, 264787, 264767, 264777,
      264758, 264788, 264768, 264778 },
    { 263264, 17203 },
    { 257605 },
    { 264749, 264936, 264748, 264935, 264746, 264934, 264933, 264745,
      264932, 264744, 264931, 264743, 264930, 264742, 264929, 264741,
      264928, 264731, 264927, 259908, 264926 },
    { 265522, 265521, 265520, 265519, 265518, 265517, 265516, 265515,
      265514, 19019, 19018 },
    { 265570, 265569, 265568, 265567, 265566, 265565, 265564, 265563,
      22632, 265841 },
    { 17142, 269677, 269675, 269672, 269679, 269676, 269680, 269674, 272955 },
    -- 索利达尔，群星之怒: original 34334 plus the Titan P6 variants (269842 is the
    -- 270158 exchange reward in DB_Loot_Titan_P6.lua; 269845-269849 are its
    -- higher item-level variants in the Titan client item table).
    { 269849, 269848, 269847, 269846, 269845, 269842, 34334 },
    -- P6 瓦兰奈尔，远古王者之锤: two Titan families (healer / DPS). IDs read from
    -- ItemSparse of Titan build 3.80.2.71312 via wowdata; highest variant first,
    -- original last. 46017 is the original (spell power) healer mace; 287189 is
    -- the original (agility) DPS mace.
    { 270186, 270185, 270184, 270183, 270182, 46017 },
    { 287188, 287187, 287186, 287185, 287184, 287189 },
    -- P7 战歌回荡，格罗玛什之戒: base 292883 plus four higher item-level variants
    -- (ItemSparse, same Titan build).
    { 292900, 292899, 292898, 292897, 292883 },
    -- P7 魔法旋涡，麦迪文披风: base 292902 plus three higher item-level variants.
    { 292925, 292924, 292917, 292902 },
    -- P7 圣光壁垒，乌瑟尔肩铠: base 292926 plus two higher item-level variants.
    { 292928, 292927, 292926 },
}

local TITAN_UPGRADE_ITEMS = {
    265340, 265524, 267339, 269664, 265335, 265523, 267338, 269667,
    265526, 267335, 269669, 267340, 269665, 269670,
    -- P6 upgrade originals (DB_Loot_Titan_P6.lua)
    270148, 270157, 270156, 270149, 270150, 270158,
    -- P7 legendary upgrade materials (DB_Loot_Titan_P7.lua), 1st..6th upgrade
    270908, 270907, 270906, 270902, 270904, 270903, 270905,
}

local function clone(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    for key, child in pairs(value) do
        copy[clone(key, seen)] = clone(child, seen)
    end
    return copy
end

M.clone = clone

function M.familyFromFlags(flags)
    if type(flags) ~= "table" then return nil end
    -- Season of Discovery intentionally has no own-character overview. Check
    -- this before IsVanilla because BGLite sets both flags on that client.
    if flags.IsVanilla_Sod then return nil end
    for _, entry in ipairs(FAMILY_ORDER) do
        if flags[entry.flag] then return entry.family end
    end
    return nil
end

-- Detects the family from the live BGLite globals. Kept separate from
-- familyFromFlags so tests never need WoW globals.
function M.detect(globals)
    return M.familyFromFlags(globals or BG)
end

function M.isFamily(family)
    return CAPABILITIES[family] ~= nil
end

function M.capabilities(family)
    local caps = CAPABILITIES[family]
    if not caps then return nil end
    return clone(caps)
end

-- Calls an optional Blizzard API. Returns nil when the API is absent on this
-- client, is not callable, or throws because the value is protected.
function M.safeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if not ok then return nil end
    return result
end

-- Calls an optional Blizzard API and returns ok plus every result, or ok=false
-- when the API is absent or throws. Several item/lockout/profession APIs return
-- tuples rather than a single value, so this is kept separate from safeCall().
local function callAll(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

--------------------------------------------------------------------------
-- Current-character readers
--
-- Each reader reads only the logged-in player (or the player's own currencies
-- and saved instances) and returns plain string/number/boolean/table data. A
-- missing or protected API, or a wrong-typed value, degrades to nil rather than
-- throwing or fabricating a value. None of these readers accepts a unit token,
-- a player name, or any parameter that could address another player.
--------------------------------------------------------------------------

function M.readPlayerName(api, family)
    if family == "forever" then
        -- Forever's second UnitName result is a surname, not a realm.
        -- Use both readable parts even if an init/display helper kept only one.
        local ok, first, surname = callAll(api and api.UnitName, "player")
        if ok and type(first) == "string" and type(surname) == "string"
            and not M.isSecretValue(api, first) and not M.isSecretValue(api, surname)
            and first ~= "" and surname ~= "" then
            return first .. " " .. surname, true
        end
    end
    local name = M.safeCall(api and api.GetUnitName, "player", true)
    -- A temporarily unavailable full identity must not fall back to a colliding
    -- short key. UnitName remains only for clients without GetUnitName at all.
    if type(api and api.GetUnitName) ~= "function" then
        name = M.safeCall(api and api.UnitName, "player")
    end
    if type(name) ~= "string" or M.isSecretValue(api, name) or name == "" then return nil end
    if family == "forever" and type(api and api.GetUnitName) == "function"
        and not name:find("[%s%-]") then return nil end
    return name
end

function M.readRealmId(api)
    local id = M.safeCall(api and api.GetRealmID)
    if type(id) ~= "number" then return nil end
    return id
end

function M.readRealmName(api)
    local name = M.safeCall(api and api.GetRealmName)
    if type(name) ~= "string" or name == "" then return nil end
    return name:gsub(" ", ""):gsub("%-", "")
end

-- Reports whether a value is a protected (secret) value on this client.
-- BG.IsSecret (function1.lua) wraps the retail issecretvalue() guard; when it
-- is absent the raw global is the fallback, and otherwise a value is assumed
-- readable. A secret value must never be compared, concatenated or used as a
-- SavedVariables key.
function M.isSecretValue(globals, value)
    local isSecret = type(globals) == "table" and globals.IsSecret or nil
    if type(isSecret) == "function" then
        return isSecret(value) == true
    end
    local raw = type(globals) == "table" and globals.issecretvalue or nil
    if type(raw) == "function" then
        return value ~= nil and raw(value) == true
    end
    return false
end

-- Validates the init-time current-character identity captured by Core/DB/Init.lua
-- (BG.playerName / BG.realmID / BG.realmName). Retail 12.x can keep the live
-- UnitName/GetRealmID calls secret-protected even though these init globals
-- already hold the real logged-in character. Returns nil unless both a readable
-- player name and a numeric realm id are present, so an empty string, a secret
-- value or a wrong-typed value can never become a snapshot key.
function M.validatedIdentity(globals)
    if type(globals) ~= "table" then return nil end

    local name = globals.playerName
    if type(name) ~= "string" or name == "" or M.isSecretValue(globals, name) then
        name = nil
    end

    local realmId = globals.realmID
    if type(realmId) ~= "number" or M.isSecretValue(globals, realmId) then
        realmId = nil
    end

    local realmName = globals.realmName
    if type(realmName) ~= "string" or realmName == "" or M.isSecretValue(globals, realmName) then
        realmName = nil
    end

    if not name or not realmId then return nil end
    return { playerName = name, realmId = realmId, realmName = realmName }
end

function M.readFaction(api)
    local faction = M.safeCall(api and api.UnitFactionGroup, "player")
    if type(faction) ~= "string" or faction == "" then return nil end
    return faction
end

function M.readClass(api)
    local fn = api and api.UnitClass
    if type(fn) ~= "function" then return nil end
    local ok, classFile = pcall(function() return select(2, fn("player")) end)
    if not ok or type(classFile) ~= "string" or classFile == "" then return nil end
    return classFile
end

function M.readLevel(api)
    local level = M.safeCall(api and api.UnitLevel, "player")
    if type(level) ~= "number" then return nil end
    return level
end

function M.readItemLevel(api)
    local fn = api and api.GetAverageItemLevel
    if type(fn) ~= "function" then return nil end
    local ok, overall, equipped = pcall(fn)
    if not ok then return nil end
    local value = type(equipped) == "number" and equipped
        or (type(overall) == "number" and overall or nil)
    return value
end

function M.readMoney(api)
    local money = M.safeCall(api and api.GetMoney)
    if type(money) ~= "number" then return nil end
    return money
end

-- Reads the logged-in character's rested XP amount. The Classic-family client
-- exposes GetXPExhaustion; modern clients use C_PlayerInfo.GetRestExperience.
-- Either way only the amount is recorded, never the level-split maximum, and a
-- missing or protected API degrades to nil instead of a fabricated zero.
function M.readRestExperience(api)
    if type(api) ~= "table" then return nil end
    local xp
    local legacy = api.GetXPExhaustion
    if type(legacy) == "function" then
        xp = M.safeCall(legacy)
    else
        local playerInfo = api.C_PlayerInfo
        local modern = type(playerInfo) == "table" and playerInfo.GetRestExperience or nil
        if type(modern) == "function" then
            local ok, restXp = callAll(modern)
            if ok then xp = restXp end
        end
    end
    if type(xp) ~= "number" then return nil end
    return xp
end

local function finiteNumber(value)
    local secret = type(issecretvalue) == "function" and issecretvalue(value)
    return not secret and type(value) == "number" and value == value
        and value > -math.huge and value < math.huge
end

-- Resolve the current client's cap rather than embedding expansion levels.
function M.readMaxLevel(api)
    if type(api) ~= "table" then return nil end
    for _, key in ipairs({ "GetMaxPlayerLevel", "GetMaxLevelForPlayerExpansion", "GetMaxLevelForLatestExpansion" }) do
        local cap = M.safeCall(api[key])
        if finiteNumber(cap) and cap > 0 then return cap end
    end
    local expansion = M.safeCall(api.GetExpansionLevel)
    if finiteNumber(expansion) and type(api.MAX_PLAYER_LEVEL_TABLE) == "table" then
        local cap = api.MAX_PLAYER_LEVEL_TABLE[expansion]
        if finiteNumber(cap) and cap > 0 then return cap end
    end
    if finiteNumber(api.MAX_PLAYER_LEVEL) and api.MAX_PLAYER_LEVEL > 0 then return api.MAX_PLAYER_LEVEL end
end

function M.readRestedSnapshot(api)
    if type(api) ~= "table" then return nil end
    local reader = api.GetXPExhaustion
    if type(reader) ~= "function" then
        reader = type(api.C_PlayerInfo) == "table" and api.C_PlayerInfo.GetRestExperience
    end
    local ok, xp = callAll(reader)
    -- A successful nil from the exhaustion API means no rested XP. An absent
    -- or throwing API must never be turned into a zero observation.
    if not ok then return nil end
    if type(issecretvalue) == "function" and issecretvalue(xp) then return nil end
    if xp == nil then xp = 0 end
    local maxXp = M.safeCall(api.UnitXPMax, "player")
    if not finiteNumber(xp) or xp < 0 or not finiteNumber(maxXp) or maxXp <= 0 then return nil end
    local percent = xp / maxXp * 100
    if not finiteNumber(percent) then return nil end
    local resting = M.safeCall(api.IsResting)
    if type(issecretvalue) == "function" and issecretvalue(resting) then resting = nil end
    if type(resting) ~= "boolean" then resting = nil end
    return {
        restXpPercent = percent,
        restXpObservedAt = M.readNow(api),
        restXpResting = resting,
    }
end

-- Spell metadata and cooldown values are globally queryable, so neither proves
-- that this character learned the configured recipe. Prefer the modern spell
-- book ownership API, then the Classic-compatible spell-known calls. Missing
-- evidence is deliberately false: an omitted cell is safer than a false ready
-- checkmark on a character that only owns the profession.
function M.isProfessionRecipeKnown(api, spellId, learnedSpellOnly)
    -- Legacy talents may be absent from the spell book but known to IsPlayerSpell.
    -- Only explicit talent entries accept positive evidence from any API.
    if type(api) ~= "table" or type(spellId) ~= "number" then return false end
    local spellBook = api.C_SpellBook
    local modern = type(spellBook) == "table" and spellBook.IsSpellKnown or nil
    if type(modern) == "function" then
        local enum = api.Enum or Enum
        local bank = type(enum) == "table" and type(enum.SpellBookSpellBank) == "table"
            and enum.SpellBookSpellBank.Player or nil
        local ok, known = callAll(modern, spellId, bank)
        if ok and known == true then return true end
        if not learnedSpellOnly then return false end
    end
    for _, name in ipairs({ "IsPlayerSpell", "IsSpellKnown" }) do
        local legacy = api[name]
        if type(legacy) == "function" then
            local ok, known = callAll(legacy, spellId)
            if ok and known == true then return true end
            if not learnedSpellOnly then return false end
        end
    end
    return false
end

-- The client reports a cooldown that began before GetTime()'s origin (for
-- example after a PC reboot) with startTime wrapped by 2^32 milliseconds, so it
-- lands in the future. A genuine cooldown never starts after "now", hence any
-- start > relativeNow is treated as wrapped and shifted back by one wrap.
M.CLOCK_WRAP_SECONDS = 4294967.296
function M.unwrapCooldownStart(start, relativeNow)
    if type(start) ~= "number" or type(relativeNow) ~= "number" then return start end
    if start > relativeNow then return start - M.CLOCK_WRAP_SECONDS end
    return start
end

-- Reads one known profession cooldown for the logged-in character. The modern
-- C_Spell table API is preferred; the legacy GetSpellCooldown form is the
-- fallback. Cooldown starts use the client-relative GetTime clock while this
-- module stores epoch timestamps, so active cooldowns are converted with both
-- clocks. A missing clock, API, ownership proof or wrong-typed result yields
-- nil so the column hides instead of displaying an incorrect state.
function M.readProfessionCooldown(api, spellId, learnedSpellOnly)
    if type(api) ~= "table" or type(spellId) ~= "number" then return nil end
    if not M.isProfessionRecipeKnown(api, spellId, learnedSpellOnly) then return nil end
    local start, duration

    local spellApi = api.C_Spell
    local modern = type(spellApi) == "table" and spellApi.GetSpellCooldown or nil
    if type(modern) == "function" then
        local ok, info = callAll(modern, spellId)
        if ok and type(info) == "table" then
            start = info.startTime
            duration = info.duration
        end
    end

    if type(start) ~= "number" or type(duration) ~= "number" then
        local legacy = api.GetSpellCooldown
        if type(legacy) ~= "function" then return nil end
        local ok, s, d = callAll(legacy, spellId)
        if not ok then return nil end
        start, duration = s, d
    end

    if type(start) ~= "number" or type(duration) ~= "number" then return nil end
    if duration <= 0 then return { ready = true } end
    -- A global-cooldown sample (<= 1.5s) is not a recipe cooldown. The transient
    -- gcd flag lets the store keep an earlier valid cooldown; it is never stored.
    if duration <= 1.5 then return { ready = true, gcd = true } end
    local epochNow = M.readNow(api)
    local relativeNow = M.safeCall(api.GetTime)
    if type(epochNow) ~= "number" or type(relativeNow) ~= "number" then return nil end
    start = M.unwrapCooldownStart(start, relativeNow)
    local remaining = math.max(0, start + duration - relativeNow)
    return { endsAt = epochNow + remaining }
end

-- A shared category needs one learned recipe, not a separate ready indicator
-- for every recipe. Salt Shaker is an owned item, not a learnable recipe.
local function knownCooldownSpell(api, source)
    for _, id in ipairs(source.spellIds or {source.spellId}) do
        if M.isProfessionRecipeKnown(api, id, source.learnedSpellOnly) then return id end
    end
end

local function ownsProfessionItem(api, source)
    -- Higher leatherworking ranks replace the apprentice spell in the spell book.
    local known = false
    for _, id in ipairs(source.professionSpellIds or {source.professionSpellId}) do
        if M.isProfessionRecipeKnown(api, id) then known = true break end
    end
    if not known then return false end
    local items = api.C_Item
    local count = M.safeCall(api.GetItemCount or (type(items) == "table" and items.GetItemCount), source.itemId, true)
    return type(count) == "number" and count > 0
end

local function readProfessionItemCooldown(api, source)
    if not ownsProfessionItem(api, source) then return nil end
    local items = api.C_Item
    local get = type(items) == "table" and items.GetItemCooldown or api.GetItemCooldown
    local ok, start, duration, enabled = callAll(get, source.itemId)
    if not ok or type(start) ~= "number" or type(duration) ~= "number"
        or start < 0 or start >= math.huge or duration < 0 or duration >= math.huge
        or start ~= start or duration ~= duration or (enabled ~= true and enabled ~= 1) then return nil end
    if duration == 0 then return {ready = true} end
    -- Same global-cooldown guard as the spell path: never stored, only lets the
    -- store keep an earlier valid cooldown.
    if duration <= 1.5 then return {ready = true, gcd = true} end
    local epoch, relative = M.readNow(api), M.safeCall(api.GetTime)
    if type(epoch) ~= "number" or type(relative) ~= "number" then return nil end
    start = M.unwrapCooldownStart(start, relative)
    return {endsAt = epoch + math.max(0, start + duration - relative)}
end

-- Resolves a spell ID to a non-empty localized name via the Blizzard spell
-- APIs, or nil when the name cannot be confirmed. A profession cooldown is
-- only offered when its spell resolves, so a bare cooldown API surface alone
-- never surfaces an unresolvable cooldown.
local function resolveSpellName(api, spellId)
    if type(api) ~= "table" or type(spellId) ~= "number" then return nil end

    local spellApi = api.C_Spell
    local modern = type(spellApi) == "table" and spellApi.GetSpellInfo or nil
    if type(modern) == "function" then
        local ok, info = callAll(modern, spellId)
        if ok and type(info) == "table" and type(info.name) == "string"
            and info.name ~= "" then
            return info.name
        end
    end

    local legacy = api.GetSpellInfo
    if type(legacy) == "function" then
        local ok, name = callAll(legacy, spellId)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end

    return nil
end

function M.readNow(api)
    local clock = (api and api.time) or time
    local now = M.safeCall(clock)
    if type(now) ~= "number" then return nil end
    return now
end

local function itemAPI(api, name)
    if type(api) ~= "table" then return nil end
    if type(api[name]) == "function" then return api[name] end
    local modern = api.C_Item
    if name == "GetItemIcon" and type(modern) == "table" and type(modern.GetItemIconByID) == "function" then
        return modern.GetItemIconByID
    end
    return type(modern) == "table" and type(modern[name]) == "function" and modern[name] or nil
end

-- Reads the currently equipped items into a slot-keyed table. Each entry is
-- only the plain data the whitelist allows; nothing else reaches storage.
function M.readEquipment(api)
    local getLink = api and api.GetInventoryItemLink
    if type(getLink) ~= "function" then return nil end
    local getInstant = itemAPI(api, "GetItemInfoInstant")
    local getInfo = itemAPI(api, "GetItemInfo")
    local getIcon = itemAPI(api, "GetItemIcon")

    local slots = {}
    for slot = 1, 19 do
        local readable, link = callAll(getLink, "player", slot)
        if readable and type(link) == "string" and link ~= "" then
            local itemId
            if type(getInstant) == "function" then
                local id = M.safeCall(getInstant, link)
                if type(id) == "number" then itemId = id end
            end

            local itemLevel, quality, icon
            if type(getInfo) == "function" then
                local ok, name, itemLink, itemQuality, itemLvl, _, _, _, _, _, itemTexture =
                    pcall(getInfo, link)
                if ok then
                    quality = type(itemQuality) == "number" and itemQuality or nil
                    itemLevel = type(itemLvl) == "number" and itemLvl or nil
                    if type(itemTexture) == "number" then
                        icon = itemTexture
                    elseif type(itemTexture) == "string" and itemTexture ~= "" then
                        icon = itemTexture
                    end
                end
            end

            if not icon and itemId and type(getIcon) == "function" then
                local iconPath = M.safeCall(getIcon, itemId)
                if type(iconPath) == "number" or (type(iconPath) == "string" and iconPath ~= "") then
                    icon = iconPath
                end
            end

            -- The inventory link is already a valid observation, even before
            -- the item cache (or GetItemInfoInstant on older clients) is ready.
            if link then
                slots[slot] = {
                    itemId = itemId,
                    itemLevel = itemLevel,
                    quality = quality,
                    icon = icon,
                    count = 1,
                    link = link,
                }
            end
        elseif readable and link == nil and type(api.GetInventoryItemID) == "function" then
            -- Two successful inventory reads distinguish unequipped from a
            -- missing link for an existing, uncached item. Errors stay unknown.
            local idReadable, id = callAll(api.GetInventoryItemID, "player", slot)
            if idReadable and id == nil then slots[slot] = { empty = true } end
        end
    end
    if next(slots) == nil then return nil end
    return slots
end

-- Verified retail difficulty IDs from BGLite's BG.diffIDTbl (Core/DB/DB.lua):
-- the modern client reports Raid Finder/Normal/Heroic/Mythic as 17/14/15/16.
-- Any other difficulty ID stays numeric and renders without a letter, so a
-- classic or private-server lockout can never be mislabelled as Mythic.
local DIFFICULTY_LABELS = { [14] = "N", [15] = "H", [16] = "M", [17] = "LFR" }

local function difficultyRank(label)
    if label == "M" then return 4 end
    if label == "H" then return 3 end
    if label == "N" then return 2 end
    if label == "LFR" then return 1 end
    return 0
end

-- A saved-instance boss count is usable only as a whole number of at least one
-- boss, and its kill count must be a whole number inside that total. The two
-- values are validated together as one pair so a missing, protected or
-- wrong-typed progress can never fabricate a "0/N" state.
local function validEncounterPair(numEncounters, encounterProgress)
    if type(numEncounters) ~= "number" or numEncounters < 1
        or math.floor(numEncounters) ~= numEncounters then
        return false
    end
    if type(encounterProgress) ~= "number" or encounterProgress < 0
        or encounterProgress > numEncounters
        or math.floor(encounterProgress) ~= encounterProgress then
        return false
    end
    return true
end

-- Reads the real saved-instance per-boss status. GetSavedInstanceEncounterInfo
-- returns (bossName, fileDataID, isKilled, unknown4) for a locked instance; only
-- the localized name and the boss's own killed flag are kept, never the texture
-- id or the unknown fourth return. The whole list is dropped (nil) when the API
-- is missing or any boss tuple is abnormal, so a missing name or a non-boolean
-- kill flag can never be fabricated into a boss state.
local function readBossEncounters(api, instanceIndex, numEncounters)
    local getEncounter = api and api.GetSavedInstanceEncounterInfo
    if type(getEncounter) ~= "function" or type(instanceIndex) ~= "number"
        or type(numEncounters) ~= "number" or numEncounters < 1 then
        return nil
    end
    local bosses = {}
    for encounterIndex = 1, numEncounters do
        local ok, bossName, _, isKilled = callAll(getEncounter, instanceIndex, encounterIndex)
        if not ok or type(isKilled) ~= "boolean"
            or type(bossName) ~= "string" or bossName == "" then
            return nil
        end
        bosses[#bosses + 1] = { name = bossName, killed = isKilled }
    end
    return bosses
end

-- Reads the saved-instance lockouts for the raids this family renders. Only
-- columns whose zoneId matches a saved instance produce a state; a lockout with
-- no reset time still records progress/completion but not a countdown.
--
-- Retail raids are locked separately per difficulty, so a retail column keeps
-- one cell whose flat fields (difficulty, completedParts, totalParts, completed)
-- describe the highest difficulty carrying progress (M > H > N > LFR), and whose
-- `difficulties` array carries every difficulty's own killed/total boss count and
-- reset timestamp so no two difficulties ever merge or share an expiry. A retail
-- difficulty is published only when its numEncounters and encounterProgress form
-- one valid pair, so a missing, protected or out-of-range progress leaves the
-- difficulty absent instead of a fabricated 0/N. Each retail difficulty also
-- carries its own `encounters` array of {name, killed} records read from the real
-- GetSavedInstanceEncounterInfo API; the whole list fails closed to nil when the
-- API is missing or any boss tuple is abnormal, so per-boss completion is never
-- reconstructed from the aggregate kill count or the encounter-journal ordering.
-- Every other family keeps the first
-- matching lockout per instance, so classic and private-server behaviour is
-- unchanged.
function M.readRaidStates(api, raidColumns, family)
    local getNum = api and api.GetNumSavedInstances
    local getInfo = api and api.GetSavedInstanceInfo
    if type(getNum) ~= "function" or type(getInfo) ~= "function" then return nil end

    local count = M.safeCall(getNum)
    if type(count) ~= "number" or count <= 0 then return nil end

    local byInstance = {}
    for _, column in ipairs(raidColumns or {}) do
        local source = type(column) == "table" and column.source or nil
        local instanceIds = type(source) == "table" and source.instanceIds or nil
        if type(column) == "table" and type(column.id) == "string" and type(instanceIds) == "table" then
            for _, instanceId in ipairs(instanceIds) do
                if type(instanceId) == "number" then
                    byInstance[instanceId] = {
                        columnId = column.id, totalParts = #instanceIds, maxPlayers = source.maxPlayers,
                    }
                end
            end
        end
    end

    local now = (api and api.time) or time
    local nowValue = M.safeCall(now)

    local states = {}
    local seenInstances = {}
    local byDifficulty = {}
    for index = 1, count do
        local ok, name, lockoutId, reset, difficulty, locked, extended, mostSig, isRaid,
            maxPlayers, difficultyName, numEncounters, encounterProgress, _, instanceId = callAll(getInfo, index)
        local mapping = byInstance[instanceId]
        -- Size-restricted new raids require a reliable boss-count pair as well.
        -- Keep legacy columns on their existing path; missing or malformed P6
        -- counts must not become a fabricated complete/zero-progress lock.
        if ok and locked == true and isRaid == true and mapping
            and (mapping.maxPlayers == nil or (maxPlayers == mapping.maxPlayers
                and validEncounterPair(numEncounters, encounterProgress)
                and numEncounters < math.huge)) then
            local label = type(difficulty) == "number" and DIFFICULTY_LABELS[difficulty] or nil
            if family == "retail" and label then
                -- Publish a difficulty only when its boss total and kill count are
                -- one valid pair; otherwise the difficulty is absent, never a
                -- fabricated 0/N.
                if validEncounterPair(numEncounters, encounterProgress) then
                    local rank = difficultyRank(label)
                    local ranked = byDifficulty[mapping.columnId]
                    if not ranked then
                        ranked = {}
                        byDifficulty[mapping.columnId] = ranked
                    end
                    local state = ranked[rank]
                    if not state then
                        local encounters = readBossEncounters(api, index, numEncounters)
                        -- Fail closed: the killed count exists only when the real
                        -- per-boss list was read. Without it the aggregate farthest
                        -- index is never exposed as a killed count, so a degraded
                        -- difficulty keeps its reliable total but a blank numerator.
                        local completedParts
                        local completed
                        if encounters then
                            -- The real per-boss list is authoritative. Progress is
                            -- the number of bosses whose own isKilled flag is true,
                            -- never the farthest-reached encounter index.
                            local killedCount = 0
                            for _, boss in ipairs(encounters) do
                                if boss.killed == true then killedCount = killedCount + 1 end
                            end
                            completedParts = killedCount
                            if killedCount == numEncounters then completed = true end
                        end
                        state = {
                            completedParts = completedParts,
                            totalParts = numEncounters,
                            difficulty = type(difficulty) == "number" and difficulty or nil,
                            difficultyLabel = label,
                            encounters = encounters,
                            -- Only a reliable per-boss list can prove a full clear;
                            -- the aggregate farthest index is never a killed count.
                            completed = completed,
                        }
                        ranked[rank] = state
                    end
                    -- A retail lockout is reported once per difficulty; taking the
                    -- max guards against any duplicate row without over-counting.
                    if numEncounters > state.totalParts then state.totalParts = numEncounters end
                    if type(reset) == "number" and reset >= 0 and type(nowValue) == "number" then
                        local resetsAt = nowValue + reset
                        if state.resetsAt == nil or resetsAt < state.resetsAt then state.resetsAt = resetsAt end
                    end
                end
            elseif not seenInstances[instanceId] then
                seenInstances[instanceId] = true
                local state = states[mapping.columnId] or {
                    progress = 0,
                    total = 0,
                    completedParts = 0,
                    totalParts = mapping.totalParts,
                }
                if type(difficulty) == "number" then state.difficulty = difficulty end
                if type(numEncounters) == "number" and type(encounterProgress) == "number" then
                    state.total = state.total + numEncounters
                    state.progress = state.progress + encounterProgress
                    if numEncounters > 0 and encounterProgress >= numEncounters then
                        state.completedParts = state.completedParts + 1
                    end
                end
                if type(reset) == "number" and reset >= 0 and type(nowValue) == "number" then
                    local resetsAt = nowValue + reset
                    if state.resetsAt == nil or resetsAt < state.resetsAt then state.resetsAt = resetsAt end
                end
                states[mapping.columnId] = state
            end
        end
    end

    -- Collapse each retail column to its representative difficulty while keeping
    -- every difficulty's own count in a sorted `difficulties` array. The
    -- representative is the highest difficulty carrying progress; when none has
    -- any kills yet it falls back to the highest difficulty so a fresh lockout
    -- still renders as 0/N instead of disappearing. The column keeps the nearest
    -- difficulty reset, so each difficulty still expires on its own timestamp.
    for columnId, ranked in pairs(byDifficulty) do
        local difficulties = {}
        local best
        for _, entry in pairs(ranked) do
            difficulties[#difficulties + 1] = entry
            if not best then
                best = entry
            else
                local entryProgress = type(entry.completedParts) == "number" and entry.completedParts > 0
                local bestProgress = type(best.completedParts) == "number" and best.completedParts > 0
                local entryRank = difficultyRank(entry.difficultyLabel)
                local bestRank = difficultyRank(best.difficultyLabel)
                if entryProgress and not bestProgress then
                    best = entry
                elseif entryProgress == bestProgress and entryRank > bestRank then
                    best = entry
                end
            end
        end
        table.sort(difficulties, function(a, b)
            return difficultyRank(a.difficultyLabel) < difficultyRank(b.difficultyLabel)
        end)
        if best then
            local resetsAt
            for _, entry in ipairs(difficulties) do
                if type(entry.resetsAt) == "number" and (resetsAt == nil or entry.resetsAt < resetsAt) then
                    resetsAt = entry.resetsAt
                end
            end
            states[columnId] = {
                difficulty = best.difficulty,
                difficultyLabel = best.difficultyLabel,
                completedParts = best.completedParts,
                totalParts = best.totalParts,
                progress = best.completedParts,
                total = best.totalParts,
                resetsAt = resetsAt,
                difficulties = difficulties,
                completed = best.completed,
            }
        end
    end

    for _, state in pairs(states) do
        -- Retail (per-difficulty) states already carry their representative's
        -- reliable completion above; this flat aggregate is the classic family's
        -- "every mapped instance cleared" check.
        if type(state.difficulties) ~= "table" then
            if state.totalParts > 0 and state.completedParts == state.totalParts then
                state.completed = true
            end
        end
    end
    if next(states) == nil then return nil end
    return states
end

local function professionTexture(api, name)
    local texture = M.safeCall(api and api.GetSpellTexture, name)
    if type(texture) == "number" or (type(texture) == "string" and texture ~= "") then
        return texture
    end
    local spellApi = api and api.C_Spell
    texture = M.safeCall(type(spellApi) == "table" and spellApi.GetSpellTexture or nil, name)
    if type(texture) == "number" or (type(texture) == "string" and texture ~= "") then
        return texture
    end
    local ok, _, _, legacyTexture = callAll(api and api.GetSpellInfo, name)
    if ok and (type(legacyTexture) == "number"
        or (type(legacyTexture) == "string" and legacyTexture ~= "")) then
        return legacyTexture
    end
end

-- Some Classic-family clients expose GetProfessions but return no primary
-- profession indexes. Their own skill-line list still marks primary skills as
-- abandonable, which lets us read the logged-in character without a localized
-- profession-name table or access to another player.
local function readSkillLineProfessions(api)
    local ok, count = callAll(api and api.GetNumSkillLines)
    if not ok or type(count) ~= "number" then return nil end
    local result = {}
    for index = 1, count do
        local infoOk, name, isHeader, _, rank, _, _, maxRank, isAbandonable =
            callAll(api.GetSkillLineInfo, index)
        if infoOk and isHeader ~= true and (isAbandonable == true or isAbandonable == 1)
            and type(name) == "string" and name ~= "" then
            result[#result + 1] = {
                name = name,
                skill = type(rank) == "number" and rank or nil,
                maxSkill = type(maxRank) == "number" and maxRank or nil,
                icon = professionTexture(api, name),
            }
            if #result == 2 then break end
        end
    end
    if #result == 0 then return nil end
    return result
end

-- Reads the two primary professions into an index-keyed table (position 1 and
-- 2 only). Cooking, fishing and first aid are read separately by
-- M.readSecondarySkills() and only shown through their own optional columns.
function M.readProfessions(api)
    local getProfs = api and api.GetProfessions
    local getInfo = api and api.GetProfessionInfo
    local result = {}
    if type(getProfs) == "function" and type(getInfo) == "function" then
        local _, prof1, prof2 = callAll(getProfs)
        local primaryProfessions = { prof1, prof2 }
        for position = 1, 2 do
            local index = primaryProfessions[position]
            if type(index) == "number" then
                local ok, name, texture, rank, maxRank, _, _, skillLineId = callAll(getInfo, index)
                if ok and type(name) == "string" and name ~= "" then
                    result[position] = {
                        name = name,
                        skill = type(rank) == "number" and rank or nil,
                        maxSkill = type(maxRank) == "number" and maxRank or nil,
                        skillLineId = type(skillLineId) == "number" and skillLineId or nil,
                        icon = (type(texture) == "number" or (type(texture) == "string" and texture ~= ""))
                            and texture or nil,
                    }
                end
            end
        end
    end
    if next(result) ~= nil then return result end
    return readSkillLineProfessions(api)
end

-- Spell metadata is global and resolves even when the logged-in character has
-- never learned the corresponding profession. Use Blizzard's stable primary
-- profession skill-line ID to prevent an unowned recipe from appearing ready.
local function hasPrimaryProfession(api, skillLineId)
    if type(skillLineId) ~= "number" then return true end
    if type(api) ~= "table" or type(api.GetProfessions) ~= "function"
        or type(api.GetProfessionInfo) ~= "function" then return false end
    local ok, profession1, profession2 = callAll(api.GetProfessions)
    if not ok then return false end
    local primaryProfessions = { profession1, profession2 }
    for position = 1, 2 do
        local index = primaryProfessions[position]
        if type(index) == "number" then
            local infoOk, _, _, _, _, _, _, currentSkillLineId = callAll(api.GetProfessionInfo, index)
            if infoOk and currentSkillLineId == skillLineId then return true end
        end
    end
    return false
end

-- The primary-profession gate for one cooldown. Entries flagged
-- `displayOnlyProfession` carry their profession id only so the overview can
-- show who owns the cooldown; it never gates collection or readability.
local function cooldownGateSkillLine(source)
    if source.displayOnlyProfession == true then return nil end
    return source.professionSkillLineId
end

local function addCooldownSpec(cooldownSpells, key, source)
    if type(source) ~= "table" or type(key) ~= "string" or type(source.spellId) ~= "number" then return end
    cooldownSpells[key] = {
        spellId = source.spellId,
        learnedSpellOnly = source.learnedSpellOnly == true,
        professionSkillLineId = cooldownGateSkillLine(source),
        spellIds = source.spellIds,
        itemId = source.itemId,
        professionSpellId = source.professionSpellId,
        professionSpellIds = source.professionSpellIds,
    }
end

local function resourceWhitelist(columns)
    local keys, prefixes, cooldownSpells = {}, {}, {}
    for _, column in ipairs(columns or {}) do
        local source = type(column) == "table" and column.source or nil
        if type(source) == "table" then
            if source.kind == "currency" then
                keys[source.key or column.id] = true
            elseif source.kind == "tracked-items" and type(source.prefix) == "string" then
                prefixes[source.prefix] = true
            elseif source.kind == "profession-cooldown" then
                addCooldownSpec(cooldownSpells, source.key or column.id, source)
            elseif source.kind == "profession-cooldown-list" and type(source.entries) == "table" then
                -- A list column expands to its entries; each keeps the key the
                -- old per-cooldown column used, so collected records are unchanged.
                for _, entry in ipairs(source.entries) do
                    addCooldownSpec(cooldownSpells, type(entry) == "table" and entry.key or nil, entry)
                end
            end
        end
    end
    return keys, prefixes, cooldownSpells
end

local function normalizeCurrencyRecord(family, key, record)
    -- The currency API uses zero when a weekly limit is unavailable or not
    -- represented by the client. Zero is not a usable cap and must not be
    -- presented as one.
    if type(record.maxWeeklyQuantity) == "number" and record.maxWeeklyQuantity <= 0 then
        record.maxWeeklyQuantity = nil
    end
    if family ~= "mop" or key ~= "valor" then return record end
    local weekly = record.quantityEarnedThisWeek
    local maximum = record.maxQuantity
    if type(weekly) ~= "number" or type(maximum) ~= "number" or maximum <= 0 then return record end

    -- Some Mists Classic clients report Valor earned in hundredths while the
    -- other fields use whole points. Only correct the value when the raw amount
    -- is impossible against the total cap and the scaled value fits that cap.
    if weekly > maximum and weekly % 100 == 0 and weekly / 100 <= maximum then
        record.quantityEarnedThisWeek = weekly / 100
    end
    return record
end

-- Reads only resources that the current family's explicit catalog declares.
-- A readable API alone is not permission to collect a value: absent and
-- pending columns stay absent from the snapshot as well as the UI.
function M.readResources(api, family, resourceColumns, selection)
    local scoped = type(selection) == "table"
    local wantCurrencies = not scoped or selection.currencies == true
    local wantItems = not scoped or selection.items == true
    local wantCooldowns = not scoped or selection.professionCooldowns == true
    local result = {}
    if wantCurrencies then result.currencies = {} end
    if wantItems then result.items = {} end
    local allowedKeys, allowedPrefixes, allowedCooldowns = resourceWhitelist(resourceColumns)

    local getHonor = api and api.UnitHonor
    if wantCurrencies and allowedKeys.honor and type(getHonor) == "function" then
        local honor = M.safeCall(getHonor, "player")
        if type(honor) == "number" then result.currencies.honor = honor end
    end

    local getRest = api and api.GetXPExhaustion
    local getRestModern = api and api.C_PlayerInfo and api.C_PlayerInfo.GetRestExperience or nil
    if wantCurrencies and allowedKeys.restXp and (type(getRest) == "function" or type(getRestModern) == "function") then
        local restXp = M.readRestExperience(api)
        if type(restXp) == "number" then result.currencies.restXp = restXp end
    end

    local ids = CURRENCY_IDS[family]
    local getCurrency = api and api.GetCurrencyInfo
    if type(getCurrency) ~= "function" and type(api and api.C_CurrencyInfo) == "table" then
        getCurrency = api.C_CurrencyInfo.GetCurrencyInfo
    end
    -- MoP and Retail currencies carry weekly caps; their snapshots record the
    -- cap fields alongside the amount. Legacy families keep a plain count.
    local readCaps = family == "mop" or family == "retail"
    if wantCurrencies and ids and type(getCurrency) == "function" then
        for key, id in pairs(ids) do
            if allowedKeys[key] and type(id) == "number" then
                local ok, first, amount = callAll(getCurrency, id)
                if ok and type(first) == "table" then
                    if readCaps then
                        local record = {}
                        for _, field in ipairs({ "quantity", "maxQuantity", "quantityEarnedThisWeek", "maxWeeklyQuantity" }) do
                            if type(first[field]) == "number" then record[field] = first[field] end
                        end
                        normalizeCurrencyRecord(family, key, record)
                        if type(record.quantity) == "number" then result.currencies[key] = record end
                    else
                        amount = first.quantity
                    end
                end
                if not readCaps and ok and type(amount) == "number" then
                    result.currencies[key] = amount
                end
            end
        end
    end

    local itemIds = ITEM_IDS[family]
    local getCount = api and api.GetItemCount
    if wantItems and itemIds and type(getCount) == "function" then
        for key, itemId in pairs(itemIds) do
            if allowedKeys[key] and type(itemId) == "number" then
                local count = M.safeCall(getCount, itemId, true)
                if type(count) == "number" then
                    result.items[key] = count
                end
            end
        end
    end

    if wantItems and family == "titan" and allowedPrefixes["legendary:"] and type(getCount) == "function" then
        for _, group in ipairs(TITAN_LEGENDARY_GROUPS) do
            for _, itemId in ipairs(group) do
                local count = M.safeCall(getCount, itemId, true)
                if type(count) == "number" and count > 0 then
                    result.items["legendary:" .. tostring(itemId)] = count
                    break
                end
            end
        end
    end
    if wantItems and family == "titan" and allowedPrefixes["upgrade:"] and type(getCount) == "function" then
        for _, itemId in ipairs(TITAN_UPGRADE_ITEMS) do
            local count = M.safeCall(getCount, itemId, true)
            if type(count) == "number" and count > 0 then
                result.items["upgrade:" .. tostring(itemId)] = count
            end
        end
    end

    if wantCooldowns then
        local cooldowns = {}
        for key, spec in pairs(allowedCooldowns) do
            local entry
            if hasPrimaryProfession(api, spec.professionSkillLineId) then
                if spec.itemId then
                    entry = readProfessionItemCooldown(api, spec)
                else
                    entry = M.readProfessionCooldown(api, knownCooldownSpell(api, spec), spec.learnedSpellOnly)
                end
            end
            if type(entry) == "table" and next(entry) ~= nil then
                cooldowns[key] = entry
            end
        end
        if next(cooldowns) ~= nil then result.professionCooldowns = cooldowns end
    end

    if next(result.currencies or {}) == nil and next(result.items or {}) == nil
        and next(result.professionCooldowns or {}) == nil then return nil end
    return result
end

local MOP_FARM_SUBZONES = {
    ["Sunsong Ranch"] = true,
    ["日歌农场"] = true,
    ["日歌農莊"] = true,
}

-- These are the ten ordinary Sunsong crops plus the seven special-plot
-- harvest items. They are stable Blizzard item ids, not copied UI or source.
local MOP_FARM_HARVEST_ITEMS = {
    [74840] = true, [74841] = true, [74842] = true, [74843] = true, [74844] = true,
    [74846] = true, [74847] = true, [74848] = true, [74849] = true, [74850] = true,
    [72092] = true, [72093] = true, [72094] = true, [72096] = true, [72120] = true,
    [72988] = true, [89112] = true,
}

local function globalStringPattern(template)
    if type(template) ~= "string" or template == "" then return nil end
    local stringMarker, numberMarker = string.char(1), string.char(2)
    local pattern = string.gsub(template, "%%s", stringMarker)
    pattern = string.gsub(pattern, "%%d", numberMarker)
    pattern = string.gsub(pattern, "([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    pattern = string.gsub(pattern, stringMarker, "(.+)")
    -- A function replacement is inserted literally by string.gsub, so the
    -- Lua pattern needs one percent sign here (not the doubled form used in a
    -- replacement string).
    pattern = string.gsub(pattern, numberMarker, function() return "(%d+)" end)
    return "^" .. pattern .. "$"
end

local function selfLootLink(api, message)
    for _, key in ipairs({
        "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE",
        "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF",
    }) do
        local pattern = globalStringPattern(api and api[key])
        if pattern then
            local link = string.match(message, pattern)
            if type(link) == "string" then return link end
        end
    end
    return nil
end

-- CHAT_MSG_LOOT contains nearby players' loot as well as the local player's.
-- Accept only Blizzard's localized SELF formats, discard the message
-- immediately, and retain no item, quantity, location or raw chat content.
function M.isFarmHarvestLoot(api, family, message)
    if family ~= "mop" or type(api) ~= "table" or type(message) ~= "string" then return false end
    local subzone = M.safeCall(api.GetSubZoneText)
    if not MOP_FARM_SUBZONES[subzone] then return false end
    local link = selfLootLink(api, message)
    local itemId = type(link) == "string" and tonumber(string.match(link, "|Hitem:(%d+):")) or nil
    return type(itemId) == "number" and MOP_FARM_HARVEST_ITEMS[itemId] == true
end

local function activityColumns(resourceColumns)
    local columns = {}
    for _, column in ipairs(resourceColumns or {}) do
        local source = type(column) == "table" and column.source or nil
        if type(source) == "table" and source.kind == "activity" and type(column.id) == "string" then
            columns[#columns + 1] = column
        end
    end
    return columns
end

local function resetAt(api, cadence, nowValue)
    local seconds
    if cadence == "daily" then
        seconds = M.safeCall(api and api.GetQuestResetTime)
    elseif cadence == "weekly" then
        local dateApi = api and api.C_DateAndTime
        local getWeekly = type(dateApi) == "table" and dateApi.GetSecondsUntilWeeklyReset or nil
        seconds = M.safeCall(getWeekly)
    end
    if type(nowValue) ~= "number" or type(seconds) ~= "number" or seconds < 0 then return nil end
    return nowValue + seconds
end

local function containsToken(name, tokens)
    if type(name) ~= "string" or type(tokens) ~= "table" then return false end
    local folded = string.lower(name)
    for _, token in ipairs(tokens) do
        if type(token) == "string" and token ~= ""
            and string.find(folded, string.lower(token), 1, true) then return true end
    end
    return false
end

local function packResults(...) return { n = select("#", ...), ... } end

-- Optional secondary skills. Blizzard's skill-line ids are language neutral;
-- the spell ids resolve to the client's own localized skill names for the
-- older skill-line list, so no localized name is hard-coded here.
local SECONDARY_SKILLS = {
    { key = "cooking", skillLineId = 185, spellId = 2550 },
    { key = "fishing", skillLineId = 356, spellId = 7620 },
    { key = "firstAid", skillLineId = 129, spellId = 3273 },
}

-- A level or cap becomes a plain integer in 0..1000, or nil when it is not a
-- readable finite number (wrong type, NaN, infinite, negative or protected).
local function skillLevel(api, value)
    if type(value) ~= "number" or M.isSecretValue(api, value) then return nil end
    if value ~= value or value < 0 or value > 1000 then return nil end
    return math.floor(value)
end

local function secondaryEntry(api, rank, maxRank)
    local skill = skillLevel(api, rank)
    if skill == nil then return nil end
    return { skill = skill, maxSkill = skillLevel(api, maxRank) }
end

local function readSecondarySkillsUnsafe(api)
    if type(api) ~= "table" then return nil end
    local found, readable = {}, false

    -- Preferred: every GetProfessions position (secondary skills follow the two
    -- primary ones), matched by skill-line id. Absence is only conclusive for a
    -- full-length tuple whose every index could be read.
    if type(api.GetProfessions) == "function" and type(api.GetProfessionInfo) == "function" then
        local values = packResults(pcall(api.GetProfessions))
        if values[1] == true then
            local complete = values.n >= 6
            for position = 2, values.n do
                local index = values[position]
                if type(index) == "number" then
                    local ok, _, _, rank, maxRank, _, _, skillLineId = callAll(api.GetProfessionInfo, index)
                    if ok then
                        for _, skill in ipairs(SECONDARY_SKILLS) do
                            if skillLineId == skill.skillLineId and found[skill.key] == nil then
                                found[skill.key] = secondaryEntry(api, rank, maxRank)
                                if found[skill.key] == nil then complete = false end
                            end
                        end
                    else
                        complete = false
                    end
                elseif index ~= nil then
                    complete = false
                end
            end
            readable = complete
        end
    end

    -- Fallback / complement: the skill-line list carries no skill-line id on
    -- classic clients, so compare each line's name with the client's own
    -- localized spell name for that skill. Header rows are never matched.
    if type(api.GetNumSkillLines) == "function" and type(api.GetSkillLineInfo) == "function" then
        local wanted, resolvedAll = {}, true
        for _, skill in ipairs(SECONDARY_SKILLS) do
            if found[skill.key] == nil then
                local name = resolveSpellName(api, skill.spellId)
                if name then wanted[name] = skill.key else resolvedAll = false end
            end
        end
        local okCount, count = callAll(api.GetNumSkillLines)
        if okCount and type(count) == "number" and count >= 0 and count <= 1000
            and count == math.floor(count) and next(wanted) ~= nil then
            local complete = resolvedAll
            for index = 1, count do
                local ok, name, header, _, rank, _, _, maxRank = callAll(api.GetSkillLineInfo, index)
                if not ok then
                    complete = false
                elseif header ~= true and header ~= 1 and type(name) == "string"
                    and not M.isSecretValue(api, name) then
                    local key = wanted[name]
                    if key and found[key] == nil then
                        found[key] = secondaryEntry(api, rank, maxRank)
                        if found[key] == nil then complete = false end
                    end
                end
            end
            readable = readable or complete
        end
    end

    if next(found) == nil and not readable then return nil end
    return found
end

-- Reads the logged-in character's cooking, fishing and first aid levels as
-- { cooking = { skill, maxSkill }, ... } containing only learned skills. nil
-- means "could not be read" (missing API, error, protected or malformed
-- values); an empty table means the lists were readable and none is learned.
function M.readSecondarySkills(api)
    local ok, result = pcall(readSecondarySkillsUnsafe, api)
    if ok then return result end
    return nil
end

-- Read all profession positions, including secondary skills. A short tuple
-- cannot prove that an omitted secondary skill is unlearned. Older Titan APIs
-- may expose skills only in the skill list; match Blizzard's localized spell
-- name there, without expanding collapsed headers or using hardcoded names.
local function dailyProfessionKnown(api, source)
    local absent
    if type(api.GetProfessions) == "function" and type(api.GetProfessionInfo) == "function" then
        local values = packResults(pcall(api.GetProfessions))
        local reliable, seen = values[1] == true, false
        if reliable then
            for index = 2, values.n do
                local skillIndex = values[index]
                if type(skillIndex) == "number" then
                    seen = true
                    local ok, _, _, _, _, _, _, skillId = callAll(api.GetProfessionInfo, skillIndex)
                    if ok and skillId == source.professionSkillLineId then return true end
                    if not ok or type(skillId) ~= "number" or not (skillId > 0 and skillId < math.huge)
                        or skillId ~= math.floor(skillId) then reliable = false end
                elseif skillIndex ~= nil then
                    reliable = false
                end
            end
            local complete = values.n >= 7
                or (source.professionSkillLineId == 755 and values.n >= 3)
            if reliable and complete then absent = true end
            if not seen and type(api.GetNumSkillLines) == "function" then absent = nil end
        end
    end
    local name = resolveSpellName(api, source.professionSpellId)
    local count = M.safeCall(api.GetNumSkillLines)
    if name and type(count) == "number" and count >= 0 and count <= 1000
        and count == math.floor(count) and type(api.GetSkillLineInfo) == "function" then
        for index = 1, count do
            local ok, skillName, header = callAll(api.GetSkillLineInfo, index)
            local nonHeader = header == false or header == nil or header == 0
            if ok and nonHeader and skillName == name then return true end
        end
    end
    if absent then return false end
    return nil
end

local function readProfessionDaily(api, source, nowValue)
    local state = { status = "unknown" }
    if type(nowValue) ~= "number" or nowValue < 0 or nowValue >= math.huge
        or nowValue ~= nowValue then return state end
    state.observedAt = nowValue
    local expires = resetAt(api, "daily", nowValue)
    if type(expires) ~= "number" or not (expires > nowValue and expires < math.huge) then return state end
    state.resetsAt = expires
    local known = dailyProfessionKnown(api, source)
    if known == false then state.status = "not-applicable"; return state end
    if known ~= true then return state end
    local ids = source.questIds
    if type(source.questIdsByFaction) == "table" then
        local faction = M.safeCall(api.UnitFactionGroup, "player")
        ids = source.questIdsByFaction[faction]
    end
    if type(ids) ~= "table" or #ids == 0 then return state end
    local questApi = api.C_QuestLog
    local isComplete = type(questApi) == "table" and questApi.IsQuestFlaggedCompleted
        or api.IsQuestFlaggedCompleted
    local reliable = true
    for _, id in ipairs(ids) do
        local completed = M.safeCall(isComplete, id)
        if completed == true then state.status = "completed"; return state end
        if completed ~= false then reliable = false end
    end
    if reliable then state.status = "incomplete" end
    return state
end

local function readWeeklyQuests(api, source, nowValue)
    local state = { status = "unknown" }
    if type(nowValue) ~= "number" or nowValue ~= nowValue or nowValue < 0 or nowValue >= math.huge then return state end
    state.observedAt = nowValue
    local expires = resetAt(api, "weekly", nowValue)
    if type(expires) ~= "number" or not (expires > nowValue and expires < math.huge) then return state end
    state.resetsAt = expires
    local questApi = api.C_QuestLog
    local isComplete = type(questApi) == "table" and questApi.IsQuestFlaggedCompleted or api.IsQuestFlaggedCompleted
    local reliable = type(source.questIds) == "table" and #source.questIds > 0
    for _, id in ipairs(source.questIds or {}) do
        local value = M.safeCall(isComplete, id)
        if value == true then state.status = "completed"; return state end
        if value ~= false then reliable = false end
    end
    if reliable then state.status = "incomplete" end
    return state
end

-- Reads Titan/Forever quest activities and the deliberately small MoP catalog. World-boss completion
-- uses BGLite's official quest ids, and the daily dungeon uses Blizzard's own
-- random-dungeon `doneToday` result. The farm starts unknown and becomes
-- complete only after the runtime observes the current player's localized
-- self-loot line for a known crop at Sunsong Ranch.
function M.readActivityStates(api, family, resourceColumns)
    if (family ~= "mop" and family ~= "titan" and family ~= "forever") or type(api) ~= "table" then return nil end
    local columns = activityColumns(resourceColumns)
    if #columns == 0 then return nil end
    local nowValue = M.safeCall(api.time or api.GetServerTime)
    local states = {}

    for _, column in ipairs(columns) do
        local source = column.source
        local key = source.key or column.id
        if source.detector == "profession-daily" and family == "titan" then
            states[key] = readProfessionDaily(api, source, nowValue)
        elseif source.detector == "weekly-quest" and (family == "titan" or family == "forever") then
            states[key] = readWeeklyQuests(api, source, nowValue)
        elseif source.detector == "farm-loot" then
            states[key] = {
                status = "unknown",
                observedAt = type(nowValue) == "number" and nowValue or nil,
                reason = "farm-observation-required",
            }
        elseif source.detector == "quest-flag" and type(source.questId) == "number" then
            local questApi = api.C_QuestLog
            local isComplete = type(questApi) == "table" and questApi.IsQuestFlaggedCompleted
                or api.IsQuestFlaggedCompleted
            local expires = resetAt(api, source.cadence, nowValue)
            local completed = M.safeCall(isComplete, source.questId)
            if type(completed) == "boolean" and type(expires) == "number" then
                states[key] = {
                    status = completed and "completed" or "incomplete",
                    observedAt = nowValue,
                    resetsAt = expires,
                }
            end
        elseif source.detector == "lfg-daily" then
            local getCount = api.GetNumRandomDungeons
            local getInfo = api.GetLFGRandomDungeonInfo
            local getRewards = api.GetLFGDungeonRewards
            local expires = resetAt(api, source.cadence, nowValue)
            local count = M.safeCall(getCount)
            if type(count) == "number" and count >= 0 and type(getInfo) == "function"
                and type(getRewards) == "function" and type(expires) == "number" then
                local matched, observed, completed = false, false, false
                for index = 1, count do
                    local ok, dungeonId, dungeonName = callAll(getInfo, index)
                    if ok and type(dungeonId) == "number" and containsToken(dungeonName, source.nameTokens) then
                        matched = true
                        local rewardOk, doneToday = callAll(getRewards, dungeonId)
                        if rewardOk and type(doneToday) == "boolean" then
                            observed = true
                            if doneToday then completed = true end
                        end
                    end
                end
                if matched and observed then
                    states[key] = {
                        status = completed and "completed" or "incomplete",
                        observedAt = nowValue,
                        resetsAt = expires,
                    }
                elseif matched then
                    states[key] = {
                        status = "unknown",
                        observedAt = nowValue,
                        resetsAt = expires,
                        reason = "unreadable-lfg-reward",
                    }
                else
                    states[key] = {
                        status = "unknown",
                        observedAt = nowValue,
                        resetsAt = expires,
                        reason = "no-matching-dungeon",
                    }
                end
            end
        end
    end
    if next(states) == nil then return nil end
    return states
end

-- Builds the environment the collector consumes. Every entry is a zero-argument
-- reader so the collector can treat missing APIs and protected values uniformly.
function M.readers(family, api, raidColumns, resourceColumns)
    return {
        playerName = function() return M.readPlayerName(api, family) end,
        realmId = function() return M.readRealmId(api) end,
        realmName = function() return M.readRealmName(api) end,
        faction = function() return M.readFaction(api) end,
        class = function() return M.readClass(api) end,
        level = function() return M.readLevel(api) end,
        itemLevel = function() return M.readItemLevel(api) end,
        money = function() return M.readMoney(api) end,
        now = function() return M.readNow(api) end,
        equipment = function() return M.readEquipment(api) end,
        raidStates = function() return M.readRaidStates(api, raidColumns, family) end,
        professions = function() return M.readProfessions(api) end,
        secondarySkills = function() return M.readSecondarySkills(api) end,
        resources = function(selection) return M.readResources(api, family, resourceColumns, selection) end,
        activities = function() return M.readActivityStates(api, family, resourceColumns) end,
        rested = function() return M.readRestedSnapshot(api) end,
    }
end

function M.currencyId(family, columnId)
    local ids = CURRENCY_IDS[family]
    if not ids or type(columnId) ~= "string" then return nil end
    return ids[columnId]
end

-- A column is verified only when this client family has a confirmed reader for
-- it. Unverified columns must be hidden rather than rendered with a guess.
function M.isVerifiedColumn(family, columnId)
    return M.currencyId(family, columnId) ~= nil
end

-- One cooldown is readable when its recipe (or shaker item) is owned and the
-- client can both report the cooldown and name the spell.
local function canReadCooldownSource(api, source)
    if source.itemId then
        local items = api.C_Item
        return ownsProfessionItem(api, source)
            and type(type(items) == "table" and items.GetItemCooldown or api.GetItemCooldown) == "function"
            and resolveSpellName(api, source.spellId) ~= nil
    end
    local spellId = knownCooldownSpell(api, source)
    return type(source.spellId) == "number"
        and hasPrimaryProfession(api, cooldownGateSkillLine(source))
        and spellId ~= nil
        and (type(api.GetSpellCooldown) == "function"
            or (type(api.C_Spell) == "table" and type(api.C_Spell.GetSpellCooldown) == "function"))
        and resolveSpellName(api, spellId) ~= nil
end

-- Reports whether the current client exposes every API needed to populate one
-- declared column. Catalog presence alone is never treated as runtime support.
function M.canReadColumn(family, api, column)
    if not M.isFamily(family) or type(api) ~= "table" or type(column) ~= "table" then return false end
    local source = column.source or {}
    -- Missing APIs leave blank cells, while the preference remains available.
    if source.kind == "rested-xp" then return true end
    if source.kind == "raid" then
        return source.readable == true and type(source.instanceIds) == "table" and #source.instanceIds > 0
            and type(api.GetNumSavedInstances) == "function"
            and type(api.GetSavedInstanceInfo) == "function"
    end
    if source.kind == "money" then return type(api.GetMoney) == "function" end
    if source.kind == "equipment" then
        return type(api.GetInventoryItemLink) == "function"
            and (itemAPI(api, "GetItemInfoInstant") ~= nil
                or itemAPI(api, "GetItemInfo") ~= nil or itemAPI(api, "GetItemIcon") ~= nil)
    end
    if source.kind == "profession" or source.kind == "profession-summary"
        or source.kind == "secondary-skill" then
        return (type(api.GetProfessions) == "function" and type(api.GetProfessionInfo) == "function")
            or (type(api.GetNumSkillLines) == "function" and type(api.GetSkillLineInfo) == "function")
    end
    if source.kind == "currency" then
        local key = source.key or column.id
        local currencyId = CURRENCY_IDS[family] and CURRENCY_IDS[family][key]
        if type(currencyId) == "number" then
            return type(api.GetCurrencyInfo) == "function"
                or (type(api.C_CurrencyInfo) == "table" and type(api.C_CurrencyInfo.GetCurrencyInfo) == "function")
        end
        if key == "honor" then return type(api.UnitHonor) == "function" end
        if key == "restXp" then
            return type(api.GetXPExhaustion) == "function"
                or (type(api.C_PlayerInfo) == "table" and type(api.C_PlayerInfo.GetRestExperience) == "function")
        end
        local itemId = ITEM_IDS[family] and ITEM_IDS[family][key]
        if type(itemId) == "number" then return type(api.GetItemCount) == "function" end
        return false
    end
    if source.kind == "profession-cooldown" then
        return canReadCooldownSource(api, source)
    end
    if source.kind == "profession-cooldown-list" then
        -- A list is readable as soon as any one entry is.
        for _, entry in ipairs(type(source.entries) == "table" and source.entries or {}) do
            if type(entry) == "table" and canReadCooldownSource(api, entry) then return true end
        end
        return false
    end
    if source.kind == "activity" then
        if source.detector == "weekly-quest" then
            local questApi = api.C_QuestLog
            local isComplete = type(questApi) == "table" and questApi.IsQuestFlaggedCompleted or api.IsQuestFlaggedCompleted
            return (family == "titan" or family == "forever") and type(isComplete) == "function"
        end
        if source.detector == "profession-daily" then
            local questApi = api.C_QuestLog
            local isComplete = type(questApi) == "table" and questApi.IsQuestFlaggedCompleted
                or api.IsQuestFlaggedCompleted
            return family == "titan" and type(isComplete) == "function"
                and type(api.GetQuestResetTime) == "function"
        end
        if family ~= "mop" then return false end
        if source.detector == "farm-loot" then
            local hasSelfLootFormat = type(api.LOOT_ITEM_SELF) == "string"
                or type(api.LOOT_ITEM_SELF_MULTIPLE) == "string"
                or type(api.LOOT_ITEM_PUSHED_SELF) == "string"
                or type(api.LOOT_ITEM_PUSHED_SELF_MULTIPLE) == "string"
            return type(api.GetSubZoneText) == "function"
                and type(api.GetQuestResetTime) == "function" and hasSelfLootFormat
        end
        if source.detector == "quest-flag" then
            local questApi = api.C_QuestLog
            local isComplete = type(questApi) == "table" and questApi.IsQuestFlaggedCompleted
                or api.IsQuestFlaggedCompleted
            local dateApi = api.C_DateAndTime
            return type(source.questId) == "number" and type(isComplete) == "function"
                and type(dateApi) == "table" and type(dateApi.GetSecondsUntilWeeklyReset) == "function"
        end
        if source.detector == "lfg-daily" then
            return type(api.GetNumRandomDungeons) == "function"
                and type(api.GetLFGRandomDungeonInfo) == "function"
                and type(api.GetLFGDungeonRewards) == "function"
                and type(api.GetQuestResetTime) == "function"
        end
        return false
    end
    if source.kind == "tracked-items" then return type(api.GetItemCount) == "function" end
    return false
end

BG.BGNext.OwnCharactersAdapters = M
return M

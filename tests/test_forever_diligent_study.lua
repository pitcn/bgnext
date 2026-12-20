-- 潜心研究 (Legacy talent, spell 1225469, 23h cooldown): shown only for characters
-- that learned it; never a "ready" cell for characters that did not.
return function(T)
    BG = {BGNext = {}}
    local Catalog = dofile('Core/BGNext/OwnCharactersCatalog.lua')
    local Adapters = dofile('Core/BGNext/OwnCharactersAdapters.lua')
    local SPELL = 1225469
    local columns = Catalog.forFamily('forever').resourceColumns
    local list = assert(Catalog.column('forever', 'resource', 'professionCd'))
    local entry
    for _, candidate in ipairs(list.source.entries) do
        if candidate.key == 'diligentStudy' then entry = candidate end
    end
    entry = assert(entry, 'forever lists diligentStudy')
    T.eq(entry.spellId, SPELL)
    T.eq(entry.title, '潜心研究')

    local known = {}
    local api = {time = function() return 10000 end, GetTime = function() return 1000 end,
        IsSpellKnown = function(id) return known[id] == true end,
        C_Spell = {
            GetSpellInfo = function(id) return {name = 'spell' .. id} end,
            GetSpellCooldown = function() return {startTime = 900, duration = 82800} end,
        },
    }
    -- Not learned: spell metadata resolves globally but nothing is collected.
    T.eq(Adapters.readResources(api, 'forever', columns), nil, 'unlearned talent collects nothing')
    local column = {id = 'diligentStudy', source = {kind = 'profession-cooldown', spellId = SPELL}}
    T.eq(Adapters.canReadColumn('forever', api, column), false, 'unlearned talent is unreadable')
    -- Learned: cooldown is collected.
    known = {[SPELL] = true}
    api.C_SpellBook = {IsSpellKnown = function() return false end}
    api.IsPlayerSpell = function(id) return id == SPELL end
    local result = Adapters.readResources(api, 'forever', columns)
    T.eq(result.professionCooldowns.diligentStudy.endsAt, 10000 + 82800 - 100, 'learned talent shows its cooldown')
    api.C_Spell.GetSpellCooldown = function() return {startTime = 0, duration = 0} end
    T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.diligentStudy.ready, true)

    -- A pure spell cooldown change must reach collection without bag/profession events.
    local Collector = dofile("Core/BGNext/OwnCharactersCollector.lua")
    local handler, timers, writes, observed = nil, {}, 0, nil
    local registered = {}
    local frame = {
        RegisterEvent = function(_, event) registered[event] = true end,
        SetScript = function(_, _, fn) handler = fn end,
    }
    api.UnitName = function() return "Local" end
    api.GetRealmID = function() return 1 end
    local env = Adapters.readers("forever", api, {}, columns)
    env.family, env.frame, env.after = "forever", frame, function(_, fn) timers[#timers + 1] = fn end
    Collector.installEvents(env, function(sections)
        writes = writes + 1
        T.eq(sections.professionCooldowns, true, "spell changes refresh only declared cooldowns")
        T.eq(sections.full, nil, "spell burst avoids full character scan")
        observed = Collector.collect(env, sections)
    end)
    api.C_Spell.GetSpellCooldown = function() return {startTime = 900, duration = 82800} end
    for _, event in ipairs({ "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELLS_CHANGED",
        "PLAYER_TALENT_UPDATE", "TRADE_SKILL_LIST_UPDATE", "NEW_RECIPE_LEARNED" }) do
        T.eq(registered[event], true, event .. " has an independent refresh entry")
        for _ = 1, 100 do handler(frame, event) end
    end
    T.eq(#timers, 1, "six hundred spell/recipe events schedule one bounded refresh")
    timers[1]()
    T.eq(writes, 1, "spell/recipe event burst writes once")
    T.eq(observed.professionCooldowns.diligentStudy.endsAt, 92700, "pure spell change updates displayed cooldown snapshot")
    api.C_Spell.GetSpellCooldown = function() return {startTime = 0, duration = 0} end

    -- Ordinary recipes keep the modern API's negative result authoritative.
    T.eq(Adapters.isProfessionRecipeKnown(api, SPELL), false)
    local function talent()
        local r = Adapters.readResources(api, 'forever', columns)
        return r and r.professionCooldowns and r.professionCooldowns.diligentStudy
    end
    local broken = function() error('API unavailable') end
    local unknown = function() return nil end
    for _, probe in ipairs({false, unknown, broken}) do
        api.C_SpellBook.IsSpellKnown = probe
        T.eq(talent().ready, true, 'talent falls through unavailable modern ownership')
    end
    api.C_SpellBook = nil
    api.IsPlayerSpell = broken
    T.eq(talent().ready, true, 'legacy spell-known can prove talent ownership')
    for _, probe in ipairs({false, unknown, broken}) do
        api.IsSpellKnown = probe
        T.eq(talent(), nil, 'no ownership evidence never produces ready')
    end
    api.IsPlayerSpell = function() return true end
    for _, probe in ipairs({false, unknown, broken}) do
        api.C_Spell.GetSpellCooldown = probe
        api.GetSpellCooldown = probe
        T.eq(talent(), nil, 'unavailable cooldown hides talent safely')
    end
    -- Epoch end remains stable after a simulated relog resets the relative clock.
    api.GetSpellCooldown = function() return 900, 82800 end
    T.eq(talent().endsAt, 92700, 'legacy 23h cooldown')
    api.time = function() return 11000 end
    api.GetTime = function() return 100 end
    api.C_Spell.GetSpellCooldown = function() return {startTime = -1000, duration = 82800} end
    T.eq(talent().endsAt, 92700, 'relog preserves epoch end')

    -- View: a stored record shows without any profession; no record shows nothing.
    BG = {BGNext = {}}
    local View = dofile('Core/BGNext/OwnCharactersView.lua')
    local function cell(records)
        local view = View.project({family = 'forever', catalog = Catalog.forFamily('forever'),
            currentRealmId = 1, now = 1000, visibility = {resource = {professionCd = true}},
            snapshots = {{realmId = 1, realmName = 'R', player = 'P', class = 'WARRIOR', level = 60,
                updatedAt = 1000, raidStates = {}, currencies = {}, items = {}, equipment = {},
                professions = {}, professionCooldowns = records}}})
        for index, column in ipairs(view.resource.columns) do
            if column.id == 'professionCd' then return view.resource.rows[1].cells[index] end
        end
    end
    local shown = cell({diligentStudy = {endsAt = 5000}})
    T.eq(shown and shown.state, 'cooldowns', 'learned talent displays without a profession')
    T.eq(shown.all[1].key, 'diligentStudy')
    local hidden = cell({})
    T.eq(hidden and hidden.state, 'empty', 'not learned: nothing displayed')
end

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
    local result = Adapters.readResources(api, 'forever', columns)
    T.eq(result.professionCooldowns.diligentStudy.endsAt, 10000 + 82800 - 100, 'learned talent shows its cooldown')
    api.C_Spell.GetSpellCooldown = function() return {startTime = 0, duration = 0} end
    T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.diligentStudy.ready, true)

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

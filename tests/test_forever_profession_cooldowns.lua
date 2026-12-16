return function(T)
    BG = {BGNext = {}}
    local Catalog = dofile('Core/BGNext/OwnCharactersCatalog.lua')
    local Adapters = dofile('Core/BGNext/OwnCharactersAdapters.lua')
    local columns = Catalog.forFamily('forever').resourceColumns

    -- The per-cooldown columns were merged into one list column; each cooldown is
    -- now an entry keyed exactly as before. This helper rebuilds the old
    -- single-cooldown column shape so the collection assertions stay unchanged.
    local function entryColumn(family, key)
        local list = assert(Catalog.column(family, 'resource', 'professionCd'), family .. ' has the list column')
        for _, entry in ipairs(list.source.entries) do
            if entry.key == key then
                local source = {kind = 'profession-cooldown'}
                for field, value in pairs(entry) do source[field] = value end
                return {id = key, source = source}
            end
        end
        error('missing cooldown entry ' .. key)
    end
    local transmute = entryColumn('forever', 'transmute')
    local mooncloth = entryColumn('forever', 'mooncloth')
    local salt = entryColumn('forever', 'saltShaker')
    local known, counts = {}, {}
    local calls = {}
    local api = {time = function() return 10000 end, GetTime = function() return 1000 end,
        IsSpellKnown = function(id) return known[id] == true end,
        C_Spell = {
            GetSpellInfo = function(id) return {name = 'spell'..id} end,
            GetSpellCooldown = function(id) calls[#calls+1] = id; return {startTime = 900, duration = 1000} end,
        },
        C_Item = {
            GetItemCount = function(id) return counts[id] or 0 end,
            GetItemCooldown = function(id) T.eq(id, 15846); return 800, 2000, true end,
        },
    }
    T.eq(Adapters.readResources(api, 'forever', columns), nil, 'globally resolvable recipes do not prove ownership')
    T.eq(Adapters.canReadColumn('forever', api, transmute), false)
    for _, id in ipairs({17187, 1317279, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 25146}) do
        known = {[id] = true}; calls = {}
        local result = Adapters.readResources(api, 'forever', columns)
        T.eq(result.professionCooldowns.transmute.endsAt, 10900, 'shared cooldown via learned recipe '..id)
        T.eq(Adapters.canReadColumn('forever', api, transmute), true)
        T.eq(calls[1], id, 'query only learned recipe')
    end
    known = {[18560] = true}
    T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.mooncloth.endsAt, 10900)
    T.eq(Adapters.canReadColumn('forever', api, mooncloth), true)
    known = {[2108] = true}; counts = {[15846] = 1}
    T.eq(Adapters.canReadColumn('forever', api, salt), true, 'owned salt shaker and learned leatherworking')
    T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.saltShaker.endsAt, 11800)
    counts = {}
    T.eq(Adapters.canReadColumn('forever', api, salt), false, 'no salt shaker is not ready')
    counts = {[15846] = 1}; known = {}
    T.eq(Adapters.canReadColumn('forever', api, salt), false, 'item ownership alone is insufficient')
    known = {[18560] = true}
    api.C_Spell.GetSpellCooldown = function() return {startTime = 0, duration = 0} end
    T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.mooncloth.ready, true)
    for key, id in pairs({ironToGold = 11479, mithrilToTruesilver = 11480}) do
        local column = entryColumn('forever', key)
        known = {[id] = true}
        T.eq(Adapters.canReadColumn('forever', api, column), true)
        T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns[key].ready, true)
    end

    -- S2: higher leatherworking ranks replace the apprentice spell in the book.
    counts = {[15846] = 1}
    for _, id in ipairs({3104, 3811, 10662}) do
        known = {[id] = true}
        T.eq(Adapters.canReadColumn('forever', api, salt), true, 'higher leatherworking rank '..id..' counts as learned')
        T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.saltShaker.endsAt, 11800)
    end
    known = {[3104] = true}; counts = {}
    T.eq(Adapters.canReadColumn('forever', api, salt), false, 'higher rank without shaker is still not readable')

    -- S8: a global-cooldown sample on an idle recipe is not a recipe cooldown.
    known = {[18560] = true}
    api.C_Spell.GetSpellCooldown = function() return {startTime = 999.5, duration = 1.5} end
    local gcd = Adapters.readResources(api, 'forever', columns).professionCooldowns.mooncloth
    T.eq(gcd.ready, true, 'GCD sample is treated as ready, not a false 1-second cooldown')
    T.eq(gcd.endsAt, nil)
    api.C_Spell.GetSpellCooldown = function(id) calls[#calls+1] = id; return {startTime = 900, duration = 1000} end
    T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.mooncloth.endsAt, 10900)

    -- Salt shaker item path: a global-cooldown sample is not a real cooldown.
    known = {[2108] = true}; counts = {[15846] = 1}
    local itemCooldown = {800, 2000, true}
    api.C_Item.GetItemCooldown = function() return itemCooldown[1], itemCooldown[2], itemCooldown[3] end
    itemCooldown = {999.5, 1.5, true}
    local saltGcd = Adapters.readResources(api, 'forever', columns).professionCooldowns.saltShaker
    T.eq(saltGcd.ready, true, 'salt shaker GCD sample is ready, not a 1-second cooldown')
    T.eq(saltGcd.gcd, true, 'salt shaker GCD sample carries the transient gcd flag')
    T.eq(saltGcd.endsAt, nil)
    itemCooldown = {999, 0.5, true}
    T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.saltShaker.gcd, true,
        'any duration up to 1.5s is a GCD sample')
    itemCooldown = {800, 2000, true}
    T.eq(Adapters.readResources(api, 'forever', columns).professionCooldowns.saltShaker.endsAt, 11800,
        'a real salt shaker cooldown is still read')

    -- Classic/era family: salt shaker uses the item path like Forever.
    local vcols = Catalog.forFamily('vanilla').resourceColumns
    local vsalt = entryColumn('vanilla', 'saltShaker')
    local vtransmute = entryColumn('vanilla', 'transmute')
    api.C_Item.GetItemCooldown = function(id) T.eq(id, 15846); return 800, 2000, true end
    known = {[2108] = true}; counts = {[15846] = 1}
    T.eq(Adapters.canReadColumn('vanilla', api, vsalt), true, 'vanilla: shaker plus leatherworking')
    T.eq(Adapters.readResources(api, 'vanilla', vcols).professionCooldowns.saltShaker.endsAt, 11800)
    for _, id in ipairs({3104, 3811, 10662}) do
        known = {[id] = true}
        T.eq(Adapters.readResources(api, 'vanilla', vcols).professionCooldowns.saltShaker.endsAt, 11800,
            'vanilla: higher leatherworking rank '..id)
    end
    known = {[19566] = true}
    T.eq(Adapters.canReadColumn('vanilla', api, vsalt), false, 'vanilla: the shaker use-spell is not proof of learning')
    known = {[2108] = true}; counts = {}
    T.eq(Adapters.canReadColumn('vanilla', api, vsalt), false, 'vanilla: no shaker is unreadable')
    T.eq(Adapters.readResources(api, 'vanilla', vcols), nil, 'vanilla: unreadable salt shaker stays absent')
    counts = {[15846] = 1}
    itemCooldown = {999.5, 1.5, true}
    api.C_Item.GetItemCooldown = function() return itemCooldown[1], itemCooldown[2], itemCooldown[3] end
    T.eq(Adapters.readResources(api, 'vanilla', vcols).professionCooldowns.saltShaker.gcd, true,
        'vanilla: GCD sample on the shaker is flagged')

    -- Classic/era family: any learned shared-cooldown transmute counts.
    for _, id in ipairs({17187, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 25146}) do
        known = {[id] = true}; calls = {}
        T.eq(Adapters.canReadColumn('vanilla', api, vtransmute), true, 'vanilla transmute via '..id)
        T.eq(Adapters.readResources(api, 'vanilla', vcols).professionCooldowns.transmute.endsAt, 10900,
            'vanilla shared cooldown via learned recipe '..id)
        T.eq(calls[1], id, 'vanilla: query only the learned recipe')
    end
    known = {}
    T.eq(Adapters.canReadColumn('vanilla', api, vtransmute), false, 'vanilla: nothing learned')

    -- S4: the column stays visible when another character already stored it,
    -- even if the logged-in character cannot read it. No new fields are stored.
    BG = {BGNext = {}}
    Adapters = dofile('Core/BGNext/OwnCharactersAdapters.lua')
    local View = dofile('Core/BGNext/OwnCharactersView.lua')
    local catalog = Catalog.forFamily('forever')
    local function project(snapshots)
        return View.project({family = 'forever', catalog = catalog, snapshots = snapshots,
            currentRealmId = 1, now = 1000, visibility = {},
            available = function(section, id)
                return not (section == 'resource' and id == 'professionCd')
            end})
    end
    local function hasSalt(view)
        for _, column in ipairs(view.resource.columns) do
            if column.id == 'professionCd' then return true end
        end
        return false
    end
    local function snap(cooldowns)
        return {realmId = 1, realmName = 'R', player = 'P', class = 'WARRIOR', level = 60,
            updatedAt = 1000, raidStates = {}, currencies = {}, items = {}, equipment = {},
            professions = {}, professionCooldowns = cooldowns}
    end
    T.eq(hasSalt(project({snap({saltShaker = {endsAt = 5000}})})), true, 'stored salt cooldown keeps the column')
    T.eq(hasSalt(project({snap(nil)})), false, 'no stored salt data and unreadable stays hidden')
    T.eq(hasSalt(project({snap({mithrilToTruesilver = {ready = true}})})), true,
        'any entry key in any snapshot keeps the list column')
    T.eq(hasSalt(project({snap({unrelatedKey = {ready = true}})})), false,
        'a key that is not a list entry does not keep the column')

    -- Collection keys are exactly the pre-merge cooldown keys; the list column
    -- only regroups them for display and never changes what is collected.
    BG = {BGNext = {}}
    Catalog = dofile('Core/BGNext/OwnCharactersCatalog.lua')
    Adapters = dofile('Core/BGNext/OwnCharactersAdapters.lua')
    local function sortedKeys(map)
        local keys = {}
        for key in pairs(map or {}) do keys[#keys + 1] = key end
        table.sort(keys)
        return table.concat(keys, ',')
    end
    local expectedKeys = {
        forever = 'diligentStudy,ironToGold,mithrilToTruesilver,mooncloth,saltShaker,transmute',
        vanilla = 'mooncloth,saltShaker,transmute',
        titan = 'alchemyResearch,alchemyTransmute,smeltTitansteel,glacialBag,ebonweave,icyPrism,inscriptionResearch,'
            .. 'minorInscription,moonshroud,spellweave',
        mop = 'facetsOfResearch,imperialSilk,jardsPeculiarEnergy,lightningSteelIngot,magnificenceOfLeather,'
            .. 'scrollOfWisdom,serpentsHeart,shaCrystal,transmuteLivingSteel',
    }
    do -- sort the literal lists so the comparison is order independent
        for family, text in pairs(expectedKeys) do
            local list = {}
            for key in text:gmatch('[^,]+') do list[#list + 1] = key end
            table.sort(list)
            expectedKeys[family] = table.concat(list, ',')
        end
    end
    for family, expected in pairs(expectedKeys) do
        local listColumn = assert(Catalog.column(family, 'resource', 'professionCd'))
        local entryKeys = {}
        for _, entry in ipairs(listColumn.source.entries) do entryKeys[entry.key] = true end
        T.eq(sortedKeys(entryKeys), expected, family .. ' list entries keep the pre-merge cooldown keys')
    end

    -- With every recipe known and the shaker owned, the whole key set is collected
    -- on Forever and Classic without any primary-profession API: the display-only
    -- profession ids on the new entries must not become a collection gate.
    local allKnown = {}
    for _, family in ipairs({'forever', 'vanilla'}) do
        local listColumn = Catalog.column(family, 'resource', 'professionCd')
        for _, entry in ipairs(listColumn.source.entries) do
            for _, id in ipairs(entry.spellIds or {entry.spellId}) do allKnown[id] = true end
            for _, id in ipairs(entry.professionSpellIds or {}) do allKnown[id] = true end
        end
        local everything = {time = function() return 10000 end, GetTime = function() return 1000 end,
            IsSpellKnown = function(id) return allKnown[id] == true end,
            C_Spell = {GetSpellInfo = function(id) return {name = 'spell'..id} end,
                GetSpellCooldown = function() return {startTime = 0, duration = 0} end},
            C_Item = {GetItemCount = function() return 1 end,
                GetItemCooldown = function() return 0, 0, true end}}
        local result = Adapters.readResources(everything, family, Catalog.forFamily(family).resourceColumns)
        T.eq(sortedKeys(result.professionCooldowns), expectedKeys[family],
            family .. ' still collects exactly the pre-merge keys')
        T.eq(Adapters.canReadColumn(family, everything, Catalog.column(family, 'resource', 'professionCd')), true,
            family .. ' list column is readable when any entry is')
        local none = {time = everything.time, GetTime = everything.GetTime, IsSpellKnown = function() return false end,
            C_Spell = everything.C_Spell, C_Item = everything.C_Item}
        T.eq(Adapters.canReadColumn(family, none, Catalog.column(family, 'resource', 'professionCd')), false,
            family .. ' list column is unreadable when no entry is')
    end

    -- Display ownership ids exist on the Forever and Classic entries.
    local foreverList = Catalog.column('forever', 'resource', 'professionCd')
    local ownerByKey = {}
    for _, entry in ipairs(foreverList.source.entries) do ownerByKey[entry.key] = entry.professionSkillLineId end
    T.eq(ownerByKey.transmute, 171, 'transmute is attributed to alchemy')
    T.eq(ownerByKey.mooncloth, 197, 'mooncloth is attributed to tailoring')
    T.eq(ownerByKey.saltShaker, 165, 'salt shaker is attributed to leatherworking')
    T.eq(ownerByKey.ironToGold, 171)
    T.eq(ownerByKey.mithrilToTruesilver, 171)

    -- The new Forever item timers use the existing debounced scoped writer.
    local Collector = dofile('Core/BGNext/OwnCharactersCollector.lua')
    local handler, queued, captured
    local frame = {RegisterEvent = function() end,
        SetScript = function(_, _, callback) handler = callback end}
    Collector.installEvents({frame = frame, family = 'forever',
        after = function(_, callback) queued = callback end},
        function(sections) captured = sections end)
    handler(frame, 'BAG_UPDATE_DELAYED')
    T.eq(type(queued), 'function', 'craft reagent change schedules cooldown refresh')
    queued()
    T.eq(captured.professionCooldowns, true)
    T.eq(captured.money, nil, 'cooldown event cannot overwrite gold')
    queued = nil; captured = nil
    handler(frame, 'BAG_UPDATE_COOLDOWN')
    T.eq(type(queued), 'function', 'salt shaker cooldown schedules refresh')
    queued()
    T.eq(captured.professionCooldowns, true)

    -- Classic/era refreshes the salt shaker item cooldown the same way.
    local vhandler, vqueued, vcaptured
    local vframe = {RegisterEvent = function() end,
        SetScript = function(_, _, callback) vhandler = callback end}
    Collector.installEvents({frame = vframe, family = 'vanilla',
        after = function(_, callback) vqueued = callback end},
        function(sections) vcaptured = sections end)
    vhandler(vframe, 'BAG_UPDATE_COOLDOWN')
    T.eq(type(vqueued), 'function', 'vanilla salt shaker cooldown schedules refresh')
    vqueued()
    T.eq(vcaptured.professionCooldowns, true)
    vqueued = nil; vcaptured = nil
    vhandler(vframe, 'BAG_UPDATE_DELAYED')
    vqueued()
    T.eq(vcaptured.professionCooldowns, true, 'vanilla bag change refreshes shaker ownership')
end

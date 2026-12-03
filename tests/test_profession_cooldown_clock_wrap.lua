-- Regression: a cooldown that began before GetTime()'s origin (e.g. PC reboot)
-- is reported with startTime wrapped by 2^32 ms, which used to show "50天2小时".
return function(T)
    BG = {BGNext = {}}
    local Catalog = dofile('Core/BGNext/OwnCharactersCatalog.lua')
    local Store = dofile('Core/BGNext/OwnCharacters.lua')
    local Adapters = dofile('Core/BGNext/OwnCharactersAdapters.lua')
    local View = dofile('Core/BGNext/OwnCharactersView.lua')
    local columns = Catalog.forFamily('forever').resourceColumns

    local WRAP = 4294967.296
    local NOW, REL = 1800000000, 1000
    local DAY = 86400
    local known, counts = {[18560] = true, [2108] = true}, {[15846] = 1}
    local spell, item = {}, {}
    local function makeApi(modern)
        local api = {time = function() return NOW end, GetTime = function() return REL end,
            IsSpellKnown = function(id) return known[id] == true end,
            C_Spell = {GetSpellInfo = function(id) return {name = 'spell'..id} end},
            C_Item = {GetItemCount = function(id) return counts[id] or 0 end,
                GetItemCooldown = function() return item.start, item.duration, true end}}
        if modern then
            api.C_Spell.GetSpellCooldown = function() return {startTime = spell.start, duration = spell.duration} end
        else
            api.GetSpellCooldown = function() return spell.start, spell.duration end
        end
        return api
    end
    local function read(api)
        return Adapters.readResources(api, 'forever', columns).professionCooldowns
    end

    -- a) mooncloth: cast 3.5 days ago, 4 day duration, wrapped start.
    spell = {start = (REL - 3.5 * DAY) + WRAP, duration = 4 * DAY}
    for _, modern in ipairs({true, false}) do
        local cd = read(makeApi(modern)).mooncloth
        T.eq(cd.endsAt, NOW + 0.5 * DAY, 'mooncloth wrapped start (modern='..tostring(modern)..')')
        T.eq(cd.endsAt - NOW < 4 * DAY, true, 'remaining below the cooldown duration')
    end

    -- b) salt shaker item path, 3 day duration.
    item = {start = (REL - 2.5 * DAY) + WRAP, duration = 3 * DAY}
    T.eq(read(makeApi(true)).saltShaker.endsAt, NOW + 0.5 * DAY, 'salt shaker wrapped start')

    -- d) unwrapped values are unchanged; start == now / earlier is not corrected.
    spell = {start = 900, duration = 1000}
    T.eq(read(makeApi(true)).mooncloth.endsAt, NOW + 900, 'normal start unchanged')
    spell = {start = REL, duration = 1000}
    T.eq(read(makeApi(true)).mooncloth.endsAt, NOW + 1000, 'start == GetTime is not wrapped')
    T.eq(Adapters.unwrapCooldownStart(REL + 0.5, REL), REL + 0.5 - WRAP,
        'documented rule: any start after GetTime is treated as wrapped')
    T.eq(Adapters.unwrapCooldownStart(REL - 5, REL), REL - 5)

    -- c) the overview cell never exceeds the cooldown duration, even for a
    -- record stored by an older build; e) bad records self-heal.
    local catalog = Catalog.forFamily('forever')
    -- The cooldown is shown as one entry of the merged list column, and only for
    -- a character whose stored professions prove tailoring (skill line 197).
    local function cellFor(endsAt, key)
        local view = View.project({family = 'forever', catalog = catalog, currentRealmId = 1,
            now = NOW, visibility = {}, available = function() return true end,
            snapshots = {{realmId = 1, realmName = 'R', player = 'P', class = 'WARRIOR', level = 60,
                updatedAt = NOW, raidStates = {}, currencies = {}, items = {}, equipment = {},
                professions = {{name = 'tailoring', skillLineId = 197}},
                professionCooldowns = {[key or 'mooncloth'] = {endsAt = endsAt}}}}})
        for _, cell in ipairs(view.resource.rows[1].cells) do
            if cell.columnId == 'professionCd' then return cell.entries[1] end
        end
    end
    local bad = cellFor(NOW + WRAP + 0.5 * DAY)
    T.eq(bad.state, 'cooldown')
    T.eq(bad.endsAt, NOW + 0.5 * DAY, 'stored wrapped record corrected at display')
    T.eq(bad.text, '12时', 'no 50天 text')
    T.eq(cellFor(NOW + WRAP + 2 * 3600).text, '2时', 'wrapped record shows its real remaining hours')
    T.eq(cellFor(NOW + WRAP - 1000).state, 'ready', 'wrapped record already expired shows ready')
    T.eq(cellFor(NOW + WRAP - 60).state, 'ready', 'wrapped record that finished a minute ago shows ready')
    T.eq(cellFor(NOW + 3 * DAY).endsAt, NOW + 3 * DAY, 'genuine multi-day cooldown untouched')

    -- Store-level helper and GCD keep-old-record path.
    T.eq(Store.normalizeCooldownEnd(NOW + WRAP + 100, NOW), NOW + 100)
    T.eq(Store.normalizeCooldownEnd(NOW + WRAP - 100, NOW), nil)
    T.eq(Store.normalizeCooldownEnd(NOW + 7 * DAY, NOW), NOW + 7 * DAY)
    local root = {}
    local function snapshot(cooldowns)
        return {realmId = 1, realmName = 'R', player = 'P', class = 'WARRIOR', level = 60,
            updatedAt = NOW, raidStates = {}, currencies = {}, items = {}, equipment = {},
            professions = {}, professionCooldowns = cooldowns}
    end
    Store.upsert(root, 'forever', snapshot({mooncloth = {endsAt = NOW + WRAP + 3600}}))
    local stored = Store.upsert(root, 'forever', snapshot({mooncloth = {ready = true, gcd = true}}))
    T.eq(stored.professionCooldowns.mooncloth.endsAt, NOW + 3600, 'GCD sample keeps a healed old record')
end

-- Optional secondary-skill columns (Cooking / Fishing / First Aid) of the
-- own-character overview: reader, collector, storage whitelist, catalog,
-- settings and projection. All identities and skill names below are synthetic.
return function(test)
    BG = { BGNext = {} }
    local Catalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")
    local Adapters = dofile("Core/BGNext/OwnCharactersAdapters.lua")
    local Collector = dofile("Core/BGNext/OwnCharactersCollector.lua")
    local Model = dofile("Core/BGNext/OwnCharacters.lua")
    local Settings = dofile("Core/BGNext/RoleOverviewSettings.lua")
    local Runtime = dofile("Core/BGNext/OwnCharactersRuntime.lua")
    local View = dofile("Core/BGNext/OwnCharactersView.lua")
    local Lifecycle = dofile("Core/BGNext/DataLifecycle.lua")

    local function keysOf(value)
        local keys = {}
        for key in pairs(value) do keys[#keys + 1] = tostring(key) end
        table.sort(keys)
        return table.concat(keys, ",")
    end

    ------------------------------------------------------------------
    -- Reader: GetProfessions / GetProfessionInfo (skill line id based)
    ------------------------------------------------------------------
    local function modernApi(infoByIndex, positions)
        return {
            GetProfessions = function()
                return unpack(positions, 1, 5)
            end,
            GetProfessionInfo = function(index)
                local info = infoByIndex[index]
                if not info then error("bad index") end
                return unpack(info, 1, 7)
            end,
        }
    end

    -- name, icon, rank, maxRank, numAbilities, spellOffset, skillLineId
    local primaryOnly = {
        [1] = { "FakeSmithing", 1, 150, 300, 0, 0, 164 },
        [2] = { "FakeMining", 2, 120, 300, 0, 0, 186 },
        [3] = { "FakeArchaeology", 3, 10, 75, 0, 0, 794 },
        [4] = { "FakeAngling", 4, 77.9, 150, 0, 0, 356 },
        [5] = { "FakeCookery", 5, 300, 300, 0, 0, 185 },
        [6] = { "FakeBandaging", 6, 225, 300, 0, 0, 129 },
    }
    local all = Adapters.readSecondarySkills(modernApi(primaryOnly, { 1, 2, 3, 4, 5 }))
    test.eq(keysOf(all), "cooking,fishing", "skill line ids 185 and 356 are matched at positions 3..5")
    test.eq(all.cooking.skill, 300, "cooking rank")
    test.eq(all.cooking.maxSkill, 300, "cooking max rank")
    test.eq(all.fishing.skill, 77, "fractional rank is floored")
    test.eq(all.fishing.maxSkill, 150, "fishing max rank")
    test.eq(keysOf(all.cooking), "maxSkill,skill", "only the two numbers are kept (no name/icon/id)")

    local withFirstAid = Adapters.readSecondarySkills(modernApi(primaryOnly, { 1, 2, 6, 4, 5 }))
    test.eq(keysOf(withFirstAid), "cooking,firstAid,fishing", "skill line id 129 maps to first aid")
    test.eq(withFirstAid.firstAid.skill, 225, "first aid rank")

    local primariesOnly = Adapters.readSecondarySkills(modernApi(primaryOnly, { 1, 2, nil, nil, nil }))
    test.eq(type(primariesOnly), "table", "a complete tuple with no secondary skills is a real answer")
    test.eq(next(primariesOnly), nil, "primary professions are never mistaken for secondary skills")

    local partial = Adapters.readSecondarySkills(modernApi(primaryOnly, { 1, nil, nil, 4, nil }))
    test.eq(keysOf(partial), "fishing", "only learned secondary skills are returned")

    test.eq(Adapters.readSecondarySkills(modernApi(primaryOnly, { 1, 2, 3, 4, 5 })).cooking.skill, 300,
        "result does not depend on localized names")

    -- A short tuple cannot prove a skill is unlearned.
    local shortTuple = Adapters.readSecondarySkills({
        GetProfessions = function() return 1, 2 end,
        GetProfessionInfo = primaryOnly and function(i) return unpack(primaryOnly[i], 1, 7) end,
    })
    test.eq(shortTuple, nil, "an unprovable absence stays unknown")

    ------------------------------------------------------------------
    -- Reader: classic skill-line list matched by spell name
    ------------------------------------------------------------------
    local function classicApi(lines, spellNames)
        return {
            GetNumSkillLines = function() return #lines end,
            GetSkillLineInfo = function(index)
                local line = lines[index]
                if not line then error("bad line") end
                return unpack(line, 1, 8)
            end,
            GetSpellInfo = function(id) return spellNames[id] end,
        }
    end
    -- name, isHeader, isExpanded, rank, numTemp, modifier, maxRank, isAbandonable
    local fake = { [2550] = "ZZ-Cook", [7620] = "ZZ-Fish", [3273] = "ZZ-Aid" }
    local lines = {
        { "ZZ-Cook", 1, 1, 0, 0, 0, 0, nil },          -- header with a colliding name
        { "FakeSmithing", nil, nil, 200, 0, 0, 300, 1 },
        { "FakeMining", nil, nil, 100, 0, 0, 300, 1 },
        { "ZZ-Fish", nil, nil, 90, 0, 0, 150, nil },
        { "ZZ-Cook", nil, nil, 175, 0, 0, 225, nil },
        { "ZZ-Aid", nil, nil, 300, 0, 0, 300, nil },
    }
    local classic = Adapters.readSecondarySkills(classicApi(lines, fake))
    test.eq(keysOf(classic), "cooking,firstAid,fishing", "classic lines are matched by spell-derived names")
    test.eq(classic.cooking.skill, 175, "header rows are skipped; the real row supplies the rank")
    test.eq(classic.cooking.maxSkill, 225, "max rank comes from the seventh return")
    test.eq(classic.fishing.skill, 90, "fishing rank")

    local renamed = Adapters.readSecondarySkills(classicApi(lines, { [2550] = "Other", [7620] = "Names", [3273] = "Here" }))
    test.eq(next(renamed), nil, "a different spell name does not match (no fixed localized strings)")

    local onlyFishing = Adapters.readSecondarySkills(classicApi({
        { "FakeSmithing", nil, nil, 200, 0, 0, 300, 1 },
        { "ZZ-Fish", nil, nil, 10, 0, 0, 75, nil },
    }, fake))
    test.eq(keysOf(onlyFishing), "fishing", "partial classic list")

    local noSecondary = Adapters.readSecondarySkills(classicApi({
        { "FakeSmithing", nil, nil, 200, 0, 0, 300, 1 },
    }, fake))
    test.eq(type(noSecondary), "table", "a readable list without secondary skills is an empty table")
    test.eq(next(noSecondary), nil, "and stays empty")

    local viaCSpell = Adapters.readSecondarySkills({
        GetNumSkillLines = function() return 1 end,
        GetSkillLineInfo = function() return "ModernName", false, true, 50, 0, 0, 75 end,
        C_Spell = { GetSpellInfo = function(id) if id == 7620 then return { name = "ModernName" } end end },
    })
    test.eq(keysOf(viaCSpell), "fishing", "C_Spell.GetSpellInfo table results are accepted")

    local mixed = Adapters.readSecondarySkills({
        GetProfessions = function() return 1, 2 end,
        GetProfessionInfo = function(i) return unpack(primaryOnly[i], 1, 7) end,
        GetNumSkillLines = function() return 1 end,
        GetSkillLineInfo = function() return "ZZ-Cook", false, true, 40, 0, 0, 75 end,
        GetSpellInfo = function(id) return fake[id] end,
    })
    test.eq(keysOf(mixed), "cooking", "skill lines fill in what a primary-only tuple cannot show")

    ------------------------------------------------------------------
    -- Reader: failure modes
    ------------------------------------------------------------------
    test.eq(Adapters.readSecondarySkills(nil), nil, "no api table")
    test.eq(Adapters.readSecondarySkills({}), nil, "no skill APIs at all")
    test.eq(Adapters.readSecondarySkills({
        GetProfessions = function() error("protected") end,
        GetProfessionInfo = function() end,
    }), nil, "throwing GetProfessions stays unknown")
    test.eq(Adapters.readSecondarySkills({
        GetNumSkillLines = function() error("protected") end,
        GetSkillLineInfo = function() end,
        GetSpellInfo = function(id) return fake[id] end,
    }), nil, "throwing GetNumSkillLines stays unknown")
    test.eq(Adapters.readSecondarySkills({
        GetNumSkillLines = function() return "many" end,
        GetSkillLineInfo = function() end,
        GetSpellInfo = function(id) return fake[id] end,
    }), nil, "wrong-typed line count stays unknown")
    test.eq(Adapters.readSecondarySkills({
        GetNumSkillLines = function() return 2 end,
        GetSkillLineInfo = function() return "ZZ-Fish", false, true, 10, 0, 0, 75 end,
    }), nil, "no spell API to resolve names stays unknown")

    local function oneLine(rank, maxRank)
        return Adapters.readSecondarySkills({
            GetNumSkillLines = function() return 1 end,
            GetSkillLineInfo = function() return "ZZ-Fish", false, true, rank, 0, 0, maxRank end,
            GetSpellInfo = function(id) return fake[id] end,
        })
    end
    test.eq(oneLine("75", 150), nil, "string rank is unreadable, not zero")
    test.eq(oneLine(0 / 0, 150), nil, "NaN rank is unreadable")
    test.eq(oneLine(math.huge, 150), nil, "infinite rank is unreadable")
    test.eq(oneLine(-5, 150), nil, "negative rank is unreadable")
    test.eq(oneLine(1001, 1100), nil, "rank above 1000 is unreadable")
    test.eq(oneLine(0, 75).fishing.skill, 0, "zero is a legal lower bound")
    test.eq(oneLine(1000, 1000).fishing.skill, 1000, "1000 is a legal upper bound")
    test.eq(oneLine(75.9, 150).fishing.skill, 75, "ranks are floored")
    local noMax = oneLine(75, "bad").fishing
    test.eq(noMax.skill, 75, "a valid rank survives an unreadable max rank")
    test.eq(noMax.maxSkill, nil, "the unreadable max rank is left empty, never zero")
    test.eq(oneLine(75, 0 / 0).fishing.maxSkill, nil, "NaN max rank is left empty")

    local secret = Adapters.readSecondarySkills({
        GetNumSkillLines = function() return 1 end,
        GetSkillLineInfo = function() return "ZZ-Fish", false, true, 75, 0, 0, 150 end,
        GetSpellInfo = function(id) return fake[id] end,
        issecretvalue = function(value) return value == 75 end,
    })
    test.eq(secret, nil, "protected (secret) values are never stored")

    local throwingRows = Adapters.readSecondarySkills({
        GetNumSkillLines = function() return 2 end,
        GetSkillLineInfo = function(index)
            if index == 1 then error("protected") end
            return "ZZ-Fish", false, true, 12, 0, 0, 75
        end,
        GetSpellInfo = function(id) return fake[id] end,
    })
    test.eq(keysOf(throwingRows), "fishing", "one throwing row does not hide the others")

    local noOverrideOnBadRead = Adapters.readSecondarySkills({
        GetProfessions = function() return 1, 2, 3, 4, 5 end,
        GetProfessionInfo = function(i)
            if i == 5 then return "x", 1, "300", 300, 0, 0, 185 end
            return unpack(primaryOnly[i], 1, 7)
        end,
    })
    test.eq(noOverrideOnBadRead.cooking, nil, "a wrong-typed rank from GetProfessionInfo is dropped")

    ------------------------------------------------------------------
    -- Collector
    ------------------------------------------------------------------
    local function baseEnv(overrides)
        local env = {
            family = "titan",
            now = function() return 1000 end,
            playerName = function() return "Piti" end,
            realmId = function() return 123 end,
        }
        for key, value in pairs(overrides or {}) do env[key] = value end
        return env
    end
    local calls = 0
    local env = baseEnv({ secondarySkills = function() calls = calls + 1; return { cooking = { skill = 12, maxSkill = 75 } } end })
    test.eq(Collector.collect(env).secondarySkills.cooking.skill, 12, "full collection reads secondary skills")
    test.eq(Collector.collect(env, { secondarySkills = true }).secondarySkills.cooking.maxSkill, 75,
        "a scoped collection reads secondary skills")
    calls = 0
    test.eq(Collector.collect(env, { money = true }).secondarySkills, nil, "unrelated sections skip the reader")
    test.eq(calls, 0, "the reader is not even called")
    test.eq(Collector.collect(baseEnv({ secondarySkills = function() return "bad" end })).secondarySkills, nil,
        "wrong-typed reader result is dropped")
    test.eq(Collector.collect(baseEnv({ secondarySkills = function() error("x") end })).secondarySkills, nil,
        "throwing reader result is dropped")

    for _, event in ipairs({ "SKILL_LINES_CHANGED", "TRADE_SKILL_UPDATE" }) do
        local handler, flushed
        Collector.installEvents({ family = "vanilla", frame = {
            RegisterEvent = function() end,
            SetScript = function(_, _, fn) handler = fn end,
        } }, function(sections) flushed = sections end)
        handler(nil, event)
        test.eq(flushed and flushed.secondarySkills, true, event .. " refreshes secondary skills")
        test.eq(flushed and flushed.professions, true, event .. " still refreshes professions")
    end

    ------------------------------------------------------------------
    -- Storage whitelist
    ------------------------------------------------------------------
    local root = {}
    local stored = Model.upsert(root, "titan", {
        player = "Piti", realmId = 1,
        secondarySkills = {
            cooking = { skill = 300, maxSkill = 300, name = "FakeCook", icon = 5, skillLineId = 185, guid = "G" },
            fishing = { skill = "75", maxSkill = 150 },
            firstAid = { skill = 0 / 0, maxSkill = 300 },
            archaeology = { skill = 10, maxSkill = 75 },
            [1] = { skill = 5, maxSkill = 10 },
        },
    })
    test.eq(keysOf(stored.secondarySkills), "cooking", "unknown keys and invalid entries are dropped")
    test.eq(keysOf(stored.secondarySkills.cooking), "maxSkill,skill", "only skill and maxSkill survive")

    local clean = Model.upsert(root, "titan", {
        player = "Piti2", realmId = 1,
        secondarySkills = {
            cooking = { skill = -1, maxSkill = 300 },
            fishing = { skill = math.huge, maxSkill = 150 },
            firstAid = { skill = 80.7, maxSkill = -4 },
        },
    })
    test.eq(keysOf(clean.secondarySkills), "firstAid", "negative / infinite skills drop the entry")
    test.eq(clean.secondarySkills.firstAid.skill, 80, "stored skills are integers")
    test.eq(clean.secondarySkills.firstAid.maxSkill, nil, "an invalid max is dropped, not zeroed")
    test.eq(Model.upsert(root, "titan", { player = "Piti3", realmId = 1, secondarySkills = "x" }).secondarySkills,
        nil, "a non-table field is dropped")

    local legacy = Model.upsert(root, "titan", { player = "Legacy", realmId = 1, level = 10 })
    test.eq(legacy.secondarySkills, nil, "old snapshots without the field are fine")
    test.eq(Model.get(root, "titan", 1, "Legacy").level, 10, "and are not migrated")

    -- Section merge replaces only the secondary-skill field.
    Model.mergeSections(root, "titan", { player = "Piti", realmId = 1, updatedAt = 5,
        secondarySkills = { fishing = { skill = 20, maxSkill = 75 } } }, { secondarySkills = true })
    test.eq(keysOf(Model.get(root, "titan", 1, "Piti").secondarySkills), "fishing", "the section replaces the field")
    Model.mergeSections(root, "titan", { player = "Piti", realmId = 1, updatedAt = 6, money = 9 }, { money = true })
    test.eq(keysOf(Model.get(root, "titan", 1, "Piti").secondarySkills), "fishing", "other sections leave it alone")

    -- Clearing removes it together with the snapshot.
    Model.delete(root, "titan", 1, "Piti")
    test.eq(Model.get(root, "titan", 1, "Piti"), nil, "delete removes the snapshot and its skills")
    Model.upsert(root, "vanilla", { player = "Piti", realmId = 1, secondarySkills = { cooking = { skill = 1 } } })
    Model.clearFamily(root, "vanilla")
    test.eq(Model.get(root, "vanilla", 1, "Piti"), nil, "clearing a family removes it")
    Model.upsert(root, "tbc", { player = "Piti", realmId = 1, secondarySkills = { cooking = { skill = 1 } } })
    Model.clearAll(root)
    test.eq(Model.get(root, "tbc", 1, "Piti"), nil, "clearing everything removes it")

    ------------------------------------------------------------------
    -- Catalog and settings
    ------------------------------------------------------------------
    local newIds = { "secondaryCooking", "secondaryFishing", "secondaryFirstAid" }
    local keyById = { secondaryCooking = "cooking", secondaryFishing = "fishing", secondaryFirstAid = "firstAid" }
    -- Default visible resource columns exactly as they were before the change.
    local expectedDefault = {
        forever = "mainProfession,bootyBayWeekly,transmute,mooncloth,saltShaker,ironToGold,mithrilToTruesilver,"
            .. "weapons,trinkets,money,undermineReal,restXp",
        vanilla = "mainProfession,weapons,trinkets,atieshFragment,transmute,saltShaker,mooncloth,money,restXp",
        tbc = "mainProfession,weapons,trinkets,badgeOfJustice,honor,money,restXp",
        wrath = "restXp",
        titan = "mainProfession,weapons,trinkets,legendaryItems,upgradeItems,raidWeekly,zgWeekly,fishingDaily,"
            .. "jewelcraftingDaily,cookingDaily,titanEmber,titanShard,stoneKeeper,honor,money,restXp",
        cata = "restXp",
        mop = "mainProfession,weapons,trinkets,valor,justice,roll,money,restXp",
        retail = "mainProfession,weapons,trinkets,money,restXp",
    }
    for family, expected in pairs(expectedDefault) do
        local catalog = Catalog.forFamily(family)
        local visible, byId = {}, {}
        for _, column in ipairs(catalog.resourceColumns) do
            byId[column.id] = column
            if column.defaultVisible then visible[#visible + 1] = column.id end
        end
        test.eq(table.concat(visible, ","), expected, family .. " default visible columns are unchanged")
        local hasMain = byId.mainProfession ~= nil
        for _, id in ipairs(newIds) do
            local column = byId[id]
            if hasMain then
                test.eq(column ~= nil, true, family .. " declares " .. id)
                test.eq(column.defaultVisible, false, family .. " " .. id .. " is hidden by default")
                test.eq(column.width, "narrow", family .. " " .. id .. " is a narrow column")
                test.eq(column.total, false, family .. " " .. id .. " has no total")
                test.eq(column.source.kind, "secondary-skill", family .. " " .. id .. " source kind")
                test.eq(column.source.key, keyById[id], family .. " " .. id .. " source key")
                test.eq(type(column.settingsTitle), "string", family .. " " .. id .. " has a descriptive settings label")
                test.eq(Catalog.defaultVisible(family, "resource", id), false, family .. " " .. id .. " default lookup")
            else
                test.eq(column, nil, family .. " has no " .. id .. " without a profession column")
            end
        end
        -- restXp stays the last column.
        test.eq(catalog.resourceColumns[#catalog.resourceColumns].id, "restXp", family .. " keeps restXp last")
    end

    -- Opting in shows the columns; the default layout is unchanged otherwise.
    local titan = Catalog.forFamily("titan")
    local snapshotWithSkills = { player = "Piti", realmId = 1, level = 80, class = "MAGE",
        secondarySkills = { cooking = { skill = 300, maxSkill = 375 }, fishing = { skill = 12.0, maxSkill = 75 } },
        professions = {
            { name = "P1", skill = 1, maxSkill = 2 }, { name = "P2", skill = 3, maxSkill = 4 },
            { name = "P3", skill = 5, maxSkill = 6 },
        } }
    local function project(visibility)
        return View.project({ family = "titan", catalog = Catalog.forFamily("titan"),
            snapshots = { snapshotWithSkills }, currentRealmId = 1, visibility = visibility })
    end
    local base = project(nil)
    local baseIds = {}
    for _, column in ipairs(base.resource.columns) do baseIds[#baseIds + 1] = column.id end
    test.eq(table.concat(baseIds, ","), "mainProfession,weapons,trinkets,legendaryItems,upgradeItems,raidWeekly,zgWeekly,"
        .. "fishingDaily,jewelcraftingDaily,cookingDaily,titanEmber,titanShard,stoneKeeper,honor,money,restXp",
        "projection hides the secondary columns by default")
    local enabled = project({ raid = {}, resource = { secondaryCooking = true, secondaryFishing = true, secondaryFirstAid = true } })
    local cells = {}
    for index, column in ipairs(enabled.resource.columns) do cells[column.id] = enabled.resource.rows[1].cells[index] end
    test.eq(cells.secondaryCooking.state, "value", "a learned skill shows a value")
    test.eq(cells.secondaryCooking.text, "300", "the cell text is the level")
    test.eq(cells.secondaryCooking.skill, 300, "the cell carries the level for the tooltip")
    test.eq(cells.secondaryCooking.maxSkill, 375, "the cell carries the cap for the tooltip")
    test.eq(cells.secondaryFishing.text, "12", "fishing level")
    test.eq(cells.secondaryFirstAid.state, "empty", "a missing skill is blank")
    test.eq(cells.secondaryFirstAid.text, "", "a missing skill never shows zero")
    test.eq(#cells.mainProfession.entries, 2, "the primary summary still shows only two professions")
    test.eq(enabled.resource.totals.secondaryCooking, nil, "no total for skill levels")
    -- Corrupt saved data renders blank rather than erroring.
    snapshotWithSkills.secondarySkills = { cooking = { skill = "x" }, fishing = "y" }
    local corrupt = project({ raid = {}, resource = { secondaryCooking = true, secondaryFishing = true } })
    for index, column in ipairs(corrupt.resource.columns) do
        if column.id == "secondaryCooking" or column.id == "secondaryFishing" then
            test.eq(corrupt.resource.rows[1].cells[index].text, "", "corrupt data is blank: " .. column.id)
        end
    end
    -- Hover text: current level and, only when recorded, the cap.
    local UI = dofile("Core/BGNext/OwnCharactersUI.lua")
    local tip = UI.secondarySkillTooltip({ skill = 300, maxSkill = 375, skillTitle = "烹饪技能等级" })
    test.eq(tip.title, "烹饪技能等级", "tooltip title is the localized full title")
    test.eq(#tip.lines, 2, "level and cap lines")
    test.eq(#UI.secondarySkillTooltip({ skill = 5, skillTitle = "x" }).lines, 1, "no cap line without a cap")
    test.eq(UI.secondarySkillTooltip({ text = "5" }), nil, "other cells have no skill tooltip")
    snapshotWithSkills.secondarySkills = nil
    local missing = project({ raid = {}, resource = { secondaryCooking = true } })
    for index, column in ipairs(missing.resource.columns) do
        if column.id == "secondaryCooking" then
            test.eq(missing.resource.rows[1].cells[index].state, "empty", "legacy snapshot is blank")
        end
    end

    -- Settings: the checkbox list is generated from the catalog.
    local settingsRoot = {}
    for _, id in ipairs(newIds) do
        test.eq(Settings.isVisible(settingsRoot, "titan", "resource", id, titan), false, id .. " is off by default")
        Settings.setVisible(settingsRoot, "titan", "resource", id, true)
        test.eq(Settings.isVisible(settingsRoot, "titan", "resource", id, titan), true, id .. " can be turned on")
    end
    Settings.resetFamily(settingsRoot, "titan")
    test.eq(Settings.isVisible(settingsRoot, "titan", "resource", "secondaryFishing", titan), false,
        "restoring defaults hides them again")
    local labels = {}
    for _, column in ipairs(titan.resourceColumns) do
        if keyById[column.id] then labels[#labels + 1] = Settings.columnLabel(column) end
    end
    test.eq(table.concat(labels, "|"), "副专业：烹饪|副专业：钓鱼|副专业：急救", "settings labels are explicit")
    local available = Settings.availableColumns("titan", titan, { GetNumSkillLines = function() end,
        GetSkillLineInfo = function() end })
    test.eq(available("resource", "secondaryCooking"), true, "offered when a skill API exists")
    local unavailable = Settings.availableColumns("titan", titan, {})
    test.eq(unavailable("resource", "secondaryCooking"), false, "hidden when no skill API exists")

    ------------------------------------------------------------------
    -- Runtime: login collection, refresh and last-good preservation
    ------------------------------------------------------------------
    local cookRank, readable = 150, true
    local linesNow
    local api = {
        UnitName = function() return "Skilltest" end,
        GetRealmID = function() return 1 end,
        UnitLevel = function() return 20 end,
        time = function() return 1000 end,
        GetNumSkillLines = function()
            if not readable then error("protected") end
            return #linesNow()
        end,
        GetSkillLineInfo = function(index) return unpack(linesNow()[index], 1, 8) end,
        GetSpellInfo = function(id) return fake[id] end,
    }
    linesNow = function()
        return {
            { "FakeSmithing", nil, nil, 200, 0, 0, 300, 1 },
            { "ZZ-Cook", nil, nil, cookRank, 0, 0, 300, nil },
        }
    end
    local saved = {}
    local deps = { family = "titan", globals = {}, api = api, root = Lifecycle.ensureRoot(saved),
        catalog = Catalog.forFamily("titan"), adapters = Adapters, collector = Collector, model = Model,
        settings = Settings, now = function() return 1000 end }
    Runtime.collectAndStore(deps)
    test.eq(Model.get(deps.root, "titan", 1, "Skilltest").secondarySkills.cooking.skill, 150,
        "login stores the secondary skill even though the column is hidden")
    cookRank = 225
    Runtime.collectAndStore(deps, { secondarySkills = true })
    test.eq(Model.get(deps.root, "titan", 1, "Skilltest").secondarySkills.cooking.skill, 225,
        "a skill-line event refreshes the stored level")
    readable = false
    Runtime.collectAndStore(deps, { secondarySkills = true })
    test.eq(Model.get(deps.root, "titan", 1, "Skilltest").secondarySkills.cooking.skill, 225,
        "an unreadable scoped refresh keeps the last valid value")
    Runtime.collectAndStore(deps)
    test.eq(Model.get(deps.root, "titan", 1, "Skilltest").secondarySkills.cooking.skill, 225,
        "an unreadable full refresh keeps the last valid value")
    readable = true
    linesNow = function() return { { "FakeSmithing", nil, nil, 200, 0, 0, 300, 1 } } end
    Runtime.collectAndStore(deps, { secondarySkills = true })
    test.eq(Model.get(deps.root, "titan", 1, "Skilltest").secondarySkills.cooking, nil,
        "a readable list without the skill clears it")
end

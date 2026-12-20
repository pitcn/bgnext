return function(test)
    BG = { BGNext = {} }
    local Adapters = dofile("Core/BGNext/OwnCharactersAdapters.lua")
    local Catalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")

    local titanRaidColumns = Catalog.forFamily("titan").raidColumns

    local titanById = {}
    for _, column in ipairs(titanRaidColumns) do titanById[column.id] = column end
    test.eq(#titanById.SSCtitan.source.instanceIds, 1, "Titan SSC is an independent lockout")
    test.eq(titanById.SSCtitan.zoneId, 548, "Titan SSC keeps its own Blizzard instance id")
    test.eq(titanById.MCtitan.zoneId, 409, "a single raid may use Blizzard's localized zone title")
    test.eq(titanById.SSCtitan.source.instanceIds[1], 548, "Titan SSC maps only instance 548")
    test.eq(titanById.TKtitan.source.instanceIds[1], 550, "Titan TK maps only instance 550")
    test.eq(titanById.NAXXtitan.source.instanceIds[1], 533, "Titan Naxx maps only instance 533")
    test.eq(titanById.OStitan.source.instanceIds[1], 615, "Titan OS maps only instance 615")
    test.eq(titanById.EOEtitan.source.instanceIds[1], 616, "Titan EOE maps only instance 616")
    test.eq(titanById.TOCtitan.source.instanceIds[1], 649, "Titan TOC maps only instance 649")
    test.eq(titanById.ZUGtitan.source.instanceIds[1], 309, "Titan ZG maps only instance 309")
    test.eq(titanById.SWtitan.source.instanceIds[1], 580, "Titan Sunwell maps only instance 580")
    test.eq(titanById.ZAtitan.source.instanceIds[1], 568, "Titan ZA maps only instance 568")
    test.eq(titanById.Worldtitan, nil, "synthetic combined world-boss column is absent")

    local function api(overrides)
        local base = {
            time = function() return 5000 end,
            UnitName = function(unit) return "Piti" end,
            GetRealmID = function() return 123 end,
            GetRealmName = function() return "时-光 II" end,
            UnitFactionGroup = function(unit) return "Alliance" end,
            UnitClass = function(unit) return "猎人", "HUNTER" end,
            UnitLevel = function(unit) return 80 end,
            GetAverageItemLevel = function() return 230, 231 end,
            GetMoney = function() return 50000 end,
            UnitHonor = function(unit) return 15 end,
            GetInventoryItemLink = function(unit, slot) return string.format("item:%d:0:0", 10000 + slot) end,
            GetItemInfoInstant = function(link) return tonumber(string.match(link, "item:(%d+)")) end,
            GetItemInfo = function(link) return "Item", link, 4, 226, 80, "Armor", "Misc", 1, "", "interface/icons/inv_1", 100 end,
            GetItemIcon = function(id) return "interface/icons/inv_" .. tostring(id) end,
        }
        for key, value in pairs(overrides or {}) do
            if value == false then base[key] = nil else base[key] = value end
        end
        return base
    end

    local modern = {
        GetInventoryItemLink = function(_, slot) if slot == 16 then return "item:16" end end,
        C_Item = {
            GetItemInfoInstant = function() return 16 end,
            GetItemInfo = function(link) return "Local", link, 4, 99 end,
            GetItemIconByID = function() return 123 end,
        },
    }
    local modernEquipment = Adapters.readEquipment(modern)
    test.eq(modernEquipment[16].itemId, 16, "C_Item-only equipment preserves item id")
    test.eq(modernEquipment[16].itemLevel, 99, "C_Item-only equipment preserves item level")
    test.eq(modernEquipment[16].icon, 123, "C_Item-only equipment preserves icon")
    test.eq(Adapters.canReadColumn("retail", modern, { source = { kind = "equipment" } }), true,
        "C_Item-only client keeps equipment preference visible")

    -- readers() builds the environment the collector consumes.
    local env = Adapters.readers("titan", api(), titanRaidColumns)
    test.eq(type(env), "table", "readers builds an environment")
    test.eq(env.playerName(), "Piti", "reads the logged-in name")
    test.eq(env.realmId(), 123, "reads the logged-in realm id")
    test.eq(env.realmName(), "时光II", "normalizes the realm name")
    test.eq(env.faction(), "Alliance", "reads the logged-in faction")
    test.eq(env.class(), "HUNTER", "reads the logged-in class file")
    test.eq(env.level(), 80, "reads the logged-in level")
    test.eq(env.itemLevel(), 231, "reads the equipped average item level")
    test.eq(env.money(), 50000, "reads the logged-in money")
    test.eq(env.now(), 5000, "reads the observation time")

    -- Equipment is read into slot-keyed entries with plain item data.
    local equipment = env.equipment()
    test.eq(type(equipment), "table", "equipment is read")
    test.eq(equipment[1].itemId, 10001, "equipment carries the item id")
    test.eq(equipment[1].itemLevel, 226, "equipment carries the item level")
    test.eq(equipment[1].quality, 4, "equipment carries the quality")
    test.eq(equipment[1].icon, "interface/icons/inv_1", "equipment carries the icon")
    test.eq(equipment[1].link, "item:10001:0:0", "equipment carries the link for the tooltip")
    test.eq(equipment[19] ~= nil, true, "all equipped slots are read")
    local numericEquipment = Adapters.readers("titan", api({
        GetItemInfo = function(link)
            return "Item", link, 4, 226, 80, "Armor", "Misc", 1, "", 134400, 100
        end,
    }), titanRaidColumns).equipment()
    test.eq(numericEquipment[1].icon, 134400, "numeric item texture file IDs are retained")

    -- Raid-state reader uses GetSavedInstanceInfo's real tuple: the second
    -- value is a lockout id, while the 14th value is the instance id used by
    -- BGLite's catalog. The third value is the reset duration in seconds.
    local raidApi = api({
        GetNumSavedInstances = function() return 3 end,
        GetSavedInstanceInfo = function(index)
            if index == 1 then
                return "熔火之心", 900001, 3600, 3, true, false, 1, true,
                    40, "25人", 10, 10, nil, 409
            elseif index == 2 then
                return "毒蛇神殿", 900002, 7200, 3, true, false, 1, true,
                    25, "25人", 6, 6, nil, 548
            elseif index == 3 then
                return "风暴要塞", 900003, 5400, 3, true, false, 1, true,
                    25, "25人", 4, 2, nil, 550
            end
            return nil
        end,
    })
    local raidStates = Adapters.readers("titan", raidApi, titanRaidColumns).raidStates()
    test.eq(raidStates.MCtitan.completed, true, "a full lockout maps to its column and is complete")
    test.eq(raidStates.MCtitan.difficulty, 3, "raid difficulty is numeric")
    test.eq(raidStates.MCtitan.total, 10, "raid total encounters are read")
    test.eq(raidStates.MCtitan.progress, 10, "raid progress is read")
    test.eq(raidStates.MCtitan.resetsAt, 8600, "raid reset time is now plus remaining lockout")
    test.eq(raidStates.SSCtitan.progress, 6, "SSC progress stays on the SSC column")
    test.eq(raidStates.SSCtitan.total, 6, "SSC total stays on the SSC column")
    test.eq(raidStates.SSCtitan.completed, true, "a complete SSC lockout is complete")
    test.eq(raidStates.SSCtitan.resetsAt, 12200, "SSC keeps its own reset")
    test.eq(raidStates.TKtitan.progress, 2, "TK progress stays on the TK column")
    test.eq(raidStates.TKtitan.total, 4, "TK total stays on the TK column")
    test.eq(raidStates.TKtitan.completed, nil, "a partial TK lockout is not complete")
    test.eq(raidStates.TKtitan.resetsAt, 10400, "TK keeps its own reset")

    -- Retail raids lock per difficulty; the overview keeps the highest cleared
    -- difficulty (M > H > N) as one cell carrying an explicit letter.
    local retailCatalog = Catalog.forFamily("retail")
    local retailRaidApi = api({
        GetNumSavedInstances = function() return 3 end,
        GetSavedInstanceInfo = function(index)
            if index == 1 then
                return "梦境裂隙", 900101, 3600, 14, true, false, 1, true,
                    20, "普通", 6, 6, nil, 2939
            elseif index == 2 then
                return "梦境裂隙", 900102, 3600, 15, true, false, 1, true,
                    20, "英雄", 6, 3, nil, 2939
            elseif index == 3 then
                return "梦境裂隙", 900103, 3600, 16, true, false, 1, true,
                    20, "史诗", 6, 6, nil, 2939
            end
            return nil
        end,
    })
    local retailStates = Adapters.readers("retail", retailRaidApi,
        retailCatalog.raidColumns, retailCatalog.resourceColumns).raidStates()
    test.eq(retailStates.DR.difficultyLabel, "M", "retail keeps the highest cleared difficulty")
    test.eq(retailStates.DR.difficulty, 16, "retail records the mythic difficulty ID")
    test.eq(retailStates.DR.completed, nil, "without a per-boss list the aggregate never claims completion")

    -- A retail lockout with an unknown difficulty ID stays numeric and unlabelled
    -- rather than guessing a letter.
    local unknownDifficulty = Adapters.readers("retail", api({
        GetNumSavedInstances = function() return 1 end,
        GetSavedInstanceInfo = function()
            return "梦境裂隙", 900104, 3600, 7, true, false, 1, true,
                20, "未知", 6, 6, nil, 2939
        end,
    }), retailCatalog.raidColumns, retailCatalog.resourceColumns).raidStates()
    test.eq(unknownDifficulty.DR.difficulty, 7, "an unknown difficulty ID stays numeric")
    test.eq(unknownDifficulty.DR.difficultyLabel, nil, "an unknown difficulty ID has no label")

    -- Professions read the two primary skill lines into index-keyed entries.
    local profApi = api({
        GetProfessions = function() return 164, 165, nil, nil, nil, nil end,
        GetProfessionInfo = function(index)
            if index == 164 then return "锻造", "interface/icons/prof1", 450, 450, 0, 0, 164 end
            if index == 165 then return "工程", "interface/icons/prof2", 300, 450, 0, 0, 165 end
            return nil
        end,
    })
    local professions = Adapters.readers("titan", profApi, titanRaidColumns).professions()
    test.eq(professions[1].name, "锻造", "first profession name is read")
    test.eq(professions[1].skill, 450, "first profession skill is read")
    test.eq(professions[1].icon, "interface/icons/prof1", "first profession icon is read")
    test.eq(professions[1].skillLineId, 164, "first profession keeps Blizzard's stable skill-line id")
    test.eq(professions[2].name, "工程", "second profession name is read")
    local numericProfessions = Adapters.readers("titan", api({
        GetProfessions = function() return 164, nil, nil, nil, nil, nil end,
        GetProfessionInfo = function() return "锻造", 136241, 450, 450, 0, 0 end,
    }), titanRaidColumns).professions()
    test.eq(numericProfessions[1].icon, 136241, "numeric profession texture file IDs are retained")

    local classicProfessions = Adapters.readers("titan", api({
        GetProfessions = function() return nil end,
        GetProfessionInfo = function() return nil end,
        GetNumSkillLines = function() return 4 end,
        GetSkillLineInfo = function(index)
            if index == 1 then return "专业", true, true end
            if index == 2 then return "锻造", false, nil, 441, 0, 0, 450, true end
            if index == 3 then return "工程学", false, nil, 450, 0, 0, 450, true end
            return "烹饪", false, nil, 450, 0, 0, 450, false
        end,
        GetSpellTexture = function(name) return "interface/icons/" .. name end,
    }), titanRaidColumns).professions()
    test.eq(#classicProfessions, 2, "classic skill lines fall back to the two primary professions")
    test.eq(classicProfessions[1].name, "锻造", "classic fallback retains the profession name")
    test.eq(classicProfessions[1].skill, 441, "classic fallback retains the skill rank")
    test.eq(classicProfessions[1].icon, "interface/icons/锻造", "classic fallback resolves an available icon")
    test.eq(classicProfessions[2].name, "工程学", "secondary skills are excluded from the fallback")

    -- Titan resources use the verified game IDs and table-returning currency API.
    local resources = Adapters.readers("titan", api({
        C_CurrencyInfo = {
            GetCurrencyInfo = function(id)
                local amounts = { [3403] = 12, [3406] = 34, [161] = 56, [1900] = 78, [1901] = 90 }
                return { quantity = amounts[id] or 0 }
            end,
        },
        GetItemCount = function(id)
            if id == 255103 then return 1 end
            if id == 265340 then return 2 end
            return 0
        end,
    }), titanRaidColumns, Catalog.forFamily("titan").resourceColumns).resources()
    test.eq(resources.currencies.honor, 90, "Titan honor uses currency 1901")
    test.eq(resources.currencies.titanEmber, 12, "Titan ember uses currency 3403")
    test.eq(resources.currencies.titanShard, 34, "Titan shard uses currency 3406")
    test.eq(resources.currencies.stoneKeeper, 56, "Stone Keeper shards use currency 161")
    test.eq(resources.currencies.arena, 78, "Titan arena points use currency 1900")
    test.eq(resources.items["legendary:255103"], 1, "owned legendary items are tracked by item id")
    test.eq(resources.items["upgrade:265340"], 2, "legendary upgrade items are tracked by item id")

    local scopedCalls = { currency = 0, item = 0 }
    local currencyOnly = Adapters.readers("titan", api({
        C_CurrencyInfo = { GetCurrencyInfo = function()
            scopedCalls.currency = scopedCalls.currency + 1
            return { quantity = 1 }
        end },
        GetItemCount = function()
            scopedCalls.item = scopedCalls.item + 1
            return 1
        end,
    }), titanRaidColumns, Catalog.forFamily("titan").resourceColumns).resources({ currencies = true })
    test.eq(type(currencyOnly.currencies), "table", "currency refresh returns the currency section")
    test.eq(scopedCalls.currency > 0, true, "currency refresh calls currency APIs")
    test.eq(scopedCalls.item, 0, "currency refresh skips bag item APIs")
    test.eq(currencyOnly.items, nil, "currency refresh omits the unrequested item section")

    scopedCalls = { currency = 0, item = 0 }
    local itemsOnly = Adapters.readers("titan", api({
        C_CurrencyInfo = { GetCurrencyInfo = function()
            scopedCalls.currency = scopedCalls.currency + 1
            return { quantity = 1 }
        end },
        GetItemCount = function()
            scopedCalls.item = scopedCalls.item + 1
            return 0
        end,
    }), titanRaidColumns, Catalog.forFamily("titan").resourceColumns).resources({ items = true })
    test.eq(scopedCalls.item > 0, true, "bag refresh calls item-count APIs")
    test.eq(scopedCalls.currency, 0, "bag refresh skips currency APIs")
    test.eq(itemsOnly, nil, "an empty scoped bag read safely returns no values")

    local vanillaCatalog = Catalog.forFamily("vanilla")
    local vanillaResources = Adapters.readers("vanilla", api({
        UnitHonor = function() return 999 end,
    }), vanillaCatalog.raidColumns, vanillaCatalog.resourceColumns).resources()
    test.eq(vanillaResources, nil,
        "a family does not collect honor or currencies absent from its explicit resource whitelist")

    -- Rested XP, item counts and profession cooldowns are read only when the
    -- family's explicit resource whitelist declares them.
    local vanillaFull = Adapters.readers("vanilla", api({
        GetTime = function() return 1000 end,
        IsPlayerSpell = function() return true end,
        GetXPExhaustion = function() return 4200 end,
        GetItemCount = function(id) return (id == 22726 and 12) or (id == 15846 and 1) or 0 end,
        GetItemCooldown = function() return 0, 0, true end,
        GetSpellCooldown = function(id)
            if id == 17187 then return 1000, 7200 end
            return 0, 0
        end,
    }), vanillaCatalog.raidColumns, vanillaCatalog.resourceColumns).resources()
    test.eq(vanillaFull.currencies.restXp, nil, "raw rested XP is replaced by the independent percentage snapshot")
    test.eq(vanillaFull.items.atieshFragment, 12, "vanilla reads the Atiesh fragment by item id")
    test.eq(vanillaFull.professionCooldowns.transmute.endsAt, 12200,
        "a cooling transmute converts the relative cooldown end into epoch time")
    test.eq(vanillaFull.professionCooldowns.saltShaker.ready, true, "a zero-duration cooldown is ready")
    test.eq(vanillaFull.professionCooldowns.mooncloth.ready, true, "the third vanilla cooldown is ready when idle")

    -- The modern C_Spell table form is preferred over the legacy call.
    local modernCd = Adapters.readers("vanilla", api({
        GetTime = function() return 1000 end,
        IsPlayerSpell = function() return true end,
        GetSpellCooldown = false,
        C_Spell = { GetSpellCooldown = function(id)
            return { startTime = 1000, duration = 7200, isEnabled = true }
        end },
    }), vanillaCatalog.raidColumns, vanillaCatalog.resourceColumns).resources()
    test.eq(modernCd.professionCooldowns.transmute.endsAt, 12200,
        "the modern C_Spell cooldown API is preferred and converted to epoch time")

    -- Profession spell names are globally resolvable, so collection must use
    -- the current character's primary skill line rather than treating every
    -- configured recipe as learned and ready.
    local mopCatalog = Catalog.forFamily("mop")
    local mopProfessionCooldowns = Adapters.readers("mop", api({
        GetProfessions = function() return 7 end,
        GetProfessionInfo = function()
            return "锻造", 136241, 600, 600, 1, 0, 164
        end,
        IsPlayerSpell = function(spellId) return spellId == 138646 end,
        GetSpellCooldown = function() return 0, 0 end,
    }), mopCatalog.raidColumns, mopCatalog.resourceColumns).resources({ professionCooldowns = true })
    test.eq(mopProfessionCooldowns.professionCooldowns.lightningSteelIngot.ready, true,
        "the learned primary profession exposes its ready cooldown")
    test.eq(mopProfessionCooldowns.professionCooldowns.transmuteLivingSteel, nil,
        "an unlearned profession never produces a false ready checkmark")

    local unlearnedRecipe = Adapters.readers("mop", api({
        GetProfessions = function() return 7 end,
        GetProfessionInfo = function() return "炼金", 136240, 600, 600, 1, 0, 171 end,
        IsPlayerSpell = function() return false end,
        GetSpellCooldown = function() return 0, 0 end,
    }), mopCatalog.raidColumns, mopCatalog.resourceColumns).resources({ professionCooldowns = true })
    test.eq(unlearnedRecipe, nil,
        "an owned profession without the configured recipe never produces a false ready checkmark")

    -- Missing rest-XP, item and cooldown APIs leave those columns empty.
    local noVanillaApi = api({ GetXPExhaustion = false, GetItemCount = false, GetSpellCooldown = false })
    test.eq(Adapters.readers("vanilla", noVanillaApi,
        vanillaCatalog.raidColumns, vanillaCatalog.resourceColumns).resources(), nil,
        "missing vanilla resource APIs yield no resources")

    -- TBC reads badges by item id, honor via UnitHonor and arena via currency 1900.
    local tbcResources = Adapters.readers("tbc", api({
        GetItemCount = function(id) return id == 29434 and 40 or 0 end,
        UnitHonor = function() return 2500 end,
        C_CurrencyInfo = { GetCurrencyInfo = function(id)
            return id == 1900 and { quantity = 1500 } or { quantity = 0 }
        end },
    }), Catalog.forFamily("tbc").raidColumns, Catalog.forFamily("tbc").resourceColumns).resources()
    test.eq(tbcResources.items.badgeOfJustice, 40, "tbc reads badges by item id")
    test.eq(tbcResources.currencies.honor, 2500, "tbc reads honor via UnitHonor")
    test.eq(tbcResources.currencies.arenaPoints, 1500, "tbc reads arena points via currency 1900")

    -- MoP reads capped currencies as records carrying the weekly caps; a
    -- legacy family with the same API still stores a plain count.
    local mopResources = Adapters.readers("mop", api({
        C_CurrencyInfo = { GetCurrencyInfo = function(id)
            if id == 396 then
                return { quantity = 3900, maxQuantity = 6400, quantityEarnedThisWeek = 160000, maxWeeklyQuantity = 0 }
            end
            if id == 395 then return { quantity = 500, maxQuantity = 4000 } end
            return nil
        end },
    }), Catalog.forFamily("mop").raidColumns, Catalog.forFamily("mop").resourceColumns).resources()
    test.eq(mopResources.currencies.valor.quantity, 3900, "MoP Valor records its quantity")
    test.eq(mopResources.currencies.valor.maxQuantity, 6400, "MoP Valor records its maximum")
    test.eq(mopResources.currencies.valor.quantityEarnedThisWeek, 1600,
        "MoP Valor normalizes the client weekly amount from hundredths")
    test.eq(mopResources.currencies.valor.maxWeeklyQuantity, nil,
        "an API placeholder zero is not exposed as a real weekly cap")
    test.eq(mopResources.currencies.justice.quantity, 500, "MoP Justice records its quantity")
    test.eq(mopResources.currencies.justice.maxQuantity, 4000, "MoP Justice records its maximum")
    test.eq(mopResources.currencies.justice.maxWeeklyQuantity, nil, "an absent cap stays empty")
    local fixedValor = Adapters.readers("mop", api({
        C_CurrencyInfo = { GetCurrencyInfo = function(id)
            if id == 396 then
                return { quantity = 3900, maxQuantity = 6400, quantityEarnedThisWeek = 1600 }
            end
        end },
    }), Catalog.forFamily("mop").raidColumns, Catalog.forFamily("mop").resourceColumns).resources()
    test.eq(fixedValor.currencies.valor.quantityEarnedThisWeek, 1600,
        "a client that already returns whole Valor points is left unchanged")
    local mopMissing = Adapters.readers("mop", api({ C_CurrencyInfo = false }),
        Catalog.forFamily("mop").raidColumns, Catalog.forFamily("mop").resourceColumns).resources()
    test.eq(mopMissing.currencies.valor, nil, "missing MoP currency API records no Valor")

    -- MoP routine progress reads only the current character. The daily first
    -- reward comes from Blizzard's LFG doneToday flag; weekly world bosses use
    -- the official BGLite quest ids and the client's weekly reset boundary.
    local mopActivities = Adapters.readers("mop", api({
        GetNumRandomDungeons = function() return 2 end,
        GetLFGRandomDungeonInfo = function(index)
            if index == 1 then return 9001, "随机天神地下城" end
            return 9002, "随机英雄地下城"
        end,
        GetLFGDungeonRewards = function(id) return id == 9001 end,
        GetQuestResetTime = function() return 3600 end,
        C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 7200 end },
        C_QuestLog = { IsQuestFlaggedCompleted = function(id) return id == 33117 end },
    }), Catalog.forFamily("mop").raidColumns, Catalog.forFamily("mop").resourceColumns).activities()
    test.eq(mopActivities.celestialFirst.status, "completed", "daily first reward reads the LFG completion flag")
    test.eq(mopActivities.celestialFirst.resetsAt, 8600, "daily first reward expires at the daily reset")
    test.eq(mopActivities.augustCelestials.status, "completed", "Celestials read as completed")
    test.eq(mopActivities.ordos.status, "incomplete", "Ordos reads as incomplete")
    test.eq(mopActivities.ordos.resetsAt, 12200, "world-boss flags expire at weekly reset")
    test.eq(mopActivities.farmHarvest.status, "unknown", "farm harvest is explicit unknown")
    test.eq(mopActivities.farmHarvest.reason, "farm-observation-required", "farm unknown explains the evidence gap")

    local farmLootApi = api({
        GetSubZoneText = function() return "日歌农场" end,
        LOOT_ITEM_SELF = "你获得了物品：%s。",
        LOOT_ITEM_SELF_MULTIPLE = "你获得了物品：%sx%d。",
        LOOT_ITEM_PUSHED_SELF = "你获得了物品：%s。",
        LOOT_ITEM_PUSHED_SELF_MULTIPLE = "你获得了物品：%sx%d。",
    })
    local cabbage = "|cff1eff00|Hitem:74840::::::::90:::::|h[绿色卷心菜]|h|r"
    test.eq(Adapters.isFarmHarvestLoot(farmLootApi, "mop", "你获得了物品：" .. cabbage .. "x5。"), true,
        "the current character's crop loot at Sunsong Ranch is a harvest observation")
    local multipleOnlyApi = api({
        GetSubZoneText = function() return "日歌农场" end,
        LOOT_ITEM_SELF = false,
        LOOT_ITEM_PUSHED_SELF = false,
        LOOT_ITEM_SELF_MULTIPLE = "你获得了物品：%sx%d。",
        LOOT_ITEM_PUSHED_SELF_MULTIPLE = false,
    })
    test.eq(Adapters.isFarmHarvestLoot(multipleOnlyApi, "mop", "你获得了物品：" .. cabbage .. "x5。"), true,
        "the localized multiple-loot format works without relying on the single-item fallback")
    test.eq(Adapters.isFarmHarvestLoot(farmLootApi, "mop", "玩家甲获得了物品：" .. cabbage .. "x5。"), false,
        "another player's loot never marks the current character's farm")
    farmLootApi.GetSubZoneText = function() return "半山" end
    test.eq(Adapters.isFarmHarvestLoot(farmLootApi, "mop", "你获得了物品：" .. cabbage .. "x5。"), false,
        "crop loot outside Sunsong Ranch is not treated as a harvest")
    farmLootApi.GetSubZoneText = function() return "日歌农场" end
    local ordinaryItem = "|cff1eff00|Hitem:99999::::::::90:::::|h[普通物品]|h|r"
    test.eq(Adapters.isFarmHarvestLoot(farmLootApi, "mop", "你获得了物品：" .. ordinaryItem .. "x5。"), false,
        "unrelated self loot at the farm is ignored")

    local missingActivities = Adapters.readers("mop", api({
        GetNumRandomDungeons = false, GetLFGRandomDungeonInfo = false,
        GetLFGDungeonRewards = false, GetQuestResetTime = false,
        C_DateAndTime = false, C_QuestLog = false,
    }), Catalog.forFamily("mop").raidColumns, Catalog.forFamily("mop").resourceColumns).activities()
    test.eq(missingActivities.farmHarvest.status, "unknown", "farm remains honest when every progress API is absent")
    test.eq(missingActivities.celestialFirst, nil, "missing LFG APIs never fabricate an incomplete daily")
    test.eq(missingActivities.augustCelestials, nil, "missing quest APIs never fabricate a world-boss result")

    local noMatchingDungeon = Adapters.readers("mop", api({
        GetNumRandomDungeons = function() return 1 end,
        GetLFGRandomDungeonInfo = function() return 9002, "随机英雄地下城" end,
        GetLFGDungeonRewards = function() return false end,
        GetQuestResetTime = function() return 3600 end,
        C_DateAndTime = false, C_QuestLog = false,
    }), Catalog.forFamily("mop").raidColumns, Catalog.forFamily("mop").resourceColumns).activities()
    test.eq(noMatchingDungeon.celestialFirst.status, "unknown", "a present LFG API without the target stays unknown")
    test.eq(noMatchingDungeon.celestialFirst.reason, "no-matching-dungeon", "the unknown daily records its reason")

    local unreadableReward = Adapters.readers("mop", api({
        GetNumRandomDungeons = function() return 1 end,
        GetLFGRandomDungeonInfo = function() return 9001, "随机天神地下城" end,
        GetLFGDungeonRewards = function() return nil end,
        GetQuestResetTime = function() return 3600 end,
        C_DateAndTime = false, C_QuestLog = false,
    }), Catalog.forFamily("mop").raidColumns, Catalog.forFamily("mop").resourceColumns).activities()
    test.eq(unreadableReward.celestialFirst.status, "unknown", "a nil reward result never becomes not complete")
    test.eq(unreadableReward.celestialFirst.reason, "unreadable-lfg-reward", "the unreadable reward is explained")

    -- Missing, non-function or throwing APIs degrade to nil, never an error.
    local degraded = Adapters.readers("titan", api({
        UnitName = function() error("protected") end,
        GetRealmID = function() return "not-a-number" end,
        GetMoney = false,
        GetInventoryItemLink = false,
        GetNumSavedInstances = false,
        GetProfessions = false,
        UnitHonor = false,
    }), titanRaidColumns)
    test.eq(degraded.playerName(), nil, "a throwing name API yields nil")
    test.eq(degraded.realmId(), nil, "a non-numeric realm id yields nil")
    test.eq(degraded.money(), nil, "a missing money API yields nil")
    test.eq(degraded.equipment(), nil, "a missing equipment API yields nil")
    test.eq(degraded.raidStates(), nil, "a missing saved-instance API yields nil")
    test.eq(degraded.professions(), nil, "a missing profession API yields nil")
    test.eq(degraded.resources(), nil, "a missing honor API yields nil")

    -- No reader accepts a unit token or another player's name.
    local received = {}
    local probe = api({
        UnitName = function(unit) received[#received + 1] = unit return "Piti" end,
        UnitFactionGroup = function(unit) received[#received + 1] = unit return "Alliance" end,
        UnitClass = function(unit) received[#received + 1] = unit return "猎人", "HUNTER" end,
        UnitLevel = function(unit) received[#received + 1] = unit return 80 end,
        UnitHonor = function(unit) received[#received + 1] = unit return 15 end,
        GetInventoryItemLink = function(unit, slot) received[#received + 1] = unit return nil end,
    })
    local probeEnv = Adapters.readers("titan", probe, titanRaidColumns)
    probeEnv.playerName(); probeEnv.faction(); probeEnv.class(); probeEnv.level()
    probeEnv.resources(); probeEnv.equipment()
    for _, arg in ipairs(received) do
        test.eq(arg, "player", "readers address only the player unit")
    end
end

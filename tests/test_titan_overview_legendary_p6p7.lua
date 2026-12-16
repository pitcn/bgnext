return function(test)
    -- Titan character overview: the "已有" (legendary) and "升级" (upgrade)
    -- columns must cover the P6 and P7 legendary families and upgrade items
    -- that the Titan loot catalogs already know about.
    BG = { BGNext = {} }
    local Adapters = dofile("Core/BGNext/OwnCharactersAdapters.lua")
    local Catalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")
    local titan = Catalog.forFamily("titan")

    local function readItems(owned)
        return Adapters.readResources({
            GetItemCount = function(id) return owned[id] or 0 end,
        }, "titan", titan.resourceColumns).items
    end

    -- P6 upgrade originals (DB_Loot_Titan_P6.lua zaXiangItems / ExchangeItems keys)
    local p6Upgrades = { 270148, 270149, 270150, 270156, 270157, 270158 }
    -- P7 legendary upgrade materials (DB_Loot_Titan_P7.lua p7LegendaryUpgrades)
    local p7Upgrades = { 270908, 270907, 270906, 270902, 270904, 270903, 270905 }
    -- Earlier upgrade items already tracked before this change.
    local oldUpgrades = {
        265340, 265524, 267339, 269664, 265335, 265523, 267338, 269667,
        265526, 267335, 269669, 267340, 269665, 269670,
    }

    local owned = {}
    for _, list in ipairs({ p6Upgrades, p7Upgrades, oldUpgrades }) do
        for _, id in ipairs(list) do owned[id] = 1 end
    end
    local items = readItems(owned)
    for _, id in ipairs(oldUpgrades) do
        test.eq(items["upgrade:" .. id], 1, "existing upgrade item still tracked " .. id)
    end
    for _, id in ipairs(p6Upgrades) do
        test.eq(items["upgrade:" .. id], 1, "P6 upgrade original tracked " .. id)
    end
    for _, id in ipairs(p7Upgrades) do
        test.eq(items["upgrade:" .. id], 1, "P7 upgrade material tracked " .. id)
    end

    -- P6 索利达尔，群星之怒: 269842 is the 270158 exchange reward; 269845-269849
    -- are its higher item-level variants. Same family as the original 34334.
    local thoridal = { 269849, 269848, 269847, 269846, 269845, 269842 }
    for _, id in ipairs(thoridal) do
        local single = readItems({ [id] = 1 })
        test.eq(single["legendary:" .. id], 1, "Titan Thoridal variant tracked " .. id)
    end
    local both = readItems({ [269842] = 1, [269849] = 1, [34334] = 1 })
    local shown = 0
    for _, id in ipairs(thoridal) do if both["legendary:" .. id] then shown = shown + 1 end end
    if both["legendary:34334"] then shown = shown + 1 end
    test.eq(shown, 1, "Thoridal family shows only one owned variant")
    test.eq(both["legendary:269849"], 1, "highest Thoridal variant is the one shown")

    -- P6 瓦兰奈尔，远古王者之锤 (Val'anyr): Titan has two families, healer
    -- (spell power, 270182-270186 + original 46017) and DPS (agility,
    -- 287184-287188 + original 287189). Verified in ItemSparse of the Titan
    -- build 3.80.2.71312 (wowdata, wow_classic_titan).
    local function readItemsOrEmpty(owned)
        local result = Adapters.readResources({
            GetItemCount = function(id) return owned[id] or 0 end,
        }, "titan", titan.resourceColumns)
        return result and result.items or {}
    end
    local valanyrHealer = { 270186, 270185, 270184, 270183, 270182, 46017 }
    local valanyrDps = { 287188, 287187, 287186, 287185, 287184, 287189 }
    -- P7 战歌回荡，格罗玛什之戒: base 292883 plus four upgrade variants.
    local grommashRing = { 292900, 292899, 292898, 292897, 292883 }
    -- P7 魔法旋涡，麦迪文披风 / 圣光壁垒，乌瑟尔肩铠 (ItemSparse, Titan 3.80.2.71312).
    local medivhCloak = { 292925, 292924, 292917, 292902 }
    local utherShoulders = { 292928, 292927, 292926 }
    for name, family in pairs({ valanyrHealer = valanyrHealer, valanyrDps = valanyrDps, grommashRing = grommashRing, medivhCloak = medivhCloak, utherShoulders = utherShoulders }) do
        for _, id in ipairs(family) do
            local single = readItemsOrEmpty({ [id] = 1 })
            test.eq(single["legendary:" .. id], 1, name .. " variant tracked " .. id)
        end
        local all = {}
        for _, id in ipairs(family) do all[id] = 1 end
        local shownIds = {}
        for _, id in ipairs(family) do
            if readItemsOrEmpty(all)["legendary:" .. id] then shownIds[#shownIds + 1] = id end
        end
        test.eq(#shownIds, 1, name .. " family shows only one owned variant")
        test.eq(shownIds[1], family[1], name .. " shows the highest owned variant")
    end
    -- Healer and DPS maces are separate families: owning both shows both.
    local bothMaces = readItemsOrEmpty({ [270186] = 1, [287188] = 1 })
    test.eq(bothMaces["legendary:270186"], 1, "healer mace shown alongside DPS mace")
    test.eq(bothMaces["legendary:287188"], 1, "DPS mace shown alongside healer mace")

    -- Non-Titan families never get the Titan legendary list.
    local forever = Catalog.forFamily("forever")
    local foreverResult = Adapters.readResources({
        GetItemCount = function() return 1 end,
    }, "forever", forever.resourceColumns)
    local foreverItems = foreverResult and foreverResult.items or {}
    for _, id in ipairs({ 46017, 270186, 287188, 292900, 292883, 292925, 292902, 292928, 292926 }) do
        test.eq(foreverItems["legendary:" .. id], nil, "non-Titan family has no legendary:" .. id)
    end
end

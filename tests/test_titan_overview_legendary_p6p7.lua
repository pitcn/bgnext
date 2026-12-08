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
end
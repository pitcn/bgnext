return function(test)
    -- Player feedback: "能看各角色专业CD吗". The overview already keeps a profession
    -- cooldown column visible when any stored snapshot holds that cooldown, but the
    -- settings page only offered its checkbox when the *currently logged-in*
    -- character could read a cooldown. On a default-hidden client (Titan, MoP) a
    -- player on a character without a cooldown recipe therefore had no way to turn
    -- the column on. The settings page must use the same stored-snapshot rule.
    local oldBG = BG
    local ok, err = pcall(function()
        BG = { BGNext = {} }
        dofile("Core/BGNext/OwnCharactersAdapters.lua")
        local Catalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")
        local Settings = dofile("Core/BGNext/RoleOverviewSettings.lua")

        for _, family in ipairs({ "titan", "mop" }) do
            local catalog = Catalog.forFamily(family)
            local entryKey
            for _, column in ipairs(catalog.resourceColumns) do
                if column.id == "professionCd" then entryKey = column.source.entries[1].key end
            end
            test.eq(entryKey ~= nil, true, family .. " declares the merged profession cooldown column")

            -- The current character can read nothing (no recipe, no profession).
            local blind = Settings.availableColumns(family, catalog, {})
            test.eq(blind("resource", "professionCd"), false,
                family .. ": no readable cooldown and no stored data keeps the checkbox hidden")

            local stored = { { professionCooldowns = { [entryKey] = { ready = true } } } }
            local withStored = Settings.availableColumns(family, catalog, {}, stored)
            test.eq(withStored("resource", "professionCd"), true,
                family .. ": a stored cooldown from another character offers the checkbox")

            local unrelated = { { professionCooldowns = { notACooldown = { ready = true } } } }
            local withUnrelated = Settings.availableColumns(family, catalog, {}, unrelated)
            test.eq(withUnrelated("resource", "professionCd"), false,
                family .. ": unrelated stored keys do not offer the checkbox")

            -- Stored cooldowns never make an unreadable column of another kind available.
            test.eq(withStored("resource", "money"), false,
                family .. ": the stored-cooldown rule is limited to the cooldown list column")
        end
    end)
    BG = oldBG
    if not ok then error(err, 0) end
end

-- Lists the item and spell ids that catalog source lines can show, per client family.
-- Usage (repository root): lua tools/list-item-library-ids.lua > ids.json
-- Maintenance input for tools/dump-item-library-names.py; not shipped.
local load = dofile('tests/item_library_real_data.lua')()
GetLocale = function() return 'zhCN' end
local function sorted(set)
    local list = {}
    for id in pairs(set) do list[#list + 1] = id end
    table.sort(list)
    return '[' .. table.concat(list, ',') .. ']'
end
local parts = {}
for _, family in ipairs({{'IsForever', 'forever'}, {'IsTitan', 'titan'}}) do
    local _, rows = load(family[1])
    local items, spells = {}, {}
    for _, row in ipairs(rows) do
        for _, source in ipairs(row.sources) do
            if source.tokenId then items[source.tokenId] = true end
            if source.otherItemId then items[source.otherItemId] = true end
            if source.spellId then spells[source.spellId] = true end
        end
    end
    parts[#parts + 1] = string.format('"%s":{"items":%s,"spells":%s}', family[2], sorted(items), sorted(spells))
end
print('{' .. table.concat(parts, ',') .. '}')

-- Player-visible names for catalog sources. Official client names are generated into
-- ItemLibraryNamesData.lua; this module never guesses or shows internal identifiers.
local _, ns = ...
local L = ns and ns.L or setmetatable({}, {__index=function(_,key) return key end})
BG = BG or {}
BG.BGNext = BG.BGNext or {}
local M = {}

local neutral = {
    boss = '未收录中文名的首领', npc = '未收录中文名的NPC', place = '未收录中文名的地点',
    quest = '未收录中文名的任务', other = '未收录中文名的来源',
    item = '未收录中文名的物品', spell = '未收录中文名的法术',
}

function M.chinese()
    local getter = type(GetLocale) == 'function' and GetLocale
    local locale = getter and getter() or nil
    return locale == 'zhCN' or locale == 'zhTW'
end

function M.family(bg)
    bg = bg or BG
    return bg.IsForever and 'forever' or 'titan'
end

-- Expands the placeholders written by tools/prepare-item-library-names.py.
function M.expand(text, professions)
    if type(text) ~= 'string' or not text:find('{', 1, true) then return text or '' end
    return (text:gsub('{(%a+):?(%d*)}', function(kind, number)
        if kind == 'skill' then
            local name = professions and professions[tonumber(number)]
            return name or L[neutral.other]
        elseif kind == 'rank' then
            return string.format(L['军衔 %d'], tonumber(number) or 0)
        elseif kind == 'upgrade' then
            return L['PVP 装备升级']
        end
        return L[neutral[kind] or neutral.other]
    end))
end

-- Official client names of the items and spells a source line mentions (token, extra item,
-- recipe spell). The packaged table comes first; the running client's own localized name is
-- the fallback for ids the table does not cover. No id is ever shown to the player.
local function clientName(kind, id)
    local ok, name
    if kind == 'item' then
        local getter = C_Item and C_Item.GetItemNameByID or GetItemInfo
        if type(getter) == 'function' then ok, name = pcall(getter, id) end
    else
        local getter = C_Spell and C_Spell.GetSpellName or GetSpellInfo
        if type(getter) == 'function' then ok, name = pcall(getter, id) end
    end
    if ok and type(name) == 'string' and name ~= '' then return name end
end

function M.idName(kind, id, family)
    local data = BG.BGNext.ItemLibraryNamesData
    data = data and data[family or M.family()]
    local table = data and data[kind == 'item' and 'items' or 'spells']
    local entry = table and table[tonumber(id)]
    local name = entry and (M.chinese() and entry[1] or entry[2])
    if name and name ~= '' then return name end
    return clientName(kind, tonumber(id)) or L[neutral[kind]]
end

local function entryText(entry, professions)
    if not entry then return nil end
    return M.expand(M.chinese() and entry[1] or entry[2], professions)
end

-- Display text for source.detail; '' when the category/other columns already say enough.
function M.detail(source, professions, family)
    local data = BG.BGNext.ItemLibraryNamesData
    data = data and data[family or M.family()]
    local detail = source.detail or ''
    if source.skillLine then return professions and professions[source.skillLine] or L['专业'] end
    if source.raidId == 'miaoying' then
        local text = entryText(data and data.details[(source.category or '') .. '|' .. detail], professions)
        if text then return text end
        return M.expand('{other}')
    end
    if source.category == 'currency' then
        local entry = data and data.currencies[tonumber(source.currencyId or detail)]
        return entryText(entry) or L['货币']
    end
    if source.category == 'reputation' then
        local faction = tostring(detail):match('^(%d+):%d+$')
        local entry = faction and data and data.factions[tonumber(faction)]
        return entryText(entry) or L['声望']
    end
    if source.category == 'exchange' and tostring(detail):match('^token:%d+$') then return '' end
    if detail ~= '' then return L[detail] end
    return detail
end

-- One complete source line. ctx supplies the UI-owned names: L, categories, raids, professions,
-- difficulty(code) and boss(source).
function M.sourceLabel(source, ctx)
    local text = ctx.L
    local parts = {ctx.categories[source.category] or text['其他来源'], ctx.raids[source.raidId] or text['其他来源']}
    if source.bossIndex then
        parts[#parts + 1] = ctx.boss(source) or string.format(text['首领 %d'], source.bossIndex)
    else
        local detail = M.detail(source, ctx.professions)
        if detail ~= '' then parts[#parts + 1] = detail end
    end
    if source.difficulty then parts[#parts + 1] = ctx.difficulty(source.difficulty) end
    if source.tokenId then parts[#parts + 1] = string.format(text['兑换物 %s'], M.idName('item', source.tokenId)) end
    if source.count then parts[#parts + 1] = string.format(text['数量 %d'], source.count) end
    if source.otherItemId then
        parts[#parts + 1] = string.format(text['另需物品 %s × %d'], M.idName('item', source.otherItemId), source.otherCount or 0)
    end
    if source.spellId then
        parts[#parts + 1] = string.format(text['配方技能 %s（获取条件待核）'], M.idName('spell', source.spellId))
    end
    return table.concat(parts, ' / ')
end

BG.BGNext.ItemLibraryNames = M
return M

-- BGNext Forever declarations. Game identifiers only; see docs/design/2026-11-13-forever-raids.md.
if not BG.IsForever then return end
local _, ns = ...
local L = ns.L
BG.ForeverRaids = {
    { id = "UBRSforever", mapID = 229, phase = "P0", players = 10, requiresRaid = true,
      name = L["黑石塔上层"], rows = { 4, 3, 3, 3, 3, 4, 3, 4, 3 }, bosses = {
        L["烈焰卫士艾博希尔"],
        L["索拉卡·火冠"],
        L["杰德"],
        L["古拉鲁克"],
        L["盖斯"],
        L["大酋长雷德·黑手"],
        L["比斯巨兽"],
        L["达基萨斯将军"],
        L["瓦塔拉克公爵"],
    } },
    { id = "BDforever", mapID = 3052, phase = "P1", players = 10,
      name = L["深穴"], bosses = {
        L["寒嚎"],
        L["长者纠爪"],
        L["恐网者卡利斯"],
        L["悲伤之井"],
        L["阿梅斯拉克斯"],
        L["德利纳尔·歌木"],
        L["拉弗斯与达莉莎"],
        L["索尼娅·暗影之谷"],
    } },
    { id = "HSforever", mapID = 2981, phase = "P1", players = 20,
      name = L["海加尔峰"], bosses = {
        L["班达拉尔"],
        L["腐朽古树"],
        L["迷时军团"],
        L["希尔维斯翠丝·暮歌"],
        L["老暮暗潜伏者"],
        L["深渊者加拉里斯"],
        L["鬼影缠身的卡斯里斯"],
        L["阿娜拉·寒风"],
        L["长者敏德雷尔"],
        L["追踪者静风"],
        L["荆棘议会"],
        L["缚梦者尼苏斯"],
        L["荒野之王"],
    } },
    { id = "ONYforever", mapID = 249, phase = "P1", players = 40,
      name = L["奥妮克希亚的巢穴"], bosses = {
        L["奥妮克希亚"],
    } },
}

local raids = BG.ForeverRaids
local compactRows = { [10] = 2, [20] = 4 }
function BG.ForeverRaidActive(fb, inRaid)
    for _, raid in ipairs(raids) do
        if raid.id == fb and raid.requiresRaid then
            return inRaid == true
        end
    end
    return true
end

-- SavedVariables becomes available before ADDON_LOADED. Keep any occupied
-- bill row visible rather than truncating a ledger when adopting compact rows.
local fields = { zhuangbei = true, maijia = true, jine = true, qiankuan = true,
    loot = true, itemLevel = true, bindOnEquip = true, guanzhu = true }

local function lastOccupiedRow(boss)
    local last = 0
    if type(boss) == "table" then
        for key, value in pairs(boss) do
            if type(key) == "string" and value ~= "" and value ~= false then
                local field, suffix = key:match("^(%a+)(%d+)$")
                local row = tonumber(suffix)
                if fields[field] and row and row <= BG.Maxi then last = math.max(last, row) end
            end
        end
    end
    return last
end

-- A bundled trade keeps its bill coordinates even if the cell text was cleared.
local function lastBundledRows(raid, bundles)
    local last = {}
    if type(bundles) ~= "table" then return last end
    for _, bundle in ipairs(bundles) do
        if type(bundle) == "table" then
            for _, item in ipairs(bundle) do
                if type(item) == "table" and item.FB == raid.id then
                    local b, i = item.b, item.i
                    if raid.bosses[b] and type(i) == "number" and i % 1 == 0 and i >= 1 and i <= BG.Maxi then
                        last[b] = math.max(last[b] or 0, i)
                    end
                end
            end
        end
    end
    return last
end

BG.Init(function()
    for _, raid in ipairs(raids) do
        -- Raids with declared per-boss rows (UBRS) keep them; others compact.
        local limit = raid.id == "ONYforever" and 10 or compactRows[raid.players]
        local slots = ns.Maxi and ns.Maxi[raid.id]
        if limit and slots then
            local saved = type(BiaoGe) == "table" and BiaoGe[raid.id]
            if type(saved) ~= "table" then saved = {} end
            local bundled = lastBundledRows(raid, saved.tradeTbl)
            for b = 1, #raid.bosses do
                local last = math.max(lastOccupiedRow(saved["boss" .. b]), bundled[b] or 0)
                local original = slots[b] -- capacity supplied by AddDB, before compaction
                local rows = raid.rows and raid.rows[b] or limit
                local previousRows = rows
                if b == #raid.bosses then rows = rows + 2 end
                if last > original then BG.FBHeight[raid.id] = 960 end
                slots[b] = last > previousRows and math.max(rows, original, last) or rows
            end
        end
    end
end)

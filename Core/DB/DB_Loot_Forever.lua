-- A deliberately small reference equipment selection, not a complete or
-- verified Forever drop table. No probabilities, stats, third-party code,
-- private table layouts or assets are imported. See the provenance notes.
if not BG.IsForever then return end

BG.Loot.encounterID = BG.Loot.encounterID or {}
-- Exact DungeonEncounter rows in the local 1.60.1.70938 client. Optional
-- bosses without an encounter row deliberately have an empty event list.
BG.Loot.encounterID.UBRSforever = {
    { 3062 }, {}, {}, {}, {}, { 3063 }, { 3068 }, { 3069 }, { 3070 },
}
BG.Loot.encounterID.ONYforever = { { 1084 } }

for _, raid in ipairs(BG.ForeverRaids) do
    for b = 1, #raid.bosses + 1 do
        BG.Loot[raid.id].N["boss" .. b] = {}
    end
end

local loot = BG.Loot.UBRSforever.N
-- Equipment only. Quests, recipes and uncertain additions stay out of this
-- initial reference pool. Boss order is BGNext's own ledger order.
loot.boss1 = { 12905, 12926, 12927, 12929, 16672 }
loot.boss2 = { 12589, 12603, 12606, 12609, 16695 }
loot.boss3 = { 12604, 12605, 12930 }
loot.boss4 = { 13498, 13502, 18047, 18048 }
loot.boss5 = { 12952, 12953, 12960, 16669, 22225 }
loot.boss6 = { 12583, 12587, 12588, 12590, 12935, 12936, 12939, 12940, 16733, 18102, 18103, 18104, 22247 }
loot.boss7 = { 12963, 12964, 12965, 12966, 12967, 12968, 12969, 16729, 22311 }
loot.boss8 = { 12592, 12602, 13098, 13141, 13142, 16666, 16674, 16688, 16690, 16700, 16706, 16721, 16726, 16730, 22253, 22267, 22268, 22269 }
loot.boss9 = { 22302, 22335, 22336, 22337, 22339, 22340, 22342, 22343 }

-- 这四个首领在无限服客户端没有首领战事件，掉落会落入杂项；按物品固定记到各自首领。
-- 图纸同样固定记录（其他首领的图纸仍记杂项）。表由 DB_Loot_BlackWhiteList.lua 保留。
BG.Loot.itemToBoss = BG.Loot.itemToBoss or {}
BG.Loot.itemToBoss.UBRSforever = {
    -- 2 索拉卡·火冠
    [12589] = 2, -- 尘羽腰带
    [12603] = 2, -- 深夜外套
    [12606] = 2, -- 晶化束带
    [12609] = 2, -- 幻色裹衣
    [16695] = 2, -- 虔诚衬肩
    [18657] = 2, -- 结构图：高辐射烈焰反射器（图纸，经典服来源，未在无限服验证）
    -- 3 杰德
    [12604] = 3, -- 星火头冠（经典服来源）
    [12605] = 3, -- 蜿蜒骨杖（经典服来源）
    [12930] = 3, -- 石楠之环
    -- 4 古拉鲁克
    [13498] = 4, -- 手工精制护腿
    [13502] = 4, -- 手工精制束带
    [18047] = 4, -- 烈焰行者
    [18048] = 4, -- 大铸甲师之锤
    [12834] = 4, -- 设计图：奥金圣剑（图纸）
    [12837] = 4, -- 设计图：精工风暴战锤（图纸）
    [18779] = 4, -- 《高级铸甲技术：第一卷》的下半部
    -- 5 盖斯
    [12952] = 5, -- 盖斯之颅
    [12953] = 5, -- 龙眼头巾
    [12960] = 5, -- 部族作战羽盔
    [16669] = 5, -- 元素护肩
    [22225] = 5, -- 龙皮罩帽
    [12871] = 5, -- 多彩龙鳞
    [13522] = 5, -- 配方：多重抗性合剂（图纸，经典服来源）
}

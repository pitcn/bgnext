-- Titan P7 (Karazhan, Gruul's Lair, Magtheridon's Lair) basic drops.
--
-- Source: anniversary TBC boss assignment (which boss drops which item IDs)
-- plus Pit's confirmation on 2026-12-04 that Karazhan is a 25-player raid
-- and that basic drops will not change. Only IDs that exist in the Titan
-- 3.80.2.70522 client are kept (every anniversary ID in these lists does).
-- Display names and icons are read from the Titan client at runtime; five
-- items were renamed there and will show the new names automatically.
--
-- The Titan base ring is listed only under Prince Malchezaar (see the
-- 2026-12-13 P7 design, Dec 29 update). Seven Titan-only upgrade items (quality 5,
-- descriptions "进行第N次升级") are listed only on the raid-wide 杂项 row
-- of both tables, and also flagged as zaXiangItems so a real loot event
-- during either raid is recorded there. Which boss (or even which of the
-- three raids) drops them is unknown.
--
-- The anniversary TBC loot file is never loaded on Titan.
if not BG.IsTitan then return end

local hard = "N"

-- P7 legendary upgrade materials: not attributed to a boss.
local p7LegendaryUpgrades = { 270908, 270907, 270906, 270902, 270904, 270903, 270905 }
for _, itemID in ipairs(p7LegendaryUpgrades) do
    BG.Loot.zaXiangItems[itemID] = true
end

do
    local FB = "KZtitan"
    -- 猎手阿图门
    BG.Loot[FB][hard].boss1 = { 28477, 28507, 28508, 28453, 28506, 28503, 28454, 28502, 28505, 28509, 28510, 28504, 30480, 23809, }
    -- 莫罗斯
    BG.Loot[FB][hard].boss2 = { 28529, 28570, 28565, 28545, 28567, 28566, 28569, 28530, 28528, 28525, 28568, 28524, 22559, }
    -- 贞节圣女
    BG.Loot[FB][hard].boss3 = { 28511, 28515, 28517, 28514, 28521, 28520, 28519, 28512, 28518, 28516, 28523, 28522, }
    -- 歌剧院
    BG.Loot[FB][hard].boss4 = { 28586, 28585, 28587, 28588, 28582, 28583, 28584, 28581, 28578, 28579, 28572, 28573, 28594, 28591, 28589, 28593, 28590, 28592, }
    -- 馆长
    BG.Loot[FB][hard].boss5 = { 28612, 28647, 28631, 28621, 28649, 28633, 29757, 29758, 29756, }
    -- 特雷斯坦·邪蹄（插件短名「邪蹄」）
    BG.Loot[FB][hard].boss6 = { 28660, 28653, 28652, 28654, 28655, 28656, 28662, 28661, 28785, 28657, 28658, 28659, 22561, }
    -- 埃兰之影
    BG.Loot[FB][hard].boss7 = { 28672, 28726, 28670, 28663, 28669, 28671, 28666, 28674, 28675, 28727, 28728, 28673, 22560, }
    -- 虚空幽龙
    BG.Loot[FB][hard].boss8 = { 28744, 28742, 28732, 28741, 28735, 28740, 28743, 28733, 28731, 28730, 28734, 28729, }
    -- 国际象棋
    BG.Loot[FB][hard].boss9 = { 28756, 28755, 28750, 28752, 28751, 28746, 28748, 28747, 28745, 28753, 28749, 28754, }
    -- 玛克扎尔王子
    BG.Loot[FB][hard].boss10 = { 28765, 28766, 28764, 28762, 28763, 28757, 28770, 28768, 28767, 28773, 28771, 28772, 29760, 29761, 29759, 292883, }
    -- 夜之魇
    BG.Loot[FB][hard].boss11 = { 28602, 28600, 28601, 28599, 28610, 28597, 28608, 28609, 28603, 28604, 28611, 28606, }
    -- 杂项（周年服卡拉赞区域/图纸等，另附未归属的橙装升级材料）
    BG.Loot[FB][hard].boss12 = { 30642, 30668, 30673, 30644, 30674, 30643, 30641, 30666, 30667, 21903, 21904, 22545, 22450 }
    for _, itemID in ipairs(p7LegendaryUpgrades) do
        tinsert(BG.Loot[FB][hard].boss12, itemID)
    end

    -- Servants' Quarters rare bosses (one spawns per lockout) have no
    -- DungeonEncounter row and no ledger row of their own, so their drops are
    -- fixed to 杂项 instead of following the previous boss. IDs: Titan client
    -- item table (3.80.2.71312: epic, item level 251) and the boss association
    -- cross-checked against the local AtlasLootMY Titan data (data only).
    local servantsQuartersRares = {
        30675, 30676, 30677, 30678, -- Hyakiss the Lurker
        30680, 30681, 30682, 30683, -- Shadikith the Glider
        30684, 30685, 30686, 30687, -- Rokad the Ravager
    }
    BG.Loot.itemToBoss[FB] = BG.Loot.itemToBoss[FB] or {}
    for _, itemID in ipairs(servantsQuartersRares) do
        tinsert(BG.Loot[FB][hard].boss12, itemID)
        BG.Loot.itemToBoss[FB][itemID] = 12 -- 杂项 row: 11 bosses + 1
    end

    BG.Loot[FB].ExchangeItems = {
    }

    -- 套装：周年服馆长/王子代币兑换，成品进入对应 boss 的 other 列表
    BG.InsertSetLoot(FB, {
        ["5"] = {
            ["N"] = {
                [29757] = { 29065, 29067, 29072, 29048, 29032, 29034, 29039, },
                [29758] = { 29090, 29092, 29020, 29017, 29097, 29057, 29055, },
                [29756] = { 28968, 29085, 29080, },
            },
        },
        ["10"] = {
            ["N"] = {
                [29760] = { 29028, 29035, 29073, 29068, 29061, 29040, 29044, },
                [29761] = { 29086, 29093, 29021, 29011, 29098, 29058, 29049, },
                [29759] = { 28963, 29081, 29076, },
            },
        },
    })
end

do
    local FB = "GLtitan"
    -- 莫加尔大王
    BG.Loot[FB][hard].boss1 = { 28797, 28799, 28796, 28801, 28795, 28800, 29763, 29764, 29762, }
    -- 屠龙者格鲁尔
    BG.Loot[FB][hard].boss2 = { 28804, 28803, 28828, 28827, 28810, 28824, 28822, 28823, 28830, 31750, 29766, 29767, 29765, 28802, 28794, 28825, 28826, }
    -- 玛瑟里顿
    BG.Loot[FB][hard].boss3 = { 28777, 28780, 28776, 28778, 28775, 28779, 28789, 28781, 28774, 28782, 29458, 28783, 29754, 29753, 29755, 32385, 34845, 34846, }
    -- 杂项（周年服虚空水晶，另附未归属的橙装升级材料）
    BG.Loot[FB][hard].boss4 = { 22450 }
    for _, itemID in ipairs(p7LegendaryUpgrades) do
        tinsert(BG.Loot[FB][hard].boss4, itemID)
    end

    -- 特殊兑换物：32385 在时光服客户端里的名字是「玛瑟里顿的徽记」（周年服为「玛瑟里顿的头颅」）
    BG.InsertExLoot(FB, {
        [32385] = {
            boss = { "3" .. "-" .. hard },
            items = { 28792, 28791, 28790, 28793, }
        },
    })

    BG.InsertSetLoot(FB, {
        ["1"] = {
            ["N"] = {
                [29763] = { 29037, 29031, 29075, 29070, 29064, 29043, 29047, },
                [29764] = { 29089, 29054, 29100, 29016, 29023, 29060, 29095, },
                [29762] = { 29079, 28967, 29084, },
            },
        },
        ["2"] = {
            ["N"] = {
                [29766] = { 29042, 29046, 29069, 29030, 29074, 29063, 29036, },
                [29767] = { 29088, 29059, 29094, 29022, 29015, 29053, 29099, },
                [29765] = { 29078, 28966, 29083, },
            },
        },
        ["3"] = {
            ["N"] = {
                [29754] = { 29029, 29045, 29062, 29038, 29071, 29066, 29033, },
                [29753] = { 29096, 29050, 29087, 29012, 29019, 29056, 29091, },
                [29755] = { 29077, 28964, 29082, },
            },
        },
    })
end

-- P7三本 (P7titan): the combined Karazhan + Gruul's Lair + Magtheridon's Lair
-- ledger. It holds exactly the items of the two tables above, renumbered:
-- Karazhan bosses 1-11 keep their rows, the Gruul table's bosses 1-3 become
-- 12-14, and both misc rows merge into misc 15 (shared items listed once).
-- Token/set products ("bossNother") and exchange lists move with their boss.
do
    local FB, KZ, GL = "P7titan", BG.Loot.KZtitan, BG.Loot.GLtitan
    local P7 = BG.Loot[FB]
    local KZ_BOSSES, MISC = 11, 15
    local function copy(list)
        local out = {}
        for i, v in ipairs(list or {}) do out[i] = v end
        return out
    end
    local function move(source, fromBoss, toBoss)
        P7[hard]["boss" .. toBoss] = copy(source[hard]["boss" .. fromBoss])
        local other = source[hard]["boss" .. fromBoss .. "other"]
        if other then P7[hard]["boss" .. toBoss .. "other"] = copy(other) end
    end
    for b = 1, KZ_BOSSES do move(KZ, b, b) end
    for b = 1, 3 do move(GL, b, KZ_BOSSES + b) end

    local misc, seen = {}, {}
    for _, list in ipairs({ KZ[hard].boss12, GL[hard].boss4 }) do
        for _, itemID in ipairs(list or {}) do
            if not seen[itemID] then
                seen[itemID] = true
                tinsert(misc, itemID)
            end
        end
    end
    P7[hard]["boss" .. MISC] = misc

    P7.ExchangeItems = P7.ExchangeItems or {}
    for _, source in ipairs({ KZ, GL }) do
        for exItemID, items in pairs(source.ExchangeItems or {}) do
            P7.ExchangeItems[exItemID] = copy(items)
        end
    end

    -- Servants' Quarters rares stay fixed to misc, now row 15.
    BG.Loot.itemToBoss[FB] = {}
    for itemID, b in pairs(BG.Loot.itemToBoss.KZtitan or {}) do
        BG.Loot.itemToBoss[FB][itemID] = (b == 12) and MISC or b
    end
end

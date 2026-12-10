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

-- P1 首领掉落（深穴 5 个、海加尔峰 10 个、奥妮克希亚 1 个首领）。
-- 来源与日期：2026-12-10 首版按 DungeonsForever 2.2.47 与公开玩家实掉记录（wowtbc.gg、LootGuard、
-- Wowhead Forever 指南）交叉后收录；同日 13:42 CT Pit 确认「可以相信喵影」，之后以喵影
-- （DungeonsForever 2.2.48 + MYLoots_DungeonLoot 的 Raid.lua）的首领归属为准，不再要求公开来源交叉，
-- 与公开站冲突时按喵影（例如 Legplates of Mourning 记到卡斯里斯）。只有物品 ID 事实，没有复制任何第三方插件代码。
-- 只收装备：碎片、职业套装代币、坐骑、任务物品不收；喵影标为「小怪掉落」的装备也不挂首领
-- （278218、278255、278257、278263、278540、278663、278929、278930、278992、279489）。
-- 德利纳尔·歌木、拉弗斯与达莉莎、索尼娅·暗影之谷、荆棘议会、缚梦者尼苏斯、荒野之王喵影也没有数据，保持为空；
-- 喵影多出的第 9 个深穴首领「翁布里诺斯」是空表，BGNext 不加。
-- 尚待游戏内验收；团本刚开放，掉落可能还会补充。
-- 深穴和海加尔峰没有首领战事件，所以和黑石塔上层一样用 itemToBoss 固定记到对应首领；
-- 奥妮克希亚有战事件 1084，直接用 boss1 即可。

BG.Loot.itemToBoss.BDforever = {
    -- 1 寒嚎
    [18204] = 1, -- Eskhandar's Pelt
    [278555] = 1, -- Deepscar Knucklebreaker
    [278607] = 1, -- Auroral Epaulets
    [278611] = 1, -- Legguards of Bitter Cold
    [278616] = 1, -- Winterhide Cinch
    [278656] = 1, -- Snowrunners
    [278657] = 1, -- Deepwell Armguards
    [278666] = 1, -- Crystalstring Hornbow
    [279493] = 1, -- Chillhowl's Dominion
    -- 2 长者纠爪
    [278668] = 2, -- The Tangleclaw
    [278669] = 2, -- Blackmaw Chopper
    [278947] = 2, -- Hands of the Ancestors
    [278958] = 2, -- Greatbear Legguards
    [278960] = 2, -- Crown of the Blackmaw
    [278961] = 2, -- Earthshaker Sabatons
    [278962] = 2, -- Omenfur Pelt
    [278963] = 2, -- Totem of Elders
    -- 3 恐网者卡利斯
    [278659] = 3, -- Webwoven Sash
    [278664] = 3, -- Gallowsbough
    [278934] = 3, -- Dreadspun Legwraps
    [278936] = 3, -- Mask of the Dreadmother
    [278938] = 3, -- Venomclasp Gauntlets
    [278939] = 3, -- The Hanging Thread
    [278942] = 3, -- Gravesilk Mantle
    [279496] = 3, -- Broodweaver's Sabatons
    -- 4 悲伤之井
    [278661] = 4, -- Hexcalibur
    [278931] = 4, -- Breastplate of the Drowned Moon
    [278932] = 4, -- Undertow Legplates
    [278933] = 4, -- Riptide Pendant
    -- 5 阿梅斯拉克斯
    [278662] = 5, -- Garb of Endless Gleam
    [278914] = 5, -- Crystalheart Skullcap
    [278918] = 5, -- Gemcutter's Grips
    [278919] = 5, -- Pulsewalker Boots
    [278920] = 5, -- Talusguard Legplates
    [278921] = 5, -- Ring of Violet Diamonds
}

BG.Loot.itemToBoss.HSforever = {
    -- 1 班达拉尔
    [278202] = 1, -- Dreampiercer
    [278203] = 1, -- Moonwoven Leggings
    [278204] = 1, -- Wildkeeper's Cord
    [278205] = 1, -- Longwatch Handguards
    [278206] = 1, -- Dreamcaller's Visage
    [278207] = 1, -- Ironoak Breastplate
    [278208] = 1, -- Seed of Eternity
    [278209] = 1, -- Bandalar's Grasp
    [278210] = 1, -- Moonwake Bands
    [278211] = 1, -- Grovewalker Treads
    [278212] = 1, -- Mantle of the Greatstag
    [278213] = 1, -- Stormroot Bindings
    [278215] = 1, -- Drape of the Black Thorn
    [278496] = 1, -- Starbreaker Gauntlets
    [278509] = 1, -- Vest of the Lightless Sky
    [278513] = 1, -- Belt of Fallen Kingdoms
    [278519] = 1, -- Votive Ring
    -- 2 腐朽古树
    [278216] = 2, -- Bulwark of Lost Seasons
    [278238] = 2, -- Thornrot Treads
    [278240] = 2, -- Rootbound Girdle
    [278251] = 2, -- Blightbark Hauberk
    [278253] = 2, -- Fallen Grove Sabatons
    [278270] = 2, -- Decayer's Drape
    [278271] = 2, -- Seed of Unreason
    [278511] = 2, -- Kaldorei Resistance Leggings
    [279485] = 2, -- Gloves of Unbound Thought
    [279486] = 2, -- Dynastic Breastplate
    -- 3 迷时军团
    [278259] = 3, -- Phantom Commander Cloak
    [278260] = 3, -- Wraithfang Knives
    [278264] = 3, -- Vaelorian's Clutches
    [278266] = 3, -- Legionstriders
    [278267] = 3, -- Legguards of the Last Stand
    [278269] = 3, -- Basaltus' Seal
    [278526] = 3, -- Pauldrons of Zin-Azshari
    [278539] = 3, -- Astral Veil
    -- 4 希尔维斯翠丝·暮歌
    [278219] = 4, -- Featherstorm Longbow
    [278278] = 4, -- Libram of the Wild Sky
    [278280] = 4, -- Tempestwing Circlet
    -- 5 老暮暗潜伏者
    [278226] = 5, -- Wand of Forgotten Wails
    [278227] = 5, -- Dreadmire Hatchet
    [278413] = 5, -- Mirewoven Mitts
    [278414] = 5, -- Miststalker Leggings
    [278416] = 5, -- Belt of Faded Steps
    [278417] = 5, -- Helm of the Murkwatch
    [278418] = 5, -- Suffocating Gauntlets
    [278419] = 5, -- Old Gloomlurker Eye
    [278420] = 5, -- Robe of Unseen Whispers
    [278421] = 5, -- Spaulders of Lost Paths
    [278422] = 5, -- Gloomhide Chestguard
    [278424] = 5, -- Girdle of the Drowned
    [278425] = 5, -- Patient Terror Pauldrons
    [278426] = 5, -- Gloomrunner's Ring
    [278508] = 5, -- Last Seer's Handwraps
    [278514] = 5, -- Shroud of Bygone Thrones
    -- 6 深渊者加拉里斯
    [278228] = 6, -- Halberd of Regret
    [278428] = 6, -- Cincture of Possession
    [278430] = 6, -- Rothide Handguards
    [278431] = 6, -- Pauldrons of the Hollow God
    [278432] = 6, -- Helm of the Empty Vessel
    [278433] = 6, -- Loop of Lingering Echoes
    [278434] = 6, -- Specterskin Bracers
    [278435] = 6, -- Bands of the Abyss
    [278436] = 6, -- Leggings of Borrowed Flesh
    [278438] = 6, -- Soulwake Gauntlets
    [278439] = 6, -- Monolith Sabatons
    [278440] = 6, -- Totem of the Undergrove
    [278442] = 6, -- Sunken Spaulders
    [278504] = 6, -- Gharalis' Nightmare
    [278545] = 6, -- Dawnbloom Bracers
    [279491] = 6, -- Stagspeaker Sash
    [280206] = 6, -- Abysswalker Greathammer
    -- 7 鬼影缠身的卡斯里斯
    [278445] = 7, -- Vambraces of Bound Spirit
    [278449] = 7, -- Tunic of the Restless
    [278450] = 7, -- Phantomspeaker Mask
    [278463] = 7, -- Shriekstep Slippers
    [278474] = 7, -- Legplates of Mourning
    -- 8 阿娜拉·寒风
    [278221] = 8, -- Eventide Blade
    [278299] = 8, -- Robe of Veiled Stars
    [278300] = 8, -- Astral Bindings
    [278301] = 8, -- Phasewalkers
    [278302] = 8, -- Crown of the Crescent Hunt
    [278303] = 8, -- Shattering Star Girdle
    [278304] = 8, -- Prism of Duality
    [278305] = 8, -- Wand of Pale Light
    [278306] = 8, -- Moonstep Slippers
    [278309] = 8, -- Starfall Leggings
    [278311] = 8, -- Ring of Last Light
    [278500] = 8, -- Convergence Plate
    [278538] = 8, -- Oath of Elune
    -- 9 长者敏德雷尔
    [278312] = 9, -- Frozen Shoulderpads
    [278313] = 9, -- Cowl of Winter's Grace
    [278480] = 9, -- Foreststalker Treads
    -- 10 追踪者静风
    [278224] = 10, -- Yjn'raathma, Sword of the Still Wind
    [278389] = 10, -- Wildweave Pants
    [278410] = 10, -- Spaulders of the King's Hunt
    [278451] = 10, -- Crown of Vigilance
}

local bd = BG.Loot.BDforever.N
bd.boss1 = { 18204, 278555, 278607, 278611, 278616, 278656, 278657, 278666, 279493 } -- 寒嚎
bd.boss2 = { 278668, 278669, 278947, 278958, 278960, 278961, 278962, 278963 } -- 长者纠爪
bd.boss3 = { 278659, 278664, 278934, 278936, 278938, 278939, 278942, 279496 } -- 恐网者卡利斯
bd.boss4 = { 278661, 278931, 278932, 278933 } -- 悲伤之井
bd.boss5 = { 278662, 278914, 278918, 278919, 278920, 278921 } -- 阿梅斯拉克斯

local hs = BG.Loot.HSforever.N
hs.boss1 = { 278202, 278203, 278204, 278205, 278206, 278207, 278208, 278209, 278210, 278211, 278212, 278213, 278215, 278496, 278509, 278513, 278519 } -- 班达拉尔
hs.boss2 = { 278216, 278238, 278240, 278251, 278253, 278270, 278271, 278511, 279485, 279486 } -- 腐朽古树
hs.boss3 = { 278259, 278260, 278264, 278266, 278267, 278269, 278526, 278539 } -- 迷时军团
hs.boss4 = { 278219, 278278, 278280 } -- 希尔维斯翠丝·暮歌
hs.boss5 = { 278226, 278227, 278413, 278414, 278416, 278417, 278418, 278419, 278420, 278421, 278422, 278424, 278425, 278426, 278508, 278514 } -- 老暮暗潜伏者
hs.boss6 = { 278228, 278428, 278430, 278431, 278432, 278433, 278434, 278435, 278436, 278438, 278439, 278440, 278442, 278504, 278545, 279491, 280206 } -- 深渊者加拉里斯
hs.boss7 = { 278445, 278449, 278450, 278463, 278474 } -- 鬼影缠身的卡斯里斯
hs.boss8 = { 278221, 278299, 278300, 278301, 278302, 278303, 278304, 278305, 278306, 278309, 278311, 278500, 278538 } -- 阿娜拉·寒风
hs.boss9 = { 278312, 278313, 278480 } -- 长者敏德雷尔
hs.boss10 = { 278224, 278389, 278410, 278451 } -- 追踪者静风

local ony = BG.Loot.ONYforever.N
ony.boss1 = { 17064, 17067, 17068, 17075, 17078, 18205, 18813, 228162, 228165, 228166, 278548, 278549, 278550, 278551, 278552, 278553, 279047 } -- 奥妮克希亚

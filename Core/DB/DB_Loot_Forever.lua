-- A reference drop selection, not a complete or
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
-- Equipment reference pool. Quests, recipes and uncertain additions stay out of this
-- initial reference pool. Boss order is BGNext's own ledger order.
loot.boss1 = { 12905, 12926, 12927, 12929, 16672 }
loot.boss2 = { 12589, 12603, 12606, 12609, 16695 }
loot.boss3 = { 12604, 12605, 12930 }
loot.boss4 = { 13498, 13502, 18047, 18048 }
loot.boss5 = { 12952, 12953, 12960, 16669, 22225 }
loot.boss6 = { 12583, 12587, 12588, 12590, 12935, 12936, 12939, 12940, 16733, 18102, 18103, 18104, 22247 }
loot.boss7 = { 12709, 12963, 12964, 12965, 12966, 12967, 12968, 12969, 16729, 22311 }
loot.boss8 = { 12592, 12602, 13098, 13141, 13142, 16666, 16674, 16688, 16690, 16700, 16706, 16721, 16726, 16730, 22253, 22267, 22268, 22269 }
loot.boss9 = { 22302, 22335, 22336, 22337, 22339, 22340, 22342, 22343 }

-- 这四个首领在无限服客户端没有首领战事件，掉落会落入杂项；按物品固定记到各自首领。
-- 图纸同样固定记录（其他首领的图纸仍记杂项）。表由 DB_Loot_BlackWhiteList.lua 保留。
BG.Loot.itemToBoss = BG.Loot.itemToBoss or {}
BG.Loot.itemToBoss.UBRSforever = {
    [12709] = 7, -- The Beast; public item/source fact, live drop unverified.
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

-- P1 reference drops: game item/boss facts from DungeonsForever 2.2.63.
-- Independently arranged in BGNext ledger order; see the Forever design notes.
-- Only named bosses are included; trash, plans and unattributed groups are excluded.
-- Shared HS items stay in both reference pools. The single-target recorder keeps
-- 278259/278269 on boss 3 and 278474 on boss 7, matching its existing attribution.
-- No encounter rows exist for BD/HS in the verified client; use item attribution.
-- Onyxia keeps encounter 1084. Reference membership does not bypass loot filters.
BG.Loot.itemToBoss.BDforever = {
    -- 1 寒嚎
    [18204] = 1, -- Eskhandar's Pelt
    [277172] = 1,
    [278555] = 1, -- Deepscar Knucklebreaker
    [278607] = 1, -- Auroral Epaulets
    [278611] = 1, -- Legguards of Bitter Cold
    [278615] = 1, -- Crown of the Hollow Queen
    [278616] = 1, -- Winterhide Cinch
    [278656] = 1, -- Snowrunners
    [278657] = 1, -- Deepwell Armguards
    [278666] = 1, -- Crystalstring Hornbow
    [279493] = 1, -- Chillhowl's Dominion
    -- 2 长者纠爪
    [277175] = 2,
    [278668] = 2, -- The Tangleclaw
    [278669] = 2, -- Blackmaw Chopper
    [278947] = 2, -- Hands of the Ancestors
    [278958] = 2, -- Greatbear Legguards
    [278959] = 2, -- Skyhowl Spaulder
    [278960] = 2, -- Crown of the Blackmaw
    [278961] = 2, -- Earthshaker Sabatons
    [278962] = 2, -- Omenfur Pelt
    [278963] = 2, -- Totem of Elders
    [279497] = 2, -- Warbelt of the Wildlord
    -- 3 恐网者卡利斯
    [277174] = 3,
    [278659] = 3, -- Webwoven Sash
    [278660] = 3, -- Twin Fang Mantle
    [278664] = 3, -- Gallowsbough
    [278934] = 3, -- Dreadspun Legwraps
    [278935] = 3, -- Scarletfang Vest
    [278936] = 3, -- Mask of the Dreadmother
    [278938] = 3, -- Venomclasp Gauntlets
    [278939] = 3, -- The Hanging Thread
    [278942] = 3, -- Gravesilk Mantle
    [279496] = 3, -- Broodweaver's Sabatons
    -- 4 悲伤之井
    [277178] = 4,
    [278661] = 4, -- Hexcalibur
    [278667] = 4,
    [278927] = 4,
    [278928] = 4, -- Manaflow Bracers
    [278929] = 4, -- Moonmist Mask
    [278930] = 4, -- Stillwater Striders
    [278931] = 4, -- Breastplate of the Drowned Moon
    [278932] = 4, -- Undertow Legplates
    [278933] = 4, -- Riptide Pendant
    [279495] = 4,
    -- 5 阿梅斯拉克斯
    [277179] = 5,
    [278614] = 5, -- Strataspike
    [278658] = 5, -- Crystalline Rampart
    [278662] = 5, -- Garb of Endless Gleam
    [278663] = 5,
    [278914] = 5, -- Crystalheart Skullcap
    [278918] = 5, -- Gemcutter's Grips
    [278919] = 5, -- Pulsewalker Boots
    [278920] = 5, -- Talusguard Legplates
    [278921] = 5, -- Ring of Violet Diamonds
    [279494] = 5,
    -- Public web item/boss facts, 2026-12-17; client unverified.
    [279499] = 6,
    [278665] = 6,
    [278671] = 6,
    [278937] = 6,
    [278940] = 6,
    [278941] = 6,
    [278943] = 6,
    [278945] = 6,
    [278971] = 6,
    [278975] = 6,
    [279498] = 7,
    [278556] = 7,
    [278670] = 7,
    [278916] = 7,
    [278964] = 7,
    [278965] = 7,
    [278966] = 7,
    [278967] = 7,
    [278968] = 7,
    [278969] = 7,
    [279034] = 7,
    [279035] = 7,
    [279036] = 7,
    [269027] = 8, -- Approved reference entry; equipable quest-chain starter, live acceptance pending.
    [279503] = 8,
    [278944] = 8,
    [278957] = 8, -- Buriza-Do Kyanon; task-supplied boss8 correction, game unverified
    [278976] = 8,
    [278977] = 8,
    [278978] = 8,
    [278979] = 8,
    [278980] = 8,
    [278981] = 8,
    [279037] = 8,
    [279038] = 8,
    [279039] = 8,

}

BG.Loot.itemToBoss.HSforever = {
    -- 1 班达拉尔
    [18202] = 1, -- Eskhandar's Left Claw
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
    [278214] = 1, -- Rootbreaker Boots
    [278215] = 1, -- Drape of the Black Thorn
    [278496] = 1, -- Starbreaker Gauntlets
    [278509] = 1, -- Vest of the Lightless Sky
    [278513] = 1, -- Belt of Fallen Kingdoms
    [278519] = 1, -- Votive Ring
    -- 2 腐朽古树
    [272403] = 2, -- Valiant's Waistguard
    [278216] = 2, -- Bulwark of Lost Seasons
    [278217] = 2, -- Wyr'raendor, the Rotcleaver
    [278236] = 2, -- Robe of Withered Boughs
    [278237] = 2, -- Mask of Festering Madness
    [278238] = 2, -- Thornrot Treads
    [278239] = 2, -- Grips of Fading Life
    [278240] = 2, -- Rootbound Girdle
    [278247] = 2, -- Hood of Twisted Renewal
    [278248] = 2, -- Leggings of Forgotten Duty
    [278250] = 2, -- Sporebloom Bracers
    [278251] = 2, -- Blightbark Hauberk
    [278253] = 2, -- Fallen Grove Sabatons
    [278270] = 2, -- Decayer's Drape
    [278271] = 2, -- Seed of Unreason
    [278497] = 2,
    [278511] = 2, -- Kaldorei Resistance Leggings
    [279484] = 2, -- Shawl of the Seventh Vision
    [279485] = 2, -- Gloves of Unbound Thought
    [279486] = 2, -- Dynastic Breastplate
    -- 3 迷时军团
    [278218] = 3, -- Rumination
    [278254] = 3, -- Footwraps of the Fallen Watch
    [278255] = 3, -- Echoesworn Brigandine
    [278256] = 3, -- Belt of Endless Marches
    [278257] = 3, -- Spiritbound Wristguards
    [278258] = 3, -- Greathelm of the Colossus
    [278259] = 3, -- Phantom Commander Cloak
    [278260] = 3, -- Wraithfang Knives
    [278263] = 3, -- Spritewing Mantle
    [278264] = 3, -- Vaelorian's Clutches
    [278266] = 3, -- Legionstriders
    [278267] = 3, -- Legguards of the Last Stand
    [278268] = 3, -- Girdle of Living Granite
    [278269] = 3, -- Basaltus' Seal
    [278498] = 3,
    [278520] = 3, -- Moonscribe Trousers
    [278526] = 3, -- Pauldrons of Zin-Azshari
    [278539] = 3, -- Astral Veil
    [279489] = 3, -- Starcaller Cord
    -- 4 希尔维斯翠丝·暮歌
    [18203] = 4, -- Eskhandar's Right Claw
    [278219] = 4, -- Featherstorm Longbow
    [278220] = 4, -- Stormwraith's Talon
    [278272] = 4, -- Belt of Restorative Gales
    [278273] = 4, -- Roostkeeper's Visage
    [278274] = 4, -- Summitrider Footpads
    [278275] = 4, -- Cuirass of the Broken Oath
    [278277] = 4, -- Huntmaster's Gauntlets
    [278278] = 4, -- Libram of the Wild Sky
    [278280] = 4, -- Tempestwing Circlet
    [278294] = 4, -- Dusksong Dungarees
    [278295] = 4, -- Girdle of Soothing Winds
    [278296] = 4, -- Aerieguard Breastplate
    [278297] = 4, -- Thundercrest Pauldrons
    [278298] = 4,
    [278537] = 4,
    [278546] = 4, -- Shockseed Amulet
    [278547] = 4,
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
    [278503] = 5, -- Boots of Hidden Tracks
    [278508] = 5, -- Last Seer's Handwraps
    [278510] = 5, -- Thunderwake Handguards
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
    [279492] = 6, -- Boots of Gentle Rain
    [280206] = 6, -- Abysswalker Greathammer
    -- 7 鬼影缠身的卡斯里斯
    [278229] = 7, -- Soulrip Staff
    [278445] = 7, -- Vambraces of Bound Spirit
    [278449] = 7, -- Tunic of the Restless
    [278450] = 7, -- Phantomspeaker Mask
    [278453] = 7, -- Whisperchain Amulet
    [278463] = 7, -- Shriekstep Slippers
    [278474] = 7, -- Legplates of Mourning
    [278505] = 7,
    [279028] = 7,
    [279029] = 7,
    [279030] = 7,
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
    [278307] = 8, -- Starshaper Vestments
    [278308] = 8, -- Moonsplitter Cord
    [278309] = 8, -- Starfall Leggings
    [278310] = 8, -- Gauntlets of Lunar Resolve
    [278311] = 8, -- Ring of Last Light
    [278500] = 8, -- Convergence Plate
    [278524] = 8, -- Moon Guard Warhelm
    [278538] = 8, -- Oath of Elune
    [279487] = 8,
    -- 9 长者敏德雷尔
    [278222] = 9,
    [278312] = 9, -- Frozen Shoulderpads
    [278313] = 9, -- Cowl of Winter's Grace
    [278314] = 9, -- Chain of the Dark Elder
    [278315] = 9, -- Helm of the Unbreakable
    [278316] = 9, -- Froststride Sabatons
    [278317] = 9, -- Shroud of Vitality
    [278318] = 9, -- Headdress of Enduring Faith
    [278319] = 9, -- Leggings of the White Summit
    [278320] = 9, -- Waistband of Ala'ro
    [278322] = 9,
    [278480] = 9, -- Foreststalker Treads
    [278501] = 9,
    [278541] = 9, -- Vest of Unshackled Beasts
    [278542] = 9, -- Dreamsap Wristguards
    [278321] = 9,
    [278323] = 9,
    [278544] = 9,
    -- 10 追踪者静风
    [16665] = 10,
    [278224] = 10, -- Yjn'raathma, Sword of the Still Wind
    [278389] = 10, -- Wildweave Pants
    [278390] = 10, -- Godhunter Grips
    [278410] = 10, -- Spaulders of the King's Hunt
    [278412] = 10, -- Cloak of the Unerring
    [278451] = 10, -- Crown of Vigilance
    [278502] = 10,
    [279040] = 10,
    [279041] = 10,
    [279042] = 10,
    -- 11 荆棘议会
    [278443] = 11, -- Leggings of Ancient Council
    [278455] = 11, -- Footwraps of Serenity
    [278456] = 11, -- Rootbinder's Boots
    [278506] = 11,
    [279488] = 11,
    [279490] = 11,
    [278408] = 11,
    [278409] = 11,
    [278447] = 11,
    [278454] = 11,
    [278457] = 11,
    -- 12 缚梦者尼苏斯
    [278394] = 12, -- Drake Root Pauldrons
    [278395] = 12, -- Band of the Bound Wyrm
    [278405] = 12, -- Despair's End
    [278429] = 12, -- Dreambound Husk
    [278461] = 12, -- Secare'alas, Edge of Shattering Skies
    [278464] = 12, -- Gloves of Bitter Service
    [278473] = 12, -- Sky-Shorn Bracers
    [278475] = 12, -- Gorget of Remorse
    [266151] = 12,
    -- 13 荒野之王
    [278427] = 13,
    [278477] = 13, -- Sorlandris, Branch of a Thousand Shapes
    [278481] = 13,
    [278488] = 13,
    [279024] = 13,
    [279025] = 13,
    [279026] = 13,
    [279482] = 13,
    [280207] = 13,
    [280213] = 13, -- Darkened Apotheosis Signet
    [291869] = 13,
    [278487] = 13,
    -- Public web item/boss facts, 2026-12-17; client unverified.
    [278499] = 4,
    [278223] = 9,
    [278540] = 8,
    [278393] = 10,
    [278411] = 10,
    [278392] = 11,
    [278407] = 11,
    [278446] = 11,
    [278458] = 11,
    [278459] = 11,
    [278460] = 11,
    [278522] = 11,
    [278486] = 13,
    [278495] = 13,
    [280205] = 13,
    [280208] = 13,
    [280209] = 13,
    [280210] = 13,
    [280211] = 13,
    [280212] = 13,
    [278478] = 13,
    [278507] = 12,
    [278441] = 12,
    [278444] = 12,
    [278448] = 12,
    [278476] = 12,

}

local bd = BG.Loot.BDforever.N
bd.boss1 = { 18204, 277172, 278555, 278607, 278611, 278615, 278616, 278656, 278657, 278666, 279493 } -- 寒嚎
bd.boss2 = { 277175, 278668, 278669, 278947, 278958, 278959, 278960, 278961, 278962, 278963, 279497 } -- 长者纠爪
bd.boss3 = { 277174, 278659, 278660, 278664, 278934, 278935, 278936, 278938, 278939, 278942, 279496 } -- 恐网者卡利斯
bd.boss4 = { 277178, 278661, 278667, 278927, 278928, 278929, 278930, 278931, 278932, 278933, 279495 } -- 悲伤之井
bd.boss5 = { 277179, 278614, 278658, 278662, 278663, 278914, 278918, 278919, 278920, 278921, 279494 } -- 阿梅斯拉克斯

bd.boss6 = { 279499, 278665, 278671, 278937, 278940, 278941, 278943, 278945, 278971, 278975 }

bd.boss7 = { 279498, 278556, 278670, 278916, 278964, 278965, 278966, 278967, 278968, 278969, 279034, 279035, 279036 }

bd.boss8 = { 269027, 279503, 278944, 278957, 278976, 278977, 278978, 278979, 278980, 278981, 279037, 279038, 279039 }

local hs = BG.Loot.HSforever.N
hs.boss1 = { 18202, 278202, 278203, 278204, 278205, 278206, 278207, 278208, 278209, 278210, 278211, 278212, 278213, 278214, 278215, 278496, 278509, 278513, 278519 } -- 班达拉尔
hs.boss2 = { 272403, 278216, 278217, 278236, 278237, 278238, 278239, 278240, 278247, 278248, 278250, 278251, 278253, 278270, 278271, 278497, 278511, 279484, 279485, 279486 } -- 腐朽古树
hs.boss3 = { 278218, 278254, 278255, 278256, 278257, 278258, 278259, 278260, 278263, 278264, 278266, 278267, 278268, 278269, 278498, 278520, 278526, 278539, 279489 } -- 迷时军团
hs.boss4 = { 18203, 278219, 278220, 278272, 278273, 278274, 278275, 278277, 278278, 278280, 278294, 278295, 278296, 278297, 278298, 278537, 278546, 278547, 278499 } -- 希尔维斯翠丝·暮歌
hs.boss5 = { 278226, 278227, 278413, 278414, 278416, 278417, 278418, 278419, 278420, 278421, 278422, 278424, 278425, 278426, 278503, 278508, 278510, 278514 } -- 老暮暗潜伏者
hs.boss6 = { 278228, 278428, 278430, 278431, 278432, 278433, 278434, 278435, 278436, 278438, 278439, 278440, 278442, 278504, 278545, 279491, 279492, 280206 } -- 深渊者加拉里斯
hs.boss7 = { 278229, 278445, 278449, 278450, 278453, 278463, 278474, 278505, 279028, 279029, 279030 } -- 鬼影缠身的卡斯里斯
hs.boss8 = { 278221, 278299, 278300, 278301, 278302, 278303, 278304, 278305, 278306, 278307, 278308, 278309, 278310, 278311, 278500, 278524, 278538, 279487, 278540 } -- 阿娜拉·寒风
hs.boss9 = { 278222, 278312, 278313, 278314, 278315, 278316, 278317, 278318, 278319, 278320, 278321, 278322, 278323, 278480, 278501, 278541, 278542, 278544, 278223 } -- 长者敏德雷尔
hs.boss10 = { 16665, 278224, 278389, 278390, 278410, 278412, 278451, 278502, 279040, 279041, 279042, 278393, 278411 } -- 追踪者静风
hs.boss11 = { 278259, 278269, 278408, 278409, 278443, 278447, 278454, 278455, 278456, 278457, 278506, 279488, 279490, 278392, 278407, 278446, 278458, 278459, 278460, 278522 } -- 荆棘议会
hs.boss12 = { 266151, 278394, 278395, 278405, 278429, 278461, 278464, 278473, 278475, 278507, 278441, 278444, 278448, 278476 } -- 缚梦者尼苏斯
hs.boss13 = { 278427, 278477, 278481, 278487, 278488, 279024, 279025, 279026, 279482, 280207, 280213, 291869, 278486, 278495, 280205, 280208, 280209, 280210, 280211, 280212, 278478 } -- 荒野之王

local ony = BG.Loot.ONYforever.N
-- 18422, 18705, 21106: MYLoots_DungeonLoot 0.1.1 + FojjiCore_DungeonJournal 4.1.16 (two local sources).
-- Reference drops only; keep encounter 1084 attribution and existing quest-item filters.
ony.boss1 = { 17064, 17067, 17068, 17075, 17078, 17966, 18205, 18422, 18423, 18705, 18813, 21106, 228162, 228165, 228166, 278548, 278549, 278550, 278551, 278552, 278553, 279031, 279032, 279033, 279047 } -- 奥妮克希亚

-- Public item/source facts from the 2026-12-17 and 2026-12-18 audits; live drops unverified.
-- Candidate encounter 3488 / creature 259913 deliberately NOT registered.
bd.boss9 = { 278613, 278655, 278913, 278924, 278925, 278946, 278951, 278956, 278970, 278988, 278678, 278985, 278608, 278917, 278922, 278923, 278926, 278986, 278990, 280573, 278973 }
for _, id in ipairs(bd.boss9) do BG.Loot.itemToBoss.BDforever[id] = 9 end

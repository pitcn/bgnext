-- BGNext own-character column catalog.
--
-- Declarative data only: which columns each client family may show, in which
-- order, with which title, width class and default visibility. No rendering,
-- no storage, no API calls.
--
-- Raid columns reuse the raid keys and instance IDs this repository already
-- declares in Core/DB/DB.lua. `title` is a fallback label only; the renderer
-- prefers Blizzard's own localized zone name via `zoneId` so BGNext never
-- ships a hand-written raid name where the client can supply the real one.
--
-- A declared column is not a promise that the client exposes it. Availability
-- is decided at runtime from the adapter capabilities and the collected
-- snapshot; a column with no readable source is hidden, never faked.

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local M = {}

local function raid(id, zoneId, title, fullTitle, variant, instanceIds, defaultVisible, color, maxPlayers)
    local ids = instanceIds
    if type(ids) ~= "table" then
        ids = type(zoneId) == "number" and { zoneId } or {}
    end
    return {
        id = id,
        section = "raid",
        title = title,
        fullTitle = fullTitle,
        color = color,
        zoneId = #ids == 1 and zoneId or nil,
        variant = variant,
        kind = "status",
        width = "narrow",
        defaultVisible = defaultVisible ~= false,
        total = false,
        source = {
            kind = "raid",
            key = id,
            instanceIds = ids,
            readable = #ids > 0,
            maxPlayers = maxPlayers,
        },
    }
end

local function resource(id, title, kind, width, total, source, defaultVisible, color, fullTitle)
    return {
        id = id,
        section = "resource",
        title = title,
        fullTitle = fullTitle,
        color = color,
        kind = kind,
        width = width,
        defaultVisible = defaultVisible ~= false,
        total = total,
        source = source,
    }
end

-- All profession cooldowns of a family share one list column. Each entry keeps
-- the key (and the spell/item/profession fields) of the cooldown column it
-- replaces, so stored snapshots and collection are unchanged; only the display
-- is regrouped. `iconItemId` is the produced item used for the cell icon
-- (looked up with GetItemIcon / C_Item.GetItemIconByID). `iconFileDataId` is
-- the same item's IconFileDataID from the client Item DB2, used when those
-- APIs return nothing or 0 (item not cached). Forever and vanilla IDs below
-- were confirmed with wowdata against the local wowf 1.60.1.71139 zhCN client.
-- Without either field the spell texture is used.
--
-- `professionSkillLineId`/`professionSpellIds` normally also gate collection
-- (the character must own that primary profession). Entries flagged
-- `displayOnlyProfession` carry them purely so the overview can prove who owns
-- the cooldown; collection stays exactly as it was for those entries.
local function cooldownList(entries, defaultVisible)
    return resource("professionCd", "专业CD", "cooldown-list", "dynamic-cooldowns", false,
        { kind = "profession-cooldown-list", entries = entries }, defaultVisible, "FFFFFF", "专业冷却")
end

-- These summaries are backed by the same local-player APIs on every enabled
-- family. Version-specific currencies, upgrade tokens and special equipment
-- deliberately stay out of this list until that family's visible behaviour
-- and IDs have been verified independently.
local function baseResourceColumns()
    return {
        resource("mainProfession", "主专业", "profession", "wide", false,
            { kind = "profession-summary" }, true, "ADFF2F"),
        resource("weapons", "武器", "items", "dynamic-items", false,
            { kind = "equipment", slots = { 16, 17, 18 } }, true, "C084FC"),
        resource("trinkets", "饰品", "items", "dynamic-items", false,
            { kind = "equipment", slots = { 13, 14 } }, true, "C084FC"),
        resource("money", "金币", "money", "normal", true,
            { kind = "money" }, true, "FFD700"),
        resource("equipmentDetails", "装备详情", "items", "dynamic-items", false,
            { kind = "equipment" }, false),
    }
end

local CATALOG = {
    forever = {
        status = "pending-in-game-verification",
        raidColumns = {
            raid("BDforever", 3052, "深穴", "深穴", nil, { 3052 }, true, "00BFFF"),
            raid("HSforever", 2981, "海加尔峰", "海加尔峰", nil, { 2981 }, true, "00BFFF"),
            raid("ONYforever", 249, "黑龙", "奥妮克希亚的巢穴", nil, { 249 }, true, "00BFFF"),
        },
        resourceColumns = (function()
            local columns = baseResourceColumns()
            columns[#columns + 1] = resource("undermineReal", "安德麦雷亚尔", "number", "narrow", true,
                { kind = "currency", key = "undermineReal", currencyId = 3469, showHeaderIcon = true },
                true, "FFFFFF", "褪色的安德麦雷亚尔")
            columns[#columns + 1] = resource("honorPoints", "荣誉点数", "number", "narrow", true,
                { kind = "currency", key = "honorPoints", currencyId = 1792, showHeaderIcon = true }, false, "FFFFFF")
            columns[#columns + 1] = resource("merchantsFavor", "商人青睐", "number", "narrow", true,
                { kind = "currency", key = "merchantsFavor", currencyId = 3402, showHeaderIcon = true }, false, "FFFFFF")
            table.insert(columns, 2, resource("bootyBayWeekly", "藏宝海湾周常", "status", "normal", false,
                { kind = "activity", detector = "weekly-quest", cadence = "weekly",
                    questIds = { 96075, 96076, 96087, 96088 } }, true, "ADFF2F"))
            table.insert(columns, 3, cooldownList({
                { key = "transmute", title = "炼金转化", spellId = 17187,
                    spellIds = { 17187, 1317279, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 25146 },
                    professionSkillLineId = 171, professionSpellIds = { 2259, 3101, 3464, 11611 },
                    displayOnlyProfession = true,
                    iconItemId = 12360, iconFileDataId = 134459,
                    note = "奥金、军团石与精华转化共用冷却，以已学会配方的实际剩余时间为准。" },
                { key = "mooncloth", title = "月布", spellId = 18560,
                    professionSkillLineId = 197, professionSpellIds = { 3908, 3909, 3910, 12180 },
                    displayOnlyProfession = true,
                    iconItemId = 14342, iconFileDataId = 132895 },
                { key = "saltShaker", title = "筛盐", spellId = 19566, itemId = 15846, iconItemId = 15846,
                    iconFileDataId = 132836,
                    professionSpellId = 2108, professionSpellIds = { 2108, 3104, 3811, 10662 },
                    professionSkillLineId = 165, displayOnlyProfession = true },
                { key = "ironToGold", title = "点铁成金", spellId = 11479,
                    professionSkillLineId = 171, professionSpellIds = { 2259, 3101, 3464, 11611 },
                    displayOnlyProfession = true,
                    iconItemId = 3577, iconFileDataId = 133217 },
                { key = "mithrilToTruesilver", title = "转化秘银", spellId = 11480,
                    professionSkillLineId = 171, professionSpellIds = { 2259, 3101, 3464, 11611 },
                    displayOnlyProfession = true,
                    iconItemId = 6037, iconFileDataId = 133222 },
                -- Legacy-system talent, not a profession recipe: spell 1225469 (cooldown
                -- category 82800000 ms = 23 h; referenced by TraitDefinition rows) was read
                -- with wowdata from the local wowf 1.60.1.71427 zhCN client. Not every
                -- character takes it, so it is collected and shown only when the
                -- logged-in character has learned the spell (`learnedSpellOnly`).
                { key = "diligentStudy", title = "潜心研究", spellId = 1225469,
                    learnedSpellOnly = true,
                    note = "传承天赋，每日冷却；只有学会该天赋的角色才会显示。" },
            }, true))
            return columns
        end)(),
    },
    vanilla = {
        status = "pending-in-game-verification",
        raidColumns = {
            raid("MC", 409, "MC", "熔火之心", nil, { 409 }, true, "00BFFF"),
            raid("ONY", 249, "黑龙", "奥妮克希亚的巢穴", nil, { 249 }, true, "00BFFF"),
            raid("BWL", 469, "黑翼", "黑翼之巢", nil, { 469 }, true, "00BFFF"),
            raid("ZUG", 309, "祖格", "祖尔格拉布", nil, { 309 }, true, "00BFFF"),
            raid("AQL", 509, "废墟", "安其拉废墟", nil, { 509 }, true, "00BFFF"),
            raid("TAQ", 531, "安其拉", "安其拉神殿", nil, { 531 }, true, "00BFFF"),
            raid("NAXX", 533, "NAXX", "纳克萨玛斯", nil, { 533 }, true, "00BFFF"),
        },
        resourceColumns = {
            resource("mainProfession", "主专业", "profession", "wide", false,
                { kind = "profession-summary" }, true, "ADFF2F"),
            resource("weapons", "武器", "items", "dynamic-items", false,
                { kind = "equipment", slots = { 16, 17, 18 } }, true, "C084FC"),
            resource("trinkets", "饰品", "items", "dynamic-items", false,
                { kind = "equipment", slots = { 13, 14 } }, true, "C084FC"),
            resource("atieshFragment", "埃提耶什", "number", "narrow", false,
                { kind = "currency", key = "atieshFragment" }, true, "FFFFFF"),
            cooldownList({
                { key = "transmute", title = "炼金转化", spellId = 17187,
                    spellIds = { 17187, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 25146 },
                    professionSkillLineId = 171, professionSpellIds = { 2259, 3101, 3464, 11611 },
                    displayOnlyProfession = true,
                    iconItemId = 12360, iconFileDataId = 134459,
                    note = "奥金与精华转化共用冷却，以已学会配方的实际剩余时间为准。" },
                { key = "saltShaker", title = "筛盐", spellId = 19566, itemId = 15846, iconItemId = 15846,
                    iconFileDataId = 132836,
                    professionSpellId = 2108, professionSpellIds = { 2108, 3104, 3811, 10662 },
                    professionSkillLineId = 165, displayOnlyProfession = true },
                { key = "mooncloth", title = "月布", spellId = 18560,
                    professionSkillLineId = 197, professionSpellIds = { 3908, 3909, 3910, 12180 },
                    displayOnlyProfession = true,
                    iconItemId = 14342, iconFileDataId = 132895 },
            }, true),
            resource("money", "金币", "money", "normal", true,
                { kind = "money" }, true, "FFD700"),
            resource("equipmentDetails", "装备详情", "items", "dynamic-items", false,
                { kind = "equipment" }, false),
        },
    },
    tbc = {
        status = "pending-in-game-verification",
        raidColumns = {
            raid("SW", 580, "太阳井", "太阳之井高地", nil, { 580 }, true, "00BFFF"),
            raid("BT", 564, "黑庙", "黑暗神殿", nil, { 564 }, true, "00BFFF"),
            raid("HS", 534, "海山", "海加尔山之战", nil, { 534 }, true, "00BFFF"),
            raid("ZA", 568, "祖阿曼", "祖阿曼", nil, { 568 }, true, "00BFFF"),
            raid("TK", 550, "风暴", "风暴要塞", nil, { 550 }, true, "00BFFF"),
            raid("SSC", 548, "毒蛇", "毒蛇神殿", nil, { 548 }, true, "00BFFF"),
            raid("GL", 565, "格鲁尔", "格鲁尔的巢穴", nil, { 565 }, true, "00BFFF"),
            raid("ML", 544, "玛胖", "玛瑟里顿的巢穴", nil, { 544 }, true, "00BFFF"),
            raid("KZ", 532, "卡拉赞", "卡拉赞", nil, { 532 }, true, "00BFFF"),
        },
        resourceColumns = {
            resource("mainProfession", "主专业", "profession", "wide", false,
                { kind = "profession-summary" }, true, "ADFF2F"),
            resource("weapons", "武器", "items", "dynamic-items", false,
                { kind = "equipment", slots = { 16, 17, 18 } }, true, "C084FC"),
            resource("trinkets", "饰品", "items", "dynamic-items", false,
                { kind = "equipment", slots = { 13, 14 } }, true, "C084FC"),
            resource("badgeOfJustice", "公正徽章", "number", "narrow", false,
                { kind = "currency", key = "badgeOfJustice" }, true, "FFFFFF"),
            resource("honor", "荣誉", "number", "narrow", true,
                { kind = "currency", key = "honor" }, true, "FFFFFF"),
            resource("arenaPoints", "竞技场点数", "number", "narrow", true,
                { kind = "currency", key = "arenaPoints" }, false, "FFFFFF"),
            resource("money", "金币", "money", "normal", true,
                { kind = "money" }, true, "FFD700"),
            resource("equipmentDetails", "装备详情", "items", "dynamic-items", false,
                { kind = "equipment" }, false),
        },
    },
    wrath = {
        status = "unverified",
        raidColumns = {},
        resourceColumns = {},
    },
    titan = {
        status = "tested-in-game",
        raidColumns = {
            -- P7. Pit confirmed 2026-12-04 that Karazhan is 25-player. Still no
            -- maxPlayers filter: the Map row says 10 and the lockout size the
            -- server reports is unconfirmed. A wrong filter would leave the
            -- column empty forever.
            raid("KZtitan", 532, "卡拉赞", "卡拉赞", nil, { 532 }, true, "00BFFF"),
            raid("GLtitan", 565, "格鲁尔", "格鲁尔的巢穴", nil, { 565 }, true, "00BFFF"),
            raid("MLtitan", 544, "玛胖", "玛瑟里顿的巢穴", nil, { 544 }, true, "00BFFF"),
            raid("ULDtitan", 603, "ULD", "奥杜尔", nil, { 603 }, true, "00BFFF", 25),
            raid("SWtitan", 580, "太阳井", "太阳之井高地", nil, { 580 }, true, "00BFFF"),
            raid("ZAtitan", 568, "祖阿曼", "祖阿曼", nil, { 568 }, true, "00BFFF"),
            raid("TOCtitan", 649, "TOC", "十字军的试炼", nil, { 649 }, true, "00BFFF"),
            raid("ZUGtitan", 309, "ZG", "祖尔格拉布", nil, { 309 }, true, "00BFFF"),
            raid("NAXXtitan", 533, "NAXX", "纳克萨玛斯", nil, { 533 }, true, "00BFFF"),
            raid("MCtitan", 409, "MC", "熔火之心", nil, { 409 }, true, "00BFFF"),
            raid("VOAtitan", 624, "宝库", "阿尔卡冯的宝库", nil, { 624 }, true, "00BFFF"),
            raid("OStitan", 615, "黑曜石", "黑曜石圣殿", nil, { 615 }, false, "00BFFF"),
            raid("EOEtitan", 616, "永恒", "永恒之眼", nil, { 616 }, false, "00BFFF"),
            raid("SSCtitan", 548, "毒蛇", "毒蛇神殿", nil, { 548 }, false, "00BFFF"),
            raid("TKtitan", 550, "风暴", "风暴要塞", nil, { 550 }, false, "00BFFF"),
            raid("Doomwalker", 119, "末日行者", "末日行者", nil, { 119 }, false, "99CCFF"),
            raid("DoomLordKazzak", 118, "末日领主", "末日领主卡扎克", nil, { 118 }, false, "99CCFF"),
            raid("Lanlongtitan", 116, "蓝龙", "艾索雷葛斯", nil, { 116 }, false, "99CCFF"),
            raid("Kazaketitan", 117, "卡扎克", "卡扎克", nil, { 117 }, false, "99CCFF"),
        },
        resourceColumns = {
            resource("mainProfession", "主专业", "profession", "wide", false,
                { kind = "profession-summary" }, true, "ADFF2F"),
            resource("weapons", "武器", "items", "dynamic-items", false,
                { kind = "equipment", slots = { 16, 17, 18 } }, true, "C084FC"),
            resource("trinkets", "饰品", "items", "dynamic-items", false,
                { kind = "equipment", slots = { 13, 14 } }, true, "C084FC"),
            resource("legendaryItems", "已有", "items", "dynamic-items", false,
                { kind = "tracked-items", prefix = "legendary:" }, true, "ff8000"),
            resource("upgradeItems", "升级", "items", "dynamic-items", false,
                { kind = "tracked-items", prefix = "upgrade:" }, true, "ff8000"),
            resource("raidWeekly", "周常", "status", "wide", false,
                { kind = "activity", detector = "weekly-quest", cadence = "weekly",
                    questIds = { 93975, 94577, 94579, 95037, 96312, 96315, 96318 } }, true, "FF8C00",
                "本周团本周常交付状态"),
            resource("zgWeekly", "祖格周常", "status", "wide", false,
                { kind = "activity", detector = "weekly-quest", cadence = "weekly",
                    questIds = { 98183 } }, true, "FF8C00", "本周祖格周常交付状态"),
            resource("fishingDaily", "钓鱼任务", "status", "wide", false,
                { kind = "activity", detector = "profession-daily", cadence = "daily",
                    professionSkillLineId = 356, professionSpellId = 7620,
                    questIds = { 13830, 13832, 13833, 13834, 13836 } }, true, nil,
                "达拉然钓鱼日常：今日交付状态"),
            resource("jewelcraftingDaily", "珠宝任务", "status", "wide", false,
                { kind = "activity", detector = "profession-daily", cadence = "daily",
                    professionSkillLineId = 755, professionSpellId = 25229,
                    questIds = { 12958, 12959, 12960, 12961, 12962, 12963 } }, true, nil,
                "达拉然珠宝日常：今日交付状态"),
            resource("cookingDaily", "烹饪任务", "status", "wide", false,
                { kind = "activity", detector = "profession-daily", cadence = "daily",
                    professionSkillLineId = 185, professionSpellId = 2550,
                    questIdsByFaction = {
                        Alliance = { 13100, 13101, 13102, 13103, 13107 },
                        Horde = { 13112, 13113, 13114, 13115, 13116 },
                    } }, true, nil, "达拉然烹饪日常：今日交付状态"),
            resource("titanEmber", "余烬", "number", "narrow", true,
                { kind = "currency", key = "titanEmber", currencyId = 3403, showHeaderIcon = true }, true, "ff9900"),
            resource("titanShard", "碎片", "number", "narrow", true,
                { kind = "currency", key = "titanShard", currencyId = 3406, showHeaderIcon = true }, true, "7B68EE"),
            resource("jewelcraftingToken", "珠宝日常", "number", "narrow", true,
                { kind = "currency", key = "jewelcraftingToken" }, false, "FFFFFF"),
            resource("cookingToken", "烹饪日常", "number", "narrow", true,
                { kind = "currency", key = "cookingToken" }, false, "FFFFFF"),
            resource("championSeal", "冠军徽记", "number", "narrow", true,
                { kind = "currency", key = "championSeal" }, false, "FFFFFF"),
            resource("stoneKeeper", "岩石", "number", "narrow", true,
                { kind = "currency", key = "stoneKeeper", currencyId = 161, showHeaderIcon = true }, true, "FFFFFF"),
            resource("arena", "竞技场点数", "number", "narrow", true,
                { kind = "currency", key = "arena" }, false, "FFFFFF"),
            resource("honor", "荣誉", "number", "narrow", true,
                { kind = "currency", key = "honor", currencyId = 1901, showHeaderIcon = true }, true, "FFFFFF"),
            cooldownList({
                { key = "alchemyResearch", title = "炼金研究", spellId = 60893, professionSkillLineId = 171 },
                { key = "alchemyTransmute", title = "炼金转化", spellId = 66660, professionSkillLineId = 171 },
                { key = "inscriptionResearch", title = "铭文研究", spellId = 61177, professionSkillLineId = 773 },
                { key = "minorInscription", title = "次级铭文", spellId = 61288, professionSkillLineId = 773 },
                { key = "icyPrism", title = "寒冰棱镜", spellId = 62242, professionSkillLineId = 755 },
                { key = "smeltTitansteel", title = "泰坦精钢", spellId = 55208, professionSkillLineId = 186 },
                { key = "spellweave", title = "法术纹布", spellId = 56003, professionSkillLineId = 197 },
                { key = "ebonweave", title = "乌纹布", spellId = 56002, professionSkillLineId = 197 },
                { key = "moonshroud", title = "月影布", spellId = 56001, professionSkillLineId = 197 },
                { key = "glacialBag", title = "冰川包", spellId = 56005, professionSkillLineId = 197 },
            }, false),
            resource("money", "金币", "money", "normal", true, { kind = "money" }, true, "FFD700"),
            resource("equipmentDetails", "装备详情", "items", "dynamic-items", false,
                { kind = "equipment" }, false),
        },
    },
    cata = {
        status = "unverified",
        raidColumns = {},
        resourceColumns = {},
    },
    mop = {
        status = "pending-in-game-verification",
        raidColumns = {
            raid("MSV", 1008, "宝库", "魔古山宝库", nil, { 1008 }, true, "00BFFF"),
            raid("HOF", 1009, "恐惧", "恐惧之心", nil, { 1009 }, true, "00BFFF"),
            raid("TES", 996, "永春", "永春台", nil, { 996 }, true, "00BFFF"),
            raid("TOT", 1098, "雷电", "雷电王座", nil, { 1098 }, true, "00BFFF"),
            raid("SOO", 1136, "奥格", "决战奥格瑞玛", nil, { 1136 }, true, "00BFFF"),
        },
        resourceColumns = {
            resource("mainProfession", "主专业", "profession", "wide", false,
                { kind = "profession-summary" }, true, "ADFF2F"),
            resource("weapons", "武器", "items", "dynamic-items", false,
                { kind = "equipment", slots = { 16, 17, 18 } }, true, "C084FC"),
            resource("trinkets", "饰品", "items", "dynamic-items", false,
                { kind = "equipment", slots = { 13, 14 } }, true, "C084FC"),
            resource("celestialFirst", "天神首胜", "status", "normal", false,
                { kind = "activity", key = "celestialFirst", detector = "lfg-daily",
                    cadence = "daily", nameTokens = { "天神", "Celestial" } }, false, "99CCFF"),
            resource("farmHarvest", "农场收菜", "status", "normal", false,
                { kind = "activity", key = "farmHarvest", detector = "farm-loot",
                    cadence = "daily" }, false, "99CCFF"),
            resource("augustCelestials", "四天神", "status", "normal", false,
                { kind = "activity", key = "augustCelestials", detector = "quest-flag",
                    cadence = "weekly", questId = 33117 }, false, "99CCFF"),
            resource("ordos", "火牛", "status", "normal", false,
                { kind = "activity", key = "ordos", detector = "quest-flag",
                    cadence = "weekly", questId = 33118 }, false, "99CCFF", "野牛人火神斡耳朵斯"),
            resource("valor", "勇气", "number", "narrow", false,
                { kind = "currency", key = "valor", currencyId = 396, showHeaderIcon = true }, true, "FFFFFF"),
            resource("justice", "正义", "number", "narrow", false,
                { kind = "currency", key = "justice", currencyId = 395, showHeaderIcon = true }, true, "FFFFFF"),
            resource("roll", "战火徽记", "number", "narrow", false,
                { kind = "currency", key = "roll", currencyId = 776, showHeaderIcon = true }, true, "FFFFFF"),
            resource("conquest", "征服点数", "number", "narrow", false,
                { kind = "currency", key = "conquest", currencyId = 390, showHeaderIcon = true }, false, "FFFFFF"),
            resource("honor", "荣誉", "number", "narrow", false,
                { kind = "currency", key = "honor", currencyId = 1901, showHeaderIcon = true }, false, "FFFFFF"),
            resource("ironpawToken", "铁掌代币", "number", "narrow", false,
                { kind = "currency", key = "ironpawToken", currencyId = 402, showHeaderIcon = true }, false, "FFFFFF"),
            resource("darkmoonTicket", "暗月奖券", "number", "narrow", false,
                { kind = "currency", key = "darkmoonTicket", currencyId = 515, showHeaderIcon = true }, false, "FFFFFF"),
            resource("elderCharm", "长者好运符", "number", "narrow", false,
                { kind = "currency", key = "elderCharm", currencyId = 697, showHeaderIcon = true }, false, "FFFFFF"),
            resource("lesserCharm", "次级好运符", "number", "narrow", false,
                { kind = "currency", key = "lesserCharm", currencyId = 738, showHeaderIcon = true }, false, "FFFFFF"),
            resource("moguRune", "魔古命运符文", "number", "narrow", false,
                { kind = "currency", key = "moguRune", currencyId = 752, showHeaderIcon = true }, false, "FFFFFF"),
            resource("timelessCoin", "永恒铸币", "number", "narrow", false,
                { kind = "currency", key = "timelessCoin", currencyId = 777, showHeaderIcon = true }, false, "FFFFFF"),
            cooldownList({
                { key = "transmuteLivingSteel", title = "活化钢", spellId = 114780, professionSkillLineId = 171 },
                { key = "lightningSteelIngot", title = "闪电钢锭", spellId = 138646, professionSkillLineId = 164 },
                { key = "shaCrystal", title = "煞水晶", spellId = 116499, professionSkillLineId = 333 },
                { key = "scrollOfWisdom", title = "智慧卷轴", spellId = 112996, professionSkillLineId = 773 },
                { key = "facetsOfResearch", title = "研究刻面", spellId = 131686, professionSkillLineId = 755 },
                { key = "serpentsHeart", title = "蛇心", spellId = 140050, professionSkillLineId = 755 },
                { key = "magnificenceOfLeather", title = "壮丽皮革", spellId = 140040, professionSkillLineId = 165 },
                { key = "imperialSilk", title = "帝国丝绸", spellId = 125557, professionSkillLineId = 197 },
                { key = "jardsPeculiarEnergy", title = "贾德能量", spellId = 139176, professionSkillLineId = 202 },
            }, false),
            resource("money", "金币", "money", "normal", true, { kind = "money" }, true, "FFD700"),
            resource("equipmentDetails", "装备详情", "items", "dynamic-items", false,
                { kind = "equipment" }, false),
        },
    },
    retail = {
        status = "pending-in-game-verification",
        raidColumns = {
            raid("DR", 2939, "梦境", "梦境裂隙", nil, { 2939 }, false, "00BFFF"),
            raid("MQD", 2913, "奎尔", "进军奎尔丹纳斯", nil, { 2913 }, false, "00BFFF"),
            raid("Micosis", 1592, "孢陨", "孢陨幽境", nil, { 1592 }, false, "00BFFF"),
            -- 潮缚石窟 is present in the BGLite baseline only as a commented-out
            -- candidate (Core/DB/DB.lua), so it stays a hidden pending column.
            raid("TG", 2987, "潮缚", "潮缚石窟", nil, { 2987 }, false, "00BFFF"),
        },
        -- Retail shares only the local summary columns plus a list of candidate
        -- currency IDs. None of the candidates is registered with a currency ID
        -- yet, so canReadColumn() hides every one until a real-client check
        -- confirms the ID; they never render a guessed value. Retail has no
        -- profession cooldown columns.
        resourceColumns = (function()
            local columns = baseResourceColumns()
            for _, id in ipairs({
                3319, 3316, 3373, 3376, 3377, 3379, 3385, 3392, 3400,
                3256, 3257, 3258, 3259, 3260, 3261, 3262, 3263, 3264, 3265, 3266,
                3028, 3310, 3212, 3378, 3383, 3341, 3343, 3345, 3347,
            }) do
                columns[#columns + 1] = resource("currency" .. id, "候选货币", "number", "narrow", false,
                    { kind = "currency", key = "currency" .. id }, false, "FFFFFF")
            end
            return columns
        end)(),
    },
}

-- Optional secondary-skill level columns. They are hidden by default so every
-- existing layout is unchanged; the player can opt in per column in the role
-- overview settings. Only catalogs with a profession summary get them, and the
-- level comes from the current character's own skill list.
local SECONDARY_SKILL_COLUMNS = {
    { id = "secondaryCooking", key = "cooking", title = "烹饪",
        fullTitle = "烹饪技能等级", settingsTitle = "副专业：烹饪" },
    { id = "secondaryFishing", key = "fishing", title = "钓鱼",
        fullTitle = "钓鱼技能等级", settingsTitle = "副专业：钓鱼" },
    { id = "secondaryFirstAid", key = "firstAid", title = "急救",
        fullTitle = "急救技能等级", settingsTitle = "副专业：急救" },
}

for _, catalog in pairs(CATALOG) do
    local hasProfessionSummary = false
    for _, column in ipairs(catalog.resourceColumns) do
        if column.id == "mainProfession" then hasProfessionSummary = true end
    end
    if hasProfessionSummary then
        for _, definition in ipairs(SECONDARY_SKILL_COLUMNS) do
            local column = resource(definition.id, definition.title, "number", "narrow", false,
                { kind = "secondary-skill", key = definition.key }, false, "FFFFFF", definition.fullTitle)
            column.settingsTitle = definition.settingsTitle
            catalog.resourceColumns[#catalog.resourceColumns + 1] = column
        end
    end
end

-- Common rested column across all catalogs, including Forever. Unreadable
-- observations render blank rather than a guessed percentage.
for _, catalog in pairs(CATALOG) do
    local columns = catalog.resourceColumns
    columns[#columns + 1] = resource("restXp", "休息经验", "number", "narrow", false,
        { kind = "rested-xp" }, true, "FFFFFF")
end

local function clone(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    for key, child in pairs(value) do
        copy[clone(key, seen)] = clone(child, seen)
    end
    return copy
end

local SECTION_KEY = { raid = "raidColumns", resource = "resourceColumns" }

-- Returns a defensive copy so callers may sort, filter or annotate freely.
function M.forFamily(family)
    local catalog = type(family) == "string" and CATALOG[family] or nil
    if not catalog then return nil end
    return {
        family = family,
        status = catalog.status,
        raidColumns = clone(catalog.raidColumns),
        resourceColumns = clone(catalog.resourceColumns),
    }
end

function M.status(family)
    local catalog = type(family) == "string" and CATALOG[family] or nil
    return catalog and catalog.status or "unverified"
end

function M.column(family, section, columnId)
    local catalog = type(family) == "string" and CATALOG[family] or nil
    local key = SECTION_KEY[section]
    if not catalog or not key or type(columnId) ~= "string" then return nil end
    for _, column in ipairs(catalog[key]) do
        if column.id == columnId then return clone(column) end
    end
    return nil
end

-- Unknown families and columns default to hidden rather than shown, so a
-- catalog gap can never leak an unexplained column into the table.
function M.defaultVisible(family, section, columnId)
    local column = M.column(family, section, columnId)
    if not column then return false end
    return column.defaultVisible == true
end

BG.BGNext.OwnCharactersCatalog = M
return M

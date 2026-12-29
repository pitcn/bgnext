local function read(path)
    local file = assert(io.open(path, "rb"))
    local source = file:read("*a")
    file:close()
    return source
end

local function trackedBGNextFiles()
    local pipe = assert(io.popen('git ls-files "Core/BGNext/*.lua"'))
    local files = {}
    for path in pipe:lines() do
        files[#files + 1] = path
    end
    assert(pipe:close())
    return files
end

local function staticLocaleKeys(source)
    local keys = {}
    for key in source:gmatch('L%["([^"\r\n]+)"%]') do keys[key] = true end
    for key in source:gmatch("L%['([^'\r\n]+)'%]") do keys[key] = true end
    return keys
end

local function englishAssignments(source)
    local values = {}
    for key, value in source:gmatch('L%["([^"\r\n]+)"%]%s*=%s*"([^"\r\n]*)"') do
        values[key] = value
    end
    for key, value in source:gmatch("L%['([^'\r\n]+)'%]%s*=%s*'([^'\r\n]*)'") do
        values[key] = value
    end
    return values
end

local function formatSignature(value)
    local signature = {}
    value = value:gsub("%%%%", "")
    for token in value:gmatch("%%[%d%.$%-%+ #*]*[cdeEfgGiouXxqs]") do
        signature[#signature + 1] = token
    end
    return table.concat(signature, ",")
end

local function loadLocale(locale)
    local oldGetLocale, oldGetBuildInfo = GetLocale, GetBuildInfo
    GetLocale = function() return locale end
    GetBuildInfo = function() return nil, nil, nil, 11508 end
    local ns = {}
    assert(loadfile("Locales/zhCN.lua"))("BGNext", ns)
    assert(loadfile("Locales/zhTW.lua"))("BGNext", ns)
    assert(loadfile("Locales/enUS.lua"))("BGNext", ns)
    assert(loadfile("Core/BGNext/Init.lua"))("BGNext", ns)
    GetLocale, GetBuildInfo = oldGetLocale, oldGetBuildInfo
    return ns
end

return function(test)
    local required = {}
    for _, key in ipairs({
        "本团不再提醒", "本团不再提醒仅对本表生效；换团或清空后恢复，最长7天。",
        "全部部位", "头部", "颈部", "肩部", "胸部", "腰部", "腿部", "脚部", "腕部", "手部", "手指", "饰品",
        "背部", "武器", "副手", "远程", "兑换物/其他", "待分类", "按Boss", "按部位", "已选",
        "周常", "祖格周常", "本周团本周常交付状态", "本周祖格周常交付状态",
    }) do required[key] = true end
    for _, key in ipairs({
        "入团欢迎语", "启用入团欢迎语", "欢迎语已保存。",
        "仅团长开启后，新人入团时自动发到团队频道；多人入团合并发送，至少间隔30秒。内容对全团可见，请勿填写个人敏感信息。",
        "填写一行欢迎语（最多240字节），按回车保存；不支持换行或颜色链接。",
        "请填写有效的一行欢迎语，最多240字节，不含颜色、链接或控制字符。",
    }) do required[key] = true end
    for _, path in ipairs(trackedBGNextFiles()) do
        for key in pairs(staticLocaleKeys(read(path))) do required[key] = true end
    end

    local englishSource = read("Locales/enUS.lua")
    local english = englishAssignments(englishSource)
    local traditional = englishAssignments(read("Locales/zhTW.lua"))
    -- Include BGNext-owned locale extensions loaded after upstream locales.
    -- rawget keeps fallback keys from satisfying translation coverage.
    local englishRuntime, traditionalRuntime = loadLocale("enUS"), loadLocale("zhTW")
    for key in pairs(required) do
        english[key] = english[key] or rawget(englishRuntime.L, key)
        traditional[key] = traditional[key] or rawget(traditionalRuntime.L, key)
    end
    local missing = {}
    local missingTraditional = {}
    for key in pairs(required) do
        if english[key] == nil then missing[#missing + 1] = key end
        if traditional[key] == nil then missingTraditional[#missingTraditional + 1] = key end
    end
    table.sort(missing)
    table.sort(missingTraditional)
    test.eq(#missing, 0, "every BGNext-owned static locale key has an English translation: " .. table.concat(missing, " | "))
    test.eq(#missingTraditional, 0,
        "every BGNext-owned static locale key has a Traditional Chinese translation: " .. table.concat(missingTraditional, " | "))

    for key in pairs(required) do
        local value = assert(english[key], "missing English value for " .. key)
        test.eq(value:find("[\228-\233][\128-\191][\128-\191]") == nil, true,
            "English translation contains CJK text: " .. key .. " = " .. value)
        test.eq(formatSignature(value), formatSignature(key), "format placeholders match for " .. key)
    end
    for key, value in pairs(english) do
        test.eq(formatSignature(value), formatSignature(key), "English placeholder signature matches for " .. key)
    end

    local expectedEnglish = {
        ["你可以在该模式，调整拍卖UI的位置，预览UI缩放和层级效果。只能在非团队状态下使用。"] =
            "Use this mode outside a group to reposition the auction UI and preview its scale and frame level.",
        ["调整自动拍卖UI的大小。"] = "Adjust the automatic auction UI size.",
        ["调整装备记录通知和交易通知的位置。"] = "Adjust the position of loot-record and trade notifications.",
        ["快捷命令：/BGM"] = "Shortcut: /BGM",
        ["调整表格UI的大小。"] = "Adjust the table UI size.",
        ["调整背景材质透明度。"] = "Adjust the background opacity.",
        ["调整该字体的大小。"] = "Adjust this font size.",
        ["输入金额和欠款时自动加两个0，减少记账操作，提高记账效率。"] =
            "Automatically append two zeros to amounts and debts for faster bookkeeping.",
        ["快捷命令：/BGO"] = "Shortcut: /BGO",
        ["专业冷却"] = "Profession cooldowns",
        ["已就绪"] = "Ready",
        ["%s 就绪（剩余 %s）"] = "Ready at %s (%s left)",
        ["未记录到该角色已学会的专业冷却；登录该角色后会自动刷新。"] =
            "No learned profession cooldown recorded for this character; it refreshes when you log in to it.",
        ["%d天"] = "%dd",
        ["%d时"] = "%dh",
        ["%d分"] = "%dm",
        ["<1分"] = "<1m",
        ["月布"] = "Mooncloth",
        ["筛盐"] = "Salt Shaker",
    }
    for key, value in pairs(expectedEnglish) do
        test.eq(english[key], value, "active English UI copy is reviewed: " .. key)
    end

    test.eq(englishSource:find("BGNext v0%.2%.3", 1, false), nil, "English guide is not pinned to an obsolete version")
    test.eq(english["添加装备"], "Add Equipment", "active Add Equipment label remains English")

    local wishlistSource = read("Core/BGNext/WishlistUI.lua")
    local wishlistCopy = {
        ["合并导入"] = "Merge",
        ["替换导入"] = "Replace",
        ["心愿已发生变化，请重新预览后再导入。"] =
            "Your wishlist changed. Preview the import again before applying it.",
        ["心愿导入失败：当前角色信息不可用。"] =
            "Wishlist import failed: the current character is unavailable.",
        ["心愿清单导入成功：新增%d，覆盖%d，删除%d。"] =
            "Wishlist imported: %d added, %d overwritten, %d deleted.",
        ["心愿导入失败：%s"] = "Wishlist import failed: %s",
        ["确认合并心愿？涉及%d个副本：新增%d，覆盖%d，删除%d。"] =
            "Merge wishlist data for %d raid(s)? %d added, %d overwritten, %d deleted.",
        ["确认替换心愿？涉及%d个副本：新增%d，覆盖%d，删除%d。"] =
            "Replace wishlist data for %d raid(s)? %d added, %d overwritten, %d deleted.",
    }
    for key, value in pairs(wishlistCopy) do
        test.eq(wishlistSource:find('L["' .. key .. '"]', 1, true) ~= nil, true,
            "wishlist import copy uses the locale table: " .. key)
        test.eq(english[key], value, "wishlist import English copy is reviewed: " .. key)
    end

    local zhCN = loadLocale("zhCN")
    local zhTW = loadLocale("zhTW")
    local enUS = loadLocale("enUS")
    local enGB = loadLocale("enGB")
    local deDE = loadLocale("deDE")
    for _, localized in ipairs({ zhCN, zhTW, enUS, enGB, deDE }) do
        for key, value in pairs(localized.L) do
            test.eq(type(value), "string", "loaded UI translation must be text: " .. key)
        end
        test.eq(type(localized.L["存储与隐私"]), "string", "storage tab receives text, never a boolean")
        for _, key in ipairs({ "钓鱼任务", "珠宝任务", "烹饪任务",
            "达拉然钓鱼日常：今日交付状态", "达拉然珠宝日常：今日交付状态", "达拉然烹饪日常：今日交付状态",
            "以今日交付日常任务为准；未学习对应专业时显示不适用。" }) do
            test.eq(type(rawget(localized.L, key)), "string", "profession daily text is explicitly translated: " .. key)
        end
        test.eq(type(rawget(localized.L, "无法确认交易对象，已跳过自动记账，请手动核对账单。")), "string",
            "manual trade check has an explicit translation")
        test.eq(type(localized.updateText_now), "table", "current in-game update notes are available")
        test.eq(localized.updateText_now[1], "BGNext 0.8.46-test.6", "current in-game update notes use the release version")
        for index, value in ipairs(localized.updateText_now) do
            test.eq(type(value), "string", "current in-game update note is text at index " .. index)
        end
        local guide = table.concat(localized.instructionsText, "\n")
        test.eq(guide:find(localized.L["备选"], 1, true) ~= nil, true,
            "guide explains the starting wishlist priority in every locale")
        local previousBG = BG
        BG = { BGNext = {} }
        dofile("Core/BGNext/Identity.lua")
        local releaseInfo = assert(loadfile("Core/BGNext/ReleaseInfo.lua"))("BGNext", localized)
        test.eq(releaseInfo.changelog[1], localized.L["普通邮寄收到成功回执就继续，陌生人确认框关闭后还会核对扣款。遇到“待核对”请查扣款和到账，勿整批重寄。"],
            "in-game release notes use the selected locale")
        -- Rule from 12/05: the in-game update notes list only the current release.
        test.eq(#localized.updateText_now, #releaseInfo.changelog + 1,
            "in-game update notes carry only the current release items")
        for index, text in ipairs(releaseInfo.changelog) do
            test.eq(localized.updateText_now[index + 1], text,
                "in-game update note " .. index .. " matches the current release notes")
        end
        local older = {}
        for _, release in ipairs(releaseInfo.history) do
            for _, text in ipairs(release.changelog) do older[text] = release.version end
        end
        for index = 2, #localized.updateText_now do
            test.eq(older[localized.updateText_now[index]], nil,
                "in-game update note " .. index .. " is not carried over from an older release")
        end
        BG = previousBG
    end
    -- Every cooldown name in the catalog is translated, including the ones that
    -- previously fell back to Chinese on English clients (月布, 筛盐, Titan/MoP titles).
    do
        local previousBG = BG
        BG = { BGNext = {} }
        local Catalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")
        BG = previousBG
        local traditionalValues = englishAssignments(read("Locales/zhTW.lua"))
        for _, family in ipairs({ "forever", "vanilla", "titan", "mop" }) do
            local list = assert(Catalog.column(family, "resource", "professionCd"))
            test.eq(zhTW.L["专业CD"] ~= nil, true, "list heading has a Traditional value")
            for _, entry in ipairs(list.source.entries) do
                test.eq(type(english[entry.title]), "string", family .. " English name for " .. entry.title)
                test.eq(english[entry.title]:find("[\228-\233][\128-\191][\128-\191]") == nil, true,
                    family .. " English name has no CJK: " .. entry.title)
                test.eq(type(traditionalValues[entry.title]), "string", family .. " Traditional name for " .. entry.title)
                if entry.note then
                    test.eq(type(english[entry.note]), "string", family .. " English note for " .. entry.key)
                end
            end
        end
    end
    -- Locale tables still translate the old compact unit keys; the cell itself always uses ASCII d/h/m.
    test.eq(string.format(enUS.L["%d天"], 3), "3d", "English compact days")
    test.eq(string.format(enUS.L["%d时"], 5), "5h", "English compact hours")
    test.eq(string.format(enUS.L["%d分"], 5), "5m", "English compact minutes")
    test.eq(enUS.L["<1分"], "<1m", "English compact sub-minute")
    test.eq(string.format(zhTW.L["%d时"], 5), "5時", "Traditional compact hours")
    test.eq(string.format(zhCN.L["%d天"], 3), "3天", "Simplified compact days fall back to themselves")
    do
        local previousBG = BG
        BG = { BGNext = {} }
        local englishView = assert(loadfile("Core/BGNext/OwnCharactersView.lua"))("BGNext", enUS)
        BG = previousBG
        test.eq(englishView.formatCompactCountdown(0, 3 * 86400 + 5), "3d", "English client shows compact days")
        test.eq(englishView.formatCompactCountdown(0, 3 * 86400 + 23 * 3600), "3d23h", "English client shows days and leftover hours")
        test.eq(englishView.formatCompactCountdown(0, 5 * 3600 + 5), "5h", "English client shows compact hours")
        test.eq(englishView.formatCompactCountdown(0, 5 * 3600 + 20 * 60), "5h20m", "English client shows hours and leftover minutes")
        test.eq(englishView.formatCompactCountdown(0, 5 * 60 + 5), "5m", "English client shows compact minutes")
        test.eq(englishView.formatCompactCountdown(0, 30), "<1m", "English client shows the sub-minute form")
    end
    test.eq(zhCN.L["开始对账"], "开始对账", "Simplified Chinese clients use zhCN")
    test.eq(zhTW.L["开始对账"], "開始對賬", "Traditional Chinese clients use zhTW")
    test.eq(enUS.L["开始对账"], "Start Reconciliation", "enUS clients use English")
    test.eq(enGB.L["开始对账"], "Start Reconciliation", "enGB clients fall back to English")
    test.eq(deDE.L["开始对账"], "Start Reconciliation", "all non-Chinese clients fall back to English")
    for _, path in ipairs({ "Locales/zhCN.lua", "Locales/zhTW.lua", "Locales/enUS.lua" }) do
        local count = 0
        for _ in read(path):gmatch("ns%.updateText_now%s*=") do count = count + 1 end
        test.eq(count, 1, path .. " defines the current update notes exactly once")
    end
end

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
    GetLocale, GetBuildInfo = oldGetLocale, oldGetBuildInfo
    return ns
end

return function(test)
    local required = {}
    for _, key in ipairs({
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
        test.eq(type(localized.updateText_now), "table", "current in-game update notes are available")
        test.eq(localized.updateText_now[1], "BGNext 0.8.26", "current in-game update notes use the release version")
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
        test.eq(releaseInfo.changelog[1], localized.L["小地图按钮右键菜单改成更现代的样式：标题带版本号、每项左侧带图标、分组分隔线、整行悬停高亮，宽度随文字自适应，贴着按钮弹出，可按 Esc 关闭；新增「锁定小地图图标」。同时修复菜单被 EllesmereUI 等小地图按钮收纳框盖住的问题。"],
            "in-game release notes use the selected locale")
        BG = previousBG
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

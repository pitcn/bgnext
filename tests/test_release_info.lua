return function(test)
    BG = { BGNext = {} }
    dofile("Core/BGNext/Identity.lua")
    local info = dofile("Core/BGNext/ReleaseInfo.lua")

    test.eq(info.projectName, "BGNext", "project name")
    test.eq(info.version, "0.8.46", "BGNext release version is independent")
    test.eq(info.upstreamVersion, "2.4.2", "official upstream version remains disclosed")
    test.eq(info.protocolVersion, "2.4.0", "mixed-group protocol version remains compatible")
    test.eq(info.author, "国服社区共创", "community author")
    test.eq(info.official, false, "independent project")
    test.eq(type(info.changelog), "table", "local changelog")
    local changelogItems = table.concat(info.changelog, "\n")
    test.eq(#info.changelog, 13, "formal release covers the updates since 0.8.45")
    for _, text in ipairs({ "普通邮寄", "核对扣款", "待核对", "英文逗号", "上次实测值", "离线估算", "格罗玛什之戒", "手动最低加价", "受保护姓名", "成交记录", "发送失败", "Alt+Z", "深穴", "海加尔峰", "馆长", "护腿", "格鲁尔", "手套", "清账提醒", "6小时", "本团不再提醒", "仅对本表生效", "最长7天", "无法确认交易对象", "手动核对", "同一笔交易", "本人姓名", "自动出价", "40%", "P7三本" }) do
        test.eq(changelogItems:find(text, 1, true) ~= nil, true, "in-game release notes cover " .. text)
    end
    test.eq(changelogItems:find("游戏内验收", 1, true), nil, "current player notes avoid internal QA status")
    test.eq(changelogItems:find("装备目录扩充", 1, true), nil,
        "release notes no longer advertise the removed catalog")
    test.eq(type(info.history), "table", "historical release notes are available")
    local previous = table.concat(info.history[1].changelog, "\n")
    for _, text in ipairs({ "清账提醒", "6小时", "40%", "普通交易防重", "装备库页面", "两处团本掉落", "工资抹零", "尚待游戏内验收" }) do
        test.eq(previous:find(text, 1, true) ~= nil, true, "0.8.45 history retains " .. text)
    end
    local expectedHistory = { "0.8.45", "0.8.44", "0.8.43", "0.8.42", "0.8.41", "0.8.40", "0.8.39", "0.8.38", "0.8.37", "0.8.36", "0.8.35", "0.8.34", "0.8.33", "0.8.32", "0.8.31", "0.8.30", "0.8.29", "0.8.28", "0.8.27", "0.8.26", "0.8.25", "0.8.24", "0.8.23", "0.8.22", "0.8.21", "0.8.20", "0.8.19", "0.8.18", "0.8.17", "0.8.16", "0.8.15", "0.8.14", "0.8.13", "0.8.12", "0.8.11", "0.8.10", "0.8.9", "0.8.8", "0.8.7", "0.8.6", "0.8.5", "0.8.4", "0.8.3", "0.8.2", "0.8.1", "0.8.0", "0.7.0", "0.6.0", "0.5.0", "0.4.0", "0.3.1", "0.3.0", "0.2.3", "0.2.2", "0.2.1", "0.2.0", "0.1.0" }
    for index, version in ipairs(expectedHistory) do
        test.eq(info.history[index] and info.history[index].version, version,
            "historical release order includes " .. version)
        test.eq(type(info.history[index] and info.history[index].changelog), "table",
            "historical release has player notes for " .. version)
    end
    test.eq(info.history[53].changelog[1]:find("正式服心愿", 1, true) ~= nil, true,
        "0.2.3 history describes its Retail display fixes")
    test.eq(info.history[54].changelog[1]:find("跨客户端拍卖编号", 1, true) ~= nil, true,
        "0.2.2 history describes its auction compatibility fixes")
    test.eq(changelogItems:find("Shift+点击", 1, true), nil,
        "release notes do not promise unverified chat-link Shift-click capture")
    test.eq(type(info.credits.upstream), "table", "upstream credits")
    test.eq(info.credits.contributors[1]:find("@pitcn", 1, true) ~= nil, true,
        "named BGNext maintainer is included in in-game credits")
    local contributorItems = table.concat(info.credits.contributors, "\n")
    test.eq(contributorItems:find("@wesleysui", 1, true) ~= nil, true,
        "merged pull request author is included in in-game credits")

    local about = dofile("Core/BGNext/About.lua")
    local aboutText = about.buildText("about", info)
    test.eq(aboutText:find("非官方", 1, true) ~= nil, true, "independent status disclosed")
test.eq(aboutText:find("设置 → 外观预览", 1, true) ~= nil, true, "about points to the preview theme setting")
test.eq(aboutText:find("不会自动弹出", 1, true) ~= nil, true, "about says the theme never pops up by itself")
    test.eq(aboutText:find("BGLite 2.4.2", 1, true) ~= nil, true, "upstream foundation disclosed")
    test.eq(aboutText:find("新增功能代码由社区独立原创实现", 1, true) ~= nil, true,
        "original enhancement scope disclosed")
    test.eq(aboutText:find("不生成他人的历史信息记录", 1, true) ~= nil, true,
        "other-player history boundary disclosed")
    test.eq(aboutText:find("不建立第三方排名", 1, true) ~= nil, true,
        "third-party ranking boundary disclosed")
    test.eq(aboutText:find("全部捐赠", 1, true) ~= nil, true, "charity commitment disclosed")
    test.eq(aboutText:find(info.activityUrl, 1, true) ~= nil, true, "public activity link disclosed")

    local changelogText = about.buildText("changelog", info)
    test.eq(changelogText:find("BGNext " .. info.version, 1, true) ~= nil, true, "release version rendered")
    test.eq(changelogText:find(info.changelog[1], 1, true) ~= nil, true, "changelog rendered")
    test.eq(changelogText:find("BGNext 0.6.0", 1, true) ~= nil, true, "previous release rendered")
    test.eq(changelogText:find("BGNext 0.1.0", 1, true) ~= nil, true, "oldest release rendered")
    test.eq(changelogText:find("Lua 5.1", 1, true), nil, "player changelog avoids implementation jargon")
    test.eq(about.buildText("credits", info):find(info.credits.upstream[1], 1, true) ~= nil, true, "credits rendered")

    local aboutFile = assert(io.open("Core/BGNext/About.lua", "rb"))
    local aboutSource = aboutFile:read("*a")
    aboutFile:close()
    test.eq(aboutSource:find('button:SetPoint("RIGHT", BG.ButtonExportHope, "LEFT", -12, 0)', 1, true) ~= nil,
        true, "community buttons start to the left of wishlist controls")

    local auctionFile = assert(io.open("Core/Module/Auction.lua", "rb"))
    local auctionSource = auctionFile:read("*a")
    auctionFile:close()
    test.eq(auctionSource:find('guild.title = L["BGLite版本"]', 1, true), nil,
        "mixed-client version census is not mislabeled as BGLite-only")
    test.eq(auctionSource:find('L["BGLite版本"]', 1, true), nil,
        "all mixed-client census tooltip paths avoid the BGLite-only label")
    test.eq(auctionSource:find('L["兼容插件版本"]', 1, true), nil,
        "the ambiguous compatibility-version census is removed")
    test.eq(auctionSource:find('L["团队拍卖就绪检查"]', 1, true) ~= nil, true,
        "the mixed-client check describes auction readiness")

    local tocFile = assert(io.open("BGLite.toc", "rb"))
    local toc = tocFile:read("*a")
    tocFile:close()
    test.eq(toc:find("## Author: 国服社区共创", 1, true) ~= nil, true, "community author metadata")
    test.eq(toc:find("## X-Upstream-Author: CQZS (Lite)", 1, true) ~= nil, true, "upstream author metadata")
    test.eq(toc:find("## X-Upstream: BGLite 2.4.2", 1, true) ~= nil, true, "official 2.4.2 baseline metadata")

    local auctionMessageFile = assert(io.open("Core/Module/AuctionMSG.lua", "rb"))
    local auctionMessageSource = auctionMessageFile:read("*a")
    auctionMessageFile:close()
    test.eq(auctionMessageSource:find("BiaoGe.auctionMSGhistory", 1, true), nil,
        "auction chat history is session-only and never written to SavedVariables")

    for _, path in ipairs({ "Locales/zhCN.lua", "Locales/zhTW.lua", "Locales/enUS.lua" }) do
        local file = assert(io.open(path, "rb"))
        local text = file:read("*a")
        file:close()
        test.eq(text:find("/bgn", 1, true) ~= nil, true, path .. " documents /bgn")
        test.eq(text:find("/bgnext", 1, true) ~= nil, true, path .. " documents /bgnext")
        test.eq(text:find("/gbg", 1, true) == nil, true, path .. " removes /gbg")
    end
end

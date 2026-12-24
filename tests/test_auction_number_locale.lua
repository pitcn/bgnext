return function(test)
    -- Load the real auction display module in an isolated client environment.
    -- No legacy Locale global: production does not define it.
    local locale = "zhCN"
    local env = setmetatable({
        BG = { BGNext = {}, Init = function(callback) callback() end },
        C_Timer = { After = function() end },
        C_ChatInfo = { RegisterAddonMessagePrefix = function() end },
        SOUNDKIT = { GS_TITLE_OPTION_OK = 1 },
        CreateFont = function()
            return { SetTextColor = function() end, SetFont = function() end }
        end,
        GetRealmName = function() return "TestRealm" end,
        GetLocale = function() return locale end,
        strlen = string.len,
    }, { __index = function(_, key)
        if key ~= "Locale" then return _G[key] end
    end })
    env._G = env
    local L = setmetatable({}, { __index = function(_, key) return key end })
    local chunk = assert(loadfile("Core/Module/AuctionWA.lua"))
    setfenv(chunk, env)("BGNEXT", { LibBG = {}, L = L })
    local wa = env.BGA.aura_env

    for _, client in ipairs({ "zhCN", "zhTW" }) do
        locale = client
        for _, sample in ipairs({
            { 0, "0" }, { 9999, "9999" }, { 10000, "1万" },
            { 12345, "1.2345万" }, { 12000, "1.2万" },
            { 100000000, "10000万" }, { "50000", "5万" },
        }) do
            test.eq(wa.FormatNumber(sample[1]), sample[2], client .. " preserves compact display")
        end
        test.eq(wa.FormatNumber("invalid"), "invalid", client .. " preserves non-numbers")
        test.eq(wa.FormatNumber(nil), nil, client .. " preserves nil")
    end

    locale = "enUS"
    test.eq(wa.FormatNumber(12345), "12,345", "English uses thousands separators without a Locale global")
    test.eq(wa.FormatNumber(1000000), "1,000,000", "English separates multiple groups")
    test.eq(wa.FormatNumber("50000"), "50,000", "English preserves numeric string handling")
    test.eq(wa.FormatNumber(999), "999", "English keeps short numbers")
    test.eq(wa.FormatNumber("invalid"), "invalid", "English preserves non-numbers")
end

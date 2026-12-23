return function(test)
    local globals = {}
    for key, value in pairs(_G) do globals[key] = value end
    local ok, err = pcall(function()
    local events, sent = {}, {}
    BG = { BGNext = {}, Init = function(fn) fn() end,
        RegisterEvent = function(event, fn) events[event] = fn end,
        GN = function() return "Partner" end }
    BiaoGe = { options = { tradeMSG = 1, tradeMSG_success = 1,
        tradeMSG_false = 1, tradeMSG_channel = "WHISPER" } }
    ERR_TRADE_COMPLETE, ERR_TRADE_CANCELLED = "complete", "cancel"
    local copper = 123456
    GetPlayerTradeMoney = function() return copper end
    GetTargetTradeMoney = function() return 5 end
    GetTradePlayerItemLink = function(i)
        if i == 1 then return "|cffffffff|Hitem:123::::::::|h[Crystal]|h|r" end
    end
    GetTradeTargetItemLink = function() end
    GetTradePlayerItemInfo = function(i) if i == 1 then return "Crystal", nil, 2 end end
    GetTradeTargetItemInfo = function() end
    SendChatMessage = function(msg, channel, _, target)
        sent[#sent + 1] = { msg = msg, channel = channel, target = target }
    end
    local M = dofile("Core/BGNext/TradeAnnouncement.lua")
    local function fire(event, ...) if events[event] then events[event](nil, event, ...) end end
    local function finish()
        fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
        return sent[#sent].msg
    end
    fire("TRADE_SHOW")
    fire("TRADE_ACCEPT_UPDATE", 1, 1)
    fire("TRADE_CLOSED")
    copper = 999999 -- only the frozen accepted trade may be described
    local msg = finish()
    test.eq(msg:find("12金34银56铜", 1, true) ~= nil, true, "whisper keeps copper precision")
    test.eq(msg:find("Crystal", 1, true) ~= nil, true, "whisper describes current item")
    test.eq(msg:find("×2", 1, true) ~= nil, true, "whisper keeps quantity")
    test.eq(sent[1].target, "Partner", "only current partner receives detail")
    finish()
    test.eq(#sent, 1, "duplicate completion is ignored")
    fire("TRADE_SHOW")
    test.eq(finish(), "与<Partner>交易成功！", "new window cannot reuse old detail")
    fire("TRADE_SHOW")
    fire("TRADE_ACCEPT_UPDATE", 1, 1)
    fire("UI_INFO_MESSAGE", 0, ERR_TRADE_CANCELLED)
    test.eq(sent[#sent].msg, "与<Partner>交易失败！", "failed trades never claim delivery")
    BiaoGe.options.tradeMSG_channel = "RAID"
    IsInRaid = function() return true end
    fire("TRADE_SHOW")
    fire("TRADE_ACCEPT_UPDATE", 1, 1)
    test.eq(finish(), "与<Partner>交易成功！", "raid receives result only")
    BiaoGe.options.tradeMSG_channel = "WHISPER"
    BiaoGe.options.tradeMSG = 0
    local count = #sent
    fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 1, 1); finish()
    test.eq(#sent, count, "master off never whispers")
    BiaoGe.options.tradeMSG = 1
    BiaoGe.options.tradeMSG_details = 0
    fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 1, 1)
    test.eq(finish(), "与<Partner>交易成功！", "detail switch keeps result announcements")
    BiaoGe.options.tradeMSG_details = 1
    fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 1, 1)
    fire("TRADE_MONEY_CHANGED")
    test.eq(finish(), "与<Partner>交易成功！", "offer change invalidates accepted detail")
    local links = GetTradePlayerItemLink
    GetTradePlayerItemLink = function() end
    fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 1, 1)
    test.eq(finish(), "与<Partner>交易成功！", "occupied slot without link falls back to result")
    GetTradePlayerItemLink = links
    GetPlayerTradeMoney = function() error("unavailable") end
    fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 1, 1)
    test.eq(finish(), "与<Partner>交易成功！", "unknown money falls back honestly")
    test.eq(M.render({ kind = "success", target = "Partner", channel = "WHISPER",
        details = { outgoing = string.rep("字", 200), incoming = "" } }),
        "与<Partner>交易成功！", "oversize details do not split UTF-8 or exceed chat limit")
    end)
    for key in pairs(_G) do if globals[key] == nil then _G[key] = nil end end
    for key, value in pairs(globals) do _G[key] = value end
    if not ok then error(err) end
end

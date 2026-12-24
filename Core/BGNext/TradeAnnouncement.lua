local AddonName, ns = ...

BG = BG or {}
BG.BGNext = BG.BGNext or {}

-- In-game trade-result announcements. This wires the "交易通报" settings that
-- were left visible but disconnected when the legacy TradeHistory module was
-- quarantined. It is an independent, memory-only implementation: it does not
-- reload or read the old history.
--
-- A result is announced only on reliable evidence — ERR_TRADE_COMPLETE for a
-- finished trade, or an explicit cancel / bag-full error for a failure. Merely
-- closing the trade window announces nothing. Each trade window announces at
-- most once, so a repeated completion message or a rapid succession of trades
-- can never double-send or cross-contaminate. The message carries only the
-- trade target's name and the result in group chat. An enabled whisper may
-- include only this window's accepted offer; it is never stored or archived.
local M = {}

-- Copper and ordinary trade slots are captured only at acceptance, in memory.
-- Never use the integer-gold settlement values or a previous window's data.
local function readSide(moneyFn, linkFn, infoFn, L)
    if type(moneyFn) ~= "function" or type(linkFn) ~= "function" or type(infoFn) ~= "function" then return end
    local ok, copper = pcall(moneyFn)
    if not ok or type(copper) ~= "number" or copper < 0 or copper >= 1e14 or copper % 1 ~= 0 then return end
    local parts = { string.format(L["%d金%d银%d铜"], math.floor(copper / 10000),
        math.floor(copper / 100) % 100, copper % 100) }
    for i = 1, 6 do
        local got, link = pcall(linkFn, i)
        local infoOk, itemName, icon, count = pcall(infoFn, i)
        if not got or not infoOk then return end
        if link == nil and (itemName ~= nil or icon ~= nil or (count ~= nil and count ~= 0)) then return end
        if link ~= nil then
            if type(link) ~= "string" then return end
            local name = link:match("|Hitem:%d+:[^|]*|h%[([^%]|]+)%]|h")
            if not name or name:find("[%c]") or not infoOk or type(count) ~= "number"
                or count < 1 or count > 100000 or count % 1 ~= 0 then return end
            parts[#parts + 1] = string.format("%s×%d", name, count)
        end
    end
    return table.concat(parts, ", ")
end

function M.isFeatureEnabled()
    local settings = BG.BGNext.FeatureSettings
    return not settings or type(settings.isCurrentEnabled) ~= "function"
        or settings.isCurrentEnabled("trade_announcement", BG, BG.BGNext.DB)
end

-- Resolves the configured channel preference into the concrete chat channel
-- for the current group, or nil when there is nowhere to send. The settings UI
-- accepts only WHISPER and RAID.
function M.resolveChannel(preference, inRaid, inGroup)
    if preference == "WHISPER" then
        return "WHISPER"
    end
    if preference ~= "RAID" then
        return nil
    end
    if inRaid then
        return "RAID"
    end
    if inGroup then
        return "PARTY"
    end
    return nil
end

-- Decides whether one trade result is announced and, when it is, the channel
-- and the exact whisper target. Returns nil when the master switch, the result
-- sub-switch, the target or the channel makes a send impossible or dishonest.
function M.decide(options, result)
    if type(options) ~= "table" or not options.master then
        return nil
    end
    if type(result) ~= "table" then
        return nil
    end
    local kind = result.kind
    if kind == "success" then
        if not options.success then
            return nil
        end
    elseif kind == "fail" then
        if not options.fail then
            return nil
        end
    else
        return nil
    end
    local target = result.target
    if type(target) ~= "string" or not target:find("%S") then
        return nil
    end
    local channel = M.resolveChannel(options.channel, options.inRaid, options.inGroup)
    if not channel then
        return nil
    end
    return {
        kind = kind,
        target = target,
        channel = channel,
    }
end

local FALLBACK_L = setmetatable({}, {
    __index = function(_, key)
        return tostring(key)
    end,
})

-- Renders the localized announcement text. The message reuses the strings the
-- settings already localize. Only whispers may carry accepted offer details.
function M.render(decision, L)
    L = L or FALLBACK_L
    if type(decision) ~= "table" then
        return nil
    end
    if decision.kind == "success" then
        local result = string.format(L["与<%s>交易成功！%s"], decision.target, "")
        if decision.channel == "WHISPER" and decision.details then
            local text = result .. string.format(L["我交付：%s；我收到：%s"],
                decision.details.outgoing, decision.details.incoming)
            if #text <= 255 then return text end
        end
        return result
    end
    return string.format(L["与<%s>交易失败！"], decision.target)
end

if BG.Init then
    BG.Init(function()
        local L = ns and ns.L

        -- Memory-only, per-trade-window guard: one announcement per result, and
        -- the trade partner visible when the window opened. The partner is read
        -- from the authoritative current-window unit BG.GN("NPC"), not the shared
        -- BG.trade.target snapshot: TradeAnnouncement registers before Trade.lua,
        -- so on TRADE_SHOW that snapshot can still be blank or a previous trade's
        -- partner. BG.GN("NPC") reads the unit actually shown in this window.
        local announced = false
        local tradeTarget = nil
        local details
        local locale = L or FALLBACK_L

        local function announce(kind)
            if not M.isFeatureEnabled() then return end
            local target = tradeTarget
            local options = BiaoGe and BiaoGe.options or {}
            local decision = M.decide({
                master = options.tradeMSG == 1,
                success = options.tradeMSG_success == 1,
                fail = options.tradeMSG_false == 1,
                channel = options.tradeMSG_channel,
                inRaid = IsInRaid and IsInRaid(1) and true or false,
                inGroup = IsInGroup and IsInGroup(1) and true or false,
            }, {
                kind = kind,
                target = target,
            })
            if not decision then
                return
            end
            if kind == "success" and options.tradeMSG_details ~= 0 then decision.details = details end
            SendChatMessage(M.render(decision, L), decision.channel, nil,
                decision.channel == "WHISPER" and decision.target or nil)
        end

        BG.RegisterEvent("TRADE_SHOW", function()
            announced = false
            tradeTarget = BG.GN and BG.GN("NPC") or nil
            details = nil
        end)

        BG.RegisterEvent("TRADE_ACCEPT_UPDATE", function(_, _, player, target)
            details = nil
            local options = BiaoGe and BiaoGe.options or {}
            if options.tradeMSG ~= 1 or options.tradeMSG_success ~= 1
                or options.tradeMSG_channel ~= "WHISPER" or options.tradeMSG_details == 0 then return end
            if announced or not ((player == 1 or player == true) and (target == 1 or target == true)) then return end
            if not tradeTarget or not BG.GN or BG.GN("NPC") ~= tradeTarget then return end
            local outgoing = readSide(GetPlayerTradeMoney, GetTradePlayerItemLink, GetTradePlayerItemInfo, locale)
            local incoming = readSide(GetTargetTradeMoney, GetTradeTargetItemLink, GetTradeTargetItemInfo, locale)
            if outgoing and incoming then details = { outgoing = outgoing, incoming = incoming } end
        end)
        for _, event in ipairs({ "TRADE_MONEY_CHANGED", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED",
            "TRADE_REQUEST_CANCEL", "PLAYER_LEAVING_WORLD" }) do
            BG.RegisterEvent(event, function() details = nil end)
        end

        BG.RegisterEvent("UI_INFO_MESSAGE", function(_, _, _, text)
            if text == ERR_TRADE_COMPLETE then
                if announced then
                    return
                end
                announced = true
                announce("success")
                details = nil
            elseif text == ERR_TRADE_CANCELLED
                or text == ERR_TRADE_BAG_FULL
                or text == ERR_TRADE_TARGET_BAG_FULL then
                if announced then
                    return
                end
                announced = true
                announce("fail")
                details = nil
            end
        end)
    end)
end

BG.BGNext.TradeAnnouncement = M
return M

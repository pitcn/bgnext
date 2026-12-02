return function(test)
    -- The shared pre-send gate no longer refuses a quick start just because some
    -- auction is already running; instead it enforces the same 10-concurrent
    -- ceiling the manual window uses (every BGA.Frames entry counts).
    local names = { "BG", "BGA", "InCombatLockdown", "IsInRaid" }
    local saved = {}
    for _, name in ipairs(names) do saved[name] = rawget(_G, name) end

    local ok, err = pcall(function()
        BG = { BGNext = {}, IsML = true, IsWLK = true, FB1 = "ULD" }
        BGA = { Frames = {} }
        InCombatLockdown = function() return false end
        IsInRaid = function() return false end

        local PreSend = dofile("Core/BGNext/AuctionPreSend.lua")

        test.eq(PreSend.REASON_AUCTION_LIMIT, "auction-limit", "the limit reason code is stable")
        test.eq(PreSend.MAX_CONCURRENT_AUCTIONS, 10, "the concurrent ceiling matches the manual window")
        test.eq(PreSend.REASON_AUCTION_BUSY, nil, "the old busy reason no longer exists")

        local function approvalFor(count)
            local items = {}
            for i = 1, count do
                items[i] = { itemId = 1000 + i, raidId = "ULD", price = 500, activePresetId = "p1" }
            end
            return { clientFamily = "wrath", scopeKey = PreSend.scopeKey(), items = items }
        end
        local function resolve()
            return { price = 500, source = "base", activePresetId = "p1" }
        end
        local function fill(active, ended)
            BGA.Frames = {}
            for i = 1, active do BGA.Frames[#BGA.Frames + 1] = { IsEnd = false } end
            for i = 1, ended do BGA.Frames[#BGA.Frames + 1] = { IsEnd = true } end
        end

        fill(0, 0)
        test.eq(PreSend.gate(approvalFor(1), resolve), nil, "no auctions: the gate passes")

        fill(1, 0)
        test.eq(PreSend.gate(approvalFor(1), resolve), nil,
            "a running auction no longer blocks a quick start")
        fill(3, 2)
        test.eq(PreSend.gate(approvalFor(1), resolve), nil,
            "several running and ended auctions still pass below the ceiling")

        fill(10, 0)
        test.eq(PreSend.gate(approvalFor(1), resolve), "auction-limit",
            "ten live cards reach the ceiling")
        fill(0, 10)
        test.eq(PreSend.gate(approvalFor(1), resolve), "auction-limit",
            "lingering ended cards count exactly like the manual window")
        fill(9, 0)
        test.eq(PreSend.gate(approvalFor(1), resolve), nil, "nine cards plus one item is exactly ten")
        test.eq(PreSend.gate(approvalFor(2), resolve), "auction-limit",
            "nine cards plus two items exceeds ten")
        fill(8, 0)
        test.eq(PreSend.gate(approvalFor(2), resolve), nil, "eight cards plus two items is exactly ten")

        -- The remaining checks are untouched by the relaxed busy rule.
        fill(1, 0)
        BG.IsML = false
        test.eq(PreSend.gate(approvalFor(1), resolve), "no-permission", "permission is still enforced")
        BG.IsML = true
        InCombatLockdown = function() return true end
        test.eq(PreSend.gate(approvalFor(1), resolve), "combat", "combat is still enforced")
        InCombatLockdown = function() return false end
        test.eq(PreSend.gate(approvalFor(1), function()
            return { price = 501, source = "base", activePresetId = "p1" }
        end), "price-changed", "a changed price is still enforced")
        fill(10, 0)
        InCombatLockdown = function() return true end
        test.eq(PreSend.gate(approvalFor(1), resolve), "combat", "combat is reported before the ceiling")
        InCombatLockdown = function() return false end

        -- Live-count helper used by the queue runtime.
        fill(9, 4)
        test.eq(PreSend.activeAuctionCount(), 13, "every BGA.Frames entry is counted")
        test.eq(PreSend.auctionLimitReached(1), true, "the helper agrees with the gate")
        fill(9, 0)
        test.eq(PreSend.auctionLimitReached(1), false, "nine plus one is allowed")
        test.eq(PreSend.auctionLimitReached(2), true, "nine plus two is refused")
        BGA = nil
        test.eq(PreSend.activeAuctionCount(), 0, "a missing frame table counts as zero")
    end)

    for _, name in ipairs(names) do rawset(_G, name, saved[name]) end
    if not ok then error(err, 0) end
end

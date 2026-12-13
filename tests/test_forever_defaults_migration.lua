-- All saved roots below are synthetic in-memory fixtures.
local function loadLifecycle(forever, saved)
    local callbacks = {}
    local env = setmetatable({
        BG = { IsForever = forever, Init = function(fn) callbacks[#callbacks + 1] = fn end },
        BiaoGe = saved,
        GetServerTime = function() return 123456 end,
    }, { __index = _G })
    local chunk = assert(loadfile("Core/BGNext/DataLifecycle.lua"))
    setfenv(chunk, env)
    return chunk(), callbacks, env
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = copy(child) end
    return result
end

return function(test)
    local saved = { Auction = { money = 10 } }
    local lifecycle, callbacks, env = loadLifecycle(true, saved)
    callbacks[1]()
    test.eq(saved.Auction.money, 100, "Forever old initialized starting price migrates")
    test.eq(saved.BGNext.settings.forever_defaults_v1, true, "marker lives in SavedVariables settings")
    test.eq(env.BG.BGNext.DB, saved.BGNext, "runtime uses the persisted root")

    local store = dofile("Core/BGNext/AuctionPriceStore.lua")
    local old = { Auction = { money = 10 }, BGNext = { settings = { bidIncrement = 100 } } }
    -- The historical ensureLeaderRaid wrote the supplied global price even
    -- though its DEFAULTS table had no Forever entry.
    local raid = store.ensureLeaderRaid(old.BGNext, "forever", "ONYforever", 10)
    store.createPreset(old.BGNext, "forever", "ONYforever", "custom", 50)
    store.setLeaderItemPrice(old.BGNext, "forever", "ONYforever", "p1", 123, 10)
    local another = store.ensureLeaderRaid(old.BGNext, "forever", "MCforever", 10)
    local vanilla = store.ensureLeaderRaid(old.BGNext, "vanilla", "MC", 10)
    local migrate = loadLifecycle(true, old)
    migrate.ensureRoot(old)
    test.eq(raid.presets.p1.basePrice, 100, "automatically initialized base migrates")
    test.eq(another.presets.p1.basePrice, 100, "all existing Forever raids are covered")
    test.eq(raid.presets.p2.basePrice, 50, "custom base stays unchanged")
    test.eq(raid.presets.p1.itemPrices[123], 10, "per-item price stays unchanged")
    test.eq(vanilla.presets.p1.basePrice, 10, "other family base stays unchanged")
    test.eq(old.BGNext.settings.bidIncrement, 100, "ambiguous saved increment stays unchanged")

    old.Auction.money = 10
    raid.presets.p1.basePrice = 10
    migrate.ensureRoot(old)
    test.eq(old.Auction.money, 10, "later explicit old starting price is not migrated again")
    test.eq(raid.presets.p1.basePrice, 10, "later explicit old base is not migrated again")
    -- Reconstruct SavedVariables in memory, discard all module/runtime state,
    -- and load a fresh instance to exercise persistence rather than a Lua latch.
    local reloaded = copy(old)
    local _, reloadCallbacks = loadLifecycle(true, reloaded)
    reloadCallbacks[1]()
    test.eq(reloaded.Auction.money, 10, "reloaded saved marker prevents another migration")
    test.eq(reloaded.BGNext.leaderAuctionPricePresets.forever.ONYforever.presets.p1.basePrice,
        10, "base remains user editable across reload")
    test.eq(reloaded.BGNext.settings.forever_defaults_v1, true, "marker persists across reload")

    for _, price in ipairs({ 0, 50, 100, "10", "50", false }) do
        local custom = { Auction = { money = price }, BGNext = { settings = { bidIncrement = 25 } } }
        local module = loadLifecycle(true, custom)
        module.ensureRoot(custom)
        test.eq(custom.Auction.money, price, "non-default starting value stays unchanged")
        test.eq(custom.BGNext.settings.bidIncrement, 25, "custom increment stays unchanged")
        test.eq(custom.BGNext.settings.forever_defaults_v1, true, "custom value still consumes migration")
    end
    local fresh = {}
    local module = loadLifecycle(true, fresh)
    module.ensureRoot(fresh)
    test.eq(fresh.Auction, nil, "migration does not create auction defaults")
    test.eq(fresh.BGNext.settings.bidIncrement, nil, "unset increment remains unset")
    test.eq(next(fresh.BGNext.leaderAuctionPricePresets), nil, "migration creates no schemes")
    fresh.Auction = { money = 10 }
    module.ensureRoot(fresh)
    test.eq(fresh.Auction.money, 10, "fresh root also consumes migration once")

    local other = copy(old)
    other.BGNext.settings.forever_defaults_v1 = nil
    local nonForever = loadLifecycle(false, other)
    nonForever.ensureRoot(other)
    test.eq(other.Auction.money, 10, "non-Forever starting price is unchanged")
    test.eq(other.BGNext.leaderAuctionPricePresets.forever.ONYforever.presets.p1.basePrice,
        10, "non-Forever load never migrates even a stored Forever scheme")
    test.eq(other.BGNext.settings.forever_defaults_v1, nil, "non-Forever never consumes marker")
    test.eq(other.BGNext.settings.bidIncrement, 100, "non-Forever increment is unchanged")

    local corrupt = { Auction = false, BGNext = { settings = false,
        leaderAuctionPricePresets = { forever = { bad = false, missing = {},
            broken = { presets = false }, raid = { presets = {
                bad = false, empty = {}, text = { basePrice = "10" },
                old = { basePrice = 10, itemPrices = { [123] = 10 } },
            } } } } } }
    module = loadLifecycle(true, corrupt)
    module.ensureRoot(corrupt)
    test.eq(corrupt.Auction, false, "malformed auction is not rewritten by migration")
    local presets = corrupt.BGNext.leaderAuctionPricePresets.forever.raid.presets
    test.eq(presets.text.basePrice, "10", "malformed text base is not coerced")
    test.eq(presets.old.basePrice, 100, "valid old base migrates beside malformed entries")
    test.eq(presets.old.itemPrices[123], 10, "malformed neighbors never cause item price changes")
end

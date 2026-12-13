return function(T)
    local function read(path)
        local f = assert(io.open(path, 'rb')); local s = f:read('*a'):gsub('\r\n', '\n'); f:close(); return s
    end
    local source = read('Core/BGNext/AuctionPriceUI.lua')
    local context = assert(source:match('(    local FAMILY_ORDER =.-)    local function localMessage'))
    local create = assert(source:match('(    local function leaderRaid%(raidId%).-)\n    local function activePresetId'))
    local env = setmetatable({BG = {IsForever = true, IsVanilla = true, BGNext = {DB = {}}},
        BiaoGe = {Auction = {money = 100}}}, {__index = _G})
    local store = assert(loadfile('Core/BGNext/AuctionPriceStore.lua')); setfenv(store, env)
    env.Store = store()
    local chunk = assert(loadstring(context .. create .. '\nreturn leaderRaid'))
    setfenv(chunk, env)
    local leaderRaid = chunk()
    local raid = leaderRaid('ONYforever')
    T.eq(env.BG.BGNext.DB.leaderAuctionPricePresets.vanilla.ONYforever, raid,
        'exercise the real UI namespace, not an invented forever family')
    T.eq(raid.presets.p1.basePrice, 100, 'real Forever UI creates the corrected default')
    raid.presets.p1.basePrice = 25
    T.eq(leaderRaid('ONYforever').presets.p1.basePrice, 25, 'opening UI preserves edited scheme')
    local function lifecycle(forever)
        local e = setmetatable({BG = {IsForever = forever, Init = function() end}}, {__index = _G})
        local fn = assert(loadfile('Core/BGNext/DataLifecycle.lua')); setfenv(fn,e); return fn()
    end
    local saved = {Auction = {money = 25}, BGNext = {settings = {forever_defaults_v1 = true},
        leaderAuctionPricePresets = {vanilla = {
            MC = {presets = {p1 = {basePrice = 10}}},
            ONYforever = {presets = {p1 = {basePrice = 10, itemPrices = {[123] = 10}},
                p2 = {basePrice = 25}, p3 = {basePrice = '10'}, bad = false}},
            UBRSforever = {presets = {p1 = {basePrice = 10}}},
            BDforever = {presets = {p1 = {basePrice = 10}}},
            HSforever = {presets = {p1 = {basePrice = 10}}},
            unknownforever = {presets = {p1 = {basePrice = 10}}},
        }}}}
    lifecycle(false).ensureRoot(saved)
    T.eq(saved.BGNext.settings.forever_presets_v1, nil, 'non-Forever never consumes repair marker')
    local M = lifecycle(true)
    M.ensureRoot(saved)
    local vanilla = saved.BGNext.leaderAuctionPricePresets.vanilla
    for _, id in ipairs({'ONYforever','UBRSforever','BDforever','HSforever'}) do
        T.eq(vanilla[id].presets.p1.basePrice, 100, 'real saved namespace repaired for ' .. id)
    end
    T.eq(saved.Auction.money, 25, 'already consumed global migration stays untouched')
    T.eq(vanilla.MC.presets.p1.basePrice, 10, 'ordinary Vanilla raid stays untouched')
    T.eq(vanilla.unknownforever.presets.p1.basePrice, 10, 'unknown raid is not inferred')
    T.eq(vanilla.ONYforever.presets.p1.itemPrices[123], 10, 'per-item overrides stay untouched')
    T.eq(vanilla.ONYforever.presets.p2.basePrice, 25, 'custom scheme stays untouched')
    T.eq(vanilla.ONYforever.presets.p3.basePrice, '10', 'strings are not coerced')
    T.eq(saved.BGNext.settings.forever_presets_v1, true, 'repair has its own consumed marker')
    vanilla.ONYforever.presets.p1.basePrice = 10
    lifecycle(true).ensureRoot(saved)
    T.eq(vanilla.ONYforever.presets.p1.basePrice, 10, 'fresh module preserves later explicit edit')

    local fresh = {}
    lifecycle(true).ensureRoot(fresh)
    T.eq(fresh.BGNext.settings.forever_presets_v1, true, 'fresh roots consume repair without creating schemes')
    T.eq(fresh.BGNext.leaderAuctionPricePresets.vanilla, nil, 'repair creates no vanilla family or scheme')
    local malformed = {BGNext = {leaderAuctionPricePresets = {vanilla = {ONYforever = false, BDforever = {presets = false}}}}}
    lifecycle(true).ensureRoot(malformed)
    T.eq(malformed.BGNext.leaderAuctionPricePresets.vanilla.ONYforever, false, 'malformed neighbor is not reconstructed')

end

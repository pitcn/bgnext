-- One-time migration: turn 竞拍欢呼语 off once for existing users after
-- this update. After the marker is set, an explicit re-enable stays on.

local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function loadModule()
    package.loaded["Core/BGNext/AuctionHappySayDefault"] = nil
    local inits = {}
    local previousInit = BG and BG.Init
    BG = BG or {}
    BG.BGNext = BG.BGNext or {}
    BG.options = BG.options or {}
    function BG.Once(name, dt, func)
        if BiaoGe and BiaoGe.options and BiaoGe.options.SearchHistory then
            if not BiaoGe.options.SearchHistory[name .. dt] then
                func()
                BiaoGe.options.SearchHistory[name .. dt] = true
            end
        end
    end
    function BG.Init(fn)
        inits[#inits + 1] = fn
    end
    local M = assert(dofile("Core/BGNext/AuctionHappySayDefault.lua"))
    BG.Init = previousInit
    return M, inits
end

return function(test)
    local toc = read("BGLite.toc")
    local optionsPos = toc:find("Core\\Options.lua", 1, true)
    local modulePos = toc:find("Core\\BGNext\\AuctionHappySayDefault.lua", 1, true)
    test.eq(optionsPos ~= nil, true, "Options.lua is in the TOC")
    test.eq(modulePos ~= nil, true, "migration module is in the TOC")
    test.eq(modulePos > optionsPos, true, "migration module loads after Options.lua")

    local source = read("Core/BGNext/AuctionHappySayDefault.lua")
    test.eq(source:find('BG.Once("autoAuctionHappySay", 261206', 1, true) ~= nil, true,
        "migration uses the existing BG.Once helper")
    test.eq(source:find("BG.Init(", 1, true) ~= nil, true,
        "migration is registered on BG.Init so it runs after SavedVariables and defaults")

    local M, inits = loadModule()
    test.eq(#inits >= 1, true, "module registers a BG.Init callback")
    test.eq(M.MARKER, "autoAuctionHappySay261206", "marker key matches Once name+date")

    -- Existing user with the old default on, no marker: turned off once, marker set.
    local existing = { autoAuctionHappySay = 1, SearchHistory = {} }
    M.apply(existing)
    test.eq(existing.autoAuctionHappySay, 0, "existing on (no marker) is turned off")
    test.eq(existing.SearchHistory[M.MARKER], true, "marker is set after the one-time close")

    -- After the migration, a user who turns it back on keeps it on across reloads.
    existing.autoAuctionHappySay = 1
    M.apply(existing)
    test.eq(existing.autoAuctionHappySay, 1, "re-enabled after migration stays on")
    test.eq(existing.SearchHistory[M.MARKER], true, "marker stays set on reload")
    M.apply(existing)
    test.eq(existing.autoAuctionHappySay, 1, "a second reload still does not flip it off")

    -- New install: default 0, then migration leaves 0 and sets the marker.
    local fresh = { SearchHistory = {} }
    fresh.autoAuctionHappySay = fresh.autoAuctionHappySay or 0
    M.apply(fresh)
    test.eq(fresh.autoAuctionHappySay, 0, "new install stays off")
    test.eq(fresh.SearchHistory[M.MARKER], true, "new install still records the marker")
    fresh.autoAuctionHappySay = 1
    M.apply(fresh)
    test.eq(fresh.autoAuctionHappySay, 1, "new install can later turn it on and keep it")

    -- Already off, no marker: stays off, marker set.
    local alreadyOff = { autoAuctionHappySay = 0, SearchHistory = {} }
    M.apply(alreadyOff)
    test.eq(alreadyOff.autoAuctionHappySay, 0, "already off stays off")
    test.eq(alreadyOff.SearchHistory[M.MARKER], true, "already off still gets the marker")

    -- Missing SearchHistory is created so the one-time close still runs.
    local noHistory = { autoAuctionHappySay = 1 }
    M.apply(noHistory)
    test.eq(noHistory.autoAuctionHappySay, 0, "missing SearchHistory still turns off once")
    test.eq(type(noHistory.SearchHistory), "table", "SearchHistory is created when missing")
    test.eq(noHistory.SearchHistory[M.MARKER], true, "marker is stored in the created table")

    -- Full Init path: after defaults and checkbox creation, run() closes once
    -- and refreshes the already-built checkbox so the settings UI is not stale.
    BiaoGe = { options = { autoAuctionHappySay = 1, SearchHistory = {} } }
    local checked
    local button = {
        SetChecked = function(self, value) checked = value end,
    }
    button:SetChecked(true)
    test.eq(checked, true, "checkbox starts checked from the pre-migration value")
    BG = BG or {}
    BG.options = { buttonautoAuctionHappySay = button }
    function BG.Once(name, dt, func)
        if BiaoGe and BiaoGe.options and BiaoGe.options.SearchHistory then
            if not BiaoGe.options.SearchHistory[name .. dt] then
                func()
                BiaoGe.options.SearchHistory[name .. dt] = true
            end
        end
    end
    inits[1]()
    test.eq(BiaoGe.options.autoAuctionHappySay, 0, "Init path turns an existing on value off")
    test.eq(BiaoGe.options.SearchHistory[M.MARKER], true, "Init path sets the marker")
    test.eq(checked, false, "checkbox is refreshed off after migration")

    -- A later Init/reload with the option already turned back on keeps the box on.
    BiaoGe.options.autoAuctionHappySay = 1
    button:SetChecked(true)
    inits[1]()
    test.eq(BiaoGe.options.autoAuctionHappySay, 1, "Init path does not flip a post-migration on")
    test.eq(checked, true, "checkbox stays checked after a post-migration re-enable")
end
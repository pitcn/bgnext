-- "竞拍欢呼语" (autoAuctionHappySay) must default off for new and unset
-- users. An explicit saved 0 or 1 is kept. The send gate in Auction.lua
-- still requires == 1, so a default of 0 does not send raid cheers.

local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

return function(test)
    local options = read("Core/Options.lua")

    local default = options:match('{ name = "autoAuctionHappySay", default = (%d+)')
    test.eq(default ~= nil, true, "autoAuctionHappySay default is declared")
    test.eq(tonumber(default), 0, "autoAuctionHappySay default is off")

    -- Auction checkbox init writes the declared default only when the
    -- SavedVariables key is missing. In Lua, 0 is truthy, so `or` does
    -- not overwrite an explicit off (0) or on (1).
    test.eq(options:find('BG.options[name .. "reset"] = opt.default or 1', 1, true) ~= nil, true,
        "auction option reset uses opt.default or 1")
    test.eq(options:find('BiaoGe.options[name] = BiaoGe.options[name] or BG.options[name .. "reset"]', 1, true) ~= nil, true,
        "auction option saved value falls back to the declared default only when unset")

    local function apply(saved, defaultVal)
        local BG = { options = {} }
        local BiaoGe = { options = { autoAuctionHappySay = saved } }
        local name = "autoAuctionHappySay"
        local opt = { default = defaultVal }
        BG.options[name .. "reset"] = opt.default or 1
        BiaoGe.options[name] = BiaoGe.options[name] or BG.options[name .. "reset"]
        return BiaoGe.options[name], BG.options[name .. "reset"]
    end

    local unset, reset = apply(nil, 0)
    test.eq(reset, 0, "reset follows default 0 (Lua 0 is truthy, so `or 1` does not replace it)")
    test.eq(unset, 0, "unset saved value becomes off")
    test.eq((apply(1, 0)), 1, "explicit on is kept")
    test.eq((apply(0, 0)), 0, "explicit off is kept")

    local auction = read("Core/Module/Auction.lua")
    test.eq(auction:find("BiaoGe.options.autoAuctionHappySay == 1", 1, true) ~= nil, true,
        "raid cheer still sends only when the option is on")
end
return function(T)
    local calls, callbacks = {}, {}
    local env = setmetatable({BG = {BGNext = {}, Init2 = function(fn) callbacks[#callbacks+1] = fn end,
        SendSystemMessage = function(line) calls[#calls+1] = line end}, SlashCmdList = {}}, {__index = _G})
    env._G = env
    local L = setmetatable({}, {__index = function(_, key) return 'localized:' .. key end})
    local fn = assert(loadfile('Core/BGNext/AuctionHelp.lua')); setfenv(fn, env)
    fn('BGNext', {L = L})
    T.eq(#calls, 0, 'loading emits no message')
    for _, callback in ipairs(callbacks) do callback() end
    T.eq(#calls, 0, 'login emits no message')
    T.eq(env.SLASH_BGNAUCTION1, '/bgnauction', 'dedicated help command is registered')
    env.SlashCmdList.BGNAUCTION()
    T.eq(#calls, 9, 'explicit command prints nine local help lines')
    T.eq(calls[1]:sub(1,10), 'localized:', 'help uses locale table')
    local f = assert(io.open('BGLite.toc','rb')); local toc=f:read('*a'); f:close()
    T.eq(toc:find('Core\\BGNext\\AuctionHelp.lua',1,true)~=nil,true,'help ships in runtime graph')
end

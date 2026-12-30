BG = BG or {}
BG.BGNext = BG.BGNext or {}
local M = {}

-- Qualification is supplied by the existing clear-bill entry. Sampling state,
-- answers and storage belong only to C3; no clear action is called here.
function M.install(api)
    local N, serial, queued, left = BG.BGNext, 0, false, false
    local lastSeen, departed
    local C = {}
    local function changed()
        if N.StartingBalanceUI then N.StartingBalanceUI.refresh() end
    end
    local function sampleMoney(c)
        local ok, money = pcall(GetMoney)
        if not ok then return end
        c.player, c.realm = BG.playerName, BG.realmName
        return N.StartingBalance.offer(N.DB, c, money, GetServerTime(), "entry")
    end
    local function observe(c, names, lock)
        if not BG.playerName then return end
        local now = GetServerTime()
        N.StartingBalance.prune(N.DB, now)
        local different = api.different(c.fb, names)
        local newTeam = false
        if left and departed and #departed > 0 and different == true then
            local same = 0
            for _, name in ipairs(names) do
                for _, old in ipairs(departed) do if name == old then same = same + 1; break end end
            end
            newTeam = same / math.max(#names, #departed) < 0.6
        end
        left, departed, lastSeen = false, nil, names
        local previous = N.DB.startingBalanceObservation
        local sameScope = previous and previous.instance == c.id and previous.diff == c.diff
            and previous.player == BG.playerName and previous.realm == BG.realmName
        local reset = sameScope and lock and previous.lock and lock ~= previous.lock
        if newTeam or not sameScope or (lock and (not previous or previous.lock ~= lock)) then
            N.DB.startingBalanceObservation = { instance = c.id, diff = c.diff, lock = lock,
                player = BG.playerName, realm = BG.realmName, at = now }
        end
        if newTeam or reset then sampleMoney(c) end
        changed()
    end
    function C.queue()
        if queued or type(N.DB) ~= "table" or (N.DB.settings and N.DB.settings.autoStartingBalance == false) then return end
        local ok, c = pcall(api.context)
        if not ok or not c then return end
        queued = true
        local mine, attempts = serial, 0
        local function sample()
            attempts = attempts + 1
            local names = api.roster()
            local good, lock = pcall(api.lockout, c)
            BG.After(3, function()
                if mine ~= serial then return end
                local success = pcall(function()
                    local current = api.context()
                    if not current or current.fb ~= c.fb or current.id ~= c.id or current.diff ~= c.diff
                        or (N.DB.settings and N.DB.settings.autoStartingBalance == false) then queued = false; return end
                    if not names or not good or not api.equal(names, api.roster()) or lock ~= api.lockout(c) then
                        if attempts < 4 then sample() else queued = false end
                        return
                    end
                    queued = false
                    observe(c, names, lock)
                end)
                if not success then queued = false end
            end)
        end
        sample()
    end
    function C.invalidate()
        serial, queued = serial + 1, false
        if N.StartingBalanceUI then N.StartingBalanceUI.cancelConfirmation() end
    end
    function C.leave()
        left, departed = true, lastSeen
        C.invalidate()
    end
    C.context = api.context
    M.controller = C
    if N.StartingBalanceUI then N.StartingBalanceUI.install(C) end
    return C
end
BG.BGNext.StartingBalanceRuntime = M
return M

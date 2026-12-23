BG = BG or {}
BG.BGNext = BG.BGNext or {}

-- One current amount and at most one unaccepted replacement, never a history.
local M = { MAX_AGE = 7 * 86400 }
local function integer(n)
    return type(n) == "number" and n >= 0 and n < 9007199254740991 and n % 1 == 0
end
local function text(s)
    return type(s) == "string" and #s > 0 and #s <= 160
end
local function clean(r, now)
    if type(r) ~= "table" or not integer(r.id) or r.id == 0
        or not integer(r.money) or not integer(r.at) or r.at > now or now - r.at >= M.MAX_AGE
        or not text(r.fb) or not text(r.player) or not text(r.realm)
        or not integer(r.instance) or not integer(r.diff)
        or (r.source ~= "entry" and r.source ~= "manual") then return end
    return { id = r.id, money = r.money, at = r.at, fb = r.fb, player = r.player,
        realm = r.realm, instance = r.instance, diff = r.diff, source = r.source }
end
function M.prune(root, now)
    local o = root.startingBalanceObservation
    root.startingBalanceObservation = nil
    if type(o) == "table" and integer(o.instance) and integer(o.diff) and integer(o.at)
        and o.at <= now and now - o.at < M.MAX_AGE and text(o.player) and text(o.realm)
        and (o.lock == nil or (integer(o.lock) and o.lock > 0)) then
        root.startingBalanceObservation = { instance = o.instance, diff = o.diff,
            lock = o.lock, player = o.player, realm = o.realm, at = o.at }
    end
    local s = type(root.startingBalance) == "table" and root.startingBalance or {}
    local confirmed, pending = clean(s.confirmed, now), clean(s.pending, now)
    root.startingBalance = (confirmed or pending) and { confirmed = confirmed, pending = pending } or nil
    local seq = root.startingBalanceSequence
    root.startingBalanceSequence = integer(seq) and seq or 0
    if confirmed then root.startingBalanceSequence = math.max(root.startingBalanceSequence, confirmed.id) end
    if pending then root.startingBalanceSequence = math.max(root.startingBalanceSequence, pending.id) end
end
function M.sample(root, c, money, now, source)
    M.prune(root, now)
    if type(c) ~= "table" or not integer(money) or root.startingBalanceSequence >= 9007199254740990 then return end
    local r = clean({ id = root.startingBalanceSequence + 1, money = money, at = now,
        fb = c.fb, player = c.player, realm = c.realm, instance = c.id, diff = c.diff, source = source }, now)
    if r then root.startingBalanceSequence = r.id end
    return r
end
function M.offer(root, c, money, now, source)
    M.prune(root, now)
    if root.startingBalance and root.startingBalance.pending then return root.startingBalance.pending end
    local r = M.sample(root, c, money, now, source)
    if not r then return end
    root.startingBalance = root.startingBalance or {}
    root.startingBalance.pending = r
    return r
end
function M.confirm(root, id, now)
    M.prune(root, now)
    local s = root.startingBalance
    if not s or not s.pending or s.pending.id ~= id then return false end
    root.startingBalance = { confirmed = s.pending }
    return true
end
function M.replace(root, sample, now)
    local r = clean(sample, now)
    if not r or r.source ~= "manual" then return false end
    root.startingBalance = { confirmed = r }
    return true
end
function M.clear(root)
    root.startingBalance = nil
end
BG.BGNext.StartingBalance = M
return M

BG = BG or {}
BG.BGNext = BG.BGNext or {}

-- Legacy scalar-marker helpers (kept for existing sanitized metadata).
-- The shared clear runtime uses needsReset/keep and the current bill only.
-- Older Forever-only decision/state helpers below perform no clearing or UI.
-- Those legacy helpers persist a single scalar marker,
-- BiaoGe.BGNext.billResetPrompt = { fb, billStamp, newTeamAsked,
-- resetAskedKey, at }: no names, GUIDs, hashes or roster content.

local M = {}
local MAX_AGE = 7 * 86400

local function timestamp(value, now)
    return type(value) == 'number' and value > 0 and value <= now
end

-- One current bill only. A keep answer replaces its team, never appends history.
local function changedTeam(old, names, realm)
    if type(old) ~= 'table' or old.realm ~= realm or type(old.roster) ~= 'table'
        or #old.roster == 0 or type(names) ~= 'table' or #names == 0 then return nil end
    local same, seen = 0, {}
    for _, name in ipairs(old.roster) do seen[name] = true end
    for _, name in ipairs(names) do if seen[name] then same = same + 1; seen[name] = nil end end
    return same / math.max(#names, #old.roster) < 0.6
end

-- Settlement follows the latest boss roster. Keep the accepted roster by
-- reference for stable comparisons while this bill's mute is active.
-- No second list is saved, and a replaced bill is not kept alive here.
local muteTeam = setmetatable({}, { __mode = "k" })

local function activeMute(bill, now)
    return bill.resetPromptMuted == true and timestamp(bill.resetPromptKeptAt, now)
        and now - bill.resetPromptKeptAt < MAX_AGE
end

function M.unmute(bill)
    muteTeam[bill] = nil
    bill.resetPromptMuted = nil
end

function M.beforeRosterRefresh(bill, now)
    local accepted = muteTeam[bill] or bill.raidRoster
    for previous in pairs(muteTeam) do muteTeam[previous] = nil end
    if activeMute(bill, now) and type(accepted) == 'table' and type(accepted.roster) == 'table'
        and #accepted.roster > 0 and accepted.realm == BG.realmName then
        muteTeam[bill] = accepted
    else
        M.unmute(bill)
    end
end

function M.needsReset(bill, names, realm, now)
    local old = bill.raidRoster
    local changed = changedTeam(old, names, realm)
    if bill.resetPromptMuted ~= nil then
        if activeMute(bill, now) and changed ~= nil then
            if muteTeam[bill] then changed = changedTeam(muteTeam[bill], names, realm) end
            if changed == false then return false end
        end
        M.unmute(bill)
    end
    local last = bill.lastAccountingAt
    if not timestamp(last, now) then last = type(old) == 'table' and old.time end
    local kept = bill.resetPromptKeptAt
    if timestamp(kept, now) and (not timestamp(last, now) or kept > last) then last = kept end
    return not timestamp(last, now) or now - last > 21600 or changed == true
end

function M.keep(bill, names, realm, now)
    local roster = {}
    for i, name in ipairs(names) do if i <= 40 then roster[i] = name end end
    bill.raidRoster = { time = now, realm = realm, roster = roster }
    bill.resetPromptKeptAt = now
    M.unmute(bill)
end

function M.mute(bill, names, realm, now)
    M.keep(bill, names, realm, now)
    bill.resetPromptMuted = true
end

function M.record(bill, field, before, after, now)
    if tostring(before or '') ~= tostring(after or '') and after ~= nil and tostring(after) ~= ''
        and (field == 'zhuangbei' or field == 'jine') then
        bill.lastAccountingAt = now
        if type(bill.raidRoster) ~= 'table' or type(bill.raidRoster.roster) ~= 'table'
            or #bill.raidRoster.roster == 0 then
            local names = {}
            for _, row in ipairs(BG.raidRosterInfo or {}) do
                if type(row.name) == 'string' and #names < 40 then names[#names + 1] = row.name end
            end
            if #names > 0 then bill.raidRoster = { time = now, realm = BG.realmName, roster = names } end
        end
    end
end

local function validStamp(value)
    return type(value) == "number" and value == value
end

local function parseKey(key)
    if type(key) ~= "string" then return nil end
    local instanceID, stamp, lock = key:match("^(%d+)@(%-?%d+)@(%w+)$")
    if not instanceID then return nil end
    return tonumber(instanceID), tonumber(stamp), tonumber(lock) -- lock is nil for "none"
end

function M.resetKey(instanceID, billStamp, lockoutId)
    return tostring(instanceID) .. "@" .. tostring(billStamp) .. "@" .. (lockoutId and tostring(lockoutId) or "none")
end

local function validMarker(marker, fb)
    return type(marker) == "table" and marker.fb == fb
end

-- Returns request (or nil) and, optionally, a lock key to record silently.
-- ctx: forever, enabled, fb, hasContent, billStamp, newTeam (bool),
--      reset = { instanceID, locked, lockoutId }.
function M.shouldAsk(ctx, marker)
    if type(ctx) ~= "table" or ctx.forever ~= true or ctx.enabled ~= true
        or type(ctx.fb) ~= "string" or ctx.fb == "" or ctx.hasContent ~= true then
        return nil
    end
    local stamp = validStamp(ctx.billStamp) and ctx.billStamp or 0
    local sameFb = validMarker(marker, ctx.fb)
    local sameBill = sameFb and marker.billStamp == stamp

    local newTeam = ctx.newTeam == true and not (sameBill and marker.newTeamAsked == true)

    local reset, resetKey, observe = false, nil, nil
    local info = ctx.reset
    if type(info) == "table" and type(info.instanceID) == "number" then
        -- The reset key names its own instance and bill stamp, so it is read
        -- regardless of which table the new-team fields belong to.
        local askedKey = type(marker) == "table" and type(marker.resetAskedKey) == "string"
            and marker.resetAskedKey or nil
        if info.locked then
            -- Locked on entry: only a different, known lockout id proves a reset.
            -- Without a numeric id, or without a prior numeric baseline, fail
            -- closed and just remember the lockout.
            if type(info.lockoutId) == "number" then
                resetKey = M.resetKey(info.instanceID, stamp, info.lockoutId)
                local prevInstance, _, prevLock = parseKey(askedKey)
                if prevInstance == info.instanceID and prevLock and prevLock ~= info.lockoutId then
                    reset = true
                elseif askedKey ~= resetKey then
                    observe = resetKey
                end
            end
        end
    end

    if not newTeam and not reset then
        return nil, observe
    end
    return {
        fb = ctx.fb,
        billStamp = stamp,
        newTeam = newTeam,
        reset = reset,
        resetKey = reset and resetKey or nil,
    }
end

local function writeMarker(root, fb, stamp, newTeamAsked, resetAskedKey, now)
    root.billResetPrompt = {
        fb = fb,
        billStamp = stamp,
        newTeamAsked = newTeamAsked or nil,
        resetAskedKey = resetAskedKey,
        at = now,
    }
end

-- The marker's fb/billStamp/newTeamAsked describe the new-team answer of one
-- table. An update that carries no new-team answer (a reset-only answer or a
-- silent lockout baseline, possibly for another table) keeps that answer
-- instead of overwriting it, otherwise the same party would be asked again.
local function keptTeamAnswer(old)
    if type(old) == "table" and type(old.fb) == "string" and old.fb ~= ""
        and old.newTeamAsked == true and validStamp(old.billStamp) then
        return old.fb, old.billStamp
    end
end

local function oldResetKey(old)
    return type(old) == "table" and type(old.resetAskedKey) == "string" and old.resetAskedKey or nil
end

-- Record that the user answered (clear or keep). Whitelisted fields only.
function M.markAsked(root, req, now)
    if type(root) ~= "table" or type(req) ~= "table" or type(req.fb) ~= "string" then return end
    local old = root.billResetPrompt
    local stamp = validStamp(req.billStamp) and req.billStamp or 0
    local resetKey = oldResetKey(old)
    if req.reset == true and type(req.resetKey) == "string" then resetKey = req.resetKey end
    if req.newTeam ~= true then
        local keptFb, keptStamp = keptTeamAnswer(old)
        if keptFb then
            writeMarker(root, keptFb, keptStamp, true, resetKey, now)
            return
        end
    end
    writeMarker(root, req.fb, stamp, req.newTeam == true, resetKey, now)
end

-- Silent lockout baseline: remembers the current lockout id without asking.
function M.observe(root, ctx, key, now)
    if type(root) ~= "table" or type(ctx) ~= "table" or type(ctx.fb) ~= "string"
        or type(key) ~= "string" or not parseKey(key) then
        return
    end
    local keptFb, keptStamp = keptTeamAnswer(root.billResetPrompt)
    if keptFb then
        writeMarker(root, keptFb, keptStamp, true, key, now)
        return
    end
    local stamp = validStamp(ctx.billStamp) and ctx.billStamp or 0
    writeMarker(root, ctx.fb, stamp, false, key, now)
end

function M.onGroupLeft(root)
    local marker = type(root) == "table" and root.billResetPrompt
    if type(marker) == "table" then marker.newTeamAsked = nil end
end

function M.onTableCleared(root, fb)
    if type(root) == "table" and type(root.billResetPrompt) == "table" and root.billResetPrompt.fb == fb then
        root.billResetPrompt = nil
    end
end

function M.prune(root, now)
    local marker = type(root) == "table" and root.billResetPrompt
    if marker == nil then return end
    if type(marker) ~= "table" or type(marker.fb) ~= "string" or type(marker.at) ~= "number"
        or now - marker.at >= MAX_AGE then
        root.billResetPrompt = nil
    end
end

-- Memory-only runtime state: one visible request plus one trigger deferred by
-- combat. A deferred trigger is a spec, never a request: it is re-evaluated
-- from scratch after combat.
function M.newState()
    return { shown = false, deferred = nil }
end

function M.begin(state, req)
    if state.shown or type(req) ~= "table" then return false end
    state.shown = true
    return true
end

function M.finish(state)
    state.shown = false
end

function M.defer(state, spec)
    state.deferred = spec
end

function M.takeDeferred(state)
    local spec = state.deferred
    state.deferred = nil
    return spec
end

function M.clearDeferred(state)
    state.deferred = nil
end

M.MAX_AGE = MAX_AGE

-- One bounded set for the current bill generation. Only numeric scope/lockout
-- scalars persist; the roster and session-continuity evidence stay in memory.
function M.activity(root, now)
    local a = root.billResetActivity
    local generation = root.billResetGeneration or 0
    if type(a) ~= "table" or a.generation ~= generation or type(a.at) ~= "number"
        or now < a.at or now - a.at >= MAX_AGE then
        a = { generation = generation, at = now, scopes = {} }
        root.billResetActivity = a
    end
    return a
end

function M.scope(root, instanceID, difficulty, now)
    local a = M.activity(root, now)
    local key = tostring(instanceID) .. ":" .. tostring(difficulty)
    if not a.scopes[key] then
        local count = 0
        for _ in pairs(a.scopes) do count = count + 1 end
        if count >= 64 then return nil end -- fail closed, never evict answers
        a.scopes[key] = {}
    end
    return a.scopes[key]
end

function M.newBill(root)
    root.billResetGeneration = (root.billResetGeneration or 0) + 1
    root.billResetActivity = nil
end

BG.BGNext.BillResetPrompt = M
return M

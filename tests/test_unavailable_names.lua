return function(test)
    -- Use the real Forever resolver for a protected self name. All UI and API
    -- effects below are in-memory counters, including mail and loot selection.
    local function block(path, first, last)
        local f = assert(io.open(path, "rb"))
        local s = f:read("*a"):gsub("\r\n", "\n")
        f:close()
        local i = assert(s:find(first, 1, true), first)
        return s:sub(i, assert(s:find(last, i + 1, true)) - 1)
    end
    local function run(s, env)
        local fn = assert(loadstring(s))
        setfenv(fn, env)
        return fn()
    end
    local function loadModule(name, env)
        local fn = assert(loadfile("Core/BGNext/" .. name .. ".lua"))
        setfenv(fn, env)
        return fn()
    end
    local function noop() end
    local function one() return 1 end
    local function yes() return true end
    local secret = {}
    local function setup(known)
        local env = setmetatable({
            BG = { BGNext = {}, IsForever = true, realmName = "R", playerClass = {} },
            UnitName = function() return known and "Plain" or secret, "Test" end,
            GetUnitName = function() return "Plain Test" end,
            issecretvalue = function(x) return x == secret end,
            GetRealmName = function() return "R" end,
            GetServerTime = function() return 1000 end,
            realmID = 1, realmName = "R", BiaoGe = {}, BiaoGeA = { filterClassNum = 4 },
        }, { __index = _G })
        run(block("Core/DB/Init.lua", "function BG.GN(unit)", "BG.realmName = "), env)
        return env
    end

    local function conflict(env, known)
        local calls = 0
        local function byPlayer(_, player)
            test.eq(player, "Plain Test", "conflict operation must stay character scoped")
            calls = calls + 1
            return 2
        end
        env.runtime, env.modern = {}, { GetAddOnEnableState = byPlayer, DisableAddOn = byPlayer }
        run(block("Core/BGNext/ConflictGuard.lua", "    runtime.getEnableState = function", "    runtime.reloadUI"), env)
        test.eq(env.runtime.getEnableState("BGLite"), known and 2 or 0, "enable-state query")
        test.eq(env.runtime.disableAddon("BGLite"), known, "disable action")
        test.eq(calls, known and 2 or 0, "no nil character argument")
    end

    local function mail(env, known)
        local mailPath = "Core/Module/SendMail.lua"
        local self = { name = "Plain Test", nameText = { GetText = noop },
            SetBackdropColor = noop, SetBackdropBorderColor = noop }
        local other = { name = "Other Test", nameText = self.nameText,
            SetBackdropColor = noop, SetBackdropBorderColor = noop }
        env.BG.SendMailMemberFrame = { buttons = { self, other } }
        env.BG.PlaySound, env.UpdateMailFrame = noop, noop
        env.bt = { SetScript = function(_, _, fn) fn() end }
        env.choose, env.wipe, env.chooseBackdropColor, env.chooseBorderColor = {}, noop, {}, {}
        run(block(mailPath, "local player = ", "local IsAddOnLoaded")
            .. block(mailPath, "local function SetChoose", "local function CreateTeamNum")
            .. "do " .. block(mailPath, "BG.SendMailMemberFrame.allChooseButton = bt", "-- 取消全选"), env)
        test.eq(env.choose[self.name], nil, "select all must never include the sender")
        test.eq(env.choose[other.name] ~= nil, known, "only select recipients after identifying sender")
    end

    local function history(env, known)
        loadModule("PlayerIdentity", env)
        loadModule("LeaderToolsStore", env)
        loadModule("LeaderToolsView", env)
        local runtime = loadModule("LeaderToolsRuntime", env)
        runtime.currentContext = function()
            return { root = {}, fb = "MC", bosses = 1, slotsOf = one, itemIdOf = one, now = 1000,
                table = { boss1 = { zhuangbei1 = "item:1", maijia1 = "Plain Test", jine1 = 25 } } }
        end
        test.eq(runtime.captureCurrentHistory(), known and 1 or 0, "unknown self cannot record a false mine flag")
    end

    local function filters(env, known)
        run("local player = BG.playerName\n" .. block("Core/DB/DB.lua", "    -- 高亮天赋装备", "    -- BGNext 心愿清单"), env)
        test.eq(env.BiaoGe.filterClassNum[1]["Plain Test"], known and 4 or nil, "no guessed filter owner")
        test.eq(env.BiaoGeA.filterClassNum == nil, known, "defer legacy preference until a name is known")
    end

    local function character(env, known)
        env.UnitClass = function() return "Mage", "MAGE" end
        env.UnitRace, env.UnitFactionGroup, env.GetAverageItemLevel, env.UnitLevel = one, one, one, one
        env.BG.fullLevel, env.BG.RegisterEvent = 60, noop
        env.CreateFrame = function() return { RegisterEvent = noop, SetScript = noop } end
        run("local player = BG.playerName\n" .. block("Core/DB/DB.lua", "    -- 记录每个角色的职业", "    -- 修正数据"), env)
        test.eq(env.BiaoGe.playerInfo[1]["Plain Test"] ~= nil, known, "no anonymous character data")
        test.eq(type(env.BG.GetTalentIcon), "function", "shared talent helpers still load")
    end

    local function balance(env, known)
        env.BG.After = function(_, fn) fn() end
        env.BG.BGNext.DB = {}
        loadModule("StartingBalance", env)
        local runtime = loadModule("StartingBalanceRuntime", env)
        runtime.install({ context = function() return { fb = "MC", id = 1, diff = 1 } end,
            roster = function() return { "Plain Test" } end, equal = yes, lockout = one, different = noop }).queue()
        test.eq(env.BG.BGNext.DB.startingBalanceObservation ~= nil, known, "no ownerless starting balance observation")
    end

    local function selfLoot(env, known)
        env.GetItemID, env.CurrentLootBoss = one, one
        env.LOOT_ITEM_SELF_MULTIPLE = "^loot (item:%d+) x(%d+)$"
        local parse = block("Core/Module/Loot.lua", "local lootplayer, link, count\n        link, count = msg:match",
            "        local WriteLootItem = AddLootItem")
        local key = run('local msg, event = "loot item:1 x1", "CHAT_MSG_LOOT"\n' .. parse .. "return reminderKey", env)
        test.eq(key, known and "CHAT_MSG_LOOT:item:1:Plain Test:1" or nil, "no reminder key for an unnamed looter")
    end

    local function loot(env, known)
        local given = 0
        env.BG.autoLootButton = {}
        env.IsMasterLooter, env.LootSlotHasItem, env.IsTrueLoot = yes, yes, yes
        env.GetNumLootItems, env.GetNumGroupMembers, env.GetItemID = one, one, one
        env.GetInfo, env.GetItemInfo = noop, noop
        env.GetLootSlotLink = function() return "item:1" end
        env.GetMasterLootCandidate = function() return env.BG.playerName end
        env.GiveMasterLoot = function() given = given + 1 end
        run(block("Core/Module/Loot.lua", "function BG.autoLootButton:GiveLoot", "\n    do\n        BG.autoLootButton:SetPoint"), env)
        env.BG.autoLootButton:GiveLoot()
        test.eq(given, known and 1 or 0, "an absent candidate never matches an unknown player")
    end

    local function preview(env, known)
        local count = 0
        env.UnitClass = function() return "Mage", "MAGE" end
        env.GetClassColor = function() return 1, 1, 1, "ffffffff" end
        env.SetClassCFF = run("local ns={}\n" .. block("Core/function1.lua", "local function SetClassCFF", "ns.SetClassCFF = ") .. "return SetClassCFF", env)
        env.L = setmetatable({}, { __index = function(_, key) return key end })
        env.FB, env.num, env.link, env.RR = "MC", 1, "item:1", "|r"
        env.BG.Boss = { MC = { boss1 = { color = "ffffff", name2 = "Boss" } } }
        env.BG.STC_r1, env.AddTexture = function(s) return s end, function() return "" end
        env.format = string.format
        env.f = { AddMessage = function() count = count + 1 end }
        run(block("Core/BiaoGe.lua", "if f == BG.FrameLootMsg then\n                                        f:AddMessage", "\n                                else\n                                    name, link"), env)
        test.eq(count, known and 1 or 0, "do not format a trade sample with a nil buyer")
    end

    local function solo(env, known)
        for _, path in ipairs({ "Core/Module/QuickAccounting.lua", "Core/function2.lua" }) do
            env.bt = { SetText = noop, SetTextColor = noop, SetCursorPosition = noop }
            env.i, env.t, env.IsInRaid, env.GetClassRGB = 1, 1, noop, one
            local start = path == "Core/function2.lua" and "if not filter and not IsInRaid(1) and t" or "if not IsInRaid(1) and t"
            run(block(path, start, "local num = (t - 1) * 10 + i"), env)
            test.eq(env.bt.hasName == true, known, "no empty solo buyer in " .. path)
        end
    end

    local errors = {}
    for name, scenario in pairs({ conflict=conflict, mail=mail, history=history, filters=filters,
        character=character, balance=balance, loot=loot, selfLoot=selfLoot, preview=preview, solo=solo }) do
        for _, known in ipairs({true, false}) do
            local ok, err = pcall(scenario, setup(known), known)
            if not ok then errors[#errors+1] = name .. "/" .. tostring(known) .. ": " .. tostring(err) end
        end
    end
    assert(#errors == 0, table.concat(errors, "\n"))
end

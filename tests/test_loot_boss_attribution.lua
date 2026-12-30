return function(test)
    -- Real Core/Module/Loot.lua boss attribution; only client APIs are fixtures.
    -- Two Titan-like tables: Karazhan (11 bosses, misc 12, fines 13) and
    -- Gruul (3 bosses, misc 4, fines 5).
    -- P7titan: the combined Karazhan + Gruul + Magtheridon table (14 bosses,
    -- misc 15, fines 16) where the table stays the same across instances.
    local MAXB = { KZtitan = 13, GLtitan = 5, P7titan = 16 }
    local ENCOUNTERS = {
        KZtitan = { [652] = 1, [653] = 2, [662] = 11, [7001] = 40 }, -- 7001: corrupt index
        GLtitan = { [649] = 1, [650] = 2, [651] = 3 },
        P7titan = { [652] = 1, [653] = 2, [661] = 10, [662] = 11, [649] = 12, [650] = 13, [651] = 14 },
    }

    -- Karazhan misc uses its real 20-row capacity; other rows use six.
    local function rowsOf(FB, b)
        if FB == "KZtitan" and b == 12 then return 20 end
        if FB == "P7titan" and b == 15 then return 24 end
        return 6
    end

    local function fixture(itemToBoss)
        local e = setmetatable({}, { __index = _G })
        e._G = e
        local f = { events = {}, timers = {}, now = 1000, messages = {} }
        local function noop() end
        local function widget()
            return setmetatable({ text = "", SetText = function(s, t) s.text = t end,
                GetText = function(s) return s.text end, IsVisible = function() return false end,
                CreateFontString = function() return widget() end,
                GetName = function() return "fixture" end,
            }, { __index = function() return noop end })
        end
        e.tinsert, e.strmatch, e.format = table.insert, string.match, string.format
        e.GetTime = function() return f.now end
        e.GetServerTime = e.GetTime
        e.CreateFrame = function() return widget() end
        e.SetLootMethod, e.GetLootMethod = noop, noop
        e.IsInRaid = function() return true end
        e.IsInGroup = e.IsInRaid
        f.instance = 532
        e.GetInstanceInfo = function() return "x", "raid", 1, nil, nil, nil, nil, f.instance end
        e.GetRaidDifficultyID = function() return 1 end
        e.GetItemInfo = function(link)
            if type(link) == "number" then link = "item:" .. link end
            return "item", link, 4, 251, nil, nil, nil, 1, nil, 123, nil, 4, 1, 1
        end
        local function itemID(link) return type(link) == "string" and tonumber(link:match("item:(%d+)")) end
        e.GetItemInfoInstant = itemID
        e.UnitClass = function() return "Warrior", "WARRIOR" end
        local init = {}
        e.BiaoGe = { options = { autoLoot = 1 }, point = {} }
        local bg = { IsTitan = true, playerName = "Fixture", options = {}, Movetable = {},
            Init = function(fn) init[#init + 1] = fn end, Init2 = noop,
            RegisterEvent = function(names, fn)
                if type(names) == "string" then names = { names } end
                for _, n in ipairs(names) do
                    f.events[n] = f.events[n] or {}
                    table.insert(f.events[n], fn)
                end
            end,
            IsSecret = function() return false end, FB1 = "KZtitan", FB2 = "KZtitan",
            Loot = { blacklist = {}, whitelist = {}, stackItems = {}, noStackItems = {},
                itemToBoss = itemToBoss or {}, zaXiangItems = {} },
            lootQuality = { KZtitan = 4, GLtitan = 4, P7titan = 4 }, Frame = {}, DuiZhangFrame = {},
            GetItemCount = function() return 0 end,
            LootFilterClassItem = function() return "" end, Tooltip_SetItemByID = noop,
            ItemLibMainFrame = widget(), IsHope = function() return false end,
            GetLeiTingItem = function(id) return id end,
            ShowNotLootTips = noop, raidRosterInfo = {}, realmName = "Realm",
            After = function(delay, fn) table.insert(f.timers, { at = f.now + delay, run = fn }) end,
            OnItemLoad = function() return { ContinueOnItemLoad = noop } end,
        }
        -- Same shape as BG.GetMaxi: bosses outside the table have no rows.
        bg.GetMaxi = function(FB, b)
            if b and b >= 1 and b < MAXB[FB] then return rowsOf(FB, b) end
            return 0
        end
        bg.GetBossIndexByBossID = function(id) return ENCOUNTERS[bg.FB2][id] end
        bg.PlaySound = noop
        bg.Boss = {}
        for raidId, maxb in pairs(MAXB) do
            e.BiaoGe[raidId] = {}
            bg.Boss[raidId], bg.Frame[raidId], bg.DuiZhangFrame[raidId] = {}, {}, {}
            for b = 1, maxb do
                bg.Boss[raidId]["boss" .. b] = { color = "FFFFFF", name2 = "boss" .. b }
                e.BiaoGe[raidId]["boss" .. b] = {}
                bg.Frame[raidId]["boss" .. b], bg.DuiZhangFrame[raidId]["boss" .. b] = {}, {}
                for i = 1, rowsOf(raidId, b) do
                    bg.Frame[raidId]["boss" .. b]["zhuangbei" .. i] = widget()
                    bg.DuiZhangFrame[raidId]["boss" .. b]["zhuangbei" .. i] = widget()
                end
            end
        end
        e.BG = bg
        f.env = e
        for _, key in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM", "LOOT_ITEM_PUSHED",
            "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_MULTIPLE",
            "LOOT_ITEM_PUSHED_MULTIPLE", "LOOT_ITEM_BONUS_ROLL_SELF", "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE" }) do
            e[key] = key:find("MULTIPLE") and (key .. ":%sx%d") or (key .. ":%s")
        end
        local ns = { L = setmetatable({}, { __index = function(_, k) return k end }), RR = "",
            GetClassRGB = function() return 1, 1, 1 end, GetItemID = itemID,
            AddTexture = function() return "" end, Maxb = MAXB }
        setfenv(assert(loadfile("Core/Module/Loot.lua")), e)("BGNext", ns)
        init[1]()
        bg.FrameLootMsg.AddMessage = function(_, msg) table.insert(f.messages, msg) end
        local function emit(name, ...)
            for _, fn in ipairs(f.events[name] or {}) do fn(nil, name, ...) end
        end
        function f.start(id) emit("ENCOUNTER_START", id) end
        function f.finish(id, success) emit("ENCOUNTER_END", id, nil, nil, nil, success == nil and 1 or success) end
        function f.kill(id) f.start(id); f.finish(id, 1) end
        function f.combat() emit("PLAYER_REGEN_DISABLED") end
        function f.wait(seconds) f.now = f.now + seconds end
        function f.zone() emit("ZONE_CHANGED_NEW_AREA") end
        function f.enter(raidId, instance)
            bg.FB1, bg.FB2 = raidId, raidId
            if instance then f.instance = instance end
        end
        -- Returns the boss row the item was written to, or nil if it was lost.
        function f.drop(id)
            f.events.CHAT_MSG_LOOT[1](nil, "CHAT_MSG_LOOT", "LOOT_ITEM_SELF:item:" .. id)
            f.now = f.now + 1
            local timers = f.timers; f.timers = {}
            for _, t in ipairs(timers) do if t.at <= f.now then t.run() else table.insert(f.timers, t) end end
            local raidId = bg.FB2
            for b = 1, MAXB[raidId] do
                for i = 1, rowsOf(raidId, b) do
                    if e.BiaoGe[raidId]["boss" .. b]["zhuangbei" .. i] == "item:" .. id then return b end
                end
            end
        end
        return f
    end

    -- Boss kills must refresh settlement membership without moving a mute to
    -- a different team while combat prevents the normal stable roster check.
    do
        local raid = fixture()
        local P = setfenv(assert(loadfile("Core/BGNext/BillResetPrompt.lua")), raid.env)()
        local bill, bg = raid.env.BiaoGe.KZtitan, raid.env.BG
        P.mute(bill, {"A","B","C","D","E"}, "Realm", raid.now)
        raid.wait(1)
        bg.raidRosterInfo = {{name="A"},{name="B"},{name="C"},{name="X"},{name="Y"}}
        raid.kill(652)
        test.eq(bill.raidRoster.roster[5], "Y", "settlement uses the latest boss roster")
        test.eq(bill.raidRoster.time, raid.now, "boss still refreshes the settlement timestamp")
        test.eq(P.needsReset(bill, {"A","B","C","X","Y"}, "Realm", raid.now), false,
            "exactly sixty percent still muted after boss")
        bg.raidRosterInfo = {{name="A"},{name="W"},{name="Z"},{name="X"},{name="Y"}}
        raid.kill(653)
        test.eq(P.needsReset(bill, {"A","W","Z","X","Y"}, "Realm", raid.now), true,
            "boss roster updates cannot transfer the mute to a different team")
        test.eq(bill.resetPromptMuted, nil, "changed team releases mute")
    end

    -- Unchanged: a known kill records on its row; trash before any boss goes to misc.
    local f = fixture()
    test.eq(f.drop(90001), 12, "trash before the first boss goes to misc")
    f.kill(653)
    test.eq(f.drop(90002), 2, "known boss loot records on its row")
    f.wait(20); f.combat()
    test.eq(f.drop(90003), 2, "combat within 45 seconds keeps the last boss row")
    f.wait(60); f.combat()
    test.eq(f.drop(90004), 12, "combat after 45 seconds returns to misc")
    f.kill(652)
    f.wait(120)
    test.eq(f.drop(90005), 1, "late looting without new combat keeps the killed boss")
    f.start(653); f.finish(653, 0)
    test.eq(f.drop(90006), 12, "a wipe returns to misc")

    -- Unknown encounter: no longer reuses the previous boss row.
    f = fixture()
    f.kill(653)
    f.wait(60)
    f.start(9999); f.combat(); f.finish(9999, 1)
    test.eq(f.drop(90010), 12, "unknown encounter loot goes to misc, not the previous boss")
    f.wait(120); f.combat()
    test.eq(f.drop(90011), 12, "later trash after an unknown encounter goes to misc")
    f.kill(652)
    test.eq(f.drop(90012), 1, "next known boss still records on its row")

    -- Combat event may arrive before the encounter start.
    f = fixture()
    f.kill(653)
    f.wait(10); f.combat(); f.start(9999); f.finish(9999, 1)
    test.eq(f.drop(90013), 12, "unknown encounter shortly after a kill still goes to misc")

    -- Unfinished encounter then a different raid table: next drop is not lost.
    f = fixture()
    f.start(662)
    f.enter("GLtitan")
    f.wait(60); f.combat()
    test.eq(f.drop(90020), 4, "first Gruul drop after an unfinished Karazhan pull goes to Gruul misc")
    test.eq(#f.messages, 0, "no full-table warning for that drop")
    f.kill(650)
    test.eq(f.drop(90021), 2, "Gruul known boss still records on its row")
    f = fixture()
    f.kill(662)
    f.enter("GLtitan")
    test.eq(f.drop(90022), 4, "table change without combat also falls back to misc")

    -- An index outside the table falls back to misc instead of disappearing.
    f = fixture()
    f.kill(7001)
    test.eq(f.drop(90030), 12, "out-of-range boss index falls back to misc")

    -- Fixed item-to-boss attribution still wins over the current boss.
    f = fixture({ KZtitan = { [90040] = 3 } })
    f.kill(653)
    test.eq(f.drop(90040), 3, "itemToBoss keeps its fixed row")
    f.start(9999); f.finish(9999, 1)
    test.eq(f.drop(90040), 3, "itemToBoss wins after an unknown encounter")

    -- Titan Karazhan Servants' Quarters rares: the real P7 data fixes their
    -- drops to misc even right after a boss kill, and misc holds 13+ items.
    local p7 = { IsTitan = true, Loot = { zaXiangItems = {}, itemToBoss = {},
        KZtitan = { N = {} }, GLtitan = { N = {} }, P7titan = { N = {} } }, InsertSetLoot = function() end,
        InsertExLoot = function() end }
    setfenv(assert(loadfile("Core/DB/DB_Loot_Titan_P7.lua")),
        setmetatable({ BG = p7, tinsert = table.insert }, { __index = _G }))("BGNext", {})
    f = fixture(p7.Loot.itemToBoss)
    f.kill(653)
    test.eq(f.drop(30684), 12, "Rokad drop right after Moroes goes to misc, not Moroes")
    f.wait(60); f.combat()
    test.eq(f.drop(30675), 12, "Hyakiss drop goes to misc")
    f.kill(652)
    test.eq(f.drop(30680), 12, "Shadikith drop right after Attumen goes to misc")
    test.eq(f.drop(28477), 1, "Attumen's own drop still records on Attumen")
    f.wait(60); f.combat()
    for id = 90101, 90110 do f.drop(id) end -- ten trash items: 13 in misc
    test.eq(f.drop(30685), 12, "fourteenth misc item still fits")
    test.eq(#f.messages, 0, "no full-table warning with 14 misc items")

    ----------------------------------------------------------------------
    -- Combined P7 table: one table across three instances. The boss position
    -- belongs to the instance it was set in, so moving on to the next raid
    -- never files the next drop under the previous raid's last boss.
    ----------------------------------------------------------------------
    f = fixture(p7.Loot.itemToBoss)
    f.enter("P7titan", 532)
    test.eq(f.drop(91001), 15, "Karazhan trash before any boss goes to combined misc")
    f.kill(653)
    test.eq(f.drop(28529), 2, "Moroes drop records on Moroes")
    test.eq(f.drop(30684), 15, "Servants' Quarters rare goes to combined misc")
    f.kill(661)
    f.wait(120)
    test.eq(f.drop(28765), 10, "late looting after Prince, still in Karazhan, keeps Prince")
    f.kill(662)
    test.eq(f.drop(28602), 11, "Nightbane drop records on Nightbane")
    -- Walk into Gruul's Lair right after Nightbane: same table, new instance.
    f.enter("P7titan", 565)
    test.eq(f.drop(91002), 15, "first Gruul's Lair item after Nightbane goes to misc, not Nightbane")
    f.wait(10); f.combat()
    test.eq(f.drop(91003), 15, "Gruul's Lair trash within 45 s of Nightbane still goes to misc")
    f.kill(649)
    test.eq(f.drop(28797), 12, "Maulgar drop records on combined row 12")
    f.kill(650)
    test.eq(f.drop(28804), 13, "Gruul drop records on combined row 13")
    -- Straight to Magtheridon's Lair after Gruul, no combat in between.
    f.enter("P7titan", 544)
    test.eq(f.drop(91004), 15, "first item in Magtheridon's Lair after Gruul goes to misc, not Gruul")
    f.kill(651)
    test.eq(f.drop(28777), 14, "Magtheridon drop records on combined row 14")
    -- An unknown encounter in the combined table still falls back to misc.
    f.wait(60); f.start(9999); f.combat(); f.finish(9999, 1)
    test.eq(f.drop(91005), 15, "unknown encounter in the combined table goes to misc")
    test.eq(#f.messages, 0, "no full-table warning in the combined table")

    -- A pull left unfinished in Karazhan, then Gruul's Lair: misc, not lost.
    f = fixture(p7.Loot.itemToBoss)
    f.enter("P7titan", 532)
    f.start(662)
    f.enter("P7titan", 565)
    test.eq(f.drop(91006), 15, "after an unfinished Nightbane pull, Gruul's Lair item goes to misc")

    -- Visiting another instance without combat or loot must still end the
    -- prior boss attribution, even if the player then returns to Karazhan.
    f = fixture(p7.Loot.itemToBoss)
    f.enter("P7titan", 532)
    f.kill(662)
    f.zone()
    test.eq(f.drop(91007), 11, "a zone event within Karazhan preserves late boss loot")
    f.enter("P7titan", 565); f.zone()
    f.enter("P7titan", 532); f.zone()
    test.eq(f.drop(91008), 15, "returning after an empty Gruul visit cannot revive Nightbane attribution")

    f = fixture(p7.Loot.itemToBoss)
    f.enter("P7titan", 532)
    f.kill(662)
    for _, id in ipairs({ 30675, 30676, 30677, 30678, 30680, 30681, 30682, 30683, 30684, 30685, 30686, 30687 }) do
        test.eq(f.drop(id), 15, "every Servants' Quarters rare drop stays in combined misc")
    end
end

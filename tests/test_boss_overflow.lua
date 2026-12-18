return function(test)
    local file = assert(io.open("tests/test_loot_item_cache.lua", "rb"))
    local source = file:read("*a"); file:close()
    source = source:sub(1, assert(source:find("\n    local f = fixture()", 1, true)) - 1)
    source = source:gsub("return function%(test%)", "", 1):gsub("for i = 1, 2 do", "for i = 1, 15 do")
    local fixture = assert(loadstring(source .. "\nreturn fixture"))()
    for _, capacity in ipairs({4, 6, 15}) do
        for _, full in ipairs({false, true}) do
            local f = fixture()
            f.ready = true
            f.bg.GetMaxi = function(_, b) return b == 15 and (capacity == 15 and 15 or 10) or capacity end
            f.bg.Boss = { ULDtitan = {} }
            for b = 1, 16 do
                f.bg.Boss.ULDtitan["boss" .. b] = { color = "ffffff", name2 = "Boss" }
                for i = capacity + 1, 10 do
                    if b ~= 15 then
                        f.bg.Frame.ULDtitan["boss" .. b]["zhuangbei" .. i] = nil
                    end
                end
            end
            f.bg.PlaySound = function() end
            if full then
                for i = 1, (capacity == 15 and 15 or 10) do f.bg.Frame.ULDtitan.boss15["zhuangbei" .. i]:SetText("occupied") end
            end
            f.emit("ENCOUNTER_START", 1)
            for i = 1, capacity + 1 do
                f.emit("CHAT_MSG_LOOT", "LOOT_ITEM_SELF:item:" .. (45132 + i))
                f.advance(.2)
            end
            test.eq(f.item(1, capacity) ~= nil, true, "boss capacity filled")
            test.eq(f.item(15), (not full) and "item:" .. (45133 + capacity) or nil, "overflow uses misc")
            test.eq(f.item(15, 2), nil, "one event writes only once")
            test.eq(#f.messages, 1, "one overflow notice")
            if not full then
                test.eq(f.messages[1]:find("已记入杂项", 1, true) ~= nil, true, "visible automatic fallback")
                test.eq(f.messages[1]:find("BiaoGeInSertItem", 1, true), nil, "no redundant manual insertion link")
            end
        end
    end
end

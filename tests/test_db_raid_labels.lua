return function(test)
    local function read(path)
        local file = assert(io.open(path, "rb"))
        local text = file:read("*a")
        file:close()
        return text
    end
    local source = read("Core/DB/DB.lua")
    local first = assert(source:find("        local function AddDB(FB, width", 1, true))
    local middle = assert(source:find("    -- 表格基础信息", first, true))
    local registration = assert(source:find("        local function AddDB(FB, instanceID", middle, true))
    local last = assert(source:find("    -- 装备库获取来源过滤", registration, true))
    local init = read("Core/DB/Init.lua")
    local detection = assert(init:match("local ver = select%(4, GetBuildInfo%(%)%)(.-)BG.IsNewUI = true"))
    local helpers = read("Core/function1.lua")
    local getInfo = assert(helpers:match("(function BG.GetFBinfo%(FB, info%).-)\nfunction BG.GetSpecID"))

    local families = {
        { "sod", 11509, true }, { "era", 11509, false }, { "forever", 16001, false },
        { "tbc", 20505, false }, { "wlk", 30403, false }, { "titan", 38002, false },
        { "ctm", 40402, false }, { "mop", 50505, false }, { "retail", 120100, false },
    }
    for _, family in ipairs(families) do
        local bg = { FBtable = {}, FBtable2 = {}, FBIDtable = {}, lootQuality = {},
            phaseFBtable = {}, bossPositionStartEnd = {}, FBfromBossPosition = {},
            FBWidth = {}, FBHeight = {}, BossNumtbl = {}, difficultyTable = {},
            diffIDTbl = {}, zaxiang = {}, fakuanIsFirst = {}, spFB = {}, Init = function() end }
        local L = setmetatable({}, { __index = function(_, key) return key end })
        local env = setmetatable({ BG = bg, L = L, tinsert = table.insert, UNKNOWN = "UNKNOWN",
            Maxt = {}, Maxb = {}, Maxi = {}, HopeMaxb = {}, HopeMaxn = {},
            mainFrameWidth = 1275, mainFrameWidth2 = 1685,
            C_Engraving = { IsEngravingEnabled = function() return family[3] end },
            GetRealZoneText = function(id) return "zone" .. id end,
        }, { __index = _G })
        local function execute(text)
            local fn = assert(loadstring(text))
            setfenv(fn, env)()
        end
        execute("local ver = " .. family[2] .. detection)
        if bg.IsForever then
            local fn = assert(loadfile("Core/BGNext/ForeverRaids.lua"))
            setfenv(fn, env)("BGNext", { L = L })
        end
        execute("do\n" .. source:sub(first, middle - 1))
        execute("do\n" .. source:sub(registration, last - 1))
        execute(getInfo)
        test.eq(#bg.FBtable2 > 0, true, family[1] .. " actually registered raids")
        for _, raid in ipairs(bg.FBtable2) do
            -- shortName is optional; the public UI accessor falls back to localName.
            test.eq(raid.shortName == nil or type(raid.shortName) == "string", true,
                family[1] .. ": " .. raid.FB .. " optional shortName must be text")
            test.eq(type(bg.GetFBinfo(raid.FB, "shortName")), "string",
                family[1] .. ": " .. raid.FB .. " button label must be text")
        end
        if family[1] == "sod" then
            test.eq(bg.IsVanilla_Sod, true, "engraving enables actual SoD branch")
            test.eq(bg.bossPositionStartEnd[249][1], 1, "Onyxia range starts at one")
            test.eq(bg.bossPositionStartEnd[249][2], 1, "Onyxia owns only one world-boss slot")
            test.eq(bg.GetFBinfo("Worldsod", "shortName"), "世界Boss", "world-boss label fallback")
            for id, position in pairs({ [2791] = 2, [2789] = 3, [2804] = 4 }) do
                test.eq(bg.bossPositionStartEnd[id][1], position, "other world-boss slot unchanged")
            end
        end
    end
end

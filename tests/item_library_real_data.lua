-- Loads the real Forever/Titan catalog (Core data + committed source facts) for audits and tools.
return function()
    local function read(path)
        local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s
    end
    local db=read('Core/DB/DB.lua')
    local function region(first,last)
        local a=assert(db:find(first,1,true));local b=assert(db:find(last,a,true))
        return db:sub(a,b-1)
    end
    local layout=region('        local function AddDB(FB, width, height, maxt, maxb,','    -- 表格基础信息')
    local registration=region('        local function AddDB(FB, instanceID, phase, maxplayers, lootQuality,',
        '    -- 装备库获取来源过滤')
    local function load(family)
        local bg={BGNext={},[family]=true,IsWLK=family=='IsTitan',IsVanilla=family=='IsForever',
            Init=function() end,AddHolidayLoot=function() end,InsertSetLoot=function() end,InsertExLoot=function() end,
            STC_y1=function(value) return value end}
        for _,key in ipairs({'FBtable','FBtable2','FBIDtable','lootQuality','phaseFBtable','bossPositionStartEnd',
            'FBfromBossPosition','FBWidth','FBHeight','BossNumtbl','difficultyTable','diffIDTbl','zaxiang',
            'fakuanIsFirst','spFB'}) do bg[key]={} end
        bg.Loot=setmetatable({}, {__index=function(self,key)
            local v={N={Quest={}},H={},Faction={},Currency={},ExchangeItems={},Profession={},Shop={},
                Team={},World={},WorldBoss={}}
            rawset(self,key,v);return v
        end})
        local L=setmetatable({}, {__index=function(_,key) return key end})
        local ns={L=L}
        local function copy(value)
            if type(value)~='table' then return value end
            local result={};for key,child in pairs(value) do result[key]=copy(child) end;return result
        end
        local env=setmetatable({BG=bg,ns=ns,L=L,tinsert=table.insert,UNKNOWN='未知',QUESTS_LABEL='任务',
            CopyTable=copy,Maxt={},Maxb={},Maxi={},HopeMaxb={},HopeMaxn={},mainFrameWidth=1275,mainFrameWidth2=1685,
            GetRealZoneText=function(id) return '团本'..id end}, {__index=_G})
        local function loadFile(path) return setfenv(assert(loadfile(path)),env)('BGNext',ns) end
        loadFile('Core/BGNext/ForeverRaids.lua')
        setfenv(assert(loadstring('do\n'..layout)),env)()
        setfenv(assert(loadstring('do\n'..registration)),env)()
        if family=='IsForever' then loadFile('Core/DB/DB_Loot_Forever.lua')
        else
            loadFile('Core/DB/DB_Loot_Titan.lua');loadFile('Core/DB/DB_Loot_Titan_P6.lua')
            loadFile('Core/DB/DB_Loot_Titan_P7.lua')
        end
        loadFile('Core/BGNext/WishlistBrowse.lua');loadFile('Core/BGNext/ItemLibraryData.lua')
        loadFile('Core/BGNext/ItemLibrarySources.lua');loadFile('Core/BGNext/ItemLibraryNamesData.lua')
        local Names=loadFile('Core/BGNext/ItemLibraryNames.lua')
        local Catalog=loadFile('Core/BGNext/ItemLibrary.lua')
        local rows=Catalog.collect(Catalog.sources(bg,env.Maxb),function() return {} end)
        return Names,rows,env
    end
    return load
end

-- Real, repository-owned loot files; no installed addon or player records.
return function(T)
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
    for _,family in ipairs({'IsTitan','IsForever'}) do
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
        local env=setmetatable({BG=bg,ns=ns,L=L,tinsert=table.insert,UNKNOWN='Unknown',QUESTS_LABEL='Quests',
            CopyTable=copy,
            Maxt={},Maxb={},Maxi={},HopeMaxb={},HopeMaxn={},mainFrameWidth=1275,mainFrameWidth2=1685,
            GetRealZoneText=function(id) return 'Raid '..id end}, {__index=_G})
        local function load(path) return setfenv(assert(loadfile(path)),env)('BGNext',ns) end
        load('Core/BGNext/ForeverRaids.lua')
        setfenv(assert(loadstring('do\n'..layout)),env)()
        setfenv(assert(loadstring('do\n'..registration)),env)()
        if family=='IsForever' then load('Core/DB/DB_Loot_Forever.lua')
        else
            load('Core/DB/DB_Loot_Titan.lua')
            load('Core/DB/DB_Loot_Titan_P6.lua')
            load('Core/DB/DB_Loot_Titan_P7.lua')
        end
        local Browse=load('Core/BGNext/WishlistBrowse.lua')
        local recipes=load('Core/BGNext/ItemLibraryData.lua')
        T.eq(#recipes[family=='IsTitan' and 'titan' or 'forever'],family=='IsTitan' and 1643 or 1352,
            'official recipe snapshot row count')
        local Catalog=load('Core/BGNext/ItemLibrary.lua')
        local raids=Catalog.sources(bg,env.Maxb)
        local rows,pending=Catalog.collect(raids,function() return {} end)
        T.eq(#raids,family=='IsTitan' and 11 or 5,'registered sources plus official recipes')
        T.eq(#rows>300,true,family..' has a real catalog without cached names')
        T.eq(#rows,family=='IsTitan' and 4740 or 1785,'complete declared source union')
        local seen={}
        for _,row in ipairs(rows) do
            T.eq(seen[row.itemId],nil,'unique item row');seen[row.itemId]=row
            T.eq(pending[row.itemId],true);T.eq(row.group,'UNKNOWN')
            for _,source in ipairs(row.sources) do
                if source.bossIndex then
                    T.eq(source.bossIndex<=env.HopeMaxb[source.raidId],true,'no miscellaneous row')
                end
            end
        end
        if family=='IsForever' then
            local found=false
            for _,source in ipairs(seen[280573].sources) do
                if source.raidId=='BDforever' and source.bossIndex==9 then found=true end
            end
            T.eq(found,true,'Barrow Deeps ninth boss is browsable')
        else
            T.eq(seen[270908],nil,'unattributed P7 legendary upgrades stay outside boss drops')
            local found=false
            for _,source in ipairs(seen[28477].sources) do if source.raidId=='KZtitan' then found=true end end
            T.eq(found,true,'Titan P7 equipment is browsable')
        end
        T.eq(Browse.groupFor('INVTYPE_HEAD'),'HEAD')
        T.eq(seen[2302]~=nil,true,'official Leatherworking output is browsable')
        local categories={}
        for _,row in ipairs(rows) do
            for _,source in ipairs(row.sources) do categories[source.category]=true end
        end
        T.eq(categories.profession,true,'both client families gain recipe browsing')
        if family=='IsTitan' then
            for _,category in ipairs({'currency','reputation','dungeon','world','worldboss','quest','exchange','vendor'}) do
                T.eq(categories[category],true,'existing Titan source '..category..' is reachable')
            end
        else
            T.eq(categories.quest,nil,'missing Forever quests are not invented')
            T.eq(categories.currency,nil,'missing Forever vendor rewards are not invented')
        end
    end
end

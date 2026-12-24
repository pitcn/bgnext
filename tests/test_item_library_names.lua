-- Every player-visible source label of the real catalog, both clients, both language modes.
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
    local oldLocale=GetLocale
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
    local professions={[164]='锻造',[165]='制皮',[171]='炼金',[197]='裁缝',[202]='工程',[333]='附魔',[755]='珠宝',[773]='铭文'}
    -- Official Chinese names may embed a short Latin designation (XT-002, T0.5); real words are leaks.
    local allowed={PVP=true,NPC=true,ID=true}
    local function leak(text)
        if text:find('%a+:%-?%d+') then return 'internal code' end
        if text:find('"%]') or text:find('%.%.') or text:find('\\') then return 'script residue' end
        if text:find('{',1,true) or text:find('}',1,true) then return 'unexpanded placeholder' end
        for word in text:gmatch('%a+') do
            if #word>2 and not allowed[word] then return 'English word '..word end
        end
    end
    local ctx=function(Names)
        return {L=setmetatable({}, {__index=function(_,key) return key end}),
            categories={raid='团本掉落',worldboss='世界首领',dungeon='五人本',quest='任务奖励',currency='货币兑换',
                reputation='声望奖励',profession='专业制作',world='世界掉落',exchange='物品兑换',
                related='关联奖励（非直接掉落）',vendor='商人出售',holiday='节日奖励',pvp='PVP / 军衔'},
            raids={miaoying='来源记录'},professions=professions,
            difficulty=function(code) return code=='H' and '英雄掉落' or '普通掉落' end,
            boss=function() return nil end}
    end
    for _,family in ipairs({'IsForever','IsTitan'}) do
        GetLocale=function() return 'zhCN' end
        local Names,rows,env=load(family)
        local c=ctx(Names)
        local distinct,neutral,checked={},0,0
        for _,row in ipairs(rows) do
            for _,source in ipairs(row.sources) do
                local label=Names.sourceLabel(source,c)
                local key=source.category..'|'..tostring(source.detail)..'|'..tostring(source.bossIndex)
                if not distinct[key] then
                    distinct[key]=true;checked=checked+1
                    local reason=leak(label)
                    if reason then T.eq(label,'<'..reason..'>',family..' zh label: '..key) end
                    if label:find('未收录中文名',1,true) then neutral=neutral+1 end
                end
            end
        end
        T.eq(checked>500,true,family..' audited a real label population')
        print(string.format('[names] %s zh: %d distinct source labels, %d use a neutral phrase',family,checked,neutral))
        -- Simplified/Traditional clients both use the Chinese names; other clients keep English.
        GetLocale=function() return 'zhTW' end
        local sample
        for _,row in ipairs(rows) do
            for _,source in ipairs(row.sources) do
                if source.raidId=='miaoying' and source.category=='dungeon' and not sample then sample=source end
            end
        end
        GetLocale=function() return 'zhCN' end
        local simplified=Names.sourceLabel(sample,c)
        GetLocale=function() return 'zhTW' end
        T.eq(Names.sourceLabel(sample,c),simplified,'zhTW uses the same Chinese names as zhCN')
        T.eq(leak(simplified),nil,'sample label has no English or code: '..simplified)
        local function find(match)
            for _,row in ipairs(rows) do
                for _,source in ipairs(row.sources) do if match(source) then return source end end
            end
        end
        local function show(match,locale)
            GetLocale=function() return locale end
            local source=assert(find(match),'sample source missing')
            return Names.sourceLabel(source,c)
        end
        local function fact(fragment,category)
            return function(source)
                return source.raidId=='miaoying' and source.category==(category or source.category)
                    and (source.detail or ''):find(fragment,1,true)~=nil
            end
        end
        if family=='IsForever' then
            T.eq(show(fact('Magmus (npc:9938)'),'zhCN'):find('玛格姆斯',1,true)~=nil,true,'official boss name')
            T.eq(show(fact('Magmus (npc:9938)'),'zhCN'):find('黑石深渊',1,true)~=nil,true,'official instance name')
            T.eq(show(fact('Magmus (npc:9938)'),'enUS'):find('Magmus',1,true)~=nil,true,'English client keeps the English name')
            local unresolved=show(fact('Blazeroar (npc:255702)'),'zhCN')
            T.eq(unresolved:find('未收录中文名的首领',1,true)~=nil,true,'unknown boss gets a neutral phrase')
            T.eq(unresolved:find('255702',1,true),nil,'unknown boss hides its internal number')
            T.eq(unresolved:find('Blazeroar',1,true),nil,'unknown boss hides the English name in Chinese')
            T.eq(show(fact('currency:3469'),'zhCN'):find('褪色',1,true)~=nil,true,'currency uses its client name')
            T.eq(show(fact('faction:21 / standing:6'),'zhCN'):find('藏宝海湾 / 尊敬',1,true)~=nil,true,'reputation name and standing')
            T.eq(show(fact('quest:1013'),'zhCN'):find('未收录中文名的任务',1,true)~=nil,true,'quest has no client title')
            T.eq(show(fact('Dire Maul East'),'zhCN'):find('厄运之槌 - 东',1,true)~=nil,true,'wing names come from the client')
            T.eq(find(function(source) return source.category=='worldboss' or source.category=='world' end),nil,'no world source is invented for Forever')
        else
            T.eq(show(fact('DireMaulEast / Alzzin'),'zhCN'):find('厄运之槌 - 东 / 奥兹恩',1,true)~=nil,true,'internal group key becomes a client name')
            T.eq(show(function(s) return s.category=='currency' and s.raidId~='miaoying' end,'zhCN'):find('泰坦',1,true)~=nil,true,'existing currency rows show a name')
            T.eq(show(function(s) return s.category=='reputation' and s.raidId~='miaoying' end,'zhCN'):find('%d')==nil,true,'existing reputation rows hide numbers')
            T.eq(show(fact('token:19716','exchange'),'zhCN'):find('token',1,true),nil,'exchange hides its internal token code')
        end
        GetLocale=function() return 'enUS' end
        local english={}
        for _,row in ipairs(rows) do
            for _,source in ipairs(row.sources) do
                if source.raidId=='miaoying' then
                    local label=Names.detail(source,professions,family=='IsForever' and 'forever' or 'titan')
                    if label:find('%a+:%d+') or label:find('"%]') or label:find('\\') or label:find('{',1,true) then
                        english[#english+1]=label
                    end
                end
            end
        end
        T.eq(#english,0,family..' English labels never expose internal codes: '..tostring(english[1]))
    end
    GetLocale=oldLocale
end

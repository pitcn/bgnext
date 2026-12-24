-- Every player-visible source label of the real catalog, both clients, both language modes.
return function(T)
    local load=dofile('tests/item_library_real_data.lua')()
    local oldLocale=GetLocale
    local professions={[164]='锻造',[165]='制皮',[171]='炼金',[197]='裁缝',[202]='工程',[333]='附魔',[755]='珠宝',[773]='铭文'}
    -- Official Chinese names may embed a short Latin designation (XT-002, T0.5); real words are leaks.
    local allowed={PVP=true,NPC=true,ID=true,BOSS=true}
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
                    for _,field in ipairs({'tokenId','otherItemId','spellId'}) do
                        local id=source[field]
                        if id then
                            local bare=label:gsub('%d+',function(n) return tonumber(n)==id and '<ID>' or n end)
                            if bare:find('<ID>',1,true) or label:find(' ID ',1,true) then
                                T.eq(label,'<shows '..field..'>',family..' zh label: '..key)
                            end
                            if label:find('未收录中文名的物品',1,true) or label:find('未收录中文名的法术',1,true) then
                                T.eq(label,'<id without a name>',family..' '..field)
                            end
                        end
                    end
                end
            end
        end
        T.eq(neutral<=(family=='IsForever' and 44 or 9),true,family..' neutral phrases stay at the audited level: '..neutral)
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
            local named=show(fact('Blazeroar (npc:255702)'),'zhCN')
            T.eq(named:find('未收录中文名的首领',1,true),nil,'boss with an authorized Chinese name no longer uses the neutral phrase')
            T.eq(named:find('255702',1,true),nil,'boss hides its internal number')
            T.eq(named:find('Blazeroar',1,true),nil,'boss hides the English name in Chinese')
            -- Names that already exist in the maintainer's local term library / Chinese-article project.
            local function placeOf(fragment,expected,why)
                local label=show(fact(fragment),'zhCN')
                T.eq(label:find(expected,1,true)~=nil,true,why..': '..label)
                T.eq(label:find('未收录中文名的地点',1,true),nil,why..' no longer uses the neutral place phrase')
                T.eq(leak(label),nil,why..' shows no English or code: '..label)
                T.eq(show(fact(fragment),'enUS'):find(expected,1,true),nil,why..' English client keeps English')
            end
            placeOf('Alcaz Prison (map:16620) / Blazeroar','奥卡兹监狱','Alcaz Prison from the local terms')
            placeOf('Excavation Site (map:16732) / Saltspine','挖掘场：湿地','Excavation Site from the local terms')
            placeOf('The Drowned City (map:16550) / Zul','沉没之城','The Drowned City from the article project')
            placeOf('Shapers Terrace (map:16667) / Snowtalon','塑造者之台','Shapers Terrace from the local terms')
            local duo=show(fact("Tor'Rel & Iza'Rel"),'zhCN')
            T.eq(duo:find('托雷尔',1,true)~=nil and duo:find('伊扎雷尔',1,true)~=nil,true,'Tor\'Rel and Iza\'Rel from the article project: '..duo)
            T.eq(duo:find('未收录中文名的首领',1,true),nil,'the duo no longer uses the neutral boss phrase')
            -- Scarlet Monastery wings have no own Chinese name anywhere locally: they keep the whole-instance name.
            for _,wing in ipairs({'Armory','Cathedral','Graveyard','Library'}) do
                local label=show(fact('Scarlet Monastery '..wing..' (instance:189) / Trash'),'zhCN')
                T.eq(label:find('血色修道院',1,true)~=nil,true,'Scarlet Monastery '..wing..' keeps the instance name: '..label)
                T.eq(label:find('未收录中文名的地点',1,true),nil,'Scarlet Monastery '..wing..' is not a placeholder')
            end
            -- Bosses and quests with no local Chinese name stay neutral rather than guessed.
            T.eq(show(fact('Bossman Toof (npc:264773)'),'zhCN'):find('未收录中文名的首领',1,true)~=nil,true,'Bossman Toof has no local Chinese name')
            T.eq(show(fact('npc:227853'),'zhCN'):find('227853',1,true),nil,'unnamed vendor hides its number')
            T.eq(show(fact('quest:95789'),'zhCN'):find('未收录中文名的任务',1,true)~=nil,true,'custom quest with only an English title stays neutral')
            T.eq(show(fact('currency:3469'),'zhCN'):find('褪色',1,true)~=nil,true,'currency uses its client name')
            T.eq(show(fact('faction:21 / standing:6'),'zhCN'):find('藏宝海湾 / 尊敬',1,true)~=nil,true,'reputation name and standing')
            T.eq(show(fact('quest:1013'),'zhCN'):find('乌尔之书',1,true)~=nil,true,'quest title from the name facts')
            T.eq(show(fact('quest:1013'),'zhCN'):find('1013',1,true),nil,'quest hides its number')
            T.eq(show(function(s) return s.questId==1013 end,'zhCN'):find('The Book',1,true),nil,'quest hides the English title')
            T.eq(show(fact('Dire Maul East'),'zhCN'):find('厄运之槌 - 东',1,true)~=nil,true,'wing names come from the client')
            T.eq(show(fact('quest:1318'),'zhCN'):find('戈多克食人魔的事务',1,true)~=nil,true,'quest title read from Wowhead')
            T.eq(show(fact('quest:1318'),'zhCN'):find('1318',1,true),nil,'Wowhead-named quest hides its number')
            T.eq(show(fact('quest:92401'),'zhCN'):find('未收录中文名的任务',1,true)~=nil,true,'quest with no Wowhead page keeps the neutral phrase')
            T.eq(show(fact('quest:3911'),'zhCN'):find('Last Element',1,true),nil,'English-only Wowhead title is not shown')
            T.eq(find(function(source) return source.category=='worldboss' or source.category=='world' end),nil,'no world source is invented for Forever')
        else
            T.eq(show(fact('DireMaulEast / Alzzin'),'zhCN'):find('厄运之槌 - 东 / 奥兹恩',1,true)~=nil,true,'internal group key becomes a client name')
            T.eq(show(function(s) return s.category=='currency' and s.raidId~='miaoying' end,'zhCN'):find('泰坦',1,true)~=nil,true,'existing currency rows show a name')
            T.eq(show(function(s) return s.category=='reputation' and s.raidId~='miaoying' end,'zhCN'):find('%d')==nil,true,'existing reputation rows hide numbers')
            T.eq(show(fact('Nazan & Vazruden'),'zhCN'):find('纳杉',1,true)~=nil,true,'Hellfire Ramparts boss from Wowhead')
            T.eq(show(fact('Nazan & Vazruden'),'zhCN'):find('瓦兹德',1,true)~=nil,true,'Hellfire Ramparts boss from Wowhead')
            T.eq(show(fact('Goraluk Anvilcrack'),'zhCN'):find('古拉鲁克',1,true)~=nil,true,'Goraluk from Wowhead')
            T.eq(show(fact('Ick & Krick'),'zhCN'):find('伊克',1,true)~=nil,true,'Ick from Wowhead')
            T.eq(show(fact('Sartharion'),'zhCN'):find('萨塔里奥',1,true)~=nil,true,'Sartharion from Wowhead')
            T.eq(show(fact('Fel Steed / Shadow Charger'),'zhCN'):find('Fel Steed',1,true),nil,'unnamed mounts stay neutral, not English')
            T.eq(show(fact('token:19716','exchange'),'zhCN'):find('token',1,true),nil,'exchange hides its internal token code')
            T.eq(show(function(s) return s.tokenId==19716 end,'zhCN'):find('原始哈卡莱护腕',1,true)~=nil,true,'token shows its official item name')
            T.eq(show(function(s) return s.tokenId==19716 end,'enUS'):find('Primal Hakkari Bindings',1,true)~=nil,true,'English client shows the English token name')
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
    -- Ids missing from the packaged table use the client's own localized name, never a number.
    GetLocale=function() return 'zhCN' end
    local Names=load('IsTitan')
    T.eq(Names.idName('item',2147000000,'titan'),'未收录中文名的物品','unknown item id has no number')
    T.eq(Names.idName('spell',2147000000,'titan'),'未收录中文名的法术','unknown spell id has no number')
    local oldItemInfo,oldSpellInfo=GetItemInfo,GetSpellInfo
    GetItemInfo=function() return '客户端物品' end
    GetSpellInfo=function() return '客户端法术' end
    T.eq(Names.idName('item',2147000000,'titan'),'客户端物品','client item name fallback')
    T.eq(Names.idName('spell',2147000000,'titan'),'客户端法术','client spell name fallback')
    GetItemInfo,GetSpellInfo=oldItemInfo,oldSpellInfo
    GetLocale=oldLocale
end

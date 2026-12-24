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
        T.eq(neutral,0,family..' Chinese client shows no neutral placeholder on any source row: '..neutral)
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
            -- Names read from Wowhead's Forever Chinese pages (docs/maintenance/item-library-wowhead-names.json).
            local foreverNpcs={
                {'Bossman Toof (npc:264773)','克罗多克要塞','头目图夫'},
                {'Kroldok Stronghold (map:16842) / Kroog','克罗多克要塞','克鲁格'},
                {'Gortek the Apprentice (npc:269111)','黑喉要塞','学徒戈泰克'},
                {'Moontouched Wanderer (npc:269104)','黑喉要塞','月光漫步者'},
                {'Mopes (npc:247412)','黑喉要塞','莫普斯'},
                {'Sabella No-Eyes (npc:269151)','黑喉要塞','盲眼萨贝拉'},
                {'Tunnelweb Matriarch (npc:250034)','黑喉要塞','洞网蛛母'},
                {'npc:227853','褪色的安德麦雷亚尔','皮克希·希基克斯'},
                {'Shadowfang Keep (instance:33) / Fel Steed / Shadow Charger','影牙城堡','地狱战马'},
            }
            for _,entry in ipairs(foreverNpcs) do
                local label=show(fact(entry[1]),'zhCN')
                T.eq(label:find(entry[2],1,true)~=nil and label:find(entry[3],1,true)~=nil,true,'Forever name '..entry[3]..': '..label)
                T.eq(label:find('未收录中文名的首领',1,true),nil,entry[3]..' no longer uses the neutral boss phrase')
                T.eq(label:find('未收录中文名的NPC',1,true),nil,entry[3]..' no longer uses the neutral NPC phrase')
                T.eq(leak(label),nil,entry[3]..' shows no English or code: '..label)
                T.eq(show(fact(entry[1]),'enUS'):find(entry[3],1,true),nil,entry[3]..' English client keeps English')
            end
            T.eq(show(fact('Shadowfang Keep (instance:33) / Fel Steed / Shadow Charger'),'zhCN'):find('暗影军马',1,true)~=nil,true,'Shadow Charger keeps its name')
            local foreverQuests={[92401]='惊恐的求援',[92415]='记住我爱你',[92421]='圣光的正义',[92422]='拉斯玛尔之怒',
                [92457]='饥渴的奥术',[92458]='动乱之源',[93404]='腐朽与懊悔',[94968]='莫格之眼',[94972]='暮光宝典',
                [94981]='关键耗材',[94982]='莫格之眼',[94984]='暮光宝典',[94998]='奇珍异宝',[95189]='洛丹伦纹章',
                [95195]='血污徽章',[95204]='洛丹伦纹章',[95216]='新的瘟疫',[95250]='憎恶生物',[95483]='大酋长必须知情',
                [95646]='高地的恐魔',[95697]='口味的变迁',[95776]='唯一的好盐鳞……',[95789]='可疑的盐水先知',
                [95790]='可消化的研究',[95791]='盐水先知船长',[95924]='挖掘场的恐慌',[95925]='绘制前路',[96381]='一趟湿活',
                [96393]='旧铁炉堡入侵',[96394]='永不安息的亡者',[96395]='远古的宿怨',[96403]='重要的传家宝',
                [96984]='动乱之源',[3911]='最后的元素'}
            local questCount=0
            for id,title in pairs(foreverQuests) do
                local label=show(fact('quest:'..id..'',  'quest'),'zhCN')
                T.eq(label:find(title,1,true)~=nil,true,'quest '..id..' shows '..title..': '..label)
                T.eq(label:find('未收录中文名的任务',1,true),nil,'quest '..id..' is no placeholder')
                T.eq(leak(label),nil,'quest '..id..' shows no English or code: '..label)
                questCount=questCount+1
            end
            T.eq(questCount,34,'every verified Forever quest is covered')
            -- Quest 6201 has no Chinese page title anywhere; the maintainer supplied the name by hand (2026-12-24).
            local ashbringer=show(fact('quest:6201'),'zhCN')
            T.eq(ashbringer:find('灰烬使者的遗产',1,true)~=nil,true,'quest 6201 shows the maintainer-supplied name: '..ashbringer)
            T.eq(ashbringer:find('未收录中文名',1,true),nil,'quest 6201 is no placeholder')
            T.eq(ashbringer:find('6201',1,true),nil,'quest 6201 hides its number')
            T.eq(leak(ashbringer),nil,'quest 6201 shows no English or code: '..ashbringer)
            T.eq(show(fact('quest:6201'),'enUS'):find('The Legacy of the Ashbringer',1,true)~=nil,true,'English client keeps the English quest title')
            T.eq(show(fact('currency:3469'),'zhCN'):find('褪色',1,true)~=nil,true,'currency uses its client name')
            T.eq(show(fact('faction:21 / standing:6'),'zhCN'):find('藏宝海湾 / 尊敬',1,true)~=nil,true,'reputation name and standing')
            T.eq(show(fact('quest:1013'),'zhCN'):find('乌尔之书',1,true)~=nil,true,'quest title from the name facts')
            T.eq(show(fact('quest:1013'),'zhCN'):find('1013',1,true),nil,'quest hides its number')
            T.eq(show(function(s) return s.questId==1013 end,'zhCN'):find('The Book',1,true),nil,'quest hides the English title')
            T.eq(show(fact('Dire Maul East'),'zhCN'):find('厄运之槌 - 东',1,true)~=nil,true,'wing names come from the client')
            T.eq(show(fact('quest:1318'),'zhCN'):find('戈多克食人魔的事务',1,true)~=nil,true,'quest title read from Wowhead')
            T.eq(show(fact('quest:1318'),'zhCN'):find('1318',1,true),nil,'Wowhead-named quest hides its number')
            T.eq(show(fact('quest:3911'),'zhCN'):find('Last Element',1,true),nil,'English title is not shown')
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
            local steed=show(fact('Fel Steed / Shadow Charger'),'zhCN')
            T.eq(steed:find('地狱战马',1,true)~=nil,true,'Shadowfang Keep Fel Steed shows its Chinese name: '..steed)
            T.eq(steed:find('Fel Steed',1,true),nil,'Fel Steed is never shown in English in Chinese')
            T.eq(steed:find('影牙城堡',1,true)~=nil,true,'Fel Steed row keeps the instance name')
            local timewalkSteed=show(fact('instance:33 / Fel Steed / Shadow Charger'),'zhCN')
            T.eq(timewalkSteed:find('暗影军马',1,true)~=nil,true,'Timewalking Shadow Charger shows the verified Chinese name: '..timewalkSteed)
            T.eq(timewalkSteed:find('影牙城堡',1,true)~=nil and timewalkSteed:find('地狱战马',1,true)~=nil,true,'Timewalking Shadow Charger row keeps instance and mount names: '..timewalkSteed)
            T.eq(timewalkSteed:find('未收录中文名的首领',1,true),nil,'Timewalking Shadow Charger is no longer a placeholder')
            T.eq(leak(timewalkSteed),nil,'Timewalking Shadow Charger shows no English or code: '..timewalkSteed)
            T.eq(show(fact('instance:33 / Fel Steed / Shadow Charger'),'enUS'):find('Shadow Charger',1,true)~=nil,true,'English client keeps Shadow Charger')
            -- Timewalking world bosses: maintainer-supplied unified place name 「世界首领」 (2026-12-24).
            local worldBosses={
                {'WorldBosses4ll / Emeriss (npc:14889)','艾莫莉丝','Emeriss'},
                {'WorldBosses4ll / Lethon (npc:14888)','莱索恩','Lethon'},
                {'WorldBosses4ll / Taerar (npc:14890)','泰拉尔','Taerar'},
                {'WorldBosses4ll / Ysondre (npc:14887)','伊森德雷','Ysondre'},
                {'WorldBosses81 / Azuregos (npc:6109)','艾索雷苟斯','Azuregos'},
                {'WorldBosses81 / Lord Kazzak (npc:12397)','卡扎克','Lord Kazzak'},
                {'WorldBossesBC80 / Doom Lord Kazzak (npc:18728)','末日领主卡扎克','Doom Lord Kazzak'},
                {'WorldBossesBC80 / Doomwalker (npc:17711)','末日行者','Doomwalker'},
            }
            for _,entry in ipairs(worldBosses) do
                local label=show(fact(entry[1]),'zhCN')
                T.eq(label:find('世界首领 / '..entry[2],1,true)~=nil,true,'world boss row '..entry[3]..' shows the unified place and boss name: '..label)
                T.eq(label:find('未收录中文名',1,true),nil,entry[3]..' is no placeholder')
                T.eq(leak(label),nil,entry[3]..' shows no English or code: '..label)
                T.eq(show(fact(entry[1]),'enUS'):find(entry[3],1,true)~=nil,true,entry[3]..' English client keeps English')
            end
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

return function(T)
    local previous = BG
    BG = {BGNext={}}
    local Browse = dofile('Core/BGNext/WishlistBrowse.lua')
    local M = dofile('Core/BGNext/ItemLibrary.lua')
    local raids = {
        {id='A', difficulties={'N','H'}, bossLimit=1,
            loot={N={boss1={100,101},boss2={999},ExchangeItems={998}},H={boss1={100}}}},
        {id='B', difficulties={'N'}, bossLimit=1,loot={N={boss1={100,102}}}},
    }
    local info = function(id) return {name='Item '..id,equipLoc='INVTYPE_HEAD'} end
    local facts=M.collect({{id='miaoying',facts={
        {category='dungeon',detail='instance:389 / npc:11520',difficulty='N',items={14149}},
        {category='exchange',detail='token:123',tokenId=123,items={14149,14150}},
        {category='quest',detail='quest:5724',questId=5724,items={15452}},
    }}},info)
    local factById={};for _,row in ipairs(facts) do factById[row.itemId]=row end
    T.eq(#facts,3,'normalized source facts are browsable without bill registration')
    T.eq(#factById[14149].sources,2,'direct and exchange facts remain separate')
    T.eq(factById[14150].sources[1].category,'exchange','exchange is never a direct drop')
    T.eq(factById[15452].sources[1].questId,5724,'quest identity survives collection')
    local rows = M.collect(raids,info)
    T.eq(#rows,3,'catalog merges existing direct drops across raids')
    T.eq(rows[1].itemId,100)
    T.eq(#rows[1].sources,3,'shared equipment retains each source')
    T.eq(rows[1].sources[3].raidId,'B')
    T.eq(raids[1].loot.N.boss2[1],999,'catalog leaves source data unchanged')
    T.eq(BG.BGNext.WishlistBrowse,Browse)
    local extended = {{id='A',difficulties={'N'},bossLimit=1,loot={
        N={boss1={100},boss2={999},Quest={['Quest source']={110}}},
        ExchangeItems={[100]={111}},Currency={[112]={currencyID=12,count=3}},
        Team={Dungeon={Encounter={113}}},Faction={['72:4']={114}},
        Profession={Craft={115}},World={116},WorldBoss={Dragon={117}},Shop={{id=118,m=40}},
        Holiday={{name='Holiday',items={119}}},
    }}}
    local expanded=M.collect(extended,info)
    local byId={};for _,row in ipairs(expanded) do byId[row.itemId]=row end
    T.eq(#expanded,11,'catalog includes repository non-raid sources and token rewards')
    T.eq(byId[111].sources[1].category,'exchange','rewards are not direct drops')
    T.eq(byId[111].sources[1].tokenId,100)
    T.eq(byId[112].sources[1].currencyId,12)
    T.eq(byId[113].sources[1].category,'dungeon')
    T.eq(byId[114].sources[1].detail,'72:4')
    T.eq(byId[119].sources[1].category,'holiday','existing active-calendar rewards are distinct')
    T.eq(byId[999],nil,'miscellaneous is still excluded')
    local oldItem=C_Item
    C_Item={GetItemInfo=function(id)
        return 'Cached '..id,'item:'..id,4,200,80,'Armor','Plate',1,'INVTYPE_HEAD',0,0,4,4,2
    end}
    local metadata=M.readInfo(100)
    T.eq(metadata.itemLevel,200,'catalog reads official item level without character inspection')
    T.eq(metadata.bindType,2,'bind-on-equip uses the official binding field')
    C_Item=oldItem
    local visible, renders, tasks = true, {}, {}
    local cached = false
    local controller = M.newController({
        visible=function() return visible end,raids=function() return raids end,
        readInfo=function(id)
            if id==102 and not cached then return {} end
            return info(id)
        end,
        render=function(shown,total,page,pages) renders={shown=shown,total=total,page=page,pages=pages} end,
        schedule=function(callback)
            local timer={callback=callback,Cancel=function(self) self.cancelled=true end}
            tasks[#tasks+1]=timer;return timer
        end,
    })
    controller.pageSize=1
    controller:refresh()
    T.eq(renders.total,3);T.eq(renders.pages,3)
    controller:turnPage(20);T.eq(renders.page,3)
    controller:setFilter('raidId','A');T.eq(renders.page,1);T.eq(renders.total,2)
    controller:setFilter('difficulty','H');T.eq(renders.total,1)
    T.eq(#renders.shown[1].sources,1,'source labels obey both filters')
    controller:setFilter('raidId','B');T.eq(renders.total,2,'changing raid resets difficulty')
    controller:setFilter('group','HEAD');T.eq(renders.total,1)
    cached=true;controller:onItemInfo(102,true);controller:onItemInfo(102,true)
    T.eq(#tasks,1,'cache responses coalesce')
    tasks[1].callback();T.eq(renders.total,2,'uncached equipment becomes visible under its slot')
    controller:onItemInfo(102,true);T.eq(#tasks,1,'unrelated event is ignored')
    cached=false;controller:refresh();controller:onItemInfo(102,true)
    visible=false;controller:hide();tasks[2].callback()
    T.eq(tasks[2].cancelled,true);T.eq(#controller.rows,0,'hide clears transient catalog')
    local filtering=M.newController({visible=function() return true end,raids=function() return extended end,
        readInfo=function(id) return {name='Item '..id,equipLoc='INVTYPE_HEAD',
            itemLevel=id==100 and 200 or 100,bindType=id==100 and 2 or 1} end,
        matchesProfile=function(row) return row.itemId~=100 end,render=function() end})
    filtering:refresh();filtering:setFilter('category','currency')
    T.eq(#filtering.rows,1);T.eq(filtering.rows[1].itemId,112)
    local weapons=M.newController({visible=function() return true end,raids=function() return raids end,
        readInfo=function(id) return {name='Weapon '..id,
            equipLoc=id==100 and 'INVTYPE_2HWEAPON' or 'INVTYPE_WEAPON'} end,render=function() end})
    weapons:refresh();weapons:setFilter('group','TWOHAND')
    T.eq(#weapons.rows,1,'two-handed weapons have a separate catalog slot')
    weapons:setFilter('group','ONEHAND');T.eq(#weapons.rows,2,'one-handed weapons exclude two-handed ones')
    filtering:setFilter('category','dungeon');filtering:setFilter('detail','Dungeon / Encounter')
    T.eq(#filtering.rows,1,'subcategory combines with category')
    filtering:setFilter('category',nil);T.eq(filtering.detail,nil,'category resets subcategory')
    filtering:setFilter('minLevel','200');T.eq(#filtering.rows,1,'minimum is inclusive')
    T.eq(filtering:setFilter('minLevel','-1'),false,'invalid level rejected')
    T.eq(filtering.minLevel,200)
    filtering:setFilter('boeOnly',true);T.eq(#filtering.rows,1)
    filtering:setFilter('profileOnly',true);T.eq(#filtering.rows,0,'profile toggle uses the read-only evaluator')
    filtering:setFilter('profileOnly',false);filtering:setFilter('minLevel','')
    filtering:setFilter('boeOnly',false);T.eq(#filtering.rows,11,'reset restores every original source')
    BG = previous
end

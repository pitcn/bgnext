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
    local rows = M.collect(raids,info)
    T.eq(#rows,3,'catalog merges existing direct drops across raids')
    T.eq(rows[1].itemId,100)
    T.eq(#rows[1].sources,3,'shared equipment retains each source')
    T.eq(rows[1].sources[3].raidId,'B')
    T.eq(raids[1].loot.N.boss2[1],999,'catalog leaves source data unchanged')
    T.eq(BG.BGNext.WishlistBrowse,Browse)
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
    BG = previous
end

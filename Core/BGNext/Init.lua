BG = BG or {}
BG.BGNext = BG.BGNext or {}
BG.BGNext.schemaVersion = 1

-- BGNext-owned UI strings extend the loaded locale without editing upstream
-- locale files. All non-Chinese clients use English.
local _, localeNS = ...
if localeNS and localeNS.L then
    local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
    local strings = {
        ["单手武器"] = { "单手武器", "單手武器", "One-handed weapons" },
        ["双手武器"] = { "双手武器", "雙手武器", "Two-handed weapons" },
        ["官方客户端配方"] = { "官方客户端配方", "官方用戶端配方", "Official client recipes" },
        ["喵影来源记录"] = { "喵影来源记录", "喵影來源記錄", "Miaoying source records" },
        ["PVP / 军衔"] = { "PVP / 军衔", "PVP / 軍階", "PvP / ranks" },
        ["全部来源资料表"] = { "全部来源资料表", "全部來源資料表", "All source tables" },
        ["全部来源类型"] = { "全部来源类型", "全部來源類型", "All source types" },
        ["全部子分类"] = { "全部子分类", "全部子分類", "All subcategories" },
        ["来源类型"] = { "来源类型", "來源類型", "Source type" },
        ["来源资料表"] = { "来源资料表", "來源資料表", "Source table" },
        ["来源子分类"] = { "来源子分类", "來源子分類", "Source subcategory" },
        ["团本掉落"] = { "团本掉落", "團本掉落", "Raid loot" },
        ["世界首领"] = { "世界首领", "世界首領", "World bosses" },
        ["五人本"] = { "五人本", "五人副本", "Dungeons" },
        ["任务奖励"] = { "任务奖励", "任務獎勵", "Quest rewards" },
        ["货币兑换"] = { "货币兑换", "貨幣兌換", "Currency rewards" },
        ["声望奖励"] = { "声望奖励", "聲望獎勵", "Reputation rewards" },
        ["专业制作"] = { "专业制作", "專業製作", "Crafting" },
        ["物品兑换"] = { "物品兑换", "物品兌換", "Item exchanges" },
        ["商人出售"] = { "商人出售", "商人出售", "Vendors" },
        ["节日奖励"] = { "节日奖励", "節日獎勵", "Holiday rewards" },
        ["关联奖励（非直接掉落）"] = { "关联奖励（非直接掉落）", "關聯獎勵（非直接掉落）", "Related rewards (not drops)" },
        ["仅显示有来源记录的物品；客户端配方不保证当前可获取，未缓存物品在待分类。"] = {
            "仅显示有来源记录的物品；客户端配方不保证当前可获取，未缓存物品在待分类。",
            "僅顯示有來源記錄的物品；用戶端配方不保證目前可取得，未快取物品在待分類。",
            "Only documented sources are listed. Client recipes may be unavailable. Uncached items are unclassified." },
        ["最低装等（含）"] = { "最低装等（含）", "最低裝等（含）", "Minimum item level (inclusive)" },
        ["仅装绑：开"] = { "仅装绑：开", "僅裝綁：開", "Bind on equip: On" },
        ["仅装绑：关"] = { "仅装绑：关", "僅裝綁：關", "Bind on equip: Off" },
        ["当前职业方案：开"] = { "当前职业方案：开", "目前職業方案：開", "Active class filter: On" },
        ["当前职业方案：关"] = { "当前职业方案：关", "目前職業方案：關", "Active class filter: Off" },
        ["重置目录筛选"] = { "重置目录筛选", "重設目錄篩選", "Reset catalog filters" },
        ["请先在装备过滤器中启用方案。"] = { "请先在装备过滤器中启用方案。", "請先在裝備過濾器中啟用方案。", "Enable a profile in Equipment Filters first." },
        ["货币 ID %s"] = { "货币 ID %s", "貨幣 ID %s", "Currency ID %s" },
        ["声望 ID / 等级 %s"] = { "声望 ID / 等级 %s", "聲望 ID / 等級 %s", "Faction ID / rank %s" },
        ["兑换物 %s"] = { "兑换物 %s", "兌換物 %s", "Token %s" },
        ["数量 %d"] = { "数量 %d", "數量 %d", "Quantity %d" },
        ["另需物品 %s × %d"] = { "另需物品 %s × %d", "另需物品 %s × %d", "Also requires %s x %d" },
        ["配方技能 %s（获取条件待核）"] = { "配方技能 %s（获取条件待核）", "配方技能 %s（取得條件待核）", "Recipe spell %s (acquisition unverified)" },
        ["未收录中文名的物品"] = { "未收录中文名的物品", "未收錄中文名的物品", "Item (no official Chinese name)" },
        ["未收录中文名的法术"] = { "未收录中文名的法术", "未收錄中文名的法術", "Spell (no official Chinese name)" },
        ["装备目录"] = { "装备目录", "裝備目錄", "Equipment catalog" },
        ["所有已收录副本"] = { "所有已收录副本", "所有已收錄副本", "All catalogued raids" },
        ["所有难度"] = { "所有难度", "所有難度", "All difficulties" },
        ["副本来源"] = { "副本来源", "副本來源", "Raid source" },
        ["掉落难度"] = { "掉落难度", "掉落難度", "Drop difficulty" },
        ["普通掉落"] = { "普通掉落", "普通掉落", "Normal drops" },
        ["英雄掉落"] = { "英雄掉落", "英雄掉落", "Heroic drops" },
        ["史诗掉落"] = { "史诗掉落", "史詩掉落", "Mythic drops" },
        ["装备部位"] = { "装备部位", "裝備部位", "Equipment slot" },
        ["仅浏览已收录的首领直接掉落；未缓存物品显示在待分类。"] = { "仅浏览已收录的首领直接掉落；未缓存物品显示在待分类。", "僅瀏覽已收錄的首領直接掉落；未快取物品顯示在待分類。", "Browse catalogued boss drops. Uncached items appear under Unclassified." },
        ["此筛选范围暂无已收录装备。"] = { "此筛选范围暂无已收录装备。", "此篩選範圍暫無已收錄裝備。", "No catalogued equipment matches these filters." },
        ["批量改价"] = { "批量改价", "批次改價", "Batch prices" },
        ["无法预览：请检查价格、筛选范围或方案容量。"] = { "无法预览：请检查价格、筛选范围或方案容量。", "無法預覽：請檢查價格、篩選範圍或方案容量。", "Cannot preview: check the price, filtered items or preset capacity." },
        ["预览已失效，请重新操作。"] = { "预览已失效，请重新操作。", "預覽已失效，請重新操作。", "The preview has expired. Please try again." },
        ["将修改 %d 件装备的预设价："] = { "将修改 %d 件装备的预设价：", "將修改 %d 件裝備的預設價：", "Preset prices will change for %d items:" },
        ["将修改 %d 件装备，跳过 %d 件已单独设过价的装备。"] = { "将修改 %d 件装备，跳过 %d 件已单独设过价的装备。", "將修改 %d 件裝備，跳過 %d 件已單獨設過價的裝備。", "Change %d items; skip %d items with individual prices." },
        ["跳过：%s [%d]，已单独设价，保留 %s G"] = { "跳过：%s [%d]，已单独设价，保留 %s G", "跳過：%s [%d]，已單獨設價，保留 %s G", "Skip: %s [%d], individual price kept at %s G" },
        ["修改：%s [%d]，%s G → %s G"] = { "修改：%s [%d]，%s G → %s G", "修改：%s [%d]，%s G → %s G", "Change: %s [%d], %s G → %s G" },
        ["没有可修改的装备：这些装备都已单独设过价，已全部跳过。"] = { "没有可修改的装备：这些装备都已单独设过价，已全部跳过。", "沒有可修改的裝備：這些裝備都已單獨設過價，已全部跳過。", "No items to change: all items already have individual prices and were skipped." },
        ["另有 %d 件装备未显示。"] = { "另有 %d 件装备未显示。", "另有 %d 件裝備未顯示。", "%d more items are not shown." },
        ["待输入"] = { "待输入", "待輸入", "Enter a price" },
        ["%s ×%d，起拍价：%s"] = { "%s ×%d，起拍价：%s", "%s ×%d，起拍價：%s", "%s ×%d, starting price: %s" },
    }
    local index = locale == "zhCN" and 1 or locale == "zhTW" and 2 or 3
    for key, values in pairs(strings) do localeNS.L[key] = values[index] end
end

-- A hidden EditBox can keep keyboard focus after its parent window closes.
-- Keep the release primitive tiny and frame-only so UI modules can share the
-- same safe lifecycle cleanup without changing bindings, persistence or input.
function BG.BGNext.releaseEditFocus(...)
    for index = 1, select("#", ...) do
        local edit = select(index, ...)
        local kind = type(edit)
        if (kind == "table" or kind == "userdata") and type(edit.ClearFocus) == "function" then
            edit:ClearFocus()
        end
    end
end

return BG.BGNext

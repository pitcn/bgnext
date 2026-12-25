BG = BG or {}
BG.BGNext = BG.BGNext or {}
BG.BGNext.schemaVersion = 1

-- BGNext-owned UI strings extend the loaded locale without editing upstream
-- locale files. All non-Chinese clients use English.
local _, localeNS = ...
if localeNS and localeNS.L then
    local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
    local strings = {
        ["团本掉落"] = { "团本掉落", "團本掉落", "Raid loot" },
        ["世界首领"] = { "世界首领", "世界首領", "World bosses" },
        ["任务奖励"] = { "任务奖励", "任務獎勵", "Quest rewards" },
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

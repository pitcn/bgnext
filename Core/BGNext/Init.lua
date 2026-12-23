BG = BG or {}
BG.BGNext = BG.BGNext or {}
BG.BGNext.schemaVersion = 1

-- BGNext-owned UI strings extend the loaded locale without editing upstream
-- locale files. All non-Chinese clients use English.
local _, localeNS = ...
if localeNS and localeNS.L then
    local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
    local strings = {
        ["批量改价"] = { "批量改价", "批次改價", "Batch prices" },
        ["无法预览：请检查价格、筛选范围或方案容量。"] = { "无法预览：请检查价格、筛选范围或方案容量。", "無法預覽：請檢查價格、篩選範圍或方案容量。", "Cannot preview: check the price, filtered items or preset capacity." },
        ["预览已失效，请重新操作。"] = { "预览已失效，请重新操作。", "預覽已失效，請重新操作。", "The preview has expired. Please try again." },
        ["将修改 %d 件装备的预设价："] = { "将修改 %d 件装备的预设价：", "將修改 %d 件裝備的預設價：", "Preset prices will change for %d items:" },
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

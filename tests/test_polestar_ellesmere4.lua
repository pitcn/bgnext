return function(test)
    -- Round 4 audit: preview-only skin hooks for text that still looked classic.
    local function read(path)
        local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
    end
    local function count(s, needle)
        local n, from = 0, 1
        while true do
            local a, b = s:find(needle, from, true)
            if not a then return n end
            n, from = n + 1, b + 1
        end
    end
    local price = read("Core/BGNext/AuctionPriceUI.lua")
    local wish = read("Core/BGNext/WishlistUI.lua")
    local leader = read("Core/BGNext/LeaderToolsUI.lua")
    local own = read("Core/BGNext/OwnCharactersUI.lua")
    local settle = read("Core/BGNext/CurrentSettlementUI.lua")

    -- Export and import panels: labels, summary and the multi-line boxes lose the gold-white outline.
    test.eq(count(price, 'Style.applyInk(scopeLabel, { role = "table", color = "textDim", plain = true })'), 1, "export scope label joins the ladder")
    test.eq(count(price, 'Style.applyInk(modeLabel, { role = "table", color = "textDim", plain = true })'), 1, "import mode label joins the ladder")
    test.eq(count(price, 'Style.applyInk(panel.summary, { role = "table", color = "danger", plain = true })'), 1, "import error summary uses the danger token")
    test.eq(count(price, 'Style.applyInk(panel.summary, { role = "table", color = "success", plain = true })'), 1, "import summary uses the success token")
    test.eq(count(price, 'Style.applyInk(edit, { role = "body", color = "text", plain = true })'), 2, "both multi-line text boxes are plain body text")
    test.eq(count(wish, 'if Style and Style.applyInk then Style.applyInk(edit, { role = "body", color = "text", plain = true }) end'), 1, "wishlist import box is plain body text")

    -- Leader tools status line uses state tokens instead of neon green and red.
    test.eq(count(leader, 'Style.applyInk(panel.status, { role = "caption", color = bad and "danger" or "success", plain = true })'), 1, "leader status uses state tokens")

    -- Legacy history cleanup page: warning note and state line use state tokens.
    local legacy = read("Core/BGNext/LegacyHistoryCleanup.lua")
    test.eq(count(legacy, "ink(note, \"warning\")"), 1, "cleanup warning note uses the warning token")
    test.eq(count(legacy, "ink(status, \"success\")") + count(legacy, "ink(status, \"warning\")"), 2, "cleanup state line uses state tokens")

    -- Tooltips: detail lines follow the shared tooltip vocabulary in preview, classic keeps the original call.
    test.eq(count(own, "previewTipLine("), 10, "role overview tooltips use the shared body line (definition plus nine call sites)")
    test.eq(count(settle, 'tipLine("body", self.fullReason or "", true, 1, 0.82, 0)'), 1, "checklist reason tooltip uses the body line")
    test.eq(count(settle, 'tipLine("body", line, true, 1, 1, 1)'), 1, "item tooltip lines use the body line")
end
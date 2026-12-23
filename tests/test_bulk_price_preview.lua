return function(test)
    BG = { BGNext = {} }
    local S = dofile("Core/BGNext/AuctionPriceStore.lua")
    local root = {}
    local raid = S.ensureLeaderRaid(root, "vanilla", "MC", 100)
    local id = raid.activePresetId
    S.setLeaderItemPrice(root, "vanilla", "MC", id, 1, 25)
    local preview = S.previewLeaderBatch(root, "vanilla", "MC", id, {1, 2, 1}, 50)
    test.eq(#preview.items, 2, "preview deduplicates filtered items")
    test.eq(S.resolveLeaderPrice(root, "vanilla", "MC", 1), 25, "preview writes nothing")
    test.eq(preview.items[1].before, 25, "preview includes previous override")
    test.eq(preview.items[2].before, 100, "preview includes inherited price")
    test.eq(S.commitLeaderBatch(root, preview), true, "confirmed batch applies")
    test.eq(S.resolveLeaderPrice(root, "vanilla", "MC", 2), 50, "confirmed filtered item changes")
    test.eq(raid.presets[id].basePrice, 100, "base price stays unchanged")
    local stale = S.previewLeaderBatch(root, "vanilla", "MC", id, {1, 3}, 75)
    S.setLeaderItemPrice(root, "vanilla", "MC", id, 1, 60)
    test.eq(S.commitLeaderBatch(root, stale), false, "stale preview rejected atomically")
    test.eq(raid.presets[id].itemPrices[3], nil, "rejection writes no partial batch")
    test.eq(S.previewLeaderBatch(root, "vanilla", "MC", id, {}, 50), nil, "empty scope rejected")
    test.eq(S.previewLeaderBatch(root, "vanilla", "MC", id, {1}, -1), nil, "invalid price rejected")
    local many = {}
    for i = 1, S.MAX_ITEMS do many[i] = i end
    local full = S.previewLeaderBatch(root, "vanilla", "MC", id, many, 10)
    test.eq(S.commitLeaderBatch(root, full), true, "capacity batch succeeds")
    test.eq(S.previewLeaderBatch(root, "vanilla", "MC", id, {9999}, 20), nil, "capacity overflow rejected")
end

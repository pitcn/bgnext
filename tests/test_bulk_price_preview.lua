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
    test.eq(S.resolveLeaderPrice(root, "vanilla", "MC", 1), 25, "batch preserves existing single-item price")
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
    local skipped = assert(S.previewLeaderBatch(root, "vanilla", "MC", id, {1, 2}, 90))
    test.eq(skipped.changeCount, 0, "all custom prices have no changes")
    test.eq(skipped.skipCount, 2, "all custom prices are visibly skipped")
    test.eq(S.commitLeaderBatch(root, skipped), true, "all-skipped batch is a successful no-op")
    test.eq(raid.presets[id].itemPrices[2], 50, "all-skipped confirm preserves prices")

    local same = {}
    local sameRaid = S.ensureLeaderRaid(same, "vanilla", "MC", 100)
    S.setLeaderItemPrice(same, "vanilla", "MC", "p1", 1, 100)
    S.setLeaderItemPrice(same, "vanilla", "MC", "p1", 2, 0)
    local mixed = assert(S.previewLeaderBatch(same, "vanilla", "MC", "p1", {1, 2, 3}, 75))
    test.eq(mixed.changeCount, 1, "only inherited price is writable")
    test.eq(mixed.skipCount, 2, "equal-to-base and zero custom prices are protected")
    test.eq(mixed.items[1].skip, true, "equal-to-base override marked skipped")
    local writes, setPrice = {}, S.setLeaderItemPrice
    S.setLeaderItemPrice = function(r, family, raidId, presetId, itemId, money)
        writes[#writes + 1] = itemId
        return setPrice(r, family, raidId, presetId, itemId, money)
    end
    test.eq(S.commitLeaderBatch(same, mixed), true, "mixed confirmation succeeds")
    S.setLeaderItemPrice = setPrice
    test.eq(#writes, 1, "skipped entries never enter the write path")
    test.eq(writes[1], 3, "only inherited item is written")
    test.eq(sameRaid.presets.p1.itemPrices[1], 100, "explicit base-price override survives")
    test.eq(sameRaid.presets.p1.itemPrices[2], 0, "explicit zero survives")
    test.eq(sameRaid.presets.p1.itemPrices[3], 75, "inherited item receives batch price")

    local changed = assert(S.previewLeaderBatch(same, "vanilla", "MC", "p1", {4, 5}, 90))
    S.setLeaderItemPrice(same, "vanilla", "MC", "p1", 4, 100)
    test.eq(S.commitLeaderBatch(same, changed), false, "new equal-to-base override invalidates preview")
    test.eq(sameRaid.presets.p1.itemPrices[5], nil, "stale preview writes nothing")
    local switched = assert(S.previewLeaderBatch(same, "vanilla", "MC", "p1", {5}, 90))
    local other = S.createPreset(same, "vanilla", "MC", "Other", 20)
    S.selectPreset(same, "vanilla", "MC", other)
    test.eq(S.commitLeaderBatch(same, switched), false, "scheme switch rejects writes")
    test.eq(sameRaid.presets.p1.itemPrices[5], nil, "old scheme stays untouched")
end

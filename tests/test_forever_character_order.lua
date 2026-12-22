return function(T)
    BG = { BGNext = {} }
    local model = dofile("Core/BGNext/OwnCharacters.lua")
    local settings = dofile("Core/BGNext/RoleOverviewSettings.lua")
    local root = {}
    for _, name in ipairs({ "Alpha One", "Beta Two" }) do
        model.upsert(root, "forever", { realmId = 1, player = name })
    end
    local rows = settings.characterOrderRows(root, "forever", model)
    T.eq(#rows, 2, "Forever settings exposes both characters")
    T.eq(rows[1].canMoveDown, true, "first row can move down")
    T.eq(rows[2].canMoveUp, true, "second row can move up")
    T.eq(model.moveCharacter(root, "forever", 1, rows[2].player, -1), true, "settings move succeeds")
    T.eq(settings.characterOrderRows(root, "forever", model)[1].player, rows[2].player, "settings reflects move")
    T.eq(model.customCharacterOrder(root, "forever")[1].player, rows[2].player, "view receives saved rank")
    T.eq(model.resetCharacterOrder(root, "forever"), true, "reset clears only ranks")
    T.eq(#model.list(root, "forever"), 2, "reset preserves snapshots")
    T.eq(#model.listOrdered(root, "wrath"), 0, "unverified family stays closed")
end

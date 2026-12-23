return function(test)
    local globals = {}
    for key, value in pairs(_G) do globals[key] = value end
    local ok, err = pcall(function()
    BG = { BGNext = {}, IsForever = true }
    local View = dofile("Core/BGNext/OwnCharactersView.lua")
    local Settings = dofile("Core/BGNext/RoleOverviewSettings.lua")
    local root = {}
    test.eq(Settings.raidMaxLevelOnly(root), true, "Forever raid section defaults to max level")
    test.eq(Settings.explicitMaxLevelOnly(root), false, "unset whole-row preference keeps resources")
    local input = { family = "forever", currentRealmId = 1, now = 0, maxLevel = 60,
        catalog = { status = "pending-in-game-verification", raidColumns = {},
            resourceColumns = { { id = "money", source = { kind = "money" }, total = true, defaultVisible = true } } },
        snapshots = { { player = "Main", realmId = 1, level = 60, money = 10000 },
            { player = "Alt", realmId = 1, level = 59, money = 20000 } } }
    local function project()
        input.maxLevelOnly = Settings.explicitMaxLevelOnly(root)
        input.raidMaxLevelOnly = Settings.raidMaxLevelOnly(root)
        return View.project(input)
    end
    local view = project()
    test.eq(#view.raid.rows, 1, "low-level row absent from raid")
    test.eq(#view.resource.rows, 2, "low-level resources retained")
    test.eq(view.raid.characterCount, 1, "raid header counts its own rows")
    test.eq(view.resource.characterCount, 2, "resource header counts its own rows")
    test.eq(view.resource.totals.money, 30000, "resource totals include leveling money")
    local UI = dofile("Core/BGNext/OwnCharactersUI.lua")
    local layout = UI.layout(view)
    test.eq(#layout.sections[1].rows, 1, "raid layout uses filtered count")
    test.eq(#layout.sections[2].rows, 2, "resource layout keeps independent count")
    Settings.setRaidMaxLevelOnly(root, false)
    test.eq(#project().raid.rows, 2, "new switch restores alt raid progress")
    root.settings.roleOverviewMaxLevelOnly = true
    test.eq(#project().resource.rows, 1, "explicit old whole-row choice is honored")
    root.settings.roleOverviewMaxLevelOnly = false
    input.snapshots[2].level = 60
    Settings.setRaidMaxLevelOnly(root, true)
    test.eq(#project().raid.rows, 2, "alt reappears when latest snapshot reaches cap")
    test.eq(input.snapshots[2].money, 20000, "filter never mutates snapshot")
    input.snapshots[1].level, input.snapshots[2].level = 50, 50
    test.eq(project().raid.isEmpty, true, "raid has independent empty state")
    test.eq(project().resource.isEmpty, false, "resources are not empty")
    end)
    for key in pairs(_G) do if globals[key] == nil then _G[key] = nil end end
    for key, value in pairs(globals) do _G[key] = value end
    if not ok then error(err) end
end

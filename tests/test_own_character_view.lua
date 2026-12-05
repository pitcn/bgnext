return function(test)
    BG = { BGNext = {} }
    dofile("Core/BGNext/OwnCharactersAdapters.lua")
    local Catalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")
    local View = dofile("Core/BGNext/OwnCharactersView.lua")
    local Settings = dofile("Core/BGNext/RoleOverviewSettings.lua")

    local function snapshot(overrides)
        local base = {
            realmId = 123, realmName = "时光II", player = "Piti",
            class = "HUNTER", level = 80, itemLevel = 230.75,
            money = 12340000, updatedAt = 1000,
            raidStates = {}, currencies = {}, items = {}, equipment = {}, professions = {},
        }
        for key, value in pairs(overrides or {}) do base[key] = value end
        return base
    end

    local function input(overrides)
        local base = {
            family = "titan",
            catalog = Catalog.forFamily("titan"),
            snapshots = { snapshot() },
            currentRealmId = 123,
            showAllRealms = false,
            now = 1000,
            visibility = {},
        }
        for key, value in pairs(overrides or {}) do base[key] = value end
        return base
    end

    local orderRows = Settings.characterOrderRows({}, "titan", {
        listOrdered = function()
            return {
                { realmId = 123, realmName = "时光II", player = "Piti" },
                { realmId = 456, realmName = "时光III", player = "Piti" },
                { realmId = 789, realmName = "时光IV", player = "Alt" },
            }
        end,
    })
    test.eq(orderRows[1].label, "时光II-Piti", "same-name order row includes realm label")
    test.eq(orderRows[3].label, "Alt", "unique order row remains compact")
    test.eq(orderRows[1].canMoveUp, false, "first order row cannot move up")
    test.eq(orderRows[1].canMoveDown, true, "first order row can move down")
    test.eq(orderRows[3].canMoveDown, false, "last order row cannot move down")
    local settingsSource = assert(io.open("Core/BGNext/RoleOverviewSettings.lua", "r")):read("*a")
    test.eq(string.find(settingsSource, "角色顺序", 1, true) ~= nil, true, "settings has order heading")
    test.eq(string.find(settingsSource, "Model.moveCharacter", 1, true) ~= nil, true, "settings moves through model")
    test.eq(string.find(settingsSource, "Model.resetCharacterOrder", 1, true) ~= nil, true, "settings resets through model")
    test.eq(string.find(settingsSource, "RegisterForDrag", 1, true), nil, "settings registers no drag behavior")
    test.eq(string.find(settingsSource, "只看满级角色", 1, true) ~= nil, true,
        "settings exposes the max-level-only display switch")
    test.eq(string.find(settingsSource, "M.setMaxLevelOnly(root", 1, true) ~= nil, true,
        "the display switch writes only through the validated setting helper")
    local layout = Settings.characterOrderLayout(3, -100)
    test.eq(layout.lowerY < layout.restoreY, true, "dynamic order layout leaves space below restore")
    test.eq(layout.height > 0, true, "dynamic order layout grows panel height")

    -- Two sections with the approved titles and hints.
    local view = View.project(input())
    test.eq(view.raid.title, "< 角色团本完成总览 >", "raid section title")
    test.eq(view.resource.title, "< 角色货币总览 >", "resource section title")
    test.eq(view.raid.hint, "（团本重置时间：", "raid uses the original reset prefix")
    test.eq(view.resource.hint, "（鼠标中键固定显示，长按SHIFT显示全服务器角色）",
        "resource uses the original interaction hint")
    test.eq(type(view.raid.hint), "string", "raid hint is a string")
    test.eq(type(view.resource.hint), "string", "resource hint is a string")
    test.eq(type(view.width), "number", "width is computed")
    test.eq(type(view.height), "number", "height is computed")
    test.eq(view.width > 0, true, "width is positive")
    test.eq(view.height > 0, true, "height is positive")

    -- Characters are rows and catalog descriptors are columns, in both sections.
    test.eq(#view.raid.rows, 1, "one character is one raid row")
    test.eq(#view.resource.rows, 1, "one character is one resource row")
    test.eq(view.raid.rows[1].player, "Piti", "row is keyed by character")
    test.eq(#view.raid.columns, 11, "Titan defaults include the independent P6 raid and the three P7 raids")
    test.eq(view.raid.columns[1].id, "KZtitan", "P7 appears before older default raids")
    test.eq(view.raid.columns[4].id, "ULDtitan", "P6 follows the P7 columns")
    test.eq(#view.raid.rows[1].cells, #view.raid.columns, "each row has one cell per column")
    test.eq(view.raid.rows[1].cells[1].columnId, "KZtitan", "cells follow column order")

    -- The first column header carries the visible character count.
    test.eq(type(view.raid.nameHeader), "string", "raid name header exists")
    test.eq(view.raid.characterCount, 1, "raid header counts visible characters")
    test.eq(view.resource.characterCount, 1, "resource header counts visible characters")
    test.eq(view.raid.nameHeader, "1个角色（装等）", "raid name header matches the original")
    test.eq(view.resource.nameHeader, "1个角色（等级）", "resource name header matches the original")
    test.eq(view.raid.columns[1].color, "00BFFF", "Titan raid headers keep the original blue")
    local resourceById = {}
    for _, column in ipairs(view.resource.columns) do resourceById[column.id] = column end
    test.eq(resourceById.mainProfession.color, "ADFF2F", "profession header keeps the original green")
    test.eq(resourceById.weapons.color, "C084FC", "weapon header keeps the original purple")
    test.eq(resourceById.legendaryItems.color, "ff8000", "legendary header keeps the original orange")
    test.eq(resourceById.upgradeItems.width >= View.metrics.columnWidths.narrow, true,
        "an empty upgrade-item column still fits its complete heading")
    test.eq(resourceById.money.color, "FFD700", "gold header keeps the original gold")

    local professionView = View.project(input({
        snapshots = { snapshot({
            professions = {
                [1] = { name = "锻造", skill = 441, icon = 136241 },
                [2] = { name = "工程", skill = 450, icon = 136243 },
            },
        }) },
    }))
    local professionCell
    for _, cell in ipairs(professionView.resource.rows[1].cells) do
        if cell.columnId == "mainProfession" then professionCell = cell break end
    end
    test.eq(professionCell.state, "professions", "main profession is an icon summary")
    test.eq(#professionCell.entries, 2, "both main professions are retained")
    test.eq(professionCell.entries[1].skill, 441, "profession summary retains the skill value")
    test.eq(professionCell.entries[1].icon, 136241, "profession summary retains the icon")

    -- Completion, progress and unknown states.
    local states = View.project(input({
        visibility = { raid = { SSCtitan = true, TKtitan = true } },
        snapshots = { snapshot({
            raidStates = {
                MCtitan = { completed = true, resetsAt = 9000 },
                SSCtitan = { progress = 3, total = 6, resetsAt = 9000 },
                NAXXtitan = { completed = true, resetsAt = 500 },
            },
        }) },
    }))
    local byId = {}
    for _, cell in ipairs(states.raid.rows[1].cells) do byId[cell.columnId] = cell end
    test.eq(byId.MCtitan.state, "complete", "completed raid is marked complete")
    test.eq(byId.SSCtitan.state, "progress", "partial raid shows progress")
    test.eq(byId.SSCtitan.text, "3/6", "progress text is progress over total")
    test.eq(byId.NAXXtitan.state, "empty", "raid state past its reset renders blank")
    test.eq(byId.NAXXtitan.text, "", "expired raid has no text")
    test.eq(byId.TOCtitan.state, "empty", "unvisited raid renders blank")

    test.eq(byId.TKtitan.state, "empty", "TK remains independent from SSC")

    -- A raid state carrying a difficulty letter surfaces that letter on its cell.
    local difficultyView = View.project(input({
        family = "retail",
        catalog = Catalog.forFamily("retail"),
        snapshots = { snapshot({
            raidStates = { DR = { completed = true, resetsAt = 9000, difficultyLabel = "M" } },
        }) },
        visibility = { raid = { DR = true } },
    }))
    local retailCells = {}
    for _, cell in ipairs(difficultyView.raid.rows[1].cells) do retailCells[cell.columnId] = cell end
    test.eq(retailCells.DR.state, "complete", "a labelled retail raid is still complete")
    test.eq(retailCells.DR.difficultyLabel, "M", "the raid cell carries its difficulty letter")

    -- A retail raid cell carries its per-difficulty breakdown so the hover
    -- surface can list every difficulty; the representative difficulty still
    -- drives the cell body.
    local breakdownView = View.project(input({
        family = "retail",
        catalog = Catalog.forFamily("retail"),
        snapshots = { snapshot({
            raidStates = {
                DR = {
                    completed = true, resetsAt = 9000, difficultyLabel = "M",
                    difficulties = {
                        { difficulty = 14, difficultyLabel = "N", completedParts = 6, totalParts = 6, resetsAt = 9000 },
                        { difficulty = 16, difficultyLabel = "M", completedParts = 6, totalParts = 6, resetsAt = 9000 },
                    },
                },
            },
        }) },
        visibility = { raid = { DR = true } },
    }))
    local breakdownCells = {}
    for _, cell in ipairs(breakdownView.raid.rows[1].cells) do breakdownCells[cell.columnId] = cell end
    test.eq(type(breakdownCells.DR.difficulties), "table", "the raid cell surfaces its difficulties")
    test.eq(#breakdownCells.DR.difficulties, 2, "both difficulties reach the cell")
    test.eq(breakdownCells.DR.difficultyLabel, "M", "the representative difficulty still drives the cell")
    test.eq(breakdownCells.DR.encounters, nil, "no per-boss list is fabricated from a kill count")

    -- A degraded retail difficulty (no reliable per-boss list, so no killed
    -- count) keeps its reliable boss total but renders an unknown numerator,
    -- never a fabricated 0/N or the farthest-reached encounter index.
    local degradedView = View.project(input({
        family = "retail",
        catalog = Catalog.forFamily("retail"),
        snapshots = { snapshot({
            raidStates = {
                DR = {
                    difficultyLabel = "M", resetsAt = 9000,
                    difficulties = {
                        { difficulty = 16, difficultyLabel = "M", totalParts = 3, resetsAt = 9000 },
                    },
                },
            },
        }) },
        visibility = { raid = { DR = true } },
    }))
    local degradedCells = {}
    for _, cell in ipairs(degradedView.raid.rows[1].cells) do degradedCells[cell.columnId] = cell end
    test.eq(degradedCells.DR.state, "progress", "a degraded difficulty still renders as a row")
    test.eq(degradedCells.DR.text, "未知/3", "the degraded killed count renders as unknown, never 0/3")
    test.eq(degradedCells.DR.total, 3, "the degraded cell keeps its reliable boss total")
    test.eq(degradedCells.DR.progress, nil, "the degraded cell carries no fabricated progress")
    test.eq(degradedCells.DR.difficultyLabel, "M", "the degraded cell keeps its difficulty label")

    -- Per-difficulty independent expiry: an expired difficulty is dropped at
    -- projection time while a still-active one keeps rendering, so one reset
    -- never hides another difficulty's live progress.
    local independentExpiry = View.project(input({
        family = "retail",
        catalog = Catalog.forFamily("retail"),
        snapshots = { snapshot({
            raidStates = {
                DR = {
                    difficultyLabel = "M", resetsAt = 9000,
                    difficulties = {
                        { difficulty = 14, difficultyLabel = "N", completedParts = 6, totalParts = 6, resetsAt = 500 },
                        { difficulty = 16, difficultyLabel = "M", completedParts = 3, totalParts = 6, resetsAt = 9000 },
                    },
                },
            },
        }) },
        visibility = { raid = { DR = true } },
    }))
    local expiryCells = {}
    for _, cell in ipairs(independentExpiry.raid.rows[1].cells) do expiryCells[cell.columnId] = cell end
    test.eq(#expiryCells.DR.difficulties, 1, "the expired difficulty is dropped at projection")
    test.eq(expiryCells.DR.difficulties[1].difficultyLabel, "M", "only the active difficulty survives")
    test.eq(expiryCells.DR.difficultyLabel, "M", "the cell body follows the active difficulty")
    test.eq(expiryCells.DR.text, "3/6", "the active difficulty's progress drives the cell body")
    test.eq(expiryCells.DR.resetsAt, 9000, "the cell countdown follows the active difficulty")

    -- An expired cell keeps no hover detail: body and every difficulty line are
    -- gone past reset, so previous-week progress is never exposed.
    local expiredBreakdown = View.project(input({
        family = "retail",
        catalog = Catalog.forFamily("retail"),
        snapshots = { snapshot({
            raidStates = {
                DR = {
                    completed = true, resetsAt = 500, difficultyLabel = "M",
                    difficulties = {
                        { difficulty = 16, difficultyLabel = "M", completedParts = 6, totalParts = 6, resetsAt = 500 },
                    },
                },
            },
        }) },
        visibility = { raid = { DR = true } },
    }))
    local expiredCells = {}
    for _, cell in ipairs(expiredBreakdown.raid.rows[1].cells) do expiredCells[cell.columnId] = cell end
    test.eq(expiredCells.DR.state, "empty", "an expired raid renders blank")
    test.eq(expiredCells.DR.text, "", "an expired raid has no text")
    test.eq(expiredCells.DR.difficulties, nil, "an expired raid exposes no difficulty detail")

    -- Real reset countdown, surfaced as a section-level hint.
    test.eq(View.formatCountdown(1000, 1000 + 2 * 86400 + 3 * 3600), "2天3小时", "countdown spans days and hours")
    test.eq(View.formatCountdown(1000, 1000 + 3 * 3600 + 20 * 60), "3小时20分", "countdown spans hours and minutes")
    test.eq(View.formatCountdown(1000, 1000 + 5 * 60), "5分", "countdown under an hour shows minutes")
    test.eq(View.formatCountdown(1000, 1000 + 30), "不足1分钟", "countdown under a minute is clamped")
    test.eq(View.formatCountdown(1000, 1000), nil, "a reset at now has no countdown")
    test.eq(View.formatCountdown(2000, 1000), nil, "a past reset has no countdown")
    test.eq(View.formatCountdown(nil, 1000), nil, "a missing now has no countdown")
    test.eq(View.formatCountdown(1000, nil), nil, "a missing reset has no countdown")

    test.eq(View.nearestReset(states.raid.rows, 1000), 9000, "nearest reset picks the closest future reset")
    test.eq(View.nearestReset({}, 1000), nil, "no rows means no reset")
    test.eq(states.raid.resetCountdown ~= nil, true, "the raid section carries a countdown")
    test.eq(type(states.raid.resetCountdown), "string", "the countdown is a string")
    test.eq(View.project(input()).raid.resetCountdown, nil, "no raid states means no countdown")

    -- Expiry is a render-time decision; the caller's snapshot is untouched.
    local sourceSnapshot = snapshot({ raidStates = { NAXXtitan = { completed = true, resetsAt = 500 } } })
    View.project(input({ snapshots = { sourceSnapshot } }))
    test.eq(sourceSnapshot.raidStates.NAXXtitan.completed, true, "projection does not mutate snapshots")

    -- Class colour and item level travel with the row.
    test.eq(view.raid.rows[1].class, "HUNTER", "row carries the class for colouring")
    test.eq(view.raid.rows[1].itemLevel, 230.75, "row carries item level")
    test.eq(view.resource.rows[1].level, 80, "resource row carries level")

    -- Alternating stripes are deterministic.
    local striped = View.project(input({
        snapshots = {
            snapshot({ player = "Aaa" }), snapshot({ player = "Bbb" }),
            snapshot({ player = "Ccc" }), snapshot({ player = "Ddd" }),
        },
    }))
    test.eq(striped.raid.rows[1].stripe, "dark", "first row is dark")
    test.eq(striped.raid.rows[2].stripe, "light", "second row is light")
    test.eq(striped.raid.rows[3].stripe, "dark", "third row is dark")
    test.eq(striped.raid.rows[4].stripe, "light", "fourth row is light")
    local again = View.project(input({
        snapshots = {
            snapshot({ player = "Aaa" }), snapshot({ player = "Bbb" }),
            snapshot({ player = "Ccc" }), snapshot({ player = "Ddd" }),
        },
    }))
    test.eq(again.raid.rows[3].stripe, striped.raid.rows[3].stripe, "stripes are stable across calls")

    -- Default view is the current realm only; Shift widens it.
    local multiRealm = {
        snapshot({ realmId = 123, realmName = "时光II", player = "Piti" }),
        snapshot({ realmId = 456, realmName = "时光III", player = "Piti", class = "MAGE" }),
        snapshot({ realmId = 456, realmName = "时光III", player = "Alt", class = "MAGE" }),
    }
    local currentOnly = View.project(input({ snapshots = multiRealm }))
    test.eq(#currentOnly.raid.rows, 1, "default shows only the current realm")
    test.eq(currentOnly.raid.rows[1].realmId, 123, "current realm row is kept")

    local allRealms = View.project(input({ snapshots = multiRealm, showAllRealms = true }))
    test.eq(#allRealms.raid.rows, 3, "shift shows every local realm")
    test.eq(allRealms.raid.rows[1].realmId, 123, "current realm sorts first")

    local customOrder = {
        { realmId = 456, player = "Piti" },
        { realmId = 123, player = "Piti" },
    }
    local orderedAll = View.project(input({ snapshots = multiRealm, showAllRealms = true, characterOrder = customOrder }))
    test.eq(orderedAll.raid.rows[1].realmId, 456, "custom rank overrides current realm sorting")
    test.eq(orderedAll.raid.rows[2].realmId, 123, "custom order retains full identity")
    test.eq(orderedAll.raid.rows[3].player, "Alt", "unranked characters follow ranked rows")
    local orderedCurrent = View.project(input({ snapshots = multiRealm, characterOrder = customOrder }))
    test.eq(orderedCurrent.raid.rows[1].realmId, 123, "current-realm filtering retains relative custom order")
    local malformedOrder = View.project(input({ snapshots = multiRealm, showAllRealms = true, characterOrder = {
        { realmId = 456, player = "Piti" }, { realmId = 456, player = "Piti" }, { realmId = "bad", player = "Piti" },
    } }))
    test.eq(#malformedOrder.raid.rows, 3, "bad order entries cannot hide or duplicate rows")

    -- Same-name cross-realm characters stay two rows and gain a short prefix.
    local piti = {}
    for _, row in ipairs(allRealms.raid.rows) do
        if row.player == "Piti" then piti[#piti + 1] = row end
    end
    test.eq(#piti, 2, "same-name cross-realm characters remain distinct rows")
    test.eq(piti[1].realmId ~= piti[2].realmId, true, "the two rows are different realms")
    test.eq(piti[1].prefix ~= "", true, "same-name row shows a realm prefix")
    test.eq(piti[2].prefix ~= "", true, "both same-name rows show a prefix")
    test.eq(piti[1].prefix ~= piti[2].prefix, true, "prefixes distinguish the two realms")
    test.eq(piti[1].display ~= piti[2].display, true, "the two rows display differently")
    -- "时光II" and "时光III" share their first codepoints, so the prefix has to
    -- grow past the default length until it actually disambiguates.
    test.eq(string.sub(piti[1].realmName, 1, #piti[1].prefix), piti[1].prefix, "prefix comes from the realm name")
    test.eq(string.sub(piti[2].realmName, 1, #piti[2].prefix), piti[2].prefix, "prefix comes from the realm name")

    -- Realms that differ early keep the compact two-character prefix.
    local distinctRealms = View.project(input({
        showAllRealms = true,
        snapshots = {
            snapshot({ realmId = 123, realmName = "白银之手", player = "Piti" }),
            snapshot({ realmId = 456, realmName = "洛萨", player = "Piti" }),
        },
    }))
    test.eq(distinctRealms.raid.rows[1].prefix, "白银", "distinct realms use a short prefix")
    test.eq(distinctRealms.raid.rows[2].prefix, "洛萨", "distinct realms use a short prefix")
    for _, row in ipairs(allRealms.raid.rows) do
        if row.player == "Alt" then
            test.eq(row.prefix, "", "unique names need no prefix")
            test.eq(row.display, "Alt", "unique name displays bare")
        end
    end

    -- Keys are the full family/realm/name triple so deletion cannot collide.
    test.eq(piti[1].key ~= piti[2].key, true, "same-name rows have different keys")
    test.eq(type(piti[1].key), "string", "row key is a string")

    -- Hiding a column removes it from the projection and shrinks the width,
    -- without touching the stored snapshots.
    local wide = View.project(input())
    local hiddenRaid = View.project(input({ visibility = { raid = { MCtitan = false } } }))
    test.eq(#hiddenRaid.raid.columns, #wide.raid.columns - 1, "hidden raid column disappears")
    -- Both sections share one window, so the window is as wide as the wider
    -- section; the raid section always narrows when one of its columns goes.
    test.eq(hiddenRaid.raid.width < wide.raid.width, true, "hiding a raid column narrows the raid section")
    test.eq(hiddenRaid.width <= wide.width, true, "hiding a raid column never widens the window")
    for _, column in ipairs(hiddenRaid.raid.columns) do
        test.eq(column.id ~= "MCtitan", true, "hidden column is absent from the projection")
    end
    test.eq(#hiddenRaid.raid.rows[1].cells, #hiddenRaid.raid.columns, "row cells follow visible columns")

    local hiddenResource = View.project(input({ visibility = { resource = { titanShard = false } } }))
    test.eq(hiddenResource.width < wide.width, true, "hiding a resource column shrinks the window")
    for _, column in ipairs(hiddenResource.resource.columns) do
        test.eq(column.id ~= "titanShard", true, "hidden resource column is absent")
    end

    local keptSnapshot = snapshot({ currencies = { titanShard = 12 } })
    View.project(input({ snapshots = { keptSnapshot }, visibility = { resource = { titanShard = false } } }))
    test.eq(keptSnapshot.currencies.titanShard, 12, "hiding a column keeps the underlying snapshot")

    -- The main table limits equipment to the original weapon/trinket summaries.
    -- Full equipment remains an explicitly enabled details column.
    local function equipped(count)
        local slots = {}
        for slot = 1, count do slots[slot] = { itemId = 1000 + slot, itemLevel = 200 } end
        return slots
    end
    local fewItems = View.project(input({
        snapshots = { snapshot({ equipment = equipped(3) }) },
        visibility = { resource = { equipmentDetails = true } },
    }))
    local manyItems = View.project(input({
        snapshots = { snapshot({ equipment = equipped(10) }) },
        visibility = { resource = { equipmentDetails = true } },
    }))
    test.eq(manyItems.resource.width > fewItems.resource.width, true, "more equipment icons widen the column")
    local function equipmentColumn(projection)
        for _, column in ipairs(projection.resource.columns) do
            if column.id == "equipmentDetails" then return column end
        end
    end
    test.eq(equipmentColumn(fewItems).slots, 3, "column reserves one slot per drawn icon")
    test.eq(equipmentColumn(manyItems).slots, 10, "column grows with the icon count")
    local firstRowItems = manyItems.resource.rows[1].cells
    for _, cell in ipairs(firstRowItems) do
        if cell.columnId == "equipmentDetails" then
            test.eq(#cell.items, 10, "every equipped slot becomes an icon")
            test.eq(cell.items[1].slot, 1, "icons are ordered by slot")
        end
    end

    -- Weapons column: slot 18 (ranged/relic) is shown for HUNTER only. Filtering
    -- is projection-only; stored equipment and the details column keep slot 18.
    local function weaponProjection(snapshots, family)
        return View.project(input({
            family = family or "titan",
            catalog = Catalog.forFamily(family or "titan"),
            snapshots = snapshots,
            visibility = { resource = { equipmentDetails = true } },
        }))
    end
    local function cellOf(projection, rowIndex, columnId)
        for _, cell in ipairs(projection.resource.rows[rowIndex].cells) do
            if cell.columnId == columnId then return cell end
        end
    end
    local function columnOf(projection, columnId)
        for _, column in ipairs(projection.resource.columns) do
            if column.id == columnId then return column end
        end
    end
    local function gear(slot18)
        return {
            [16] = { itemId = 2016, icon = 1 },
            [17] = { itemId = 2017, icon = 2 },
            [18] = slot18,
        }
    end
    local function slotsOf(cell)
        local out = {}
        for index, item in ipairs(cell.items) do out[index] = item.slot end
        return table.concat(out, ",")
    end

    local weaponTable = weaponProjection({
        snapshot({ player = "HunterA", class = "HUNTER", equipment = gear({ itemId = 2018, icon = 3 }) }),
        snapshot({ player = "PaladinA", class = "PALADIN", equipment = gear({ itemId = 2019, icon = 4 }) }),
        snapshot({ player = "MageA", class = "MAGE", equipment = gear({ itemId = 2020, icon = 5 }) }),
        snapshot({ player = "WarriorA", class = "WARRIOR", equipment = gear({ itemId = 2021, icon = 6 }) }),
        (function()
            -- A Lua table literal cannot override a default field with nil.
            local row = snapshot({ player = "OldA", equipment = gear({ itemId = 2022, icon = 7 }) })
            row.class = nil
            return row
        end)(),
        snapshot({ player = "OldB", class = "", equipment = gear({ itemId = 2023, icon = 8 }) }),
        snapshot({ player = "OldC", class = "NOTACLASS", equipment = gear({ itemId = 2024, icon = 9 }) }),
    })
    local function weaponsFor(rowIndex) return cellOf(weaponTable, rowIndex, "weapons") end
    local function detailsFor(rowIndex) return cellOf(weaponTable, rowIndex, "equipmentDetails") end
    local seen = {}
    for index = 1, #weaponTable.resource.rows do
        local w = weaponsFor(index)
        seen[#seen + 1] = slotsOf(w)
    end
    local threeCount, twoCount = 0, 0
    for _, text in ipairs(seen) do
        if text == "16,17,18" then threeCount = threeCount + 1 end
        if text == "16,17" then twoCount = twoCount + 1 end
    end
    test.eq(threeCount, 1, "only the hunter shows slot 18 in the weapons column")
    test.eq(twoCount, #seen - 1, "paladin/mage/warrior/unknown classes show main/off hand only")
    for index = 1, #weaponTable.resource.rows do
        test.eq(slotsOf(detailsFor(index)), "16,17,18", "equipment details keep slot 18 for every class")
        local w = weaponsFor(index)
        for position, item in ipairs(w.items) do
            test.eq(type(item.slot), "number", "weapon icon " .. position .. " is contiguous (no gap entries)")
        end
    end
    test.eq(columnOf(weaponTable, "weapons").slots, 3, "mixed table sizes weapons to the widest row")

    -- Hunter with an empty slot 18 leaves no hole; no hunter => width 2.
    local hunterEmpty = weaponProjection({ snapshot({ class = "HUNTER", equipment = gear(nil) }) })
    test.eq(slotsOf(cellOf(hunterEmpty, 1, "weapons")), "16,17", "empty hunter ranged slot leaves no icon")
    local noHunter = weaponProjection({
        snapshot({ player = "PaladinA", class = "PALADIN", equipment = gear({ itemId = 2019, icon = 4 }) }),
        snapshot({ player = "MageA", class = "MAGE", equipment = gear({ itemId = 2020, icon = 5 }) }),
    })
    test.eq(columnOf(noHunter, "weapons").slots, 2, "no hunter visible: weapons width is two icons")
    local nonHunterBow = weaponProjection({
        snapshot({ class = "WARRIOR", equipment = gear({ itemId = 2030, icon = 10 }) }),
    })
    test.eq(slotsOf(cellOf(nonHunterBow, 1, "weapons")), "16,17", "non-hunter thrown/bow/gun is hidden")

    -- Same rule on every family that declares a weapons column.
    for _, family in ipairs({ "forever", "vanilla", "tbc", "titan", "mop", "retail", "wrath", "cata" }) do
        local catalog = Catalog.forFamily(family)
        local declared = false
        for _, column in ipairs(catalog.resourceColumns or {}) do
            if column.id == "weapons" then declared = true end
        end
        if declared then
            local projection = View.project(input({
                family = family, catalog = catalog,
                visibility = { resource = { weapons = true } },
                snapshots = {
                    snapshot({ player = "HunterA", class = "HUNTER", equipment = gear({ itemId = 2018, icon = 3 }) }),
                    snapshot({ player = "PaladinA", class = "PALADIN", equipment = gear({ itemId = 2019, icon = 4 }) }),
                },
            }))
            local cellA, cellB = cellOf(projection, 1, "weapons"), cellOf(projection, 2, "weapons")
            if cellA and cellB then
                local joined = slotsOf(cellA) .. "|" .. slotsOf(cellB)
                test.eq(joined == "16,17,18|16,17" or joined == "16,17|16,17,18", true,
                    family .. " weapons column hides slot 18 for non-hunters only")
            end
        end
    end

    -- Item identity reaches the renderer, and content-derived widths prevent
    -- item strips and adjacent large numeric values from colliding.
    local measured = View.project(input({
        snapshots = { snapshot({
            equipment = {
                [13] = {
                    itemId = 1001,
                    link = "|Hitem:1001::::::::|h[Test Trinket]|h",
                    icon = 11,
                },
                [14] = { itemId = 1002, icon = 12 },
            },
            currencies = { titanEmber = 18421, titanShard = 542 },
        }) },
    }))
    local measuredColumns = {}
    for _, column in ipairs(measured.resource.columns) do measuredColumns[column.id] = column end
    local measuredCells = {}
    for _, cell in ipairs(measured.resource.rows[1].cells) do measuredCells[cell.columnId] = cell end
    test.eq(measuredCells.trinkets.items[1].link, "|Hitem:1001::::::::|h[Test Trinket]|h",
        "item link reaches the renderer")
    test.eq(measuredCells.trinkets.items[2].itemId, 1002, "item id remains a tooltip fallback")
    test.eq(measuredColumns.trinkets.width >= View.metrics.iconSize * 2 + View.metrics.iconGap, true,
        "two item icons fit without overflow")
    test.eq(measuredColumns.titanEmber.width >= View.measureNumber("18421"), true,
        "currency width fits its longest value")
    test.eq(measuredColumns.titanShard.x
        - (measuredColumns.titanEmber.x + measuredColumns.titanEmber.width)
        >= View.metrics.columnGap, true, "adjacent numeric columns retain a gap")

    -- Unavailable columns never reach the projection, so nothing is faked.
    local unavailable = View.project(input({
        available = function(section, columnId) return not (section == "resource" and columnId == "titanShard") end,
    }))
    for _, column in ipairs(unavailable.resource.columns) do
        test.eq(column.id ~= "titanShard", true, "unavailable column is not projected")
    end

    -- Totals cover only descriptors that declare total=true.
    local totals = View.project(input({
        snapshots = {
            snapshot({ player = "Aaa", money = 10000, currencies = { honor = 5 } }),
            snapshot({ player = "Bbb", money = 20000, currencies = { honor = 7 } }),
        },
    }))
    test.eq(type(totals.resource.totals), "table", "totals table exists")
    test.eq(totals.resource.totals.money, 30000, "money totals across characters")
    test.eq(totals.resource.totals.honor, 12, "honor totals across characters")
    test.eq(totals.resource.totals.equipmentDetails, nil, "equipment details have no fake total")
    test.eq(totals.resource.totals.mainProfession, nil, "professions have no fake total")
    for _, column in ipairs(totals.resource.columns) do
        if column.total ~= true then
            test.eq(totals.resource.totals[column.id], nil, column.id .. " must not report a total")
        end
    end
    test.eq(totals.raid.totals, nil, "the raid section has no totals row")

    ------------------------------------------------------------------
    -- Profession cooldowns: one merged "专业CD" list column per character.
    -- Fictional fixtures only; owners are proven from the stored profession list.
    ------------------------------------------------------------------
    local DAY = 86400
    local ALCHEMY = { name = "炼金术", icon = 136240, skillLineId = 171 }
    local TAILORING = { name = "裁缝", icon = 136249, skillLineId = 197 }
    local LEATHER = { name = "制皮", icon = 133611, skillLineId = 165 }

    local function cooldownProjection(family, snap, extra)
        local request = {
            family = family, catalog = Catalog.forFamily(family), snapshots = { snap },
            currentRealmId = 123, showAllRealms = false, now = 1000, visibility = {},
        }
        for key, value in pairs(extra or {}) do request[key] = value end
        return View.project(request)
    end
    local function cooldownCell(family, snap, extra)
        local projected = cooldownProjection(family, snap, extra)
        for index, column in ipairs(projected.resource.columns) do
            if column.id == "professionCd" then
                return projected.resource.rows[1].cells[index], column, projected
            end
        end
    end
    local function entryKeys(cell)
        local keys = {}
        for _, entry in ipairs(cell.entries or {}) do keys[#keys + 1] = entry.key end
        return table.concat(keys, ",")
    end

    -- No family keeps a per-cooldown column; exactly one list column remains.
    for _, family in ipairs({ "forever", "vanilla", "titan", "mop" }) do
        local lists = 0
        for _, column in ipairs(Catalog.forFamily(family).resourceColumns) do
            test.eq(column.kind == "cooldown", false, family .. " has no per-cooldown column kind")
            if column.id == "professionCd" then
                lists = lists + 1
                test.eq(column.kind, "cooldown-list", family .. " list column kind")
            end
        end
        test.eq(lists, 1, family .. " declares exactly one professionCd column")
    end
    for _, family in ipairs({ "tbc", "retail" }) do
        test.eq(Catalog.column(family, "resource", "professionCd"), nil, family .. " has no cooldown list column")
    end

    -- A ready cooldown for a proven owner is a ready entry.
    local readyCell = cooldownCell("forever", snapshot({
        professions = { TAILORING }, professionCooldowns = { mooncloth = { ready = true } } }))
    test.eq(readyCell.state, "cooldowns", "an owned cooldown fills the cell")
    test.eq(entryKeys(readyCell), "mooncloth", "only the owned cooldown is listed")
    test.eq(readyCell.entries[1].state, "ready", "a ready cooldown is a ready entry")
    test.eq(readyCell.overflow, 0, "a single cooldown never overflows")

    -- A cooling cooldown carries a compact remaining time and the exact end.
    local coolingEnd = 1000 + 3 * DAY + 2 * 3600
    local coolingCell = cooldownCell("forever", snapshot({
        professions = { TAILORING }, professionCooldowns = { mooncloth = { endsAt = coolingEnd } } }))
    test.eq(coolingCell.entries[1].state, "cooldown", "a future end is a cooling entry")
    test.eq(coolingCell.entries[1].text, "3d2h", "the compact remaining time keeps days and leftover hours")
    test.eq(coolingCell.entries[1].endsAt, coolingEnd, "the exact end time is passed through for the tooltip")
    test.eq(coolingCell.entries[1].remainingText, "3天2小时", "the precise countdown is kept for the tooltip")

    -- An expired record is ready, never a negative countdown.
    local expiredCell = cooldownCell("forever", snapshot({
        professions = { TAILORING }, professionCooldowns = { mooncloth = { endsAt = 500 } } }))
    test.eq(expiredCell.entries[1].state, "ready", "an expired cooldown is ready")
    -- ready wins when a record carries both fields.
    local bothCell = cooldownCell("forever", snapshot({
        professions = { TAILORING }, professionCooldowns = { mooncloth = { ready = true, endsAt = coolingEnd } } }))
    test.eq(bothCell.entries[1].state, "ready", "ready takes priority over a stale end time")
    -- A record with neither field shows nothing.
    local blankCell = cooldownCell("forever", snapshot({
        professions = { TAILORING }, professionCooldowns = { mooncloth = {} } }))
    test.eq(blankCell.state, "empty", "a record without state is not shown")

    -- Not owning the profession hides the entry, whatever kind of evidence exists.
    local function hiddenFor(professions, evidence)
        local cell = cooldownCell("forever", snapshot({
            professions = professions, professionCooldowns = { mooncloth = { ready = true } } }),
            { professionEvidence = evidence })
        return cell
    end
    local byLine = hiddenFor({ ALCHEMY })
    test.eq(byLine.state, "empty", "another profession's skill line does not prove tailoring")
    test.eq(#byLine.entries, 0, "no entry is listed without ownership")
    test.eq(byLine.overflow, 0, "an empty cell has no overflow")

    local tailorIcon = 777001
    local evidence = {
        texture = function(id) if id == 3908 or id == 3909 or id == 3910 or id == 12180 then return tailorIcon end end,
        name = function(id) if id == 3908 then return "Tailoring" end end,
    }
    test.eq(hiddenFor({ { name = "其它", icon = 555 } }, evidence).state, "empty",
        "a different profession icon does not prove tailoring")
    test.eq(hiddenFor({ { name = "其它", icon = tailorIcon } }, evidence).state, "cooldowns",
        "a profession icon matching the tailoring spell texture proves ownership")
    test.eq(hiddenFor({ { name = "Alchemy" } }, evidence).state, "empty",
        "a different profession name does not prove tailoring")
    test.eq(hiddenFor({ { name = "Tailoring" } }, evidence).state, "cooldowns",
        "a profession name matching the tailoring spell name proves ownership")
    test.eq(hiddenFor({ { name = "Tailoring" } }, {}).state, "empty",
        "name evidence needs a resolvable spell name")
    test.eq(hiddenFor({ { name = "裁缝", icon = tailorIcon } }, {}).state, "empty",
        "without spell APIs the icon and name cannot prove ownership")
    test.eq(hiddenFor({ TAILORING }, {}).state, "cooldowns", "the skill line alone proves ownership")

    -- Unknown ownership (missing or empty profession list) is never shown as ready.
    for _, professions in ipairs({ false, {} }) do
        local snap = snapshot({ professionCooldowns = { mooncloth = { ready = true } } })
        snap.professions = professions or nil
        local cell = cooldownCell("forever", snap)
        test.eq(cell.state, "empty", "unknown ownership shows nothing")
        test.eq(#cell.entries, 0, "unknown ownership lists no ready entry")
    end

    -- A snapshot without any cooldown records shows the empty state too.
    test.eq(cooldownCell("forever", snapshot({ professions = { TAILORING } })).state, "empty",
        "no records means an empty cell")

    -- Several cooldowns share one cell in catalog order, not record order.
    local multi = cooldownCell("forever", snapshot({
        professions = { ALCHEMY, TAILORING, LEATHER },
        professionCooldowns = {
            mooncloth = { ready = true },
            saltShaker = { endsAt = 1000 + 5 * 3600 },
            transmute = { endsAt = 1000 + 2 * DAY },
            ironToGold = { ready = true },
        },
    }))
    test.eq(entryKeys(multi), "transmute,mooncloth,saltShaker,ironToGold", "entries follow catalog order")
    test.eq(multi.overflow, 0, "four cooldowns all fit")
    test.eq(multi.slots, 4, "four entries use four slots")
    test.eq(#multi.all, 4, "the tooltip list holds every owned cooldown")

    -- More than four: three visible plus a "+N" slot, the full list stays available.
    local crowded, crowdedColumn, crowdedProjection = cooldownCell("titan", snapshot({
        professions = {
            { name = "炼金术", skillLineId = 171 }, { name = "铭文", skillLineId = 773 },
            { name = "珠宝", skillLineId = 755 }, { name = "锻造", skillLineId = 186 },
        },
        professionCooldowns = {
            alchemyResearch = { ready = true }, alchemyTransmute = { ready = true },
            inscriptionResearch = { ready = true }, minorInscription = { endsAt = 1000 + 3600 },
            icyPrism = { ready = true }, smeltTitansteel = { ready = true },
        },
    }), { visibility = { resource = { professionCd = true } } })
    test.eq(#crowded.entries, 3, "five or more cooldowns show three")
    test.eq(crowded.overflow, 3, "the rest is counted as overflow")
    test.eq(#crowded.all, 6, "the tooltip still lists all six")
    test.eq(crowded.slots, 4, "three entries plus the +N slot take four slots")
    test.eq(crowdedColumn.slots, 4, "the column reserves the widest row")
    local five = cooldownCell("forever", snapshot({
        professions = { ALCHEMY, TAILORING, LEATHER },
        professionCooldowns = { transmute = { ready = true }, mooncloth = { ready = true },
            saltShaker = { ready = true }, ironToGold = { ready = true }, mithrilToTruesilver = { ready = true } },
    }))
    test.eq(#five.entries, 3, "five cooldowns collapse to three visible")
    test.eq(five.overflow, 2, "five cooldowns overflow by two")

    -- Column width: max(narrow, header, slots*62 + (slots-1)*6 + 8), slots capped at 4.
    test.eq(crowdedColumn.width, 4 * 62 + 3 * 6 + 8, "a four-slot column fits four 62px slots")
    local oneSlotCell, oneSlotColumn = cooldownCell("forever", snapshot({
        professions = { TAILORING }, professionCooldowns = { mooncloth = { ready = true } } }))
    test.eq(oneSlotColumn.slots, 1, "a single cooldown reserves one slot")
    test.eq(oneSlotColumn.width, 62 + 8, "a one-slot column is one slot plus padding")
    local _, emptyColumn = cooldownCell("forever", snapshot({ professions = {} }))
    test.eq(emptyColumn.slots, 1, "an all-empty column still reserves one slot")
    test.eq(emptyColumn.width >= View.metrics.columnWidths.narrow, true, "the column is never narrower than the minimum")
    local widest = View.project({
        family = "forever", catalog = Catalog.forFamily("forever"), currentRealmId = 123, now = 1000,
        visibility = {},
        snapshots = {
            snapshot({ player = "Aaa", professions = { TAILORING }, professionCooldowns = { mooncloth = { ready = true } } }),
            snapshot({ player = "Bbb", professions = { ALCHEMY, TAILORING, LEATHER },
                professionCooldowns = { transmute = { ready = true }, mooncloth = { ready = true }, saltShaker = { ready = true } } }),
        },
    })
    for _, column in ipairs(widest.resource.columns) do
        if column.id == "professionCd" then
            test.eq(column.slots, 3, "the column slot count is the widest row")
            test.eq(column.width, 3 * 62 + 2 * 6 + 8, "the width follows the widest row")
        end
    end
    -- The column is positioned like every other column and the section grows with it.
    for index = 2, #widest.resource.columns do
        local previous, current = widest.resource.columns[index - 1], widest.resource.columns[index]
        test.eq(current.x, previous.x + previous.width + View.metrics.columnGap,
            "columns stay contiguous around the cooldown list: " .. current.id)
    end

    -- Another profession's stale record in a snapshot stays hidden on titan/mop too.
    local function mopCell(professions)
        return cooldownCell("mop", snapshot({ professions = professions,
            professionCooldowns = { transmuteLivingSteel = { ready = true } } }),
            { visibility = { resource = { professionCd = true } } })
    end
    test.eq(mopCell({ { name = "炼金术", skillLineId = 171 } }).state, "cooldowns",
        "a matching stored profession may display its cooldown")
    test.eq(mopCell({ { name = "锻造", skillLineId = 164 } }).state, "empty",
        "a stale cooldown from another profession is hidden")
    test.eq(mopCell({ { name = "炼金术" } }).state, "empty",
        "legacy snapshots without ownership proof do not show false checkmarks")

    -- Column visibility stays compatible with the old per-cooldown overrides.
    local titanSnap = snapshot({ professions = { { name = "炼金术", skillLineId = 171 } },
        professionCooldowns = { alchemyTransmute = { ready = true } } })
    local function listVisible(family, snap, visibility, extra)
        local request = { visibility = visibility }
        for key, value in pairs(extra or {}) do request[key] = value end
        local _, column = cooldownCell(family, snap, request)
        return column ~= nil
    end
    test.eq(listVisible("titan", titanSnap, {}), false, "titan keeps the list hidden by default")
    test.eq(listVisible("titan", titanSnap, { resource = { professionCd = true } }), true,
        "an explicit list override shows it")
    test.eq(listVisible("titan", titanSnap, { resource = { alchemyTransmute = true } }), true,
        "a legacy per-cooldown override that was on keeps the list visible")
    test.eq(listVisible("titan", titanSnap, { resource = { alchemyTransmute = false } }), false,
        "a legacy override that was off does not show the list")
    test.eq(listVisible("titan", titanSnap, { resource = { alchemyTransmute = true, professionCd = false } }), false,
        "an explicit list override beats legacy overrides")
    test.eq(listVisible("forever", snapshot({ professions = { TAILORING } }), { resource = { mooncloth = false } }), true,
        "a legacy hide on a default-visible family does not hide the list")
    test.eq(listVisible("forever", snapshot({ professions = { TAILORING } }), { resource = { professionCd = false } }), false,
        "an explicit professionCd=false hides the list")
    local legacyOverrides = { resource = { alchemyTransmute = true, mooncloth = false } }
    cooldownCell("titan", titanSnap, { visibility = legacyOverrides })
    test.eq(legacyOverrides.resource.alchemyTransmute, true, "projection never rewrites legacy overrides")
    test.eq(legacyOverrides.resource.mooncloth, false, "projection never rewrites legacy overrides (off)")
    test.eq(legacyOverrides.resource.professionCd, nil, "projection never writes the new override")

    -- hasStoredCooldown: an unreadable list column stays when any snapshot stores any entry key.
    local function storedVisible(cooldowns)
        local snap = snapshot({ professions = { TAILORING }, professionCooldowns = cooldowns })
        local _, column = cooldownCell("forever", snap, { available = function() return false end })
        return column ~= nil
    end
    test.eq(storedVisible({ mithrilToTruesilver = { ready = true } }), true,
        "any stored entry keeps an unreadable list column")
    test.eq(storedVisible(nil), false, "no stored cooldown hides an unreadable list column")
    test.eq(storedVisible({ bogus = { ready = true } }), false, "an unknown key does not keep the column")

    -- Compact countdown boundaries.
    test.eq(View.formatCompactCountdown(1000, 1000 + 30), "<1m", "under a minute")
    test.eq(View.formatCompactCountdown(1000, 1000 + 59), "<1m", "59 seconds is still under a minute")
    test.eq(View.formatCompactCountdown(1000, 1000 + 60), "1m", "one minute")
    test.eq(View.formatCompactCountdown(1000, 1000 + 5 * 60 + 59), "5m", "minutes are floored")
    test.eq(View.formatCompactCountdown(1000, 1000 + 3599), "59m", "just under an hour")
    test.eq(View.formatCompactCountdown(1000, 1000 + 3600), "1h", "one hour")
    test.eq(View.formatCompactCountdown(1000, 1000 + 5 * 3600), "5h", "whole hours drop the minutes")
    test.eq(View.formatCompactCountdown(1000, 1000 + 5 * 3600 + 20 * 60), "5h20m", "under a day shows hours and minutes")
    test.eq(View.formatCompactCountdown(1000, 1000 + 5 * 3600 + 3599), "5h59m", "minutes under an hour are floored")
    test.eq(View.formatCompactCountdown(1000, 1000 + DAY - 1), "23h59m", "just under a day")
    test.eq(View.formatCompactCountdown(1000, 1000 + DAY), "1d", "one exact day drops the hours")
    test.eq(View.formatCompactCountdown(1000, 1000 + 3 * DAY), "3d", "whole days drop the hours")
    test.eq(View.formatCompactCountdown(1000, 1000 + 3 * DAY + 23 * 3600), "3d23h", "a day or more shows days and leftover hours")
    test.eq(View.formatCompactCountdown(1000, 1000 + 3 * DAY + 23 * 3600 + 59 * 60), "3d23h", "minutes are omitted once a day or more remains")
    test.eq(View.formatCompactCountdown(1000, 1000), nil, "a finished cooldown has no countdown")
    test.eq(View.formatCompactCountdown(1000, 500), nil, "a past end has no countdown")
    test.eq(View.formatCompactCountdown(nil, 500), nil, "a missing clock has no countdown")
    test.eq(View.formatCompactCountdown(1000, "x"), nil, "a bad end has no countdown")

    -- A capped MoP currency record projects to its quantity, so the renderer
    -- shows the amount while the cap fields stay stored for later use.
    local mopCurrencyView = View.project({
        family = "mop",
        catalog = Catalog.forFamily("mop"),
        snapshots = { snapshot({ currencies = {
            valor = { quantity = 1000, maxQuantity = 3000 },
        } }) },
        currentRealmId = 123,
        showAllRealms = false,
        now = 1000,
        visibility = {},
    })
    local mopCurrencyCells = {}
    for _, cell in ipairs(mopCurrencyView.resource.rows[1].cells) do mopCurrencyCells[cell.columnId] = cell end
    test.eq(mopCurrencyCells.valor.state, "value", "a capped currency still renders a value")
    test.eq(mopCurrencyCells.valor.value, 1000, "the currency record projects to its quantity")
    test.eq(mopCurrencyCells.valor.text, "1000", "the record quantity becomes the cell text")
    test.eq(mopCurrencyCells.valor.maxQuantity, 3000, "the currency cell keeps its total cap")
    test.eq(mopCurrencyCells.valor.currencyId, 396, "the currency cell keeps its confirmed id")
    test.eq(mopCurrencyCells.valor.quantityEarnedThisWeek, nil,
        "missing weekly earnings stay nil rather than a fabricated zero")

    local mopActivityView = View.project({
        family = "mop",
        catalog = Catalog.forFamily("mop"),
        snapshots = { snapshot({ activityStates = {
            celestialFirst = { status = "completed", observedAt = 900, resetsAt = 2000 },
            farmHarvest = { status = "unknown", observedAt = 900, reason = "farm-observation-required" },
            augustCelestials = { status = "incomplete", observedAt = 900, resetsAt = 2000 },
            ordos = { status = "completed", observedAt = 900, resetsAt = 500 },
        } }) },
        currentRealmId = 123, showAllRealms = false, now = 1000,
        visibility = { resource = {
            celestialFirst = true, farmHarvest = true, augustCelestials = true, ordos = true,
        } },
    })
    local activityCells = {}
    for _, cell in ipairs(mopActivityView.resource.rows[1].cells) do activityCells[cell.columnId] = cell end
    test.eq(activityCells.celestialFirst.state, "complete", "completed activity renders with the completion mark")
    test.eq(activityCells.augustCelestials.text, "未完成", "observed incomplete is explicit")
    test.eq(activityCells.farmHarvest.text, "?", "unobservable farm state renders unknown")
    test.eq(activityCells.farmHarvest.reason, "farm-observation-required", "unknown reason reaches the tooltip")
    test.eq(activityCells.ordos.text, "?", "an expired weekly observation never remains completed")

    local resetFarmView = View.project({
        family = "mop",
        catalog = Catalog.forFamily("mop"),
        snapshots = { snapshot({ activityStates = {} }) },
        currentRealmId = 123, showAllRealms = false, now = 2000,
        visibility = { resource = { farmHarvest = true } },
    })
    local resetFarmCell
    for _, cell in ipairs(resetFarmView.resource.rows[1].cells) do
        if cell.columnId == "farmHarvest" then resetFarmCell = cell end
    end
    test.eq(type(resetFarmCell), "table", "the farm column remains in the projected view after reset")
    test.eq(resetFarmCell.text, "?", "an expired farm observation returns to unknown instead of a blank cell")
    test.eq(resetFarmCell.reason, "farm-observation-required", "reset farm state keeps the observation explanation")

    -- All four cap fields survive the projection untouched so the tooltip can
    -- show every real limit the API returned; the body still shows only the
    -- quantity. A wrong-typed cap is dropped, never coerced into a number.
    local fullCapView = View.project({
        family = "mop",
        catalog = Catalog.forFamily("mop"),
        snapshots = { snapshot({ currencies = {
            valor = {
                quantity = 1000, maxQuantity = 3000,
                quantityEarnedThisWeek = 400, maxWeeklyQuantity = 1000,
            },
            justice = {
                quantity = 7, maxQuantity = "3000", quantityEarnedThisWeek = "x",
            },
        } }) },
        currentRealmId = 123, showAllRealms = false, now = 1000, visibility = {},
    })
    local fullCapCells = {}
    for _, cell in ipairs(fullCapView.resource.rows[1].cells) do fullCapCells[cell.columnId] = cell end
    test.eq(fullCapCells.valor.maxQuantity, 3000, "the total cap reaches the cell")
    test.eq(fullCapCells.valor.quantityEarnedThisWeek, 400, "weekly earnings reach the cell")
    test.eq(fullCapCells.valor.maxWeeklyQuantity, 1000, "the weekly cap reaches the cell")
    test.eq(fullCapCells.justice.value, 7, "a partially capped currency still projects its quantity")
    test.eq(fullCapCells.justice.maxQuantity, nil, "a wrong-typed cap is dropped")
    test.eq(fullCapCells.justice.quantityEarnedThisWeek, nil, "a wrong-typed earning is dropped")

    -- A legacy plain-number currency stays compatible: it still projects and
    -- still carries its confirmed id for the name lookup, but has no caps.
    local legacyCurrencyView = View.project({
        family = "mop",
        catalog = Catalog.forFamily("mop"),
        snapshots = { snapshot({ currencies = { valor = 700 } }) },
        currentRealmId = 123, showAllRealms = false, now = 1000, visibility = {},
    })
    local legacyCurrencyCells = {}
    for _, cell in ipairs(legacyCurrencyView.resource.rows[1].cells) do legacyCurrencyCells[cell.columnId] = cell end
    test.eq(legacyCurrencyCells.valor.value, 700, "a legacy number currency projects to its value")
    test.eq(legacyCurrencyCells.valor.text, "700", "a legacy number currency keeps its text")
    test.eq(legacyCurrencyCells.valor.maxQuantity, nil, "a legacy number currency has no cap")
    test.eq(legacyCurrencyCells.valor.currencyId, 396, "a legacy number currency keeps its id")

    -- Height grows with rows and shrinks when characters are filtered out.
    test.eq(totals.height > view.height, true, "more characters make the window taller")

    -- Role overview defaults to max-level characters for the active client.
    -- This is a display projection only: the source snapshots remain intact.
    local levelSnapshots = {
        snapshot({ player = "Max", level = 80, money = 10000 }),
        snapshot({ player = "Alt", level = 1, money = 90000 }),
    }
    local defaultView = View.project(input({ snapshots = levelSnapshots, maxLevel = 80, maxLevelOnly = false }))
    test.eq(defaultView.characterCount, 2, "an explicit unfiltered projection shows leveling characters")
    test.eq(defaultView.hiddenByLevelCount, 0, "an explicit unfiltered projection hides no characters by level")
    local maxOnly = View.project(input({ snapshots = levelSnapshots, maxLevel = 80, maxLevelOnly = true }))
    test.eq(maxOnly.characterCount, 1, "the max-level-only filter hides non-max characters")
    test.eq(maxOnly.hiddenByLevelCount, 1, "the filter counts what it hid")
    test.eq(maxOnly.resource.rows[1].player, "Max", "the max-level character remains visible")
    test.eq(maxOnly.resource.totals.money, 10000, "totals exclude hidden non-max characters")
    test.eq(levelSnapshots[2].level, 1, "filtering never mutates hidden snapshots")
    local allLevels = View.project(input({
        snapshots = levelSnapshots, maxLevel = 80, maxLevelOnly = false,
    }))
    test.eq(allLevels.characterCount, 2, "turning the filter off shows non-max characters")
    test.eq(allLevels.resource.totals.money, 100000, "unfiltered totals include leveling characters")
    local missingThreshold = View.project(input({ snapshots = levelSnapshots }))
    test.eq(missingThreshold.characterCount, 2, "a missing client max level fails open")
    local zeroThreshold = View.project(input({ snapshots = levelSnapshots, maxLevel = 0 }))
    test.eq(zeroThreshold.characterCount, 2, "a non-positive client max level fails open")
    local unknownLevel = snapshot({ player = "Unknown" })
    unknownLevel.level = nil
    local unknownLevelView = View.project(input({ snapshots = { unknownLevel }, maxLevel = 80, maxLevelOnly = true }))
    test.eq(unknownLevelView.characterCount, 0, "a snapshot without a numeric level cannot impersonate max level")
    local allRealmMaxOnly = View.project(input({
        snapshots = {
            snapshot({ player = "LocalMax", level = 80 }),
            snapshot({ player = "RemoteAlt", realmId = 456, realmName = "时光III", level = 1 }),
        },
        maxLevel = 80,
        maxLevelOnly = true,
        showAllRealms = true,
    }))
    test.eq(allRealmMaxOnly.characterCount, 1, "all-realm view uses the same max-level filter")

    -- Empty and malformed input stay safe.
    local empty = View.project(input({ snapshots = {} }))
    test.eq(#empty.raid.rows, 0, "no characters yields no rows")
    test.eq(empty.isEmpty, true, "empty projection is flagged for the renderer")
    test.eq(empty.width > 0, true, "empty projection still has a usable width")
    test.eq(View.project(nil), nil, "missing input is safe")
    test.eq(View.project({}), nil, "input without a catalog is safe")

    local unsupported = View.project({
        family = "wrath",
        catalog = Catalog.forFamily("wrath"),
        snapshots = { snapshot() },
        currentRealmId = 123,
        now = 1000,
        visibility = {},
    })
    test.eq(unsupported.unsupported, true, "unverified client projects an explicit unsupported state")
    test.eq(unsupported.characterCount, 0, "unverified client does not render misleading character rows")

    local pending = View.project({
        family = "mop",
        catalog = Catalog.forFamily("mop"),
        snapshots = { snapshot() },
        currentRealmId = 123,
        now = 1000,
        visibility = {},
    })
    test.eq(pending.unsupported, nil, "pending clients remain renderable for real-client validation")
    test.eq(pending.verificationStatus, "pending-in-game-verification",
        "the projection preserves the client validation status")
    test.eq(pending.characterCount, 1, "a pending client renders only its local test snapshot")

    local malformed = View.project(input({
        snapshots = { snapshot(), "not a table", { player = "NoRealm" }, snapshot({ raidStates = "broken" }) },
    }))
    test.eq(#malformed.raid.rows, 2, "malformed snapshots are skipped, valid ones survive")

    -- Column visibility is stored per client family.
    local Settings = dofile("Core/BGNext/RoleOverviewSettings.lua")
    test.eq(type(Settings.Open), "function", "role overview settings expose a section-aware opener")
    local root = {}
    local titanCatalog = Catalog.forFamily("titan")
    local mopCatalog = Catalog.forFamily("mop")

    Settings.ensure(root, "titan", titanCatalog)
    test.eq(Settings.isVisible(root, "titan", "raid", "MCtitan", titanCatalog), true, "defaults come from the catalog")

    Settings.setVisible(root, "titan", "raid", "MCtitan", false)
    test.eq(Settings.isVisible(root, "titan", "raid", "MCtitan", titanCatalog), false, "hiding is remembered")
    test.eq(Settings.isVisible(root, "mop", "raid", "MSV", mopCatalog), true,
        "mop uses its explicit independent-instance default")

    Settings.setVisible(root, "mop", "raid", "MSV", false)
    test.eq(Settings.isVisible(root, "mop", "raid", "MSV", mopCatalog), false, "mop hiding is remembered")
    test.eq(Settings.isVisible(root, "titan", "raid", "MCtitan", titanCatalog), false, "mop settings do not affect titan")

    Settings.setVisible(root, "titan", "raid", "MCtitan", true)
    test.eq(Settings.isVisible(root, "titan", "raid", "MCtitan", titanCatalog), true, "re-checking restores the column")

    Settings.setVisible(root, "titan", "raid", "MCtitan", false)
    Settings.setVisible(root, "titan", "resource", "titanShard", false)
    Settings.resetFamily(root, "titan")
    test.eq(Settings.isVisible(root, "titan", "raid", "MCtitan", titanCatalog), true, "reset restores catalog defaults")
    test.eq(Settings.isVisible(root, "titan", "resource", "titanShard", titanCatalog), true, "reset restores every section")
    test.eq(Settings.isVisible(root, "mop", "raid", "MSV", mopCatalog), false,
        "resetting Titan does not change the Mogu'shan preference")

    -- Settings feed the projection, and hiding never deletes snapshot data.
    Settings.setVisible(root, "titan", "resource", "titanShard", false)
    local settingsSnapshot = snapshot({ currencies = { titanShard = 3 } })
    local projected = View.project(input({
        snapshots = { settingsSnapshot },
        visibility = Settings.visibilityFor(root, "titan"),
    }))
    for _, column in ipairs(projected.resource.columns) do
        test.eq(column.id ~= "titanShard", true, "settings hide the column in the projection")
    end
    test.eq(settingsSnapshot.currencies.titanShard, 3, "settings never delete snapshot values")
    test.eq(projected.resource.width < wide.resource.width, true, "settings-driven hiding shrinks the section")

    -- Unknown lookups stay safe and default to the catalog, never to a guess.
    test.eq(Settings.isVisible(root, "titan", "raid", "nope", titanCatalog), false, "unknown column is not visible")
    test.eq(Settings.isVisible(root, "titan", "nope", "MCtitan", titanCatalog), false, "unknown section is not visible")
    test.eq(type(Settings.visibilityFor(root, "nope")), "table", "unknown family yields an empty override set")
    test.eq(Settings.visibilityFor(nil, "titan") ~= nil, true, "missing root is safe")
    Settings.setVisible(root, nil, "raid", "MCtitan", false)
    test.eq(Settings.isVisible(root, "titan", "raid", "MCtitan", titanCatalog), true, "a missing family writes nothing")

    local originalForever = BG.IsForever
    for _, flavor in ipairs({
        { forever = true, default = false },
        { forever = false, default = true },
        { default = true }, -- A missing flavor flag is not Forever.
    }) do
        BG.IsForever = flavor.forever
        local preferenceRoot = {}
        test.eq(Settings.maxLevelOnly(preferenceRoot), flavor.default, "missing settings use the flavor default")
        test.eq(preferenceRoot.settings, nil, "reading the default writes no settings")
        test.eq(Settings.maxLevelOnly(nil), flavor.default, "missing root uses the flavor default")
        test.eq(Settings.maxLevelOnly({ settings = {} }), flavor.default, "untouched settings use the flavor default")
        test.eq(Settings.maxLevelOnly({ settings = "bad" }), flavor.default, "invalid settings use the flavor default")
        test.eq(Settings.maxLevelOnly({ settings = { roleOverviewShowNonMaxLevel = "bad" } }), flavor.default,
            "an invalid legacy type without a new preference uses the flavor default")
        for _, value in ipairs({ true, false }) do
            local legacy = { settings = { roleOverviewShowNonMaxLevel = value } }
            test.eq(Settings.maxLevelOnly(legacy), not value, "legacy booleans retain their meaning on every flavor")
            test.eq(legacy.settings.roleOverviewShowNonMaxLevel, value, "reading never rewrites the legacy key")
            legacy.settings.roleOverviewMaxLevelOnly = value
            test.eq(Settings.maxLevelOnly(legacy), value, "explicit new booleans win over conflicting legacy booleans")
        end
        for _, invalid in ipairs({ "bad", 0, {} }) do
            for _, legacy in ipairs({ true, false, "bad" }) do
                local expected = flavor.default
                if type(legacy) == "boolean" then expected = not legacy end
                test.eq(Settings.maxLevelOnly({ settings = {
                    roleOverviewMaxLevelOnly = invalid, roleOverviewShowNonMaxLevel = legacy,
                } }), expected, "invalid new types fall through to legacy booleans or the flavor default")
            end
            test.eq(Settings.maxLevelOnly({ settings = { roleOverviewMaxLevelOnly = invalid } }), flavor.default,
                "invalid new types without a legacy preference use the flavor default")
        end
        Settings.setMaxLevelOnly(preferenceRoot, true)
        test.eq(preferenceRoot.settings.roleOverviewMaxLevelOnly, true, "checking the box persists true")
        test.eq(Settings.maxLevelOnly(preferenceRoot), true, "the user can select max-level-only on every flavor")
        Settings.setMaxLevelOnly(preferenceRoot, "yes")
        test.eq(Settings.maxLevelOnly(preferenceRoot), true, "invalid values cannot overwrite the preference")
        Settings.setMaxLevelOnly(preferenceRoot, false)
        test.eq(preferenceRoot.settings.roleOverviewMaxLevelOnly, false, "clearing the box persists false")
        test.eq(Settings.maxLevelOnly(preferenceRoot), false, "the filter can be turned off on every flavor")

        -- Exercise preferences through the actual projection, including toggles and reload.
        for _, case in ipairs({
            { settings = {}, expected = flavor.default and 1 or 2 },
            { settings = { roleOverviewShowNonMaxLevel = true }, expected = 2 },
            { settings = { roleOverviewShowNonMaxLevel = false }, expected = 1 },
            { settings = { roleOverviewShowNonMaxLevel = true, roleOverviewMaxLevelOnly = true }, expected = 1 },
            { settings = { roleOverviewShowNonMaxLevel = false, roleOverviewMaxLevelOnly = "bad" }, expected = 1 },
        }) do
            local saved = { settings = case.settings, ownCharacters = levelSnapshots }
            local oldValue = saved.settings.roleOverviewShowNonMaxLevel
            local function projectSaved()
                return View.project(input({ snapshots = saved.ownCharacters, maxLevel = 80,
                    maxLevelOnly = Settings.maxLevelOnly(saved) }))
            end
            test.eq(projectSaved().characterCount, case.expected, "migration preserves explicit choices in the view")
            Settings.setMaxLevelOnly(saved, true)
            test.eq(projectSaved().characterCount, 1, "checking max-level-only filters the view")
            Settings.setMaxLevelOnly(saved, false)
            local reloaded = dofile("Core/BGNext/RoleOverviewSettings.lua")
            test.eq(reloaded.maxLevelOnly(saved), false, "the new false choice survives module reload")
            test.eq(projectSaved().characterCount, 2, "clearing the filter restores leveling characters")
            test.eq(saved.settings.roleOverviewShowNonMaxLevel, oldValue, "migration never rewrites the old key")
            test.eq(saved.ownCharacters, levelSnapshots, "migration preserves the snapshot collection")
            test.eq(levelSnapshots[2].level, 1, "migration preserves the leveling snapshot")
        end
    end
    BG.IsForever = originalForever
    local untouched = {}
    Settings.maxLevelOnly(untouched)
    test.eq(untouched.settings, nil, "reading the new default writes no settings")

    -- Only booleans are stored, so a corrupted save cannot smuggle in data.
    Settings.setVisible(root, "titan", "raid", "MCtitan", "yes")
    test.eq(Settings.isVisible(root, "titan", "raid", "MCtitan", titanCatalog), true, "non-boolean visibility is ignored")

    -- The settings page lists only columns this client can actually read, so a
    -- field with no verified reader is never offered as a checkbox and never
    -- rendered with a guessed value.
    local readableApi = {
        GetNumSavedInstances = function() return 0 end,
        GetSavedInstanceInfo = function() end,
        GetMoney = function() return 0 end,
        GetInventoryItemLink = function() end,
        GetItemInfoInstant = function() end,
        GetProfessions = function() end,
        GetProfessionInfo = function() end,
        UnitHonor = function() return 0 end,
        C_CurrencyInfo = { GetCurrencyInfo = function() return { quantity = 0 } end },
        GetItemCount = function() return 0 end,
    }
    local availability = Settings.availableColumns("titan", titanCatalog, readableApi)
    test.eq(type(availability), "function", "availability is a predicate")
    test.eq(availability("raid", "MCtitan"), true, "raid lock state is readable")
    test.eq(availability("resource", "money"), true, "gold is readable on every client")
    test.eq(availability("resource", "equipmentDetails"), true, "equipment details are readable on every client")
    test.eq(availability("resource", "weapons"), true, "weapon summary is readable on titan")
    test.eq(availability("resource", "trinkets"), true, "trinket summary is readable on titan")
    test.eq(availability("resource", "mainProfession"), true, "professions are readable on titan")
    test.eq(availability("resource", "titanShard"), true, "verified Titan currency is offered")
    test.eq(availability("resource", "legendaryItems"), true, "tracked legendary items are offered")
    test.eq(availability("resource", "nope"), false, "unknown columns are unavailable")
    local unavailable = Settings.availableColumns("titan", titanCatalog, {})
    test.eq(unavailable("raid", "MCtitan"), false, "missing saved-instance APIs hide raid columns")
    test.eq(unavailable("resource", "money"), false, "missing money API hides gold")
    test.eq(unavailable("resource", "equipmentDetails"), false, "missing inventory APIs hide equipment")
    test.eq(unavailable("resource", "mainProfession"), false, "missing profession APIs hide professions")
    test.eq(unavailable("resource", "honor"), false, "missing honor API hides honor")

    local mopCatalogForAvailability = Catalog.forFamily("mop")
    local mopActivityApi = {
        GetNumRandomDungeons = function() return 0 end,
        GetLFGRandomDungeonInfo = function() end,
        GetLFGDungeonRewards = function() return false end,
        GetQuestResetTime = function() return 3600 end,
        GetSubZoneText = function() return "日歌农场" end,
        LOOT_ITEM_SELF = "你获得了物品：%s。",
        C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 7200 end },
        C_QuestLog = { IsQuestFlaggedCompleted = function() return false end },
    }
    local mopAvailability = Settings.availableColumns("mop", mopCatalogForAvailability, mopActivityApi)
    test.eq(mopAvailability("resource", "celestialFirst"), true, "daily first win is offered with the LFG APIs")
    test.eq(mopAvailability("resource", "augustCelestials"), true, "Celestials are offered with quest and reset APIs")
    test.eq(mopAvailability("resource", "ordos"), true, "Ordos is offered with quest and reset APIs")
    test.eq(mopAvailability("resource", "farmHarvest"), true, "farm option is offered with local harvest evidence APIs")
    local missingMopAvailability = Settings.availableColumns("mop", mopCatalogForAvailability, {})
    test.eq(missingMopAvailability("resource", "celestialFirst"), false, "missing LFG APIs hide the daily tracker")
    test.eq(missingMopAvailability("resource", "augustCelestials"), false, "missing quest APIs hide world-boss trackers")
    test.eq(missingMopAvailability("resource", "farmHarvest"), false, "missing self-loot evidence APIs hide farm tracking")

    -- That same predicate drives projection; verified values reach the table.
    local guarded = View.project(input({
        snapshots = { snapshot({ currencies = { titanShard = 7 } }) },
        available = Settings.availableColumns("titan", titanCatalog, readableApi),
    }))
    local hasTitanShard = false
    for _, column in ipairs(guarded.resource.columns) do
        if column.id == "titanShard" then hasTitanShard = true end
    end
    test.eq(hasTitanShard, true, "verified Titan shard column reaches the table")

    -- Destructive clears expose distinct confirmation text naming the scope.
    test.eq(type(Settings.clearDialogText), "function", "clear confirmation text is exposed")
    test.eq(Settings.clearDialogText("family") ~= Settings.clearDialogText("all"), true,
        "family and all clears warn differently")
    test.eq(string.find(Settings.clearDialogText("family"), "当前版本", 1, true) ~= nil, true,
        "family clear names the current version")

    -- The settings page wires the clear and disable controls to the runtime.
    local settingsSource = io.open("Core/BGNext/RoleOverviewSettings.lua", "r")
    local ssrc = settingsSource:read("*a")
    settingsSource:close()
    for _, required in ipairs({ "setEnabled", "isEnabled", "clearFamily", "clearAll", "confirmClear" }) do
        test.eq(string.find(ssrc, required, 1, true) ~= nil, true, "settings page wires " .. required)
    end
end

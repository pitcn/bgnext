return function(test)
    BG = { IsForever = true, IsVanilla = true, BGNext = {} }
    local adapter = dofile("Core/BGNext/SpecializationAdapter.lua")
    test.eq(adapter.detect(), "forever", "Forever retains independent family identity")
    local api = { C_SpecializationInfo = {
        GetSpecialization = function() return 2 end,
        GetSpecializationInfo = function() return 987654, "Fixture specialization" end,
    } }
    test.eq(adapter.resolve("forever", api, "MAGE").specKey, nil, "class-level ID never identifies a talent tree")
    local catalog = dofile("Core/BGNext/EquipmentFilterSpecializations.lua")
    local profiles = dofile("Core/BGNext/EquipmentFilterProfiles.lua")
    local classes = catalog.listClasses("vanilla")
    for _, token in ipairs(classes) do
        local forever, vanilla = catalog.list("forever", token), catalog.list("vanilla", token)
        test.eq(#forever, 3, "Forever presets available: " .. token)
        for index, preset in ipairs(forever) do
            for _, field in ipairs({ "weapon", "armor", "affix", "primaryStat" }) do
                for key, value in pairs(vanilla[index][field]) do
                    test.eq(preset[field][key], value, "Vanilla baseline rule")
                end
                for key, value in pairs(preset[field]) do
                    test.eq(vanilla[index][field][key], value, "no additional rule")
                end
            end
        end
    end
    test.eq(catalog.getDefault("forever", "MAGE", "spec:987654"), nil, "class-level ID is not a preset")
    local function read(path)
        local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
    end
    local function run(source, env)
        local fn = assert(loadstring(source)); setfenv(fn, setmetatable(env, { __index = _G })); return fn()
    end
    local events, callback, frame = {}, nil, {}
    function frame:RegisterEvent(event) events[event] = true end
    function frame:SetScript(kind, fn) self[kind] = fn end
    BG.BGNext.ClientCompat = dofile("Core/BGNext/ClientCompat.lua")
    local env = { BG = BG, CreateFrame = function() return frame end,
        BiaoGe = { playerInfo = { [1] = { Fixture = {} } } }, realmID = 1, player = "Fixture",
        C_SpecializationInfo = api.C_SpecializationInfo }
    env._G = env
    run(assert(read("Core/DB/DB.lua"):match("(local function GetTalent%(_, event%).-)\n            function BG.GetTalentIcon")), env)
    test.eq(events.PLAYER_SPECIALIZATION_CHANGED, true, "legacy playerInfo registers Forever spec event")
    frame.OnEvent(frame, "PLAYER_SPECIALIZATION_CHANGED", "player")
    frame.OnUpdate(frame, 2)
    test.eq(env.BiaoGe.playerInfo[1].Fixture.talent, 2, "spec event refreshes current player talent index")

    local runtime = dofile("Core/BGNext/EquipmentFilterRuntime.lua")
    local profiles = BG.BGNext.EquipmentFilterProfiles
    local model = dofile("Core/BGNext/EquipmentFilter.lua")
    local points = { 5, 31, 0 }
    api.C_SpecializationInfo.GetSpecializationInfo = function(index)
        return 987654, "Tree " .. index, nil, 100 + index, "DAMAGER", 0, points[index]
    end
    test.eq(adapter.resolve("forever", api, "MAGE").specKey, "tree:MAGE:2", "class IDs use points, not identity")
    local defaults, selected = runtime.buildDefaults(adapter, catalog, profiles, "forever", "MAGE", api)
    test.eq(#defaults, 4, "three presets plus conservative class fallback")
    local saved = { equipmentFilters = { [1] = { Fixture = {
        profiles = { custom = { id = "custom", name = "Personal" } },
        order = { "custom" }, selectedId = "custom", selectionMode = "manual" } } } }
    local existing = model.ensureCharacter(saved, 1, "Fixture", defaults, { builtInId = selected })
    test.eq(existing.selectedId, "custom", "upgrade preserves manual selection")
    test.eq(#existing.order, 5, "existing Forever users can manually choose new presets")
    local root = {}
    local live = model.ensureCharacter(root, 1, "Fixture", defaults, { builtInId = selected })
    local ctl = runtime.new({ adapter = adapter, catalog = catalog, model = model, globals = BG, api = api,
        getClassToken = function() return "MAGE" end, getState = function() return live end })
    points = { 31, 5, 0 }
    ctl:onEvent("PLAYER_TALENT_UPDATE"); ctl:flush()
    test.eq(live.selectedId, "forever:MAGE:tree:MAGE:1", "follow switches trees")
    model.selectProfile(live, "forever:MAGE:tree:MAGE:3")
    points = { 5, 31, 0 }
    ctl:onEvent("PLAYER_TALENT_UPDATE"); ctl:flush()
    test.eq(live.selectedId, "forever:MAGE:tree:MAGE:3", "manual choice survives tree change")
    points = { 0, 0, 0 }
    test.eq(adapter.resolve("forever", api, "MAGE").reason, "zero", "unspent points are unknown")
    points = { 10, 10, 0 }
    test.eq(adapter.resolve("forever", api, "MAGE").reason, "tie", "tied points are unknown")
    api.C_SpecializationInfo.GetSpecializationInfo = function() error("unavailable") end
    api.GetTalentTabInfo = function(index) return "Legacy", "Background", nil, nil, index == 3 and 31 or 0 end
    test.eq(adapter.resolve("forever", api, "MAGE").specKey, "tree:MAGE:3", "throwing modern API falls back to legacy points")
    api.GetTalentTabInfo = nil
    test.eq(adapter.resolve("forever", api, "MAGE").specKey, nil, "missing APIs stay safe")
    local fallbackDefaults, fallbackId = runtime.buildDefaults(adapter, catalog, profiles, "forever", "MAGE", {})
    test.eq(#fallbackDefaults, 4, "missing APIs do not empty presets")
    test.eq(fallbackId, "forever:MAGE:class", "unknown initial spec uses class fallback")
    local current, refreshes = 987654, 0
    api.C_SpecializationInfo.GetSpecializationInfo = function() return current, "Fixture specialization" end
    local state = { selectionMode = "follow-spec", selectedId = "custom", profiles = { custom = {} } }
    local model = dofile("Core/BGNext/EquipmentFilter.lua")
    local controller = runtime.new({ adapter = adapter, catalog = catalog, model = model,
        globals = BG, api = api, getClassToken = function() return "MAGE" end,
        getState = function() return state end, refresh = function() refreshes = refreshes + 1 end })
    controller:onEvent("PLAYER_ENTERING_WORLD"); controller:flush()
    local previous = refreshes
    current = 987655
    controller:onEvent("PLAYER_SPECIALIZATION_CHANGED"); controller:flush()
    test.eq(refreshes, previous, "class-level ID change does not invent a tree change")
    test.eq(state.selectedId, "custom", "unmapped specialization preserves selected profile")
    controller:onEvent("PLAYER_TALENT_UPDATE"); controller:flush()
    test.eq(refreshes, previous, "duplicate unchanged events coalesce")

    events = {}
    BG.Init = function(fn) callback = fn end
    BG.realmID, BG.playerName = 1, "Fixture Surname"
    BG.BGNext.DB = { equipmentFilters = {} }
    BG.BGNext.EquipmentFilter = { ensureCharacter = function() end }
    UnitClass = function() return "Mage", "MAGE" end
    local oldCreateFrame = CreateFrame
    CreateFrame = function() return frame end
    dofile("Core/BGNext/EquipmentFilterRuntime.lua")
    callback()
    CreateFrame = oldCreateFrame
    UnitClass = nil
    test.eq(events.PLAYER_SPECIALIZATION_CHANGED, true, "live filter binding registers Forever spec event")
    test.eq(events.ACTIVE_TALENT_GROUP_CHANGED, true, "live filter binding registers talent-group event")

    local tooltip, onEnter = {}, nil
    local label = "无限服专精默认方案待验证，沿用当前方案"
    local uiEnv = { BG = BG, resolveFollowTarget = function() return nil end,
        L = setmetatable({}, { __index = function(_, key) return key end }),
        tipLine = function(_, text) tooltip[#tooltip + 1] = text end,
        followButton = { SetScript = function(_, _, fn) onEnter = fn end },
        GameTooltip = { SetOwner = function() end, Show = function() end,
            AddLine = function(_, text) tooltip[#tooltip + 1] = text end } }
    run(assert(read("Core/BGNext/EquipmentFilterUI.lua"):match('(followButton:SetScript%("OnEnter".-)\n            followButton:SetScript%("OnLeave"')), uiEnv)
    onEnter({})
    test.eq(tooltip[1], label, "Forever explicitly labels unverified defaults")

end

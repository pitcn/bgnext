return function(T)
    local env = setmetatable({}, { __index = _G })
    env.BG = { BGNext = { ClientCompat = { registerEscClose = function() end } } }
    local timers, preview = {}, nil
    local function frame()
        local f = { scripts = {}, visible = false, width = 480, height = 200 }
        function f:SetScript(k, fn) self.scripts[k] = fn end
        function f:GetWidth() return self.width end
        function f:GetHeight() return self.height end
        function f:GetEffectiveScale() return 1 end
        function f:GetRect() return 800, 550, 20, 20 end
        function f:SetSize(w, h) self.width, self.height = w, h end
        function f:Hide() self.visible = false end
        function f:SetShown(v) self.visible = v end
        function f:IsVisible() return self.visible end
        function f:IsMouseOver() return self.hovered == true end
        function f:SetPoint(...) self.point = {...} end
        return setmetatable(f, { __index = function() return function() end end })
    end
    env.UIParent = frame(); env.UIParent:SetSize(1000, 600)
    env.CreateFrame = function(_, name)
        local f = frame()
        if name == "BGNextRoleOverviewFrame" then preview = f end
        return f
    end
    env.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local function flush()
        local pending = timers; timers = {}
        for _, fn in ipairs(pending) do fn() end
    end
    local chunk = assert(loadfile("Core/BGNext/RoleOverviewEntry.lua")); setfenv(chunk, env)
    local entry = chunk()
    local source = frame(); source.visible = true; source.hovered = true
    entry.hoverEnter(source); flush()
    T.eq(preview.point[1], "BOTTOMLEFT", "edge preview uses resolved screen placement")
    T.eq(preview.point[5] + preview.height <= 550, true, "top edge flips below trigger without overlap")
    source.hovered = false
    entry.hoverLeave()
    T.eq(preview.visible, true, "leave grants time to cross into preview")
    preview.hovered = true; preview.scripts.OnEnter(preview); flush()
    T.eq(preview.visible, true, "entering preview cancels close")
    if preview.scripts.OnUpdate then preview.scripts.OnUpdate(preview, 0.3) end
    T.eq(preview.visible, true, "maintenance accepts preview hover")
    preview.hovered = false; preview.scripts.OnLeave(preview); flush()
    T.eq(preview.visible, false, "leaving both closes preview")
    entry.hoverEnter(source, "minimap"); source.hovered = true; flush()
    source.visible = false
    preview.scripts.OnUpdate(preview, 0.3); flush()
    T.eq(preview.visible, false, "hidden third-party host closes preview")
    -- All edges, oversized windows and scale-independent geometry.
    for _, rect in ipairs({ {0,0,20,20}, {980,580,20,20}, {400,290,20,20} }) do
        for _, kind in ipairs({ "minimap", "broker", "footer" }) do
            local p = entry.previewPlacement(rect, 1000, 600, 1100, 700, kind)
            local x,y,w,h = p.x,p.y,1100*p.factor,700*p.factor
            T.eq(x >= 0 and y >= 0 and x+w <= 1000.001 and y+h <= 600.001, true, "preview fits viewport")
            T.eq(x+w <= rect[1] or x >= rect[1]+rect[3] or y+h <= rect[2] or y >= rect[2]+rect[4], true,
                "preview avoids host even when resized")
        end
    end
end

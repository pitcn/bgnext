-- mockOpts.masks: true adds CreateMaskTexture/AddMaskTexture; "error" makes CreateMaskTexture raise.
return function(mockOpts)
    mockOpts = mockOpts or {}
    local created = 0

    local function region(kind)
        local r = { kind = kind, shown = true, alpha = 1, points = {} }
        function r:Show() self.shown = true end
        function r:Hide() self.shown = false end
        function r:IsShown() return self.shown end
        function r:SetShown(v) self.shown = v and true or false end
        function r:SetAlpha(a) self.alpha = a end
        function r:GetAlpha() return self.alpha end
        function r:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function r:SetAllPoints(target) self.points = { { "ALL", target } } end
        function r:ClearAllPoints() self.points = {} end
        function r:GetNumPoints() return #self.points end
        function r:GetPoint(i) return unpack(self.points[i]) end
        function r:SetWidth(w) self.width = w end
        function r:SetHeight(h) self.height = h end
        function r:SetSize(w, h) self.width, self.height = w, h end
        function r:GetWidth() return self.width or 0 end
        function r:GetHeight() return self.height or 0 end
        function r:GetObjectType() return self.objectType or kind end
        function r:GetParent() return self.parent end
        return r
    end

    local function texture(layer, sub)
        created = created + 1
        local t = region("texture")
        t.layer, t.sub = layer, sub
        function t:SetColorTexture(r, g, b, a) self.color = { r, g, b, a }; self.file = nil end
        function t:SetTexture(file, h, v, filter)
            if mockOpts.badFile and file and file:find(mockOpts.badFile, 1, true) then
                -- dropFailed: forget the half-built texture so legacy index-based suites see only the fallback.
                if mockOpts.dropFailed and self.owner then
                    for i, other in ipairs(self.owner.textures) do
                        if other == self then table.remove(self.owner.textures, i) break end
                    end
                end
                error("bad texture file")
            end
            if filter and mockOpts.noFilter then error("filter unsupported") end
            self.file, self.hwrap, self.vwrap, self.filter, self.color = file, h, v, filter, nil
            self.setTextureCalls = (self.setTextureCalls or 0) + 1
        end
        if mockOpts.snap then
            function t:SetSnapToPixelGrid(v) self.snapGrid = v end
            function t:SetTexelSnappingBias(v) self.snapBias = v end
        end
        function t:GetTexture() return self.file end
        function t:SetTexCoord(...) self.coords = { ... } end
        function t:GetTexCoord() return unpack(self.coords or { 0, 0, 0, 1, 1, 0, 1, 1 }) end
        function t:SetVertexColor(...) self.vertex = { ... } end
        function t:GetVertexColor() return unpack(self.vertex or { 1, 1, 1, 1 }) end
        if mockOpts.masks then
            function t:AddMaskTexture(mask) self.masks = self.masks or {}; self.masks[#self.masks + 1] = mask end
        end
        function t:SetDrawLayer(l, s) self.layer, self.sub = l, s end
        function t:GetDrawLayer() return self.layer, self.sub end
        return t
    end

    local function fontString()
        created = created + 1
        local fs = region("font")
        fs.font = { "Fonts\\CLASSIC.TTF", 11, "" }
        fs.color = { 1, 0.82, 0, 1 }
        function fs:SetFont(path, size, flags) self.font = { path, size, flags } end
        function fs:GetFont() return unpack(self.font) end
        function fs:SetText(text) self.text = text end
        function fs:GetText() return self.text end
        function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
        function fs:GetTextColor() return unpack(self.color) end
        function fs:SetJustifyH() end
        function fs:GetStringWidth() return #(self.text or "") * 3 end
        function fs:GetStringHeight() return self.font[2] or 12 end
        function fs:SetWordWrap(v) self.wrap = v end
        function fs:CanWordWrap() return self.wrap end
        return fs
    end

    local function frame(opts)
        opts = opts or {}
        local f = region("frame")
        f.width, f.height = opts.width or 200, opts.height or 100
        f.textures, f.fonts, f.maskTextures = {}, {}, {}
        if mockOpts.masks then
            function f:CreateMaskTexture()
                if mockOpts.masks == "error" then error("no mask support") end
                local m = region("mask")
                function m:SetTexture(file, h, v) self.file, self.hwrap, self.vwrap = file, h, v end
                self.maskTextures[#self.maskTextures + 1] = m
                return m
            end
        end
        function f:CreateTexture(_, layer, _, sub)
            local t = texture(layer, sub)
            t.owner = self
            self.textures[#self.textures + 1] = t
            return t
        end
        function f:CreateFontString()
            local fs = fontString()
            self.fonts[#self.fonts + 1] = fs
            return fs
        end
        if opts.backdrop then
            f.bdColor = { 0.1, 0.2, 0.3, 0.8 }
            f.bdBorder = { 0.5, 0.5, 0.5, 1 }
            function f:GetBackdropColor() return unpack(self.bdColor) end
            function f:SetBackdropColor(r, g, b, a) self.bdColor = { r, g, b, a } end
            function f:GetBackdropBorderColor() return unpack(self.bdBorder) end
            function f:SetBackdropBorderColor(r, g, b, a) self.bdBorder = { r, g, b, a } end
        end
        if opts.button then
            f.normal, f.pushed, f.highlight, f.disabled =
                texture("ARTWORK"), texture("ARTWORK"), texture("HIGHLIGHT"), texture("ARTWORK")
            f.normal:SetTexture("Native\\Normal")
            function f:GetNormalTexture() return self.normal end
            function f:GetPushedTexture() return self.pushed end
            function f:GetHighlightTexture() return self.highlight end
            function f:GetDisabledTexture() return self.disabled end
            function f:SetHighlightTexture() end
        end
        if opts.check then
            f.checked = texture("OVERLAY", 0)
            f.checked:SetTexture("Native\\Check")
            f.checked:SetTexCoord(0.1, 0.1, 0.1, 0.9, 0.9, 0.1, 0.9, 0.9)
            f.checked:SetVertexColor(0.2, 1, 0.2, 1)
            f.checked:SetPoint("CENTER", f, "CENTER", 1, 2)
            f.disabledChecked = texture("OVERLAY", 0)
            function f:GetCheckedTexture() return self.checked end
            function f:GetDisabledCheckedTexture() return self.disabledChecked end
        end
        f.children, f.regions, f.scripts = {}, {}, {}
        f.objectType = opts.check and "CheckButton" or (opts.button and "Button" or "Frame")
        f.enabled = true
        function f:GetChildren() return unpack(self.children) end
        function f:GetRegions() return unpack(self.regions) end
        function f:HookScript(event, fn)
            local old = self.scripts[event]
            self.scripts[event] = function(...) if old then old(...) end; fn(...) end
        end
        function f:SetScript(event, fn) self.scripts[event] = fn end
        function f:IsEnabled() return self.enabled end
        function f:SetEnabled(v) self.enabled = v end
        function f:GetChecked() return self.value end
        function f:SetChecked(v) self.value = v end
        function f:GetFontString() return self.Text end
        function f:GetHitRectInsets() return unpack(self.hit or {0,0,0,0}) end
        function f:SetHitRectInsets(...) self.hit = {...} end
        return f
    end

return { frame = frame, texture = texture, font = fontString }
end

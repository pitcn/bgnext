-- The shipped toggle textures (tools/gen-toggle-textures.py): valid power-of-two 32-bit
-- TGAs, pure white RGB, transparent margin, opaque centre and a real anti-aliased edge.
return function(test)
    local function u16(s, i) return s:byte(i) + s:byte(i + 1) * 256 end

    local function load(name, label)
        local handle = io.open("Media/textures/" .. name, "rb")
        test.eq(handle ~= nil, true, label .. "file exists")
        if not handle then return end
        local data = handle:read("*a"); handle:close()
        local kind, w, h, bpp, desc = data:byte(3), u16(data, 13), u16(data, 15), data:byte(17), data:byte(18)
        test.eq(data:byte(1) .. "/" .. data:byte(2), "0/0", label .. "no image id and no colour map")
        test.eq(kind, 2, label .. "uncompressed true-colour TGA")
        test.eq(bpp, 32, label .. "32 bits per pixel")
        test.eq(desc % 16, 8, label .. "8 alpha bits")
        test.eq(#data, 18 + w * h * 4, label .. "pixel data size matches the header")
        local topFirst = math.floor(desc / 32) % 2 == 1
        local function pixel(x, y) -- x, y from the top-left; returns b, g, r, a
            local row = topFirst and y or (h - 1 - y)
            return data:byte(19 + (row * w + x) * 4, 22 + (row * w + x) * 4)
        end
        return { w = w, h = h, pixel = pixel }
    end

    local function pow2(n) return n > 0 and math.floor(math.log(n) / math.log(2) + 0.5) % 1 == 0 and 2 ^ math.floor(math.log(n) / math.log(2) + 0.5) == n end

    local specs = { ["toggle-pill.tga"] = { 128, 64 }, ["toggle-knob.tga"] = { 64, 64 } }
    for name, size in pairs(specs) do
        local label = name .. ": "
        local img = load(name, label)
        if img then
            test.eq(img.w .. "x" .. img.h, size[1] .. "x" .. size[2], label .. "size")
            test.eq(pow2(img.w) and pow2(img.h), true, label .. "power-of-two dimensions")
            local white, edge, levels, margin = true, {}, 0, true
            for y = 0, img.h - 1 do
                for x = 0, img.w - 1 do
                    local b, g, r, a = img.pixel(x, y)
                    if r ~= 255 or g ~= 255 or b ~= 255 then white = false end
                    if a > 0 and a < 255 and not edge[a] then edge[a] = true; levels = levels + 1 end
                    if (x == 0 or y == 0 or x == img.w - 1 or y == img.h - 1) and a ~= 0 then margin = false end
                end
            end
            test.eq(white, true, label .. "RGB is pure white everywhere")
            test.eq(margin, true, label .. "one-texel transparent margin on every side")
            local _, _, _, corner = img.pixel(0, 0)
            test.eq(corner, 0, label .. "corner is transparent")
            local _, _, _, centre = img.pixel(img.w / 2, img.h / 2)
            test.eq(centre, 255, label .. "centre is opaque")
            test.eq(levels >= 16, true, label .. "edge has many intermediate alpha levels (anti-aliased)")
        end
    end
end

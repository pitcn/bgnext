local T = { passed = 0, failed = 0 }

-- Standalone UI suites start after login and load this runtime dependency too.
function T.loadClientCompat()
    local previous = IsLoggedIn
    IsLoggedIn = function() return true end
    local result = dofile("Core/BGNext/ClientCompat.lua")
    IsLoggedIn = previous
    return result
end

function T.eq(actual, expected, label)
    if actual ~= expected then
        error((label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

function T.run(name, fn)
    local ok, err = pcall(fn, T)
    if ok then
        T.passed = T.passed + 1
    else
        T.failed = T.failed + 1
        io.stderr:write(name .. ": " .. err .. "\n")
    end
end

return T

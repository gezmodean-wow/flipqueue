-- test/currentrealm_spec.lua
-- Headless coverage for ns:IsCurrentRealm (FQ-107).
--
-- Run from the repo root with stock Lua 5.1:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" test/currentrealm_spec.lua
--
-- Requested (#107): the Deal Finder should show which realm option is the
-- one the player is logged into. The UI marks cells and research rows via
-- ns:IsCurrentRealm, which rides on ns:RealmMatches so connected realms
-- (same Auction House) count as "here" too and cluster strings work.

dofile("test/wow_shim.lua")

local passed, failed = 0, 0
local function check(label, got, want)
    if got == want then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("  FAIL %s\n       got:  %s\n       want: %s",
            label, tostring(got), tostring(want)))
    end
end

local ns = {}
assert(loadfile("Core.lua"))("FlipQueue", ns)
check("helper is exposed", type(ns.IsCurrentRealm), "function")

-- Connected-realm groups, keyed the way RealmData builds REALM_LOOKUP.
local function Lookup(groups)
    local t = {}
    for id, names in ipairs(groups) do
        for _, n in ipairs(names) do t[ns:NormalizeRealmKey(n)] = id end
    end
    return t
end
ns.REALM_LOOKUP = Lookup({
    { "Thrall", "Kargath", "Ambossar" },
    { "Argent Dawn" },
    { "Confrérie du Thorium", "Les Sentinelles" },
})

print("no realm to compare against")
GetRealmName = nil
check("no GetRealmName: false", ns:IsCurrentRealm("Thrall"), false)
GetRealmName = function() return "" end
check("empty realm name: false", ns:IsCurrentRealm("Thrall"), false)

print("on Thrall")
GetRealmName = function() return "Thrall" end
check("nil option: false", ns:IsCurrentRealm(nil), false)
check("empty option: false", ns:IsCurrentRealm(""), false)
check("exact match", ns:IsCurrentRealm("Thrall"), true)
check("case and spacing folded", ns:IsCurrentRealm("thrall "), true)
check("connected realm counts as here", ns:IsCurrentRealm("Kargath"), true)
check("cluster string containing here", ns:IsCurrentRealm("Thrall, Kargath, Ambossar"), true)
check("cluster string of connected realms only", ns:IsCurrentRealm("Kargath, Ambossar"), true)
check("unrelated realm", ns:IsCurrentRealm("Argent Dawn"), false)
check("unrelated cluster", ns:IsCurrentRealm("Argent Dawn, Les Sentinelles"), false)
check("unknown realm", ns:IsCurrentRealm("Nowhere"), false)

print("on an accented realm")
GetRealmName = function() return "Confrérie du Thorium" end
check("accent-insensitive match", ns:IsCurrentRealm("Confrerie du Thorium"), true)
check("connected via accented group", ns:IsCurrentRealm("Les Sentinelles"), true)
check("different group", ns:IsCurrentRealm("Thrall"), false)

print("without a realm lookup table")
ns.REALM_LOOKUP = nil
GetRealmName = function() return "Thrall" end
check("exact still matches without lookup", ns:IsCurrentRealm("Thrall"), true)
check("connected realm unknown without lookup", ns:IsCurrentRealm("Kargath"), false)

GetRealmName = nil
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end

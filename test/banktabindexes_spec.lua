-- test/banktabindexes_spec.lua
-- Headless coverage for the bank / warbank bag-index resolver (FQ-294).
--
-- Run from the repo root with stock Lua 5.1:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" test/banktabindexes_spec.lua
--
-- Reported (#293 / #294): on patch 12.1.7 Pull Bank printed "Nothing to
-- pull" although the generator saw every warbank item. 12.1.7 grew the
-- character bank to nine tabs (bag IDs 6-14) and moved the warbank tabs to
-- 15-23; Core.lua carried literal {6..11} / {12..16} tables, so the pull
-- planner walked character-bank tabs 7-9 and only the first two warbank tabs.
-- Core.lua now resolves both tables out of Enum.BagIndex by name, with the
-- pre-12.1.7 values as the fallback when the names are absent.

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

local function join(t)
    local out = {}
    for i, v in ipairs(t) do out[i] = tostring(v) end
    return table.concat(out, ",")
end

-- Load Core.lua against a given global Enum and hand back the namespace.
-- Core.lua resolves ns.BANK_TABS / ns.WARBANK_TABS and the BankKindForBag
-- lookup at load time, so each enum shape gets its own load.
local function LoadCore(enum)
    Enum = enum
    local ns = {}
    assert(loadfile("Core.lua"))("FlipQueue", ns)
    return ns
end

local function BagIndex(numCharTabs, firstAccountTab, numAccountTabs, legacyNames)
    local e = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5 }
    for i = 1, numCharTabs do e["CharacterBankTab_" .. i] = 5 + i end
    for i = 1, numAccountTabs do e["AccountBankTab_" .. i] = firstAccountTab + i - 1 end
    if legacyNames then
        for i = 1, 7 do e["BankBag_" .. i] = 5 + i end
    end
    return e
end

-- 12.1.7: nine character tabs at 6-14, nine account tabs at 15-23.
local ENUM_12_1_7 = { BagIndex = BagIndex(9, 15, 9), BankType = { Character = 0, Account = 2 } }
-- 11.2 through 12.1.5: six character tabs at 6-11, five account tabs at 12-16.
local ENUM_12_1_5 = { BagIndex = BagIndex(6, 12, 5), BankType = { Character = 0, Account = 2 } }

--------------------------
-- Pure resolver
--------------------------
print("ResolveBankTabIndexes")
do
    local ns = LoadCore(nil)
    check("resolver is exposed", type(ns.ResolveBankTabIndexes), "function")

    local bank, wb = ns.ResolveBankTabIndexes(ENUM_12_1_7.BagIndex)
    check("12.1.7 character bank tabs", join(bank), "6,7,8,9,10,11,12,13,14")
    check("12.1.7 warbank tabs", join(wb), "15,16,17,18,19,20,21,22,23")

    bank, wb = ns.ResolveBankTabIndexes(ENUM_12_1_5.BagIndex)
    check("12.1.5 character bank tabs", join(bank), "6,7,8,9,10,11")
    check("12.1.5 warbank tabs", join(wb), "12,13,14,15,16")

    bank, wb = ns.ResolveBankTabIndexes(nil)
    check("no enum: legacy bank fallback", join(bank), "6,7,8,9,10,11")
    check("no enum: legacy warbank fallback", join(wb), "12,13,14,15,16")

    bank, wb = ns.ResolveBankTabIndexes({})
    check("empty enum: legacy bank fallback", join(bank), "6,7,8,9,10,11")
    check("empty enum: legacy warbank fallback", join(wb), "12,13,14,15,16")

    -- Pre-11.2 names (BankBag_N) are not the tab system and must not be
    -- mistaken for it; the legacy fallback applies.
    bank, wb = ns.ResolveBankTabIndexes(BagIndex(0, 13, 5, true))
    check("BankBag_N names ignored for the bank", join(bank), "6,7,8,9,10,11")
    check("account tabs still read beside BankBag_N", join(wb), "13,14,15,16,17")

    -- A gap in the numbering ends the run rather than skipping it, so the
    -- settings index i always lines up with Syndicator's tab index.
    local gappy = BagIndex(9, 15, 9)
    gappy.AccountBankTab_4 = nil
    bank, wb = ns.ResolveBankTabIndexes(gappy)
    check("gap in AccountBankTab_N stops the run", join(wb), "15,16,17")

    -- Non-numeric values are treated as missing.
    local junk = BagIndex(9, 15, 9)
    junk.CharacterBankTab_3 = "nope"
    bank = ns.ResolveBankTabIndexes(junk)
    check("non-number entry stops the run", join(bank), "6,7")

    -- Returned tables are fresh copies, not the module's fallback constants.
    local b1 = ns.ResolveBankTabIndexes(nil)
    local b2 = ns.ResolveBankTabIndexes(nil)
    check("fallback tables are distinct copies", b1 ~= b2, true)
end

--------------------------
-- Load-time resolution and BankKindForBag
--------------------------
print("load-time tables and BankKindForBag")
do
    local ns = LoadCore(ENUM_12_1_7)
    check("12.1.7 ns.BANK_TABS", join(ns.BANK_TABS), "6,7,8,9,10,11,12,13,14")
    check("12.1.7 ns.WARBANK_TABS", join(ns.WARBANK_TABS), "15,16,17,18,19,20,21,22,23")
    check("12.1.7: bag 12 is character bank", ns:BankKindForBag(12), "bank")
    check("12.1.7: bag 14 is character bank", ns:BankKindForBag(14), "bank")
    check("12.1.7: bag 15 is warbank", ns:BankKindForBag(15), "warbank")
    check("12.1.7: bag 23 is warbank", ns:BankKindForBag(23), "warbank")
    check("12.1.7: bag 24 is nothing", ns:BankKindForBag(24), nil)
    check("-1 (legacy main bank) is character bank", ns:BankKindForBag(-1), "bank")
    check("backpack is nothing", ns:BankKindForBag(0), nil)
    check("reagent bag is nothing", ns:BankKindForBag(5), nil)
    check("non-number is nothing", ns:BankKindForBag("12"), nil)
    check("nil is nothing", ns:BankKindForBag(nil), nil)
end
do
    local ns = LoadCore(ENUM_12_1_5)
    check("12.1.5 ns.BANK_TABS", join(ns.BANK_TABS), "6,7,8,9,10,11")
    check("12.1.5 ns.WARBANK_TABS", join(ns.WARBANK_TABS), "12,13,14,15,16")
    check("12.1.5: bag 12 is warbank", ns:BankKindForBag(12), "warbank")
    check("12.1.5: bag 11 is character bank", ns:BankKindForBag(11), "bank")
    check("12.1.5: bag 17 is nothing", ns:BankKindForBag(17), nil)
end
do
    local ns = LoadCore(nil)
    check("no Enum: ns.BANK_TABS falls back", join(ns.BANK_TABS), "6,7,8,9,10,11")
    check("no Enum: ns.WARBANK_TABS falls back", join(ns.WARBANK_TABS), "12,13,14,15,16")
    check("no Enum: bag 16 is warbank", ns:BankKindForBag(16), "warbank")
end

--------------------------
-- Consumers follow the tables
--------------------------
print("consumers")
do
    -- DB.lua's GetEnabledWarbankTabs / GetEnabledBankTabs iterate the
    -- resolved tables, so a 12.1.7 enum must flow through to the bag IDs the
    -- pull planner walks, with the 1-based toggle index unchanged.
    local ns = LoadCore(ENUM_12_1_7)
    ns.db = { settings = { pullTabs = { warbank = { [2] = false }, bank = {} } } }
    assert(loadfile("DB.lua"))("FlipQueue", ns)
    -- DB.lua defines ns:GetCharKey over UnitName/GetRealmName, which the shim
    -- does not provide; pin the key after the load.
    ns.GetCharKey = function() return "Tester-Realm" end
    check("enabled warbank tabs skip toggled-off tab 2", join(ns:GetEnabledWarbankTabs()),
        "15,17,18,19,20,21,22,23")
    check("enabled bank tabs default to all nine", join(ns:GetEnabledBankTabs()),
        "6,7,8,9,10,11,12,13,14")
end

Enum = nil
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end

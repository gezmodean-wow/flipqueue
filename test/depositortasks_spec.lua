-- test/depositortasks_spec.lua
-- Headless coverage for TodoList:GetDepositorTasks (FQ-142).
--
-- Run from the repo root with stock Lua 5.1:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" test/depositortasks_spec.lua
--
-- A player saw the bank popup plan a deposit his to-do view never showed:
-- the task was assigned to another character and he was only its depositor,
-- and every per-character view filters by assignee. The mini view now lists
-- those through this accessor, which must agree with the bank planner's
-- predicate (Tracker:BuildDepositOps path 1) and stop listing an item once
-- it has reached the warbank.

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

local ns = { TodoList = {} }
ns.COLORS = setmetatable({}, {__index = function() return "" end})
function ns:Print() end
function ns:PrintDebug() end
function ns:GetCharKey() return "Buyer-Kargath" end
ns.db = { settings = {}, imports = {}, todoLists = {}, characters = {}, log = {} }

assert(loadfile("TodoList.lua"))("FlipQueue", ns)
local TL = ns.TodoList
check("accessor exists", type(TL.GetDepositorTasks), "function")

local function T(over)
    local t = { status = "pending", action = "sell", name = "Widget", itemKey = "1;;",
                assignedChar = "Seller-Thrall", targetRealm = "Thrall", source = "unavailable" }
    for k, v in pairs(over) do t[k] = v end
    return t
end

print("no list")
check("no active list: empty", #TL:GetDepositorTasks("Buyer-Kargath"), 0)

ns.db.todoLists.active = { tasks = {
    T({ name = "Owed, in my bags",      depositFrom = "Buyer-Kargath" }),                      -- 1 listed
    T({ name = "Already deposited",     depositFrom = "Buyer-Kargath", source = "warbank" }),  -- 2 not
    T({ name = "Someone else deposits", depositFrom = "Other-Elune" }),                        -- 3 not
    T({ name = "My own sell task",      depositFrom = "Buyer-Kargath", assignedChar = "Buyer-Kargath" }), -- 4 not
    T({ name = "Done",                  depositFrom = "Buyer-Kargath", status = "completed" }),-- 5 not
    T({ name = "Plain sell elsewhere" }),                                                      -- 6 not
    T({ name = "Owed, still in bank",   depositFrom = "Buyer-Kargath", source = "bank" }),     -- 7 listed
} }

print("depositor view")
local got = TL:GetDepositorTasks("Buyer-Kargath")
check("two tasks owed", #got, 2)
check("first is index 1", got[1] and got[1].taskIndex, 1)
check("second is index 7", got[2] and got[2].taskIndex, 7)
check("entry carries the task item", got[1] and got[1].item and got[1].item.name, "Owed, in my bags")
check("other character owes nothing here", #TL:GetDepositorTasks("Seller-Thrall"), 0)
check("third party sees only its own", #TL:GetDepositorTasks("Other-Elune"), 1)

print("assignee view unchanged")
local mine = TL:GetCharacterTasks("Buyer-Kargath")
check("assignee list still only assigned tasks", #mine, 1)
check("assignee list holds the own sell task", mine[1] and mine[1].item.name, "My own sell task")

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end

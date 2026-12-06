-- test/generatorasync_spec.lua
-- Headless coverage for the async generator's failure path (FQ-299).
--
-- Run from the repo root with stock Lua 5.1:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" test/generatorasync_spec.lua
--
-- A player's To-Do Generator stopped drawing half way through step 3 with
-- nothing in the debug log: the generator raised, the error went only to
-- the (hidden) Blizzard error frame, and nothing told us what happened.
-- The pump must now write the error to the debug log, still report
-- completion with a nil preview exactly once, and keep later pumps quiet
-- once the run is cancelled.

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
local debugLines = {}
function ns:Print() end
function ns:PrintDebug(msg) debugLines[#debugLines + 1] = tostring(msg) end
function ns:GetCharKey() return "Main-Sargeras" end
ns.db = { settings = {}, imports = {}, todoLists = {}, characters = {}, log = {} }

assert(loadfile("TodoList.lua"))("FlipQueue", ns)
assert(loadfile("TodoGenerator.lua"))("FlipQueue", ns)
check("async entry exists", type(ns.TodoList.GenerateTodoListAsync), "function")

local errorHandlerCalls = {}
geterrorhandler = function()
    return function(err) errorHandlerCalls[#errorHandlerCalls + 1] = tostring(err) end
end

local function lastDebug()
    return debugLines[#debugLines] or ""
end

print("generator raises inside the coroutine")
do
    ns.TodoList.GenerateTodoList = function() error("boom: attempt to index a nil value") end
    debugLines, errorHandlerCalls = {}, {}
    local completions, lastPreview, progressCalls = 0, "unset", 0
    ns.TodoList:GenerateTodoListAsync("fpScanner", { "gold" }, {},
        function() progressCalls = progressCalls + 1 end,
        function(preview) completions = completions + 1; lastPreview = preview end)
    check("onComplete fired once", completions, 1)
    check("onComplete got nil preview", lastPreview, nil)
    check("no progress reported", progressCalls, 0)
    check("error reached the Blizzard handler", #errorHandlerCalls, 1)
    check("error written to the debug log",
        lastDebug():find("^%[Generate%] failed: ") ~= nil, true)
    check("debug line carries the message",
        lastDebug():find("boom: attempt to index a nil value", 1, true) ~= nil, true)
end

print("generator succeeds")
do
    ns.TodoList.GenerateTodoList = function() return { items = {}, name = "ok" } end
    debugLines, errorHandlerCalls = {}, {}
    local completions, lastPreview = 0, nil
    ns.TodoList:GenerateTodoListAsync("fpScanner", { "gold" }, {}, nil,
        function(preview) completions = completions + 1; lastPreview = preview end)
    check("onComplete fired once", completions, 1)
    check("preview handed back", lastPreview and lastPreview.name, "ok")
    check("nothing logged on success", #debugLines, 0)
    check("error handler untouched", #errorHandlerCalls, 0)
end

print("cancelled run stays silent")
do
    -- Yield once so the run is still alive when it is cancelled; the shim's
    -- C_Timer.After runs callbacks synchronously, so block the re-pump by
    -- replacing it for this case.
    local queued = {}
    local realAfter = C_Timer.After
    C_Timer.After = function(_, fn) queued[#queued + 1] = fn end
    ns.TodoList.GenerateTodoList = function()
        coroutine.yield()
        error("late boom")
    end
    debugLines, errorHandlerCalls = {}, {}
    local completions = 0
    local run = ns.TodoList:GenerateTodoListAsync("fpScanner", { "gold" }, {}, nil,
        function() completions = completions + 1 end)
    check("first pump parked a re-pump", #queued, 1)
    run.Cancel()
    queued[1]()
    check("cancelled: no completion", completions, 0)
    check("cancelled: nothing logged", #debugLines, 0)
    check("cancelled: error handler untouched", #errorHandlerCalls, 0)
    C_Timer.After = realAfter
end

geterrorhandler = nil
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end

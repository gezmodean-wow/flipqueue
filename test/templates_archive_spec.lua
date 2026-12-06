-- test/templates_archive_spec.lua
-- Headless coverage for the template and archive helpers (FQ-189, FQ-157).
--
-- Run from the repo root with stock Lua 5.1:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" test/templates_archive_spec.lua
--
-- The Regenerate track has read db.todoLists.templates since #187 and the
-- archive since #198, but nothing wrote a template and nothing showed the
-- archive. These helpers back the new Lists-page affordances: snapshots
-- must strip runtime state, template names must stay unique, and restoring
-- an archived list must copy it rather than move it.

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
function ns:GetCharKey() return "Me-Realm" end
ns.db = { settings = {}, imports = {}, todoLists = { upcoming = {}, templates = {}, archive = {} }, characters = {}, log = {} }

assert(loadfile("TodoList.lua"))("FlipQueue", ns)
local TL = ns.TodoList

local function List(name, n, over)
    local tasks = {}
    for i = 1, n do
        local t = { itemKey = tostring(i) .. ";;", name = "Item " .. i, status = "completed",
                    failReason = "x", completedAt = 123, attempts = 3, assignedChar = "Me-Realm",
                    expectedPrice = i * 100 }
        for k, v in pairs(over or {}) do t[k] = v end
        tasks[i] = t
    end
    return { name = name, importType = "fp", tasks = tasks, createdAt = 1 }
end

print("save template")
check("empty name refused", TL:SaveTemplate("   ", List("A", 2)), nil)
check("empty list refused", TL:SaveTemplate("Empty", List("E", 0)), nil)
check("saves and trims the name", TL:SaveTemplate("  Weekly flips ", List("Weekly", 3)), "Weekly flips")
local t = TL:GetTemplates()["Weekly flips"]
check("template stored", t and t.name, "Weekly flips")
check("task count kept", t and #t.tasks, 3)
check("status reset to pending", t and t.tasks[1].status, "pending")
check("failReason stripped", t and t.tasks[1].failReason, nil)
check("completedAt stripped", t and t.tasks[1].completedAt, nil)
check("attempts reset", t and t.tasks[1].attempts, 0)
check("price kept", t and t.tasks[2].expectedPrice, 200)
check("importType kept", t and t.importType, "fp")
check("savedAt set", type(t and t.savedAt), "number")

local src = List("Weekly", 3)
TL:SaveTemplate("Weekly flips", src)
src.tasks[1].name = "Mutated"
check("snapshot is a copy, not a reference", TL:GetTemplates()["Weekly flips"].tasks[1].name, "Item 1")

print("names, rename, delete")
TL:SaveTemplate("alpha", List("a", 1))
TL:SaveTemplate("Zeta", List("z", 1))
local names = TL:GetTemplateNames()
check("three names", #names, 3)
check("sorted case-insensitively", table.concat(names, ","), "alpha,Weekly flips,Zeta")
check("rename to empty refused", TL:RenameTemplate("alpha", "  "), false)
check("rename onto existing refused", TL:RenameTemplate("alpha", "Zeta"), false)
check("rename unknown refused", TL:RenameTemplate("nope", "x"), false)
check("rename works", TL:RenameTemplate("alpha", "Beta"), true)
check("old key gone", TL:GetTemplates()["alpha"], nil)
check("new key present with name field", TL:GetTemplates()["Beta"] and TL:GetTemplates()["Beta"].name, "Beta")
check("delete unknown false", TL:DeleteTemplate("nope"), false)
check("delete works", TL:DeleteTemplate("Beta"), true)
check("two left", #TL:GetTemplateNames(), 2)

print("queue a template")
check("unknown template not queued", TL:QueueTemplate("nope"), nil)
check("queued at index 1", TL:QueueTemplate("Weekly flips"), 1)
local q = ns.db.todoLists.upcoming[1]
check("queued list named after template", q.name, "Weekly flips")
check("queued tasks pending", q.tasks[3].status, "pending")
q.tasks[1].name = "Changed in queue"
check("queue copy independent of template", TL:GetTemplates()["Weekly flips"].tasks[1].name, "Item 1")

print("archive")
check("archive empty", #TL:GetArchivedLists(), 0)
TL:ArchiveList(List("Old one", 2), "completed")
TL:ArchiveList(List("Newer", 4), "discarded")
local arc = TL:GetArchivedLists()
check("two archived, newest first", arc[1].list.name, "Newer")
check("reason kept", arc[1].reason, "discarded")
check("restore unknown nil", TL:RestoreArchivedList(9), nil)
check("restore returns queue index", TL:RestoreArchivedList(2), 2)
local r = ns.db.todoLists.upcoming[2]
check("restored name", r.name, "Old one")
check("restored tasks pending", r.tasks[1].status, "pending")
check("restored failReason stripped", r.tasks[1].failReason, nil)
check("archive entry kept after restore", #TL:GetArchivedLists(), 2)
check("delete archived unknown false", TL:DeleteArchivedList(9), false)
check("delete archived works", TL:DeleteArchivedList(1), true)
check("one archived left", TL:GetArchivedLists()[1].list.name, "Old one")

print("regenerate sources still see templates and archive")
local kinds = {}
for _, s in ipairs(TL:GetRegenSources()) do kinds[s.kind] = (kinds[s.kind] or 0) + 1 end
check("templates offered", kinds.template, 2)
check("archive offered", kinds.archive, 1)
check("queued offered", kinds.queued, 2)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end

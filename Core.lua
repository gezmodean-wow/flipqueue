-- Core.lua
-- Addon namespace, constants, utilities, saved variables init
local addonName, ns = ...

ns.ADDON_NAME = "FlipQueue"
-- @project-version@ is replaced by the CurseForge / Wago / BigWigs packager
-- on release. The packager normally substitutes the bare version number
-- (e.g. "0.12.0-alpha10") but some toolchains include the leading "v" from
-- the git tag (e.g. "v0.12.0-alpha10") — strip it here so display code
-- always prepends "v" cleanly without producing "vv0.12.0-alpha10".
local tocVersion = C_AddOns and C_AddOns.GetAddOnMetadata(addonName, "Version") or "dev"
if tocVersion:find("@") then
    ns.VERSION = "dev"
else
    ns.VERSION = tocVersion:gsub("^v", "")
end

-- Cogworks suite library (fetched via .pkgmeta external at package time from
-- github.com/gezmodean-wow/cogworks tag v0.1.0). Cache the library reference
-- on the namespace so other files don't repeat the LibStub lookup, and
-- register FlipQueue with the shared addon registry so sibling cogs can
-- enumerate us. The `true` second arg to GetLibrary returns nil if missing
-- instead of erroring — staying defensive means a bad install doesn't brick
-- the whole addon, just the Cogworks event fan-out.
--
-- Prefix keeps the legacy "FlipQueue:" yellow format so Phase 2 delegation
-- is invisible to users. The unified "[CogName]" gold prefix is a branding
-- pass (Phase 5) that lands only after Phases 2-4 are stable.
do
    local cw = LibStub and LibStub("Cogworks-1.0", true)
    if cw then
        ns.cw = cw
        if cw.RegisterAddon then
            cw:RegisterAddon("FlipQueue", {
                version = ns.VERSION,
                prefix  = "|cffffff00FlipQueue:|r ",
                website = "https://github.com/gezmodean-wow/flipqueue",
            })
        end
    end
end

-- Bag index constants (TWW 12.0+)
ns.INVENTORY_BAGS = {0, 1, 2, 3, 4}      -- player bags (general use)
ns.REAGENT_BAG = 5                        -- dedicated reagent bag slot
-- ALL_PLAYER_BAGS includes the reagent bag — used when iterating items the
-- player is *carrying* (counting / depositing). Pull destinations still use
-- INVENTORY_BAGS so non-reagent bank items don't get routed to the reagent
-- bag (where the server would reject them).
ns.ALL_PLAYER_BAGS = {0, 1, 2, 3, 4, 5}

-- Bank and warbank tab bag indexes are read from Enum.BagIndex by name, not
-- hardcoded. Patch 12.1.7 grew the character bank from six tabs to nine and
-- shifted the warbank tabs from bag IDs 12-16 to 15-23; the literal tables
-- that used to live here made Pull Bank walk three character-bank tabs plus
-- the first two warbank tabs and answer "Nothing to pull" (FQ-294, #293).
-- Syndicator resolves the same enum names, which is why the generator still
-- saw the warbank items while the pull planner did not.
--
-- ns.ResolveBankTabIndexes(bagIndexEnum) is pure so the spec can feed it
-- each enum shape. Names are consecutive `CharacterBankTab_N` /
-- `AccountBankTab_N` from N = 1 and stop at the first missing one. When the
-- enum carries neither name (headless specs, or a client older than the
-- 11.2 bank-tab system) the pre-12.1.7 live values are the fallback.
local LEGACY_BANK_TABS    = {6, 7, 8, 9, 10, 11}
local LEGACY_WARBANK_TABS = {12, 13, 14, 15, 16}
local MAX_BANK_TABS = 20  -- loop guard only; 12.1.7 defines nine of each

function ns.ResolveBankTabIndexes(bagIndexEnum)
    local function collect(prefix)
        local out = {}
        if type(bagIndexEnum) ~= "table" then return out end
        for i = 1, MAX_BANK_TABS do
            local v = bagIndexEnum[prefix .. i]
            if type(v) ~= "number" then break end
            out[#out + 1] = v
        end
        return out
    end
    local bank = collect("CharacterBankTab_")
    local warbank = collect("AccountBankTab_")
    if #bank == 0 then bank = { unpack(LEGACY_BANK_TABS) } end
    if #warbank == 0 then warbank = { unpack(LEGACY_WARBANK_TABS) } end
    return bank, warbank
end

ns.BANK_TABS, ns.WARBANK_TABS = ns.ResolveBankTabIndexes(Enum and Enum.BagIndex)

-- Which bank a bag ID belongs to: "bank" (a character bank tab, or -1, the
-- pre-tab main bank container some older paths still pass), "warbank", or
-- nil for anything else (player bags, reagent bag, unknown). Set lookups
-- over the resolved tables, so this follows Enum.BagIndex as well; BankQueue
-- maps the kind onto Enum.BankType for the bank panel switch.
local bankKindByBag = {}
for _, b in ipairs(ns.BANK_TABS) do bankKindByBag[b] = "bank" end
for _, b in ipairs(ns.WARBANK_TABS) do bankKindByBag[b] = "warbank" end
bankKindByBag[-1] = "bank"
function ns:BankKindForBag(bagID)
    if type(bagID) ~= "number" then return nil end
    return bankKindByBag[bagID]
end

-- Empty slots across the bags the player is carrying, i.e. how many items a
-- pull can actually land. INVENTORY_BAGS only, matching where pulls are routed
-- (the reagent bag rejects non-reagents).
--
-- Both pull planners need this number and each used to work it out for itself
-- — except only one of them ever did. `AutoPullFromBank` counted and truncated;
-- `Tracker:BuildPullOps`, the planner behind the bank popup and the manual Pull
-- tool, had no check at all and would happily plan 304 pulls against 164 free
-- slots (FQ-233). One helper, so the two cannot drift apart again.
--
-- Counts empty slots and nothing else. A stackable item merging into a partial
-- stack costs no slot; that room is accounted separately by GetBagStackRoom so
-- PlanPullWave can credit it (FQ-254). Erring short is still the right
-- direction — a wave that fits is worth more than one that theoretically
-- could have been larger.
function ns:GetFreeBagSlots()
    local free = 0
    for _, bagIndex in ipairs(ns.INVENTORY_BAGS) do
        local ok, numSlots = pcall(C_Container.GetContainerNumSlots, bagIndex)
        if ok and numSlots then
            for slot = 1, numSlots do
                local ok2, info = pcall(C_Container.GetContainerItemInfo, bagIndex, slot)
                if ok2 and not info then free = free + 1 end
            end
        end
    end
    return free
end

-- Room left in the bags' partial stacks, per item ID: { [itemID] = units }.
-- A pulled stack that fits into this room takes no bag slot. Only stacks the
-- client can size are counted (GetItemMaxStackSizeByID nil → ignored), and
-- unstackable items never appear, so the figure can only under-credit (FQ-254).
--
-- The reported shape: "a few items" left behind on the first bank visit, taken
-- on the second. The pull cap counted empty slots alone, so a wave with a few
-- stackables that would have merged into partial stacks was cut short by
-- exactly that many; reopening the bank recomputed against the new state and
-- finished them.
function ns:GetBagStackRoom()
    local room = {}
    if not (C_Item and C_Item.GetItemMaxStackSizeByID) then return room end
    local maxStackByID = {}
    for _, bagIndex in ipairs(ns.INVENTORY_BAGS) do
        local ok, numSlots = pcall(C_Container.GetContainerNumSlots, bagIndex)
        if ok and numSlots then
            for slot = 1, numSlots do
                local ok2, info = pcall(C_Container.GetContainerItemInfo, bagIndex, slot)
                local itemID = ok2 and info and tonumber(info.itemID)
                if itemID and (info.stackCount or 1) > 0 then
                    local maxStack = maxStackByID[itemID]
                    if maxStack == nil then
                        local ok3, m = pcall(C_Item.GetItemMaxStackSizeByID, itemID)
                        maxStack = (ok3 and tonumber(m)) or false
                        maxStackByID[itemID] = maxStack
                    end
                    if maxStack and maxStack > 1 then
                        local spare = maxStack - (info.stackCount or 1)
                        if spare > 0 then room[itemID] = (room[itemID] or 0) + spare end
                    end
                end
            end
        end
    end
    return room
end

-- Turn a full pull plan into the one wave that fits, and say what was left.
-- Returns (ops, planned, freeSlots) with `ops` truncated in place.
--
-- Ordering first, capping second, and the order is the half that matters. The
-- planner emits in bank-scan order — bag index, then slot — which bears no
-- relation to the to-do list, so a wave cut off at 164 of 304 is 164 slots of
-- items scattered across every target realm and the player cannot finish a
-- single realm's posting from it. Grouped by realm then character, a short wave
-- closes out whole realms and the next one picks up where it left off.
--
-- `_seq` (the emission index) breaks ties: table.sort is not stable, so without
-- it two ops with the same realm, character and name could swap between calls
-- and the popup would reshuffle under the player between redraws.
--
-- `stackRoom` (optional, from GetBagStackRoom) credits pulls that merge into a
-- partial stack already in the bags: an op with `_itemID` and `quantity` that
-- fits the remaining room for that item takes no slot (FQ-254). Once the slots
-- are gone, only such merges are kept; the wave never skips an op to reach a
-- smaller one behind it, so the realm grouping above still holds.
function ns:PlanPullWave(ops, freeSlots, stackRoom)
    table.sort(ops, function(a, b)
        local ar, br = a._realm or "", b._realm or ""
        if ar ~= br then return ar < br end
        local ac, bc = a._char or "", b._char or ""
        if ac ~= bc then return ac < bc end
        local an, bn = a.name or "", b.name or ""
        if an ~= bn then return an < bn end
        return (a._seq or 0) < (b._seq or 0)
    end)

    local planned = #ops
    freeSlots = math.max(0, freeSlots or 0)
    if planned <= freeSlots then return ops, planned, freeSlots end

    local room = {}
    for id, units in pairs(stackRoom or {}) do room[id] = units end
    local slotsLeft = freeSlots
    local kept = 0
    for i = 1, planned do
        local op = ops[i]
        local id = tonumber(op._itemID)
        local qty = op.quantity or 1
        local merges = id and (room[id] or 0) >= qty
        if merges then
            room[id] = room[id] - qty
            kept = kept + 1
        elseif slotsLeft > 0 then
            slotsLeft = slotsLeft - 1
            kept = kept + 1
        else
            break
        end
    end
    for i = planned, kept + 1, -1 do ops[i] = nil end
    return ops, planned, freeSlots
end

--------------------------
-- Commodity Detection
--------------------------

-- Retail's commodity auction house is REGION-wide: every realm quotes the same
-- price for a commodity by construction, so a cross-realm "deal" on one can
-- never carry an edge (FQ-235). TSM ships commodity pricing under
-- `AUCTIONDB_COMMODITY_DATA` keyed "US"/"EU" rather than per realm, which is
-- why every realm row for a commodity comes back on the regional-average
-- fallback — FQ-230's fallback doing its job on an item that can never leave it.
--
-- `C_AuctionHouse.GetItemCommodityStatus` is the authority, but it answers
-- Unknown until the client has loaded that item's AH data at least once, which
-- for a player who hasn't opened the auction house this session is every item.
-- Max stack size is the standing proxy: in retail, stackable and commodity are
-- the same set. Answers are cached per item ID for the session, and an API
-- answer overwrites a stack-derived one but never the reverse — a wrong guess
-- must be correctable the moment the client knows better.
local commodityCache = {}   -- [itemID] = { commodity = bool, fromAPI = bool }

function ns:IsCommodity(itemID)
    local numID = tonumber(itemID)
    if not numID then return false end

    local cached = commodityCache[numID]
    if cached and cached.fromAPI then return cached.commodity end

    if C_AuctionHouse and C_AuctionHouse.GetItemCommodityStatus and Enum and Enum.ItemCommodityStatus then
        local ok, status = pcall(C_AuctionHouse.GetItemCommodityStatus, numID)
        if ok and status == Enum.ItemCommodityStatus.Commodity then
            commodityCache[numID] = { commodity = true, fromAPI = true }
            return true
        elseif ok and status == Enum.ItemCommodityStatus.Item then
            commodityCache[numID] = { commodity = false, fromAPI = true }
            return false
        end
    end

    if cached then return cached.commodity end

    if C_Item and C_Item.GetItemMaxStackSizeByID then
        local ok2, maxStack = pcall(C_Item.GetItemMaxStackSizeByID, numID)
        if ok2 and maxStack then
            local guess = maxStack > 1
            commodityCache[numID] = { commodity = guess, fromAPI = false }
            return guess
        end
    end

    -- Nothing knows yet. Deliberately not cached: an item the client hasn't
    -- loaded will answer properly on a later call, and caching "false" here
    -- would pin the wrong answer for the session.
    return false
end

-- Split a Deal Finder item pool into the items worth scanning cross-realm and
-- the commodities that can't be. Returns (kept, hidden) — `hidden` is a count,
-- because the only thing the player needs from it is "N region-wide items were
-- left out", and a silent filter is how a player concludes their items vanished.
function ns:FilterPoolCommodities(pool)
    if not pool then return pool, 0 end
    local kept, hidden = {}, 0
    for _, item in ipairs(pool) do
        local numID = tonumber(item.itemID)
            or (item.itemKey and tonumber(item.itemKey:match("^(%d+)")))
        if numID and ns:IsCommodity(numID) then
            hidden = hidden + 1
        else
            kept[#kept + 1] = item
        end
    end
    return kept, hidden
end

-- Colors
ns.COLORS = {
    YELLOW  = "|cffffff00",
    RED     = "|cffff0000",
    GREEN   = "|cff00ff00",
    BLUE    = "|cff3399ff",
    ORANGE  = "|cffff8800",
    WHITE   = "|cffffffff",
    GRAY    = "|cff888888",
    CYAN    = "|cff00ccff",
    RESET   = "|r",
}

--------------------------
-- Print Helpers
--------------------------
-- Phase 2 Cogworks refactor: the chat-facing output routes through
-- ns.cw:Print when the library is present so all suite cogs flow through
-- one code path. The local fallback (plain `print()`) runs when Cogworks
-- isn't loaded — defensively, since the library is a packager external
-- and a bad install could leave it missing. The registered prefix
-- ("FlipQueue:" in yellow) matches the legacy format so this delegation
-- is invisible to users; Phase 5 is where the suite-wide branding lands.

function ns:Print(msg)
    if ns.cw and ns.cw.Print then
        ns.cw:Print("FlipQueue", msg)
    else
        print(ns.COLORS.YELLOW .. "FlipQueue:|r " .. msg)
    end
end

function ns:PrintError(msg)
    if ns.cw and ns.cw.PrintError then
        ns.cw:PrintError("FlipQueue", msg)
    else
        print(ns.COLORS.RED .. "FlipQueue:|r " .. msg)
    end
end

-- Debug log + chat-echo gate live in Cogworks (cw:DebugPrint, cw:SetDebugEnabled).
-- ns:PrintDebug forwards through; ns:SetDebugEnabled keeps the persisted
-- ns.db.settings.debugMessages flag and the cw runtime flag in sync so
-- chat-echo gating matches the user's saved preference.

function ns:PrintDebug(msg)
    if ns.cw and ns.cw.DebugPrint then
        ns.cw:DebugPrint("FlipQueue", tostring(msg))
    end
end

-- Cheap gate for hot paths (FQ-223). PrintDebug always costs something even
-- with debug off — Cogworks records into its ring buffer regardless, and Lua
-- has already built the argument string by the time we're called. Sites that
-- run per-auction or per-item must wrap their :format() in this; a handful of
-- them were formatting 10-argument strings inside 200k-iteration loops.
-- Anything not on a hot path should keep calling PrintDebug unconditionally so
-- its history stays in the ring for the debug console.
function ns:IsDebugEnabled()
    if ns.cw and ns.cw.IsDebugEnabled then
        return ns.cw:IsDebugEnabled("FlipQueue")
    end
    return ns.db and ns.db.settings and ns.db.settings.debugMessages or false
end

function ns:SetDebugEnabled(enabled)
    enabled = enabled and true or false
    if ns.db and ns.db.settings then
        ns.db.settings.debugMessages = enabled
    end
    if ns.cw and ns.cw.SetDebugEnabled then
        ns.cw:SetDebugEnabled("FlipQueue", enabled)
    end
end

--------------------------
-- Item Key Generation
--------------------------

-- Item-key construction + WoW-itemString conversion delegate to Cogworks-1.0
-- (Items.lua) so all suite cogs share one canonical implementation. Format
-- matches FlippingPal's "itemID;bonusIDs;modifiers" shape; Cogworks owns the
-- modifier-9 (item level) handling.
function ns:MakeItemKey(itemID, bonusIDs, modifiers)
    return ns.cw:MakeItemKey(itemID, bonusIDs, modifiers)
end

-- Build a WoW item string from an item key. Delegates to Cogworks-1.0 (COG-83
-- fixed the bonus-block layout in v0.17.0; the local override FlipQueue
-- carried for FQ-249 is gone). test/itemstring_spec.lua pins the layout.
function ns:ItemKeyToItemString(itemKey)
    return ns.cw:ItemKeyToItemString(itemKey)
end

-- Set up GameTooltip for an item, preferring the bonus-ID-decorated
-- itemString when itemKey is available so the tooltip — and any TSM /
-- Auctionator price lines hooking it — resolves to the actual ilvl
-- variant. Falls back to SetItemByID when only a plain itemID is known
-- (or itemKey is a pet, which uses the battlepet tooltip API instead).
-- Returns true if any tooltip was set.
--
-- Always calls Show() on success: SetItemByID auto-shows in modern WoW
-- but SetHyperlink does NOT, so without an explicit Show the tooltip
-- silently stays hidden when the itemString path is taken. Calling Show
-- on a populated GameTooltip is idempotent so callers that also call it
-- afterward are fine.
function ns:SetTooltipItem(tooltip, itemKey, itemID)
    if itemKey and itemKey ~= "" and not itemKey:find("^pet:") then
        local itemString = ns:ItemKeyToItemString(itemKey)
        if itemString then
            tooltip:SetHyperlink(itemString)
            tooltip:Show()
            return true
        end
    end
    local n = tonumber(itemID)
    if n and n > 0 then
        tooltip:SetItemByID(n)
        tooltip:Show()
        return true
    end
    return false
end

-- Resolve a real, clickable item link for an itemKey. Prefers the
-- bonus-ID-decorated itemString so the link carries the actual ilvl variant
-- rather than the base item — the same reason SetTooltipItem above prefers
-- it. Returns nil when the item isn't cached yet or the key is a pet.
function ns:GetItemLinkFromKey(itemKey, fallbackItemID)
    if itemKey and itemKey ~= "" and not itemKey:find("^pet:") then
        local itemString = ns:ItemKeyToItemString(itemKey)
        if itemString then
            local ok, _, link = pcall(C_Item.GetItemInfo, itemString)
            if ok and link then return link end
        end
    end
    local n = tonumber(fallbackItemID)
    if n and n > 0 then
        local ok, _, link = pcall(C_Item.GetItemInfo, n)
        if ok and link then return link end
    end
    return nil
end

-- Insert an item's link into the chat edit box, opening one if none is
-- focused. This is the shift-click affordance every Blizzard item frame has
-- and FlipQueue's tables did not (FQ-250): without it there is no way to get
-- an item out of FlipQueue and into a /fq debug command, which made every
-- price investigation depend on the player already owning the item and
-- knowing its exact name.
--
-- Returns true when a link was inserted. A false return means the item isn't
-- in the client's cache yet, which callers should surface rather than
-- swallow — a silently dead shift-click is exactly the failure this fixes.
function ns:InsertItemLinkToChat(itemKey, fallbackItemID)
    local link = ns:GetItemLinkFromKey(itemKey, fallbackItemID)
    if not link then return false end
    -- ChatEdit_InsertLink only succeeds when an edit box is already focused;
    -- ChatFrame_OpenChat opens one seeded with the link when it isn't.
    if not ChatEdit_InsertLink(link) then
        ChatFrame_OpenChat(link)
    end
    return true
end

-- Resolve an item's actual ilvl, preferring the bonus-ID-decorated variant
-- value over the base item's ilvl. Returns 0 when nothing resolves yet
-- (item not loaded, or no info available).
--
-- The naive fallback of "GetItemInfo(itemID)" returns BASE ilvl, which for
-- modern gear is wildly wrong — e.g. an ilvl 253 ring with bonus IDs has
-- a base ilvl of 44 because that's the unsocketed/unupgraded baseline.
-- Calling GetItemInfo on the FULL itemString (including bonus IDs)
-- returns the variant's actual ilvl.
function ns:GetItemLevelFromKey(itemKey, fallbackItemID)
    if itemKey and itemKey ~= "" and not itemKey:find("^pet:") then
        local itemString = ns:ItemKeyToItemString(itemKey)
        if itemString then
            local ok, _, _, _, ilvl = pcall(C_Item.GetItemInfo, itemString)
            if ok and ilvl and ilvl > 0 then return ilvl end
        end
    end
    local n = tonumber(fallbackItemID)
    if n and n > 0 then
        local ok, _, _, _, ilvl = pcall(C_Item.GetItemInfo, n)
        if ok and ilvl and ilvl > 0 then return ilvl end
    end
    return 0
end

-- Normalize key for imports map: "itemKey:iLvl|realm" or "name|realm"
-- ilvl is included so that same-item variants with different ilvls (different
-- bonus tiers) are treated as independent deals when FP doesn't export bonusIDs.
function ns:MakeImportKey(itemKey, itemName, targetRealm, ilvl)
    -- An empty itemKey is not a key (FQ-243). `"" or itemName` yields "" in
    -- Lua, so the name fall-back this line was written for never happened:
    -- every keyless deal at the same ilvl and realm derived the SAME key and
    -- Save's exact-key branch merged them into one. ParsePBS emits itemKey ""
    -- for every row, so an Auctionator/PBS list collapsed to about one deal
    -- per distinct item level.
    local base = itemKey
    if base == nil or base == "" then base = itemName or "" end
    local realm = ns:NormalizeRealmKey(targetRealm or "")
    local ilvlSuffix = (ilvl and ilvl > 0) and (":i" .. ilvl) or ""
    return base:lower() .. ilvlSuffix .. "|" .. realm
end

-- Parse a WoW item link into (itemID, bonusIDs, modifiers) — battle-pet links
-- return ("pet:<speciesID>", "q<quality>", ""). Delegates to Cogworks-1.0.
function ns:ParseItemLink(itemLink)
    return ns.cw:ParseItemLink(itemLink)
end

--------------------------
-- Realm Matching
--------------------------

-- UTF-8 accent normalization for realm name comparison
-- Maps accented characters (multi-byte UTF-8) to their ASCII equivalents
-- Covers Latin diacritics used in EU WoW realm names (French, German, Spanish, etc.)
local ACCENT_MAP = {
    -- French: à â æ ç é è ê ë î ï ô œ ù û ü ÿ
    ["\195\160"] = "a", ["\195\161"] = "a", ["\195\162"] = "a", ["\195\163"] = "a",
    ["\195\164"] = "a", ["\195\165"] = "a", -- à á â ã ä å
    ["\195\166"] = "ae",                     -- æ
    ["\195\167"] = "c",                      -- ç
    ["\195\168"] = "e", ["\195\169"] = "e", ["\195\170"] = "e", ["\195\171"] = "e", -- è é ê ë
    ["\195\172"] = "i", ["\195\173"] = "i", ["\195\174"] = "i", ["\195\175"] = "i", -- ì í î ï
    ["\195\176"] = "d",                      -- ð
    ["\195\177"] = "n",                      -- ñ
    ["\195\178"] = "o", ["\195\179"] = "o", ["\195\180"] = "o", ["\195\181"] = "o",
    ["\195\182"] = "o",                      -- ò ó ô õ ö
    ["\195\184"] = "o",                      -- ø
    ["\195\185"] = "u", ["\195\186"] = "u", ["\195\187"] = "u", ["\195\188"] = "u", -- ù ú û ü
    ["\195\189"] = "y", ["\195\190"] = "th", ["\195\191"] = "y", -- ý þ ÿ
    -- Uppercase variants (lowered)
    ["\195\128"] = "a", ["\195\129"] = "a", ["\195\130"] = "a", ["\195\131"] = "a",
    ["\195\132"] = "a", ["\195\133"] = "a", -- À Á Â Ã Ä Å
    ["\195\134"] = "ae",                     -- Æ
    ["\195\135"] = "c",                      -- Ç
    ["\195\136"] = "e", ["\195\137"] = "e", ["\195\138"] = "e", ["\195\139"] = "e", -- È É Ê Ë
    ["\195\140"] = "i", ["\195\141"] = "i", ["\195\142"] = "i", ["\195\143"] = "i", -- Ì Í Î Ï
    ["\195\144"] = "d",                      -- Ð
    ["\195\145"] = "n",                      -- Ñ
    ["\195\146"] = "o", ["\195\147"] = "o", ["\195\148"] = "o", ["\195\149"] = "o",
    ["\195\150"] = "o",                      -- Ò Ó Ô Õ Ö
    ["\195\152"] = "o",                      -- Ø
    ["\195\153"] = "u", ["\195\154"] = "u", ["\195\155"] = "u", ["\195\156"] = "u", -- Ù Ú Û Ü
    ["\195\157"] = "y", ["\195\158"] = "th", ["\195\159"] = "ss", -- Ý Þ ß
    -- Latin Extended-A (U+0100–U+017F, \196 and \197 prefixes)
    ["\196\128"] = "a", ["\196\129"] = "a",   -- Ā ā
    ["\196\130"] = "a", ["\196\131"] = "a",   -- Ă ă
    ["\196\132"] = "a", ["\196\133"] = "a",   -- Ą ą
    ["\196\134"] = "c", ["\196\135"] = "c",   -- Ć ć
    ["\196\140"] = "c", ["\196\141"] = "c",   -- Č č
    ["\196\142"] = "d", ["\196\143"] = "d",   -- Ď ď
    ["\196\146"] = "e", ["\196\147"] = "e",   -- Ē ē
    ["\196\152"] = "e", ["\196\153"] = "e",   -- Ę ę
    ["\196\154"] = "e", ["\196\155"] = "e",   -- Ě ě
    ["\196\168"] = "i", ["\196\169"] = "i",   -- Ĩ ĩ
    ["\196\170"] = "i", ["\196\171"] = "i",   -- Ī ī
    ["\196\185"] = "l", ["\196\186"] = "l",   -- Ĺ ĺ
    ["\196\187"] = "l", ["\196\188"] = "l",   -- Ļ ļ
    ["\197\129"] = "l", ["\197\130"] = "l",   -- Ł ł
    ["\197\131"] = "n", ["\197\132"] = "n",   -- Ń ń
    ["\197\135"] = "n", ["\197\136"] = "n",   -- Ň ň
    ["\197\140"] = "o", ["\197\141"] = "o",   -- Ō ō
    ["\197\144"] = "o", ["\197\145"] = "o",   -- Ő ő
    ["\197\146"] = "oe", ["\197\147"] = "oe", -- Œ œ
    ["\197\152"] = "r", ["\197\153"] = "r",   -- Ř ř
    ["\197\154"] = "s", ["\197\155"] = "s",   -- Ś ś
    ["\197\158"] = "s", ["\197\159"] = "s",   -- Ş ş
    ["\197\160"] = "s", ["\197\161"] = "s",   -- Š š
    ["\197\164"] = "t", ["\197\165"] = "t",   -- Ť ť
    ["\197\168"] = "u", ["\197\169"] = "u",   -- Ũ ũ
    ["\197\170"] = "u", ["\197\171"] = "u",   -- Ū ū
    ["\197\174"] = "u", ["\197\175"] = "u",   -- Ů ů
    ["\197\176"] = "u", ["\197\177"] = "u",   -- Ű ű
    ["\197\185"] = "z", ["\197\186"] = "z",   -- Ź ź
    ["\197\187"] = "z", ["\197\188"] = "z",   -- Ż ż
    ["\197\189"] = "z", ["\197\190"] = "z",   -- Ž ž
}

-- Normalize a string for accent-insensitive comparison
-- Strips diacritics and lowercases
--
-- Memoized (FQ-242). This is a pure string -> string map, and it sits at the
-- bottom of the realm-comparison hot path: a large FlippingPal import calls it
-- tens of thousands of times over a few hundred distinct realm names, paying a
-- gsub plus a lower every time. The cache is bounded by the number of distinct
-- strings ever normalized; ACCENT_CACHE_MAX exists only so a caller that feeds
-- it unbounded input (item names, say) can't grow it without limit.
local accentCache = {}
local accentCacheN = 0
local ACCENT_CACHE_MAX = 4096

function ns:NormalizeAccents(str)
    if not str then return "" end
    local hit = accentCache[str]
    if hit then return hit end

    local norm = str:gsub("[\195-\197][\128-\191]", ACCENT_MAP):lower()

    if accentCacheN >= ACCENT_CACHE_MAX then
        wipe(accentCache)
        accentCacheN = 0
    end
    accentCache[str] = norm
    accentCacheN = accentCacheN + 1
    return norm
end

-- Check if a target realm string matches a given realm name
-- Uses connected realm group table for exact matching (no substring matching)
-- Supports comma-separated connected realm lists from FlippingPal
-- Accent-insensitive: "Confrérie du Thorium" matches "Confrerie du Thorium"
function ns:RealmMatches(targetRealm, realmName)
    if not targetRealm or targetRealm == "" then return true end
    if not realmName or realmName == "" then return false end

    local rNorm = ns:NormalizeRealmKey(realmName)
    local rGroup = ns.REALM_LOOKUP and ns.REALM_LOOKUP[rNorm]

    -- Check each realm name in the target (may be comma-separated)
    for name in targetRealm:gmatch("([^,]+)") do
        name = strtrim(name)
        if #name >= 3 and not name:find("^%.+$") then
            local tNorm = ns:NormalizeRealmKey(name)
            -- Exact normalized name match
            if tNorm == rNorm then return true end
            -- Connected realm group match (same AH)
            if rGroup then
                local tGroup = ns.REALM_LOOKUP[tNorm]
                if tGroup and tGroup == rGroup then return true end
            end
        end
    end

    return false
end

-- True when `realmName` is the realm the player is logged into, or shares an
-- Auction House with it (connected realms, via RealmMatches). The Deal Finder
-- marks these options so the player can see which realm needs no travel
-- (FQ-107). `realmName` may be a comma-separated cluster string, like any
-- RealmMatches target. False when there is no realm to compare against
-- (headless specs, early load), never an error.
function ns:IsCurrentRealm(realmName)
    if not realmName or realmName == "" then return false end
    local here = GetRealmName and GetRealmName()
    if not here or here == "" then return false end
    return ns:RealmMatches(realmName, here)
end

-- Split a (possibly comma-separated) realm string into its normalized names
-- and connected-realm group IDs, and remember the result (FQ-242).
--
-- RealmsOverlap used to re-split and re-normalize BOTH sides on every call,
-- allocating two tables and normalizing every name each time. A FlippingPal
-- cluster string carries up to a dozen realms, so one overlap test cost ~20
-- allocations — and an import runs tens of thousands of tests over the same
-- few hundred distinct cluster strings.
--
-- The cache is keyed on the raw string and holds derived data only. Group IDs
-- come from ns.REALM_LOOKUP, which RealmData.lua swaps when the region is
-- resolved, so entries are dropped whenever that table identity changes.
local realmSetCache = {}
local realmSetCacheN = 0
local realmSetLookup = nil
local REALM_SET_CACHE_MAX = 2048

local function RealmNameSet(realmStr)
    if realmSetLookup ~= ns.REALM_LOOKUP then
        wipe(realmSetCache)
        realmSetCacheN = 0
        realmSetLookup = ns.REALM_LOOKUP
    end

    local hit = realmSetCache[realmStr]
    if hit then return hit end

    local names, groups, count = {}, {}, 0
    for name in realmStr:gmatch("([^,]+)") do
        name = strtrim(name)
        if #name >= 3 and not name:find("^%.+$") then
            local norm = ns:NormalizeRealmKey(name)
            names[norm] = true
            count = count + 1
            if ns.REALM_LOOKUP then
                local gid = ns.REALM_LOOKUP[norm]
                if gid then groups[gid] = true end
            end
        end
    end

    local entry = { names = names, groups = groups, count = count }
    if realmSetCacheN >= REALM_SET_CACHE_MAX then
        wipe(realmSetCache)
        realmSetCacheN = 0
    end
    realmSetCache[realmStr] = entry
    realmSetCacheN = realmSetCacheN + 1
    return entry
end

-- Check if two realm strings refer to the same connected AH
-- e.g., "Kalecgos, Lightninghoof, Maelstrom" overlaps with "Lightninghoof"
-- Uses connected realm group table for exact matching
function ns:RealmsOverlap(realm1, realm2)
    local r1 = realm1 or ""
    local r2 = realm2 or ""
    if r1 == "" and r2 == "" then return true end
    if r1 == "" or r2 == "" then return false end

    local s1 = RealmNameSet(r1)

    -- Identical strings overlap iff they contain at least one usable name —
    -- a string of only too-short or dotted fragments matches nothing, itself
    -- included, which is what the split-and-compare form below yields.
    if r1 == r2 then return s1.count > 0 end

    local s2 = RealmNameSet(r2)

    -- Exact name match
    for norm in pairs(s1.names) do
        if s2.names[norm] then return true end
    end
    -- Connected realm group match (same AH)
    for gid in pairs(s1.groups) do
        if s2.groups[gid] then return true end
    end

    return false
end

-- Normalize a realm string for use as a grouping/map key
-- Strips accents and lowercases so "Confrérie du Thorium" and "Confrerie du Thorium" group together
function ns:NormalizeRealmKey(realm)
    return ns:NormalizeAccents(realm or "")
end

--------------------------
-- Item ID Resolution + Matching
--------------------------

-- Resolution + matching delegate to Cogworks-1.0 (Items.lua). Cogworks owns the
-- tier algorithm (exact key → numeric ID → exact name → fuzzy substring with
-- recipe-prefix guard) and FQ supplies a name-lookup closure that walks our
-- scanned inventory tables. Reads ns.db lazily so callers run before SV init
-- get nil instead of an indexing error.
-- Indexed rather than scanned (FQ-223). This is called from ItemsMatch whenever
-- a queue item has no numeric itemID (pets, imports with stripped keys), and
-- every MISS used to walk all characters plus the warbank — ~120k rows with a
-- :lower() allocation each — with no memoization. Sitting inside per-task or
-- per-auction loops, that was the single biggest constant factor on the mail
-- and posting paths.
--
-- Safe to cache: despite reading inventory, this is really a name -> itemID
-- dictionary, and that mapping is a property of the game's item database, not
-- of what the player currently holds. An entry staying after the item leaves a
-- bag still maps the name to the correct ID. Scanner rebuilds the index when it
-- writes inventory, which is what picks up names we hadn't seen before.
local nameIndex = nil

function ns:InvalidateInventoryNameIndex()
    nameIndex = nil
end

local function BuildInventoryNameIndex()
    local idx = {}

    local function Add(itemData)
        if not itemData.name then return end
        local n = itemData.name:lower()
        if idx[n] then return end -- first hit wins, matching the old walk order
        local invID = tonumber(itemData.itemID)
        if invID and invID > 0 then idx[n] = invID end
    end

    if ns.db.characters then
        for _, charData in pairs(ns.db.characters) do
            if charData.inventory and charData.inventory.items then
                for _, itemData in pairs(charData.inventory.items) do
                    Add(itemData)
                end
            end
        end
    end

    if ns.db.warbank and ns.db.warbank.items then
        for _, itemData in pairs(ns.db.warbank.items) do
            Add(itemData)
        end
    end

    return idx
end

local function inventoryLookupByName(searchNameLower)
    if not ns.db then return nil end
    if not nameIndex then nameIndex = BuildInventoryNameIndex() end
    return nameIndex[searchNameLower]
end

function ns:ResolveItemID(queueItem)
    return ns.cw:ResolveItemID(queueItem, inventoryLookupByName)
end

function ns:ItemsMatch(itemKey, itemName, queueItem, resolvedID, allowFuzzy)
    return ns.cw:ItemsMatch(itemKey, itemName, queueItem, resolvedID, allowFuzzy, inventoryLookupByName)
end


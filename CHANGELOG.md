# Changelog

## v0.13.4-alpha6

Eight backlog items from the 2026-12-06 tracker pass, every one a player request or an in-game finding that had been waiting: a Post Next key binding (FQ-295), net worth in the mini header (FQ-166), depositor-side rows in the mini view (FQ-142), save-as-template plus an old-lists view (FQ-189, FQ-157), in-session retry of failed pulls (FQ-133), partial-stack pulls (FQ-116) and two of the FQ-225 hot paths. **Schema stays at 14.** Cogworks-1.0 stays at `v0.17.0`. One new addon file, `Bindings.xml`; two new spec files, `test/depositortasks_spec.lua` and `test/templates_archive_spec.lua` (31 spec files). Built from PRs #302, #303, #304, #305, #306, #307 and #308 (all squash-merged); master `c0cd055` passes all 31 spec files. **F8 not run**: the maintainer is handing this build to the alpha channel for the in-game check.

### FQ-295 (#295): key bindings for Post Next and the main window

A player bound the drawer's Post Next button to a key by editing the addon: as items post the list shrinks, the button and the per-row Post buttons drift upward, and repeated clicks land on Skip.

- **`Bindings.xml`** (new, addon root): `FLIPQUEUE_POST_NEXT` and `FLIPQUEUE_TOGGLE` under Key Bindings > AddOns > FlipQueue. Labels come from `BINDING_HEADER_FLIPQUEUE` and `BINDING_NAME_*` globals in `UI/ContextDrawer.lua`.
- **`UI/ContextDrawer.lua`**: the Post Next handler is factored into a file-scope `PostNextReady`, shared by the button and the new `UI:PostNextFromKeybind`. The keybind path requires `AuctionHouseFrame` shown; with ready scan results it posts one item through the same code the click runs (a key press is a hardware event, so `C_AuctionHouse.PostItem` is allowed); with nothing scanned it clicks Scan To-Do and tells the player to press again; otherwise it says nothing is ready. Globals `FlipQueue_PostNext` and `FlipQueue_ToggleWindow` are what the XML calls.
- `README.md`: new Key Bindings section.

### FQ-166 (#166): mini view header shows net worth from Tally

- **`UI/MiniView.lua`**: a readout anchored left of the collapse button shows `NW <total>` from `TallyAPI` (major 1) `GetNetWorthSnapshotAt(time())`, which returns Tally's latest stored snapshot record: a table read per refresh, never a pricing pass. Hover lists total, gold across characters and warband, saleable item value, the `(warband)` share from `byRealm`, and the snapshot time. Hidden when Tally is absent, has no snapshot yet, the total is zero, or the setting is off. Formatting via `ns.cw:FormatGoldShort`.
- **`UI/SettingsFrame.lua`**: "Show net worth from Tally in the header" under Mini View. **`DB.lua`**: `miniShowNetWorth` defaults to true.

### FQ-142 (#142): mini view lists the deposits this character owes other characters

Zong's bank popup planned a deposit his to-do view never showed: the task was assigned to another character and he was only its depositor, and every per-character view filters by assignee.

- **`TodoList.lua`**: `GetDepositorTasks(charKey)` returns `{ taskIndex, item }` for pending tasks with `depositFrom == charKey`, `assignedChar ~= charKey` and `source ~= "warbank"`: the same predicate as path 1 of `Tracker:BuildDepositOps`, so what the mini view lists is what the popup will plan.
- **`UI/MiniView.lua`**: those tasks render as `[DEPOSIT] <item> [for <Name>]` rows, counted under "to deposit" in the header, ready icon when the item is in bags and waiting icon while it is still in the bank. Hover actions work as on any task row.
- `test/depositortasks_spec.lua` (new, 10): owed in bags and in bank listed; already in warbank, other depositor, own sell task, completed and plain tasks excluded; the assignee view unchanged.

### FQ-189 and FQ-157 (#189, #157): save lists as templates; old lists get a view, restore and delete

The Regenerate track has read `db.todoLists.templates` since #187 and the archive since #198, but nothing could write a template and the archive had no view.

- **`TodoList.lua`**: `SaveTemplate(name, list)` (snapshot with `status`, `failReason`, `completedAt`, `attempts` stripped, the shape `RegenerateList` produces; overwrites a same-named template), `DeleteTemplate`, `RenameTemplate` (unique names), `GetTemplateNames` (sorted), `QueueTemplate` (copy to `upcoming` with saved prices); `GetArchivedLists`, `RestoreArchivedList` (copy to `upcoming`, archive entry kept), `DeleteArchivedList`.
- **`UI/GeneratorPage.lua`**: a `T` button on the active list header and on every queued list header opens the inline rename box prefilled with the list name; Enter saves the template and expands the new collapsible **Templates (N)** section, which lists each template with task count and saved age and `Q` (queue a copy), `R` (rename), `x` (delete). A collapsible **Old lists (N)** section lists the archive newest first with reason and age and `Q` (restore a copy to the queue), `x` (delete), plus a hint that fresh prices come from the Regenerate track. The list headers' label inset widens by one button (`-94` active, `-130` queued) and the queue reorder buttons re-anchor to the new button.
- `test/templates_archive_spec.lua` (new, 44): snapshot stripping and copy semantics, name trimming and uniqueness, rename and delete, queueing a template, archive order, restore keeps the entry, delete, `GetRegenSources` still sees both.

### FQ-133 (#133): bank popup offers Retry failures for failed pulls in the same session

A player watched 85 of 86 pulls land and looked for a retry button; the popup only had the chat hint and FQ-132's reopen flow.

- **`BankQueue.lua`**: `ProcessSync` keeps the failed op objects in `failedOps` parallel to `failedNames` (all five failure sites) and passes both to the completion callback.
- **`Tracker.lua`**: the pull phase forwards `failedOps` to `UI:BankOpProgress`, which appends them to `execState._failedOps`.
- **`UI/BankPopup.lua`**: `ShowCompletionSummary` counts retryable (`op.op == "pull"`) failed ops; when there are any and `BankFrame` is shown the footer's button becomes **Retry failures (N)** and the hint reads "use Retry below, or reopen the bank". `RetryFailedOps` clears the failed lists, drops `execState.failed` by the retried count, re-renders the rows as "Retrying N failed pull(s)", rewires `onProgress`/`onWait`/`onWaitEnd`, and runs `ProcessSync` on exactly those ops from the click's hardware event; its callback feeds `BankOpProgress`, refreshes or clears `ns.db._lastBankFailures[charKey]`, rescans and calls `BankPopupComplete`. Deposit failures are not retried (out of scope per the ticket).

### FQ-116 (#116): pull only the quantity a task needs from a stackable bank stack

- **`Tracker.lua`**: `BuildPullOps` plans `quantity = math.min(count, stack)` and sets `_split` when that is less than the stack; `needed` is credited by what is taken. `PlanPullWave` already consumes `quantity`, so the wave cap and the FQ-254 partial-stack credit see the smaller number.
- **`BankQueue.lua`**: new `FindFreeInventorySlot(allocatedSlots)` and `SplitMove(srcBag, srcSlot, amount, dstBag, dstSlot)` (`SplitContainerItem` onto the cursor, destination re-checked for emptiness, `PickupContainerItem` to place; lockdown guard and cursor hygiene as `CursorMove`). Both engines' pull branches take the split path for a `_split` op with `quantity < stackCount`, set `_stackBefore = want` so verify-by-delta expects the split quantity, and claim the landing slot in the batch ledger. No empty bag slot: deferred in the batched engine, a listed (retryable) failure in the sync engine. Whole-stack pulls are unchanged.

### FQ-225 (#225, partial): two hot paths

- **`TodoList.lua`**: `RefreshLocations` step 5 only runs its per-character by-name quantity map (about 117k entries on the profiled account) when a pending task is still `unavailable` with no depositor; on the hot triggers there is usually none, and the map was rebuilt for nothing.
- **`TrackerAuctions.lua`**: `GetAuctionSummaryByCharacter` is cached for 5 seconds keyed by log length, so the header, characters page and mini view share one pass per refresh. The sync deserialize chunking and the owned-auction matching remain on the ticket.

### Housekeeping

Milestones `v0.13.4` and `Backlog` created and every open issue assigned (FQ-168). `CLAUDE.md` adopts the cross-repo protocol and `TODO.md` drops the ledger migration (FQ-167, FQ-203, PR #301; coordinator tickets CF-8 and CF-10). #162, #147, #106 closed as shipped. #239 is waiting on the player to say which view they mean.

## v0.13.4-alpha5

Two changes: the Deal Finder marks the realm the player is logged into (FQ-107), and the To-Do Generator page can no longer die half drawn when generation raises (FQ-299 hardening; root cause still open). **Schema stays at 14.** Cogworks-1.0 stays at `v0.17.0`. Two new files, `test/currentrealm_spec.lua` and `test/generatorasync_spec.lua` (tests only). `flipqueue.toc` drops `120105` and declares `## Interface: 120107` only, as alpha4 announced (technical-standards section 11: legacy TOC goes one release after patch day). **F8 not run**: the maintainer is handing this build to the alpha channel for the in-game check. Built from PR #298 and PR #300 (both squash-merged); master passes all 29 spec files.

### FQ-107 (#107): Deal Finder marks the realm you are logged into

- **`ns:IsCurrentRealm(realmName)`** (`Core.lua`): `ns:RealmMatches(realmName, GetRealmName())`, so connected realms (same Auction House) and comma-separated cluster strings count as "here". False when there is no realm to compare against (headless, early load).
- **Realm grid** (`UI/DealFinderDetail.lua`): a `CellColor(isSel, isHere)` helper gives the current realm's cell a blue cast whether selected or not; a leading cyan `HERE` flag; a tooltip line saying no travel is needed; the legend line explains the flag. OnLeave restores through the same helper so hover cannot drop the tint.
- **Research table**: the current realm's name prints in cyan.
- `test/currentrealm_spec.lua` (new, 18): no realm, exact, folded case and spacing, connected realm, cluster strings, accents, missing lookup table.

### FQ-299 (#299): generator page finishes drawing when generation fails, and logs why

Reported on alpha4 after a 1,004-deal import: step 3 drew the priority rows and sort buttons and nothing below, the footer still read step 2, and the debug log ended at the import's dedup line. Every symptom is a Lua error escaping the step-3 render with script errors hidden. The player has been asked for the error text; this entry is the hardening so the next report describes itself.

- **`UI/GeneratorPage.lua`**: `AutoGenerate` runs `UI:GenerateTodoListWithLoading` under `pcall`. A raise latches `UI._genAutoFailed`, logs `[Generate] auto-generate raised: ...`, forwards to `geterrorhandler`, and the render continues; the step-3 status line then reads "Could not build the list. Type /fq debug and send the log; click a priority row or filter to retry." instead of going blank. The import hand-off calls the same guarded function.
- **`UI/Shared.lua`**: `cw:ShowLoading` and `TodoList:GenerateTodoListAsync` are each `pcall`-guarded. A banner failure logs and runs without a banner; a start failure logs, forwards the error, and finishes the run with a nil preview so `_genInFlight` can no longer stay set with nothing in flight.
- **`TodoGenerator.lua`**: the coroutine pump writes `[Generate] failed: <err>` to the debug log before `geterrorhandler`.
- **`UI/MainFrame.lua`**: the page render dispatch in `UI:Refresh` runs under `xpcall` with a `debugstack` handler. A failing page logs `[UI] page '<name>' failed to draw: <err + stack>`, the footer says to send the log, and the error still reaches `geterrorhandler` for BugSack users.
- `test/generatorasync_spec.lua` (new, 15): the pump's error path logs and completes once with nil, the success path logs nothing, a cancelled run stays silent.

### Housekeeping

Tracker pass on 2026-12-06: #153 (bank popup footer, shipped in May), #177 (inflated prices, Auto default since v0.13.2) and #135 (German `2.000g` parse) closed with Player summaries; #119 and #234 closed as duplicates of #256, which is now the single multi-account sync ticket; #116 retitled to its content (stackable over-pull). #107 closed by PR #298. #299 stays open pending the player's error text. `README.md` and `CLAUDE.md` interface lines follow the TOC.

## v0.13.4-alpha4

One fix, for the 2026-12-04 reports that patch 12.1.7 broke Pull Bank (#293, #294). **Schema stays at 14.** Cogworks-1.0 stays at `v0.17.0`. One new file, `test/banktabindexes_spec.lua` (test only). `flipqueue.toc` now declares `## Interface: 120105, 120107` (multi-TOC at patch day per technical-standards section 11; 120105 drops in the next release). **F8 not run**: the maintainer is not playing actively and is handing this build to the alpha channel for the in-game check. Built on `fix/FQ-294-bank-tab-bag-indexes` (PR #297, squash-merged); master passes all 27 spec files.

### FQ-294 (#294, #293): bank and warbank tab bag indexes follow Enum.BagIndex

Allesklar reported that since 12.1.7 (and Syndicator 294) Pull Bank printed "Nothing to pull" while the generator and Task Debug showed every warbank item as Sell / Retrieve / Ready / warbank. Syndicator was a red herring: 294 only bumps its toc, and its warband cache and API are byte-identical to 287. The patch renumbered `Enum.BagIndex`: `CharacterBankTab_1..9` are now bag IDs 6-14 (up from six tabs at 6-11) and `AccountBankTab_1..9` are 15-23 (previously five tabs at 12-16). `Core.lua` carried literal `{6..11}` / `{12..16}` tables, so `Tracker:BuildPullOps` walked character-bank tabs 7-9 plus the first two warbank tabs via `C_Container` and matched nothing. Syndicator resolves the same enum names, which is why the generator still saw the items.

- **`ns.ResolveBankTabIndexes(bagIndexEnum)`** (`Core.lua`) collects consecutive `CharacterBankTab_N` / `AccountBankTab_N` values (stopping at the first missing or non-numeric one, capped at 20) and falls back to the pre-12.1.7 literals when neither name exists. `ns.BANK_TABS` / `ns.WARBANK_TABS` are built from it at load, so `GetEnabledBankTabs`, `GetEnabledWarbankTabs`, `Export`, `TrackerBank`, `AuctionPost:ScanBankForSaleable` and `ContextDrawer` all follow without changes. The 1-based toggle index in `pullTabs` is unchanged and still lines up with Syndicator's `warband.bank` tab index.
- **`ns:BankKindForBag(bagID)`** (`Core.lua`): set lookup over the resolved tables returning `"bank"`, `"warbank"` or nil; -1 counts as bank. `BankQueue.GetBankTypeForBag` maps it onto `Enum.BankType` instead of `bagID >= 12 and bagID <= 16`, which on 12.1.7 was sending pulls from character-bank tabs 7-9 to the warbank panel.
- **Characters page** (`UI/CharactersPage.lua`): one tab button per resolved index, wrapping after six (`TABS_PER_ROW`) so nine fit the 210px config panel; `ShowConfigPanel` hides tabs that `C_Bank.FetchPurchasedBankTabData` does not list (only when the API returns a non-empty list, so a missing API keeps every button visible) and re-anchors the two dividers under the rows actually shown.
- `test/banktabindexes_spec.lua` (new, 36): the resolver against 12.1.7, 12.1.5, nil, empty, `BankBag_N`-only and gappy/non-numeric enums; load-time tables and `BankKindForBag` under each shape; `DB.lua`'s enabled-tab helpers consuming the resolved tables with a toggle off.

### Housekeeping

#294 carries the Player summary and closed by the merge; #293 (same report filed directly on GitHub, in German) closed as its duplicate. The local dev install moved to 12.1.7 / Syndicator 294 this session via CurseForge. CLAUDE.md and README interface lines updated to 120107.

## v0.13.4-alpha3

Two fixes from the 2026-11-06 to 2026-11-09 reports plus the Cogworks re-pin. Embedded Cogworks-1.0 moves to **`v0.17.0`** (tagged 2026-11-11 on cogworks main @ 9559cc3 after cogworks#86); the `Core.lua` `ItemKeyToItemString` override for cogworks#83 (COG-83) is gone (PR #288, FQ-249). **Schema stays at 14.** One new file, `test/warbanktabs_spec.lua` (test only; no toc change). **F8 not yet run**; the maintainer is handing this build to players for the in-game check. Each fix was built on its own branch (PRs #291, #292, squash-merged); master passes all 26 spec files.

### FQ-290 (#290): warbank tab toggles were dead, and the generator never looked at tabs

A player unticked every warbank tab but one on the Characters page and FlipQueue still put the whole warbank on the to-do list. Two holes.

- `ns:GetEnabledWarbankTabs` / `ns:GetEnabledBankTabs` (`DB.lua`) early-returned every tab when `pullTabs.mode == "all"`. `mode` is set once by the defaults and no code path ever changes it, so the toggles (which write `pullTabs.warbank[i]` / `pullTabs.bank[char][i]`) were no-ops for `AuctionPost`, `BankQueue`, `Tracker`, `TrackerBank` and `ContextDrawer` alike. The gate is gone; the per-tab flags are the filter, default enabled. New **`ns:IsWarbankTabEnabled(i)`**.
- `TodoList:BuildItemPool` pooled `ns.db.warbank.items` by `quantity`; `Scanner.ProjectWarband` folded every Syndicator tab together. `FoldContainerSlots` takes a `tabIndex` and records **`item.tabs[i]`**; `ProjectWarband` returns **`warbank.tabs[i] = { total, free }`** (Syndicator's `warband.bank` index is the tab index in purchase order). New **`ns:GetWarbankFreeSlots()`** → `(free, total)` over enabled tabs and **`ns:GetWarbankEnabledQuantity(item)`**; the pool, the generator's warbank deposit budget and its debug line, both `TodoPage` readouts and `TrackerBank`'s deposit-all / reagent interrupts use them. Entries with no `tabs` split (pre-fix scans, partner data synced from older builds) count in full.
- Tab-button tooltip on the Characters page says what disabling does.
- `test/warbanktabs_spec.lua` (new, 36): helpers under the shipped `mode = "all"` shape, free/total fallbacks, projection split, pool with tabs toggled off, legacy entry without tabs. The three generator specs stub the two new helpers.

### FQ-256 (#256, #284): a newer warbank, character or import snapshot replaces the queued one

bredsheeran_'s `/fq state` files on #284 (same-Battle.net whisper link, both 0.13.3) showed `pending=443 CHAR=167,IMP=3,TDCLEAR=9,TDCOMMIT=10,WB=254` on the posting account while its partner's `recvSeq` already matched the sender's `sentSeq`. Every bag event re-emits the whole warbank and every scan re-emits that character, so a posting session queues hundreds of snapshots behind each other; past `REPLAY_THRESHOLD` (100) the reconnect path wipes the queue and forces a full sync, which is the slow path #256 describes.

- **`Sync:SupersedePending(partner, delta)`**, called from `EmitDelta` before fan-out: `WB` (all), `CHAR` (same `charKey`) and `IMP` (same `source`) remove the pending deltas they replace and cancel those deltas' chunks still in the send queue. Event deltas (`TD*`, `DNT±`, `CDEL`/`CUND`) are untouched and keep their order.
- `Sync:Enqueue` / `Sync:SendMessage` take a `tag` (`DELT:<seq>` for delta chunks); **`Sync:CancelQueued(tag)`** marks entries in place; `DrainQueue` pops and skips cancelled entries without firing `onSent`. The receiver's 60 s reassembly expiry absorbs a partially sent cancelled message; seq gaps are fine (`SeenDeltaSeq` is a set, not a counter). **`Sync:GetQueueDepth()`** for diagnostics; `_supersededDeltas` / `_cancelledChunks` counters.
- `/fq state` `SY|` line gains **`queue=<send-queue depth>`** and **`superseded=<count>`**. On a posting account `superseded=` should climb and `pending=` stay small; a dump where `pending=` keeps growing means something other than snapshots is piling up.
- `test/sync_spec.lua` 107 → 122 (section 22): connected pair with chunked warbanks (first one's chunks cancelled, partner holds only the newest, queue and pending drain to 0); offline partner with 254 refreshes queues one delta; one per character; one per import source; list edits and events never coalesced.

### Housekeeping

#290 closed by the merge (Player summary in the body). Alpha3 Player updates go out on #290, #284 and #256 with this tag. #284 is resolved-by-sync (both accounts held the identical import and list) and stays open for the alpha2/alpha3 retest; #256 still waits on makkenmak's alpha2 timing and `FULL_SYNC_SCOPE` lines; #261 (RU realms) was nudged 2026-11-05, no reply. PR #288 merged 2026-11-11 (ab61a31) once cogworks `v0.17.0` was tagged; cogworks#86 closed.

## v0.13.4-alpha2

Three follow-ups to the alpha1 field results. Embedded Cogworks-1.0 stays at **`v0.16.0`**; the `Core.lua` `ItemKeyToItemString` override stays (cogworks#83 is fixed upstream as 0.17.0 but has no tag; cogworks#86 asks for one, and the rollback is prepared in draft PR #288). **Schema stays at 14.** No new files. **F8 not yet run**; the maintainer tested the pre-merge `integ/v0.13.4-alpha2` branch in-game. Each fix was built on its own branch (PRs #286, #287, #289, squash-merged); master passes all 25 spec files.

### FQ-285 (#285): sold-out buy skip resolved one character's task at a time

Follow-up to FQ-278 from scraze. `BuySoldOut:Check` only collected tasks with `assignedChar == current`, so when several characters each held a buy task for the same sold-out item on a realm, each AH visit skipped one task and Next Steps routed the player to the next character for the same item.

- Candidates are now realm-wide (no `assignedChar` filter). `AlreadyHeld(task, currentCharKey)` reads live bags for the current character and the stored inventory scan (`ns.db.characters[char].inventory.items` via `ns:ItemsMatch`) for every other character.
- Tasks are grouped by `itemID:species`, one `AuctionAutoScan:ScanItem` per group. **`BuySoldOut:ResolveGroup(group, realm, gotResults, scanStartedAt)`** resolves every task in the group and prints one line: "Skipped: X — sold out on R, none listed (N characters: A, B, C[, n linked sell tasks])". `Resolve` stays as the single-task wrapper; `Check` returns the group count.
- **`TodoList:SkipBuyTaskSoldOut(idx, realm, silent)`** gains `silent` and returns `(removed, linkedSells)` so the group line owns the chat output.
- `test/buysoldout_spec.lua` 37 → 48.

### FQ-256 (#256): full sync sends only what changed since the watermark

The alpha5 delta path cut the log, but acc1 → acc2 still sent ~449 KB of characters, imports, warbank and guilds on every sync (~257 s over the whisper transport). **`Sync:BuildFullSyncPayload(excludeOwnerUUID, logSince)`** now applies the FSYN watermark (minus `LOG_SINCE_MARGIN`) to the whole payload, not just the log.

- `Changed(t)` is `since == nil or t == 0 or t >= since`. Characters by `CharacterTime = max(inventory.lastScan, updatedAt, _rcvAt)`, import deals by `importedAt`, warbank by `lastScan`. Guilds are dropped from the payload (the receiver never merged them). Returns `(payload, stats)`.
- `charData.updatedAt` is stamped by `DB:SetCharRole` and by `Scanner` on class change, phantom role → none and gold change; `MergeCharacters` stamps `_rcvAt = time()` so a character relayed from a third account counts as changed on the next hop.
- `SendFullSyncTo` logs **`FULL_SYNC_SCOPE`**: `<target> | c/C characters, i/I import deals, warbank sent|unchanged, N bytes`. Reaches the maintainer through **Settings → Multi-Account → Copy Log**; this is the line to ask makkenmak for.
- `MergeFullSync` keeps insert-or-replace semantics, so a partial payload never deletes anything on the receiver. Wire-compatible: a peer that sends no watermark still gets the full payload.
- `test/sync_spec.lua` 90 → 107 (section 21).

### FQ-264 (#264): Tools drawer button for cleaning up trapped tasks

tikiwiki1531 asked for `/fq cleanup trapped` as a button.

- New `ToolRegistry` builtin **`cleanup`** ("Clean Up Trapped", `INV_Pet_Broom`, type `action`): runs `TodoList:ClassifyTasks`, prints "No trapped tasks" when there is nothing to do, otherwise `ns.cw:ShowConfirmDialog` with the count and per-reason breakdown; confirm calls **`TodoList:PurgeTrappedAndReport()`** (purge, sorted reason summary, UI refresh), which `/fq cleanup trapped confirm` now shares.
- Hidden by default: `DEFAULT_ORDER` ends with `cleanup`, `DEFAULT_HIDDEN.cleanup = true`. `toolbox.knownBuiltins` plus the `LEGACY_BUILTINS` list let `Config()` apply the shipped visibility exactly once per new builtin on an existing install, without touching tools the player has already shown or hidden.
- `test/tooldispatch_spec.lua` 28 → 44.

### Housekeeping

#285 and #264 closed by the merges (Player summaries in both bodies; the #264 summary went in by hand after a denied `gh issue edit`). Alpha2 Player updates go out on #285, #264 and #256 with this tag. #284 (two BNet accounts, same import → different lists) awaits `/fq state` from both accounts; #261 (RU realms) was nudged 2026-11-04, no reply. Draft PR #288 (Cogworks `v0.17.0` re-pin, override removal, itemstring/ilvldisplay specs load the vendored library) waits on cogworks#86. The alpha1 `.claude/worktrees/` leftovers are still attached locally.

## v0.13.4-alpha1

Two new reports from the 2026-10-23 Discord batch plus the two carry-overs from the v0.13.3 line. Embedded Cogworks-1.0 stays at **`v0.16.0`**; the `Core.lua` `ItemKeyToItemString` override stays (cogworks#83). **Schema stays at 14.** One new file, `BuySoldOut.lua` (toc after `BuyListSync.lua`). **F8 not yet run.** Each fix was built on its own branch (PRs #279, #283, #281, #282, squash-merged); master passes all 25 spec files.

### FQ-277 (#277): tasks already listed on the realm stayed in the to-do list

Fallout from FQ-262. `Tracker._SkipPullAlreadyPosted` declined to pull a task whose item was listed on the target realm, but nothing then finished the task: `CheckOwnedAuctions` matches only the current character's own auctions and only tasks assigned to it, while `SalesIndex:HasActiveAuction` is realm-wide (any character, any linked account). A task whose listing belonged to another character was never pulled and never completed.

- **`TodoList:SkipTaskToLog(idx, reason, charKey)`** — the FQ-179 shape (skipped log entry with `failReason`, remove from the active list, `TDLOG` delta so the partner inserts the entry and removes by UUID), factored for reuse. `SkipTask` still only flips status.
- **`TodoList:SkipAlreadyListedTasks(charKey, realm)`** — gated on `dfAvoidPostedRealms`; walks this character's pending sell tasks for the realm backwards and resolves each one, printing "Skipped: … you already have it listed on …". Called at the top of `Tracker:BuildPullOps` and `Tracker:AutoPullFromBank` (replacing the inline guard) and as **phase 4 of `CheckOwnedAuctions`**, after own-listing matches complete as posted.
- `test/postedrealm_spec.lua` 22 → 31: task leaves the list, log entry carries the reason and character, other-character listing resolved by the AH-open sweep, buy tasks and other characters' tasks untouched, setting off unchanged.

### FQ-278 (#278): skip buy tasks whose item is sold out (opt-in)

- **`buyAutoSkipSoldOut`**, default **false** (maintainer: optional). Settings → Auction House → "Skip buy tasks when the item is sold out". `/fq dump` `S|` line gains `soldOut=`.
- **`BuySoldOut.lua`** (new): on `AUCTION_HOUSE_SHOW` + 1.0s, collects this character's pending buy tasks for the realm at the browse/buy step with nothing in bags, not yet checked this visit, and issues one `AuctionAutoScan:ScanItem` each. On result: `AuctionScanCache:CountListingsForItemID(itemID, species, scanStartedAt - 1)` == 0 → `TodoList:SkipBuyTaskSoldOut`. A timeout, a failed send, or a result landing after `AUCTION_HOUSE_CLOSED` removes nothing. Pending count is taken before any scan is issued so a synchronous result cannot settle early. Shopping list rebuilds once.
- **`AuctionScanCache:CountListingsForItemID`** — counts listings across every key form (`<realm>|<id>;…`, `<realm>|t:i:<id>` with a `:`/end guard so i:123 ≠ i:1234, `<realm>|c:<id>`, pet forms) with a `scannedAt` floor.
- **`AuctionAutoScan:ScanItem(…, opts)`** — `opts.ignorePostingGate` bypasses `ahPostingEnabled == false`; the gate exists so FQ does not compete with TSM's post scan, and a buy-side lookup is not posting.
- **`TodoList:SkipBuyTaskSoldOut(idx, realm)`** — resolves the buy task ("Sold out on <realm>") and the sell half of its flip ("Buy skipped: <name> sold out on <realm>") via `SkipTaskToLog`. **`FindCorrelatedSellTasks`** factored out of `DeleteTask`, same predicate.
- `test/buysoldout_spec.lua` (37 checks), incl. the real counter driven through `ITEM_SEARCH_RESULTS_UPDATED` / `COMMODITY_SEARCH_RESULTS_UPDATED`. `test/wow_shim.lua` gains `C_Timer.NewTimer` / `NewTicker`.

### FQ-271 (#271): mini view non-task rows lost their tooltip after the first refresh

`UI:RefreshMini` clears every pooled row's `OnEnter`/`OnLeave` at the top of each pass; only task rows re-wired theirs. The creation-time handler is now `MiniRowOnEnter` / `MiniRowOnLeave` / `WireMiniRowTooltip`, re-installed by the dismissible notice rows, the Next Steps rows and the "Open Generator" row. `UI.ReplayHover` (FQ-259) then restores the hover for them too. No headless coverage (needs the live UI).

### FQ-254 (#254): bank pull left a few items behind on the first visit

Leading hypothesis fixed; the reporter never answered whether the popup showed "Pull tasks (N of M)". The cap counted empty slots only, so pulls that merge into partial stacks already in the bags were cut off by exactly that many.

- **`ns:GetBagStackRoom()`** — `{ [itemID] = units }` of room in the bags' partial stacks via `C_Item.GetItemMaxStackSizeByID`; unknown sizes and unstackables are never credited.
- **`ns:PlanPullWave(ops, freeSlots, stackRoom)`** — an op whose `_itemID` and `quantity` fit the remaining room takes no slot; once slots are gone only merges are kept, in order, never skipping an op (realm grouping from FQ-233 preserved). `Tracker:BuildPullOps` tags ops with `_itemID`. **`Tracker:AutoPullFromBank` now goes through `PlanPullWave` too** instead of its own `min(#moves, freeSlots)`.
- `test/pullwave_spec.lua` 20 → 35.

### Housekeeping

Closed #258, #259, #260, #262, #263 (shipped in v0.13.3) with Player updates. #256 Player update posted: the alpha5 delta path works (acc2 → acc1 reconnect 123 chunks / 28.9 KB in 16s) but acc1 → acc2 still sends ~449 KB of non-log payload (characters, imports, warbank, guilds) in ~257s; next step is incremental characters/imports in `BuildFullSyncPayload`. Four stale agent worktrees under `.claude/worktrees/` (FQ-258/259/260/262, squash-merged) are still attached locally.

## v0.13.3

Public stable release. **Same code as `v0.13.3-alpha6`.** This promotion is the docs finalization plus the release tag, per the channel-semantics convention. Embedded Cogworks-1.0 is `v0.16.0`; `## Interface` is `120105` (WoW 12.1.5). **Schema 14**, unchanged since v0.13.2. One new file this line: `ItemLevelDisplay.lua` (alpha2). The `Core.lua` `ItemKeyToItemString` override ships again. cogworks#83 is fixed upstream but has no tagged release past v0.16.0, so the override and the `.pkgmeta` `v0.16.0` pin stay. The rollback is still owed.

Since v0.13.2 this line shipped across alpha1 to alpha6:

- **FQ-256 (alpha1 → alpha5)**: same-BNet whisper sync. alpha1: the mutual-reconnect double payload (`outboundFullSync` guard), throttle results read instead of assumed, `FULL_SYNC_INCOMPLETE`/progress/"Syncing N%", single `table.concat` reassembly, receiver-owned characters dropped from the payload. alpha2: incremental log via the `builtAt` watermark carried in FSYN (the log was ~80% of a 5.2 MB payload), archive/templates out of the payload, `TDCOMMIT` actually emitted, the newer active list wins, multi-chunk deltas marked in flight until drained. alpha5: seq-set delta dedupe (the real TDCOMMIT loss), TDCOMMIT/TDCLEAR survive queue eviction and parked retries, TDCLEAR carries list identity, idempotent TDCOMMIT, PING/PONG out of the sync log (ring 500), never-synced watermark `0`, `ns:TrimLogToCap` by time after merge, `/fq dump` `SY|` line. Wire-compatible with older clients throughout.
- **FQ-272 (alpha3 → alpha4)**: alpha3 added per-op `xpcall` in both BankQueue engines plus `GuardedPhase` around deposit sub-phases. Its first stack pointed at the root cause: the bare `GetItemInfo` global is gone from the live client. alpha4 switched `BankQueue`/`Tracker` to `C_Item.GetItemInfo`, and fixed the silently nil-guarded `GetDetailedItemLevelInfo`/`IsUsableItem`. The guards stay. Confirmed fixed by the reporter; #272 closed.
- **FQ-262 (alpha2)**: `dfAvoidPostedRealms` leaked in four places. Fixed via `DealFinder:ApplyQuantitySelection`, `DemotePostedRealmDeals`, `Tracker._SkipPullAlreadyPosted`, and expired entries no longer counting as posted in `SalesIndex`.
- **FQ-259 (alpha2)**: `UI.ReplayHover` re-fires `OnEnter` after row rebuilds. #271 (MiniView non-task rows) was filed from this work and is not fixed in this line.
- **FQ-258 (alpha2)**: `ns.IlvlDisplay` puts `Name (ilvl)` on gear rows and the import ilvl in the tooltip.
- **FQ-260 (alpha2)**: global `extrasMode` row in **Settings → Item Management**.
- **TSM audit**: v4.14.77 (alpha2, #263), then v4.14.78 (alpha6). `MakePostDecision`/`IsAuctionFiltered` unchanged both times.
- **12.1.5 (alpha6)**: Interface `120100` → `120105`; Syndicator 287 / TSM v4.14.78 / Auctionator 341 dependency surface re-checked, nothing changed.
- **Process**: `test/sync_spec.lua` added (90 checks, mutation-checked). `taskonlydeposit_spec` no longer stubs globals the live client lacks. 24 spec files green.

Known and deliberately not blocking: **#256** stays open pending makkenmak's alpha5 logs (the watermark/TDCOMMIT fixes aren't yet confirmed in the field). **FQ-254** (bank pull leaves a few items behind on the first visit) and **#271** carry over to the next line.

F8 was not run on the individual alphas. Stable was tagged on maintainer direction.

## v0.13.3-alpha6

Patch 12.1.5 compatibility. Embedded Cogworks-1.0 stays at **`v0.16.0`**; the `Core.lua` `ItemKeyToItemString` override stays (cogworks#83). **Schema stays at 14.** No new files. **F8 not yet run.**

### 12.1.5 / dependency audit (#276)

- **`## Interface: 120105`** (was 120100). 12.1.5 went live 2026-10-13 (US) / 10-14 (EU), so FlipQueue loaded as out of date. Syndicator 287 and TSM v4.14.78 both ship 120105; TSM dropped 120100 from its retail list.
- **`TSM_AUDITED_VERSION` → v4.14.78.** Re-read `AuctioningOperation.Load` (184), `IsAuctionFiltered` (269) and `MakePostDecision` (417–510): same line numbers, same setting list, every branch unchanged. `matchWhitelist` still defaults true at `Schema.lua:270`. `AuctionPost:ResolvePostPrice`'s port is still accurate. Without the bump, players on v4.14.78 got the one-time newer-TSM warning.
- **Dependency surface checked, no changes needed:**
  - **Syndicator 287:** `API.GetAllCharacters` / `GetByCharacterFullName` / `GetWarband` / `DeleteCharacter` / `IsReady`; events `Ready`, `BagCacheUpdate`, `WarbandBankCacheUpdate`; slot fields `itemLink` / `itemCount` / `isBound`; `bags` / `bankTabs[].slots` / warband `bank[].slots` layout; `SYNDICATOR_DATA.Version` 2.
  - **TSM v4.14.78:** the 8 `TSM_API` functions FQ calls; the `TradeSkillMasterDB` keys it reads (operations / sharedOperations / groups / items / whitelist / matchWhitelist / globalOperations / csv*); the `TSM_APPHELPER_LOAD_DATA` hook.
  - **Auctionator 341:** `API.v1.CreateShoppingList` / `GetShoppingListItems`; `Shopping.ListManager:GetIndexForName` / `Delete`.

All 24 spec files pass.

## v0.13.3-alpha5

FQ-256 follow-up from makkenmak's alpha3 logs. Embedded Cogworks-1.0 stays at **`v0.16.0`**; the `Core.lua` `ItemKeyToItemString` override stays (cogworks#83). **Schema stays at 14.** No new files. **F8 not yet run.**

### FQ-256 (#256): to-do list never reached the other account; logs never showed the start of a sync

The logs are from 10-14, with both accounts on alpha3. acc1 (Moexbridge) → acc2 (Moexbridges): `FULL_SYNC_SENT 18432/18432 chunks in 2498s, 0 throttled`, 4,331,323 bytes. alpha2's estimate compared this against the 10-10 transfer (22,002 chunks), but that one went **acc2 → acc1**, so the two can't be compared. acc2's log grew to 18,301 entries (its own ~9.6k plus acc1's ~8.7k): the full log was merged. That fits the first completed acc1 → acc2 sync, where `lastFullSync == 0`. acc1 dumped `TD|none` while acc2 held a 525-task list. Neither 200-line sync log reached back to the start of the transfer.

- **Delta dedupe tracks applied seqs** (`Sync:SeenDeltaSeq`). It used to drop anything with `seq <= lastRecvSeq`. When the first copy of a large TDCOMMIT lost a chunk, the resend arrived after smaller, later deltas had already raised the mark, and was dropped as seen. The ACK goes out before the dedupe, so the sender also forgot it. Now: a set of applied seqs above `recvSeqFloor`. The floor starts at the old `lastRecvSeq`, so existing records re-apply nothing; the set keeps 1,000 seqs behind the newest.
- **List deltas survive the queue.** `TrimPending` evicts the oldest delta that isn't a TDCOMMIT/TDCLEAR. The 500 cap used to drop the oldest outright, and a posting session queues hundreds of TDSTATUS/TDLOG for an offline partner. When TDCOMMIT/TDCLEAR run out of retries, they are parked (`sentAt = 0`) for `ReplayPendingDeltas` instead of dropped.
- **TDCLEAR names its list** (`{name, createdAt}`), and the receiver clears only a matching active list. An older client's empty payload still clears. **TDCOMMIT is idempotent** (`Sync:ApplyTodoCommit`): the same list, or `append`, merges by task UUID instead of committing again.
- **Sync log keeps the start of a sync.** PING/PONG are no longer logged: a pair every 15s wrote 4 lines, so the 200-line ring held about 12 minutes. `SYNC_LOG_MAX` is now 500.
- **Never-synced watermark.** With `lastFullSync == 0`, `GetLogWatermark` returned `-86400`, and FSYN's `^(%d+)` read it as no number. The result was the same (full log), but only by accident. It now returns nil, which sends `0`.
- **Log cap after a merge.** New `ns:TrimLogToCap()` (DB.lua) drops entries oldest *by time*. Login cleanup and `MergeLog` both use it. Merged entries are appended with older timestamps, so front-trimming would have dropped our own newest entries.
- **`/fq dump` `SY|` line** per partner: state, `lastFull` / `logBuilt` / `peerSince`, sent and received seq, pending deltas by type.

`test/sync_spec.lua` 65 → 90 checks. Reverting any one fix fails its targeted case (dedupe, eviction, watermark, heartbeat log, TDCLEAR identity, merge trim, double commit). All 24 spec files pass.

## v0.13.3-alpha4

Root-cause fix for FQ-272. Embedded Cogworks-1.0 stays at **`v0.16.0`**; the `Core.lua` `ItemKeyToItemString` override stays (cogworks#83). **Schema stays at 14.** No new files. **F8 not yet run.**

### FQ-272 (#272): every warbank deposit failed with "attempt to call a nil value"

The alpha3 `xpcall` guard caught it on the first try. crameroni's debug log shows all 37 deposits failing at `BankQueue.lua:306`, `FindStackTarget`'s `GetItemInfo(itemLink)`. The bare global `GetItemInfo` no longer exists on the live client (Interface 120005); only `C_Item.GetItemInfo` does. `PickDepositSlot` calls `FindStackTarget` first for every deposit, so no deposit could succeed. Pulls never reach that function, which is why they kept working.

- **Live crashes fixed:** `BankQueue.lua:188` (`ItemMatchesTabFlags`, reached only for warbank tabs with deposit filters set), `BankQueue.lua:306` (`FindStackTarget`, every deposit), and `Tracker.lua:286` (`WalkBagsInScope` reagent check, reached when reagent deposits are on) now call `C_Item.GetItemInfo`.
- **Silent no-ops fixed:** `GetDetailedItemLevelInfo` (`TSM.lua` op-price ilvl lookup, `/fq` ilvl diagnostics in `UI/SlashCommands.lua`) and `IsUsableItem` (`UI/ToolRegistry.lua`) were nil-guarded, so they quietly returned nothing. They now use the `C_Item` versions.
- `test/taskonlydeposit_spec.lua` stubbed the removed global, so it hid the bug. The class data now lives on the `C_Item.GetItemInfo` stub and there is no global; the spec errors against the old `Tracker.lua`. 24/24 specs pass.

The alpha3 guards stay in place.

## v0.13.3-alpha3

One diagnostic fix for FQ-272. Embedded Cogworks-1.0 stays at **`v0.16.0`**; the `Core.lua` `ItemKeyToItemString` override stays (cogworks#83). **Schema stays at 14.** No new files. **F8 not yet run.**

### FQ-272 (#272): deposits stall silently after a successful pull

crameroni (0.13.2): the bank popup opens but nothing is deposited, in auto or manual. Pulls work. Their dump shows 64/64 pulls through `ProcessSync`, then `Bank popup: 0 pulls, 17 deposits` and DoDeposits' opening `BankOpProgress(0, 0, "Depositing")`. After that, nothing: no `[deposit-pick]` line (logged on every `PickDepositSlot` call, debug off or not) and no `BankPopupComplete`. The chain died on an uncaught Lua error somewhere between `DoDeposits` (`Tracker.lua`) and `PickDepositSlot`, which covers the `AutoDepositToWarbank` bag scan and the first `HandleOp`. Every helper on that path checks out statically, so the cause is still open. The two later `BeginBankExecution totalOps=30` lines are the Debug Console fake-op buttons.

- **Per-op `xpcall` in both engines.** `BankQueue:Process` NextOp and `ProcessSync` doIssue run each op under `xpcall`. On error, the stack goes to the debug ring via `ReportOpError`, the op counts as failed (`stats.errors` / `nonRetryableErrors` + `failedNames`), and the batch continues. The player gets one red chat line per run.
- **Guarded deposit sub-phases.** The warbank, extras and reagents sub-phases in `DoDeposits` run through `GuardedPhase`. An error in the scan before the engine starts logs its stack, `Abort`s any queue that is still running, counts the phase's ops as failed, and continues to the next sub-phase, so the popup reaches its summary. The continuation is once-guarded, so an error thrown after the phase has already continued can't run the chain twice.

No root-cause fix yet; the next dump from an affected player carries the stack.

## v0.13.3-alpha2

Six issues: the FQ-256 follow-up from makkenmak's alpha1 measurement, four from the 2026-10-09 Discord batch, and the TSM audit #263 asked for. Embedded Cogworks-1.0 stays at **`v0.16.0`**; the `Core.lua` `ItemKeyToItemString` override stays (cogworks#83). **Schema stays at 14.** One new file, `ItemLevelDisplay.lua` (toc line 28). **F8 not yet run.** Each fix was built on its own branch, and the combination passes all 24 spec files (`test/*_spec.lua`).

### FQ-256 (#256): full sync, part 2. The log was the payload

makkenmak's alpha1 log: `FULL_SYNC_SENT … 22002/22002 chunks in 2966s, 0 throttled`, which is **5.2 MB at the queue's ~7.4 msg/s with no server throttling**. The alpha1 estimate of 400 KB was 13× low. Both status dumps show the sales log at its cap (10,000 and 9,586 entries); at ~408 bytes per entry that is ~4 MB, about 80% of the payload. `MergeLog` only inserts entries the receiver lacks and never updates existing ones, so re-sending entries the partner already holds is pure transfer cost. The receiving side was never the bottleneck: deserializing a 4 MB log costs ~0.4s of CPU in stock Lua 5.1. Character data is small and was already in sync (85 characters and 404 rows on both sides).

- **Incremental log via a watermark.** Each payload carries `builtAt` (sender's clock at build time). The receiver stores it as `partner.logBuiltAt` and returns it in FSYN as `"<w>[;n]"`. The sender stores that as `partner.peerLogSince` and sends only log entries newer than `w - 300s`. The watermark is the build time, not the merge time, because entries created during a 45-minute transfer postdate the build. It bootstraps from `lastFullSync - 1 day` for links already established, so the first alpha2 sync is already incremental. Entries inserted by `MergeLog` are stamped `_rcvAt`/`_rcvFrom`, so incremental sends relay them to third partners but never echo them back to their source. A sender that filtered from later than the receiver holds logs `FULL_SYNC_LOG_GAP`; the receiver re-requests and leaves its watermark where it was.
- **Compatible with older clients both ways.** An older client sends a bare FSYN, which clears `peerLogSince`, so it gets the full log. It also ignores the FSYN payload. A new client with no watermark sends `0`.
- **The initiator waits for the watermark.** `RequestFullSyncWith` sends FSYN and builds nothing until the partner's FSYN arrives (a current partner answers once with `;n`), falling back to building after `FSYN_REPLY_WAIT` (10s) for older partners. A mutual reconnect needs no answer, because both sides already sent FSYN. `awaitingReply` dedupes repeat requests in that window. FSYN moves from priority 5 to 4, so it no longer waits behind the partner's own FDAT.
- **Archive and templates left out of the payload.** `MergeTodoLists` reads only `active` and `upcoming`; the archive (up to 50 lists, 188 KB in the maintainer's data) was dropped on arrival.
- **To-do lists reach the partner immediately.** `TodoList:CommitList` now emits `TDCOMMIT`. `ApplyDelta` has handled it since v0.9, but nothing ever sent it. This is makkenmak's "I can only see the todo on one of the accounts": a new list could only travel inside a full sync, which takes about 50 minutes on that link. Merging different active lists no longer mixes them: the newer list (`createdAt`) wins and the replaced one is archived; the same list still merges tasks by UUID.
- **Multi-chunk deltas were sent four times and could never arrive.** The retry clock started at enqueue, so a delta that took longer than `RETRY_INTERVAL` (5s) to drain was re-queued `MAX_RETRIES` times while the first copy was still in the queue, then dropped. An `IMP` delta (a whole import source) or a `CHAR` delta could do this. Now `SendDeltaEntry` marks it `inFlight` until the last chunk drains. `inFlight` is cleared on load because `pendingDeltas` persist. The receiver also discarded a chunk-reassembly buffer 60s after its *first* chunk, so any delta over ~450 whisper chunks (~100 KB) never completed. It now expires after 60s of silence.

`test/sync_spec.lua` → 65 checks. It now uses a fake-clock `C_Timer` and `time()`, because the shim's inline timers hid the FSYN wait. New cases: incremental log, older-partner compatibility, payload trim, a ~60 KB delta over a slow link arriving once and intact, and active-list precedence. Mutation-checked: the retry fix, the reassembly fix and the log filter each fail a case when reverted.

### FQ-262 (#262): "avoid realms where I already have an auction posted" leaked in four places

Shylynce: the box is ticked, yet items are pulled for realms that already have them listed.

1. **Deal Finder undid its own avoidance.** `ApplyQuantitySelectionFn` (a local in `UI/DealFinderPage.lua`) ran after `ApplyPriority` on every scan and every reorder, and re-picked the top N realms by score, ignoring `hasActiveAuction`. It is now `DealFinder:ApplyQuantitySelection`: clean realms fill the quantity first, and a posted realm is selected only when every candidate is posted (the documented fallback, flagged by `selectedPosted`).
2. **The generator never consulted the setting.** New `DemotePostedRealmDeals` in `TodoGenerator.lua` moves deals whose target realm already lists the item behind every other deal after sorting, so they only get stock no clean realm wanted.
3. **The bank pull never re-checked.** `Tracker:BuildPullOps` and `Tracker:AutoPullFromBank` pulled for every task on the realm. On AH open, `CheckOwnedAuctions` then matched the existing listing to the task and marked it done, leaving the pulled stack in the bags. New `Tracker._SkipPullAlreadyPosted` skips those pulls and prints a yellow chat line once per task per session.
4. **Expired "active" entries counted as posted** in `SalesIndex` (false positives only). Fixed.

All gated on `dfAvoidPostedRealms` (default on). **Behaviour note:** with the setting on, a sell task for an item already listed on the current realm is no longer pulled at all, which also covers the all-realms-posted fallback. That is what the player asked for, and the chat line makes it visible. Not covered: "Pull Saleable" (`AuctionPost:ScanBankForSaleable`) ignores tasks and listings by design. `test/postedrealm_spec.lua` has 19 checks; 6 fail against the old code.

### FQ-259 (#259): to-do tooltip flashes and disappears

Every refresh rebuilds rows by hiding and re-showing them (`ScrollTableMixin:Render`, `UI:RefreshMini`). A tooltip hides with its owner, and since the mouse never left the row, no new `OnEnter` fires. Refreshes are event-driven and constant: `BAG_UPDATE_DELAYED` (debounced 0.5s), every sync delta, partner-state changes, AH/mail/bank events, and the auction-expiry ticker. New `UI.ReplayHover(frame)` (`UI/ScrollTable.lua`) re-runs the row's `OnEnter` when it is visible, under the mouse and holds mouse focus (`GetMouseFoci`, falling back to `GetMouseFocus`). It is called at the end of `Render` and `RefreshMini`, so it covers every ScrollTable page. `test/hoverreplay_spec.lua` (13). Not fixed, filed for follow-up: MiniView rows that aren't tasks lose `OnEnter` after the first refresh (`MiniView.lua:490`).

### FQ-258 (#258): item level beside gear names; the "ilvl 44" tooltip

**Why 44.** FlippingPal website pastes and Auctionator/PBS lists carry only a name plus a DATA-line item level. `Import.lua:401-404` stores `itemKey = <name>` with no bonus IDs, and buy tasks inherit it (`TodoGenerator.lua:1363`). The tooltip falls back to `SetItemByID` of the base item, which the client scales to the hovering character. Buyers usually shop on low-level alts, hence 44. No link can be built to fix this, because the variant information was never in the import. The MiniView tooltip failed outright for name-keyed tasks.

New `ItemLevelDisplay.lua` (`ns.IlvlDisplay`) resolves an item level in this order: the live import record's ilvl, the importKey's `:iNNN` suffix, `task.ilvl`, then the level computed from the item key. Only for equippable gear; nothing for bags, tabards, shirts, pets, commodities or recipes. Memoized per itemID, name and key, caching hits only. Rows show `Name (233)` on the to-do page (post-now, next-steps and grouped views) and the MiniView. The tooltip adds "Item level from import: N", plus a grey note when the tooltip's own number differs because of scaling. MiniView name-keyed tasks now resolve an itemID, so they get a tooltip at all. ScrollTable gains an optional per-row `_tooltipHook`, called in `pcall`. `test/ilvldisplay_spec.lua` (32). Side effect: the name column now sorts and filters with the ` (233)` suffix.

### FQ-260 (#260): deposit only task items

The option already existed: `extrasMode = "disabled"` (Off) makes the bank popup deposit only task items. It was reachable only from the Characters page, and the default (Manual) still puts every extra into the Execute batch, with no per-item untick. New row: **Settings → Item Management → "Extra item deposits"** (Auto / Manual / Off), writing the global `extrasMode`. Per-character overrides on the Characters page still take precedence, and the row's description says so. The bank popup's extras header now reads "Deposit extras - not tasks (N)", with a hint line pointing at the setting. `test/taskonlydeposit_spec.lua` (7).

### TSM posting audit → v4.14.77

#263's diagnostics showed `TSM posting audit: running=v4.14.76 audited=v4.14.75 status=ahead`. Re-audited against **v4.14.77** (the latest installed). `MakePostDecision` still starts at line 417 and `IsAuctionFiltered` at 269 in `LibTSMSystem/Source/Operation/AuctioningOperation.lua`, and every branch matches `AuctionPost`'s port. One nuance was confirmed rather than changed. TSM checks `matchStackSize` only when `private.maxStackSizeFunc` is set, and retail never sets it: `Core/Service/Operations/Core.lua:69` passes it only with `AH_STACKS`. `Load` therefore never registers `matchStackSize` on retail, so FlipQueue's ungated check in `IsAuctionFiltered` is an equivalent no-op. `Load` adds no setting that `MakePostDecision` reads, and `matchWhitelist` still defaults to true at `Schema.lua:270` under the same key. `TSM_AUDITED_VERSION` bumped to `v4.14.77`; no behaviour change. Players on v4.14.76 now report `status=behind`, which is silent: no chat warning, diagnostics line only.

## v0.13.3-alpha1

One issue, from makkenmak's same-Battle.net whisper link (Moexbridge ↔ Moexbridges, Aerie Peak). Embedded Cogworks-1.0 stays at **`v0.16.0`**; the `Core.lua` `ItemKeyToItemString` override stays (cogworks#83 rollback still owed). **Schema stays at 14**; no SavedVariables change. The wire format is unchanged, so this alpha syncs with v0.13.2 partners. Those partners still send duplicates and lose throttled chunks, so both sides need the alpha for the full effect. **F8 not yet run.** Before an alpha2, read a tester's `FULL_SYNC_SENT` line: elapsed time and throttle count are the first real measurement of the whisper link's rate.

### FQ-256 (#256): incredibly slow sync

**What the logs showed.** Two v0.13.2 sync logs from 17:24–17:26. Pairing and transport are healthy: no `REJECT` (the #234 symptom is gone), and PING/PONG round-trip every 15s in both directions. Both sides sent FSYN within one second of each other: A on `PING_RECONNECT`, B on `PONG_RECONNECT`. Both then logged `RECV FSYN`. Neither side ever logged `SEND FEND` or `FULL_SYNC_DONE` in the 1.5–2 minutes covered. `FDAT` is excluded from the sync log, so v0.13.2 cannot tell a slow transfer from a dead one.

**Defects found:**

- **Every mutual reconnect doubled the transfer.** `RequestFullSyncWith` sends FSYN and then the payload. The receiving side's `OnFullSyncRequest` answered that FSYN with another full payload, even though its own `RequestFullSyncWith` had already queued one. Both sides do this at once, which the logs show, so each side sent its data twice. Fixed with a per-partner `outboundFullSync` in-flight guard covering both entry points. A request inside the window logs `FULL_SYNC_SKIP`; `ForceSyncByUUID` reports "Already syncing (n/N sent)".
- **Throttled sends were counted as sent.** `DrainQueue` checked only `pcall`. Retail `SendAddonMessage` returns `Enum.SendAddonMessageResult` and drops the message on `AddonMessageThrottle`/`ChannelThrottle`; it does not raise. The result is now read (`ToSendResult`, which also tolerates boolean and no-value returns from older clients and `BNSendGameData`). A throttled entry is requeued at its bucket head, keeping chunk order, and the queue pauses `THROTTLE_BACKOFF` (1s). **Not confirmed as active in the reporter's logs:** their heartbeats all got through during the transfer, which argues against a heavy per-message throttle at 8 msg/s. Kept as correctness hardening, and the new logging will settle it.
- **A failed transfer was invisible.** At FEND with missing chunks, `OnFullSyncEnd` printed only through `PrintDebug` (the reporter has `debug=0`) and left the partner in `syncing`. It now logs `FULL_SYNC_INCOMPLETE` with the first missing index, tells the player in chat, and returns the partner to `connected`. Deserialize failure logs `FULL_SYNC_BAD_DATA`. A payload build/serialize error is caught and logged as `FULL_SYNC_ERROR` instead of leaving the partner waiting on a FEND that never comes.
- **Overlapping transfers could merge into garbage.** `OnFullSyncData` kept one buffer per sender and wrote into it regardless of transfer. Chunk 1, or a changed total, now starts a fresh buffer (`FULL_SYNC_RESTART` logs what was dropped). No wire change: chunks are sent in order.
- **Quadratic reassembly.** `serialized = serialized .. chunk` over ~2,000 chunks is replaced by one `table.concat`.

**Payload trim.** `BuildFullSyncPayload(excludeOwnerUUID)` no longer sends a partner the characters it owns; `MergeCharacters` already ignores them on arrival. Relay of third-party characters is unchanged.

**Observability.** The log now shows `FULL_SYNC_SEND` (chunks and bytes), `FULL_SYNC_RECV`, `FULL_SYNC_PROGRESS` every 25% in both directions, `FULL_SYNC_SENT` (elapsed time and throttle count), and `FULL_SYNC_DONE` (bytes and elapsed time). `THROTTLED` is rate-limited to once per 30s. Partner rows in the mini view and Settings show "Syncing N%" (`GetFullSyncProgressText`), refreshed at 5% steps. Progress counts on drain through a new `Enqueue` `onSent` callback, which also fires on a hard send error so a failed FEND still clears the in-flight state.

**Size context.** The maintainer's own SavedVariables serialize to 408 KB of full-sync payload: 1,737 whisper messages at 235 bytes, about 3.6 minutes at the 8 msg/s drain rate. The largest parts are `todoLists` (188 KB), `characters` (113 KB), and `log` (76 KB). Compression and history trimming are the next speed lever. Both change the wire format, so they need a capability handshake and were deliberately left out.

**Tests.** New `test/sync_spec.lua`, 41 checks. It loads two `Sync.lua` instances on a fake wire with a token-bucket throttle (10-message burst, 1/s refill) and a fake clock. Cases: a full sync survives the throttle; repeat requests are deduped; receiver-owned characters are excluded; a dropped chunk is reported; a restarted transfer replaces a stale buffer; a FEND send error still clears state; a mutual reconnect sends one copy per side; a build error is logged. Mutation-checked: with throttle handling disabled, 9 checks fail. 20 spec files, all passing.

## v0.13.2

Public stable release. **Same code as `v0.13.2-alpha5`** — this promotion is the docs finalization plus the release tag, per the channel-semantics convention. Embedded Cogworks-1.0 is `v0.16.0` (MINOR 31); `## Interface` is `120100` (WoW 12.1.0). **Schema 14** (the FQ-177 default flip, alpha3). The `Core.lua` `ItemKeyToItemString` override ships one more release — the corrected builder is merged upstream (cogworks#83) but v0.17.0 is untagged, so the override and the `.pkgmeta` `v0.16.0` pin stay; rollback owed on the next line.

Since v0.13.1 this line shipped across alpha1–alpha5 — a backlog round in alpha1, then a patch-day build and three tester-driven follow-ups:

- **FQ-235 (alpha1)** — commodities out of the cross-realm deal pool: `ns:IsCommodity` (API answer first, max-stack proxy while uncached, Unknown deliberately never cached), `FilterPoolCommodities` behind `dfExcludeCommodities` (default on), `AuctionPost` delegating so posting and deal-finding can't disagree.
- **FQ-217 (alpha1)** — pinned TSM profile revalidated via `TSM:GetProfileState`; dead pins fall back to the active profile with a once-per-session notice; the group tree names the profile it rendered.
- **FQ-219 (alpha1)** — toys dispatched as toys (`type = "toy"` + numeric ID, attribute cleared per call); `dispatchValue`/`dispatchName` split keeps localized names on screen.
- **FQ-245 (alpha1)** — `storage` character role: holds stock, takes no work; `ns:CharHoldsStock` / `ns:CharIsStorage`, no gate rewrites needed.
- **FQ-248 (alpha1)** — `FindBestAssignment` returns `(nil, reason)`; `noSeller` breakdown (excluded from the sum invariant by design) names buy-only realms and the actual fix.
- **FQ-177 (alpha1 → alpha3)** — inflation markers (`ns:FPPriceInflation`, 10× `DBRegionMarketAvg`) pointing at the price-source setting from where the wrong price shows (alpha1); then the default flipped Listing → **Auto** with a one-time notice, one-shot migration to **schema 14** that never touches an explicit prior choice (alpha3).
- **FQ-249 (alpha2 → alpha3, five builds of attention)** — variant gear priced wrong: item level now derived from the item key instead of guessed, nearest-ilvl matching bounded (alpha2); bound widened from measured spread, per-realm ilvl-spread check silences the `~` warning where price doesn't vary by ilvl, **Settings → Pricing** trust control, full provenance tooltips including AppData age (alpha3); item-string builder round-tripped against real WoW strings (alpha5 line).
- **FQ-251 (alpha2 → alpha3)** — alts resolved without a prior login to their realm; skip counts surfaced instead of a tidy "30 / 30"; `/fq debug alts` added, then fixed to stop reporting fiction (wrong staleness source, silently-contributing-nothing characters now called out).
- **FQ-250 (alpha2)** — shift-click item links everywhere in the UI.
- **12.1.0 (alpha2)** — Interface `120007` → `120100`; posting re-audited against TSM v4.14.75.
- **FQ-252 (alpha3)** — priority criteria normalized to one scale before the ordered comparison, so the list decides lexicographically instead of letting an unbounded criterion outweigh a boolean above it.
- **FQ-253 (alpha4)** — unknown listing counts render `?`/`unknown` instead of `0`; opt-in "count no-data realms as no competition" at half strength; reordering re-ranks immediately via the extracted `ReapplyPriority`.
- **FQ-255 (alpha5)** — deterministic realm iteration (sorted, not `pairs` over a hash); `realmOrder` criterion seeded from `TSMRealms:GetRealmActivity` (distinct-item counts from AppData, memoised), `UI/RealmOrderPopup.lua` drag list; the unreachable `population` criterion self-healed into stored orders and relabelled "Most Listings".
- **Process** — `PriceTooltip` made load-order independent; a stray `ApplyQuantitySelection` global removed; spec suite grew by ~150 assertions across seven new files.

Known and deliberately not blocking: **FQ-254** (bank pull leaves a few items behind on the first visit; reopening finishes them) — reported 2026-08-17, has a workaround, next line.

F8 was not run on the individual alphas, but the line has live tester exposure end to end: Shylynce drove alphas 2–5 (FQ-249/251/252/253/255 are all their reports) and confirmed alpha5 "working very well" on #249. **F8 waived on maintainer direction for this stable tag**, on the strength of that exposure.

## v0.13.2-alpha5

One issue, from Shylynce testing alpha4. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31) — the corrected `ItemKeyToItemString` is merged upstream as v0.17.0 but not yet tagged, so the `Core.lua` override and its `.pkgmeta` pin stay put. **Schema stays at 14** — the priority-order repair is a self-heal in `DB.lua`, not a migration. **F8 not yet run**; the realm-order popup is new UI and is the thing to look at first.

### FQ-255 (#255): realm order — tied realms were picked arbitrarily

Shylynce, after the #252/#253 fixes: *"when it chooses a realm for an item, and there are multiple realms to choose from out of the list of no items on that realm, it chooses randomly it seems like… if it can prioritize the dead realms with the most population."*

**The "randomly" was literal.** `GetSellRealms()` returns a hash and `ScanChunked` walked it with `pairs`, whose order is unspecified. `ApplyPriority` selects on strict `>`, so tied realms resolved to whichever the iterator yielded first — potentially differently between sessions for identical data. #252 made this *more* visible, not less: normalized scoring produces exact ties far more often than the old unbounded arithmetic did, and two no-data realms tie on every criterion at once. Iteration is now sorted by normalized realm key.

**Realm order as a ranking criterion.** No population data exists anywhere in the addon — `RealmData.lua` carries only connected-realm AH groupings — and the `population` criterion's per-item auction count is precisely unavailable in the case that matters, since a no-data realm has no count. So `TSMRealms:GetRealmActivity(realm)` counts the distinct items a realm's AH lists, straight from the AppData already loaded. Measured against the live 40-realm file: Moon Guard 22,849, **Area 52 22,402**, Illidan 20,869 … Goldrinn 4,158 — a 5.5× spread that agrees with which realms players call mega-servers, and puts Area 52 second, which is the call the reporter made. Counting `{` rather than parsing makes it a single character scan, memoised alongside the other AppData-derived caches; verified to reproduce the parsed entry counts exactly.

New `realmOrder` criterion scores a realm by its rank in `dfRealmOrder`, seeded from that activity and overridden by dragging. An empty setting means "follow TSM's data" rather than a frozen snapshot; a stored order self-heals by appending realms captured since it was saved, so a new mega-server ranks on merit instead of sorting last for having arrived late. Unranked realms score 0, below every ranked one.

`UI/RealmOrderPopup.lua` holds the drag list — the Deal Finder config column doesn't scroll and the realm list runs to dozens of rows. Realms you sell on are green; each row shows its listing count, so the default ordering shows its evidence rather than asking to be trusted. "Reset to busiest first" clears the stored order rather than rewriting it with today's seed.

**Also fixed, found on the way: `population` has been defined but unreachable since it shipped.** `DF_ALLOC_META` has always listed it; `dfPriorityOrder` never did, and the priority widget is reorder-only with no way to add a criterion. `DB.lua` now appends any known criterion missing from a stored order — self-healing rather than a migration, since it is idempotent, survives a restored backup, and covers criteria added later without a schema bump. Appending is safe by construction: a criterion at the bottom only decides cases that already tied and previously resolved arbitrarily. Relabelled "High Population" → "Most Listings", which is what it actually measures.

`test/dealfinderpriority_spec.lua` 28 → 36.

**Deliberately not built:** a CSV import of external realm population data. The data is ordinal and slow-moving, TSM already supplies a live signal that refreshes hourly, and an import costs a paste surface to harden plus a third-party format to track. Revisit if players ask.

## v0.13.2-alpha4

Everything here came out of Shylynce testing alpha3 the night it shipped. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31). **Schema stays at 14** — no migration. **F8 not yet run.**

### FQ-253 (#253): the two reasons alpha3's ranking fix looked like it hadn't worked

Shylynce, testing FQ-252 on alpha3: *"I tried the priority to no competition first… seems like it still isn't choosing the realms with no data, its choosing realms with high margin, for example on Sargeras and Frostmourne there is none posted, but it chose to post on tich."* Two defects either side of the scoring fix, which is why the scoring fix alone didn't resolve it.

**1. `numAuctions or 0` rendered *unknown* as *zero*.** `noCompetition` is set conservatively and correctly (`DealFinder.lua:446`): a realm on the regional-fallback rung has `numAuctions == nil` — no per-realm data for that item — so it is unknown, not empty. But both display sites collapsed nil to 0 (`UI/DealFinderDetail.lua:402` tooltip, `:614` comparison table). The player reads `0` in the AH column, concludes there is no competition, and watches "no competition" skip it. The data was right and the display contradicted it. Now `?` in the table, `unknown` in the tooltip.

Note the interaction with FQ-249: variant gear that misses on a realm lands on the regional rung, so the realms showing a false `0` are exactly the ones that item isn't priced on.

**2. Reordering the priority list never re-ranked.** `UI/DealFinderPage.lua` passed `RenderPriority` as `RenderAllocList`'s `onChanged`, and `RenderPriority` only re-renders the widget rows — `ApplyPriority` was never called, so results already on screen kept the ranking they were scanned with. The only re-rank triggers were a fresh scan or the "Auto-select by priority" checkbox, whose handler carried its own inline copy of the re-rank. Extracted that copy into `ReapplyPriority` (forward-declared above the priority list, assigned once `ShowItem` / `ApplyQuantitySelectionFn` exist) and routed both paths through it so they cannot drift.

Removed a stray global on the way: `ApplyQuantitySelection = ApplyQuantitySelectionFn` had exactly one reader — the inline copy now deleted — and was leaking a global into the WoW namespace.

**3. Made the unknown/empty question a setting rather than a ruling.** New `dfUnknownAsNoCompetition` (Deal Finder options, **default off**) decides whether the "No Competition" priority also counts realms TSM has no data for.

It grants **half credit** rather than full, which is the part worth keeping: a realm checked and found empty is better evidence than one we know nothing about, so the ordering becomes known-empty > unknown > contested instead of flattening the top two into a tie. 0.5 is still a hard gate against every lower priority (0.5 × 1e6 against a combined lower-tier maximum of ~1.02e4), so an unknown realm outranks a contested one however much more that one pays.

Default off because "no data" can mean nobody trades that item on that realm at all — no competition and no buyers — which the tooltip says plainly. Toggling it re-ranks immediately rather than waiting for the next scan.

`test/dealfinderpriority_spec.lua` 22 → 28.

### FQ-251 (#251): closed, confirmed

Reporter's alpha3 dump: `13 resolved, 0 skipped … 3 tombstoned, 0 with no record`, every character reporting a real age. Confirms all three fixes end to end — alpha2's alias fallback, alpha3's `lastScan` correction, and alpha3's tombstone labelling. The `NO RECORD` branch, which would have meant the projection path itself was passing characters over, did not fire. The three dead characters were deleted in FlipQueue; restoring them is a user decision, deliberately not automated.

## v0.13.2-alpha3

Follow-up to the two alpha2 reports, both of which came back with more information. The FQ-249 reporter pushed back on the item-level bound; the FQ-251 reporter's `/fq debug alts` dump turned out to be partly fiction. Also takes the FQ-177 default flip, which had been parked on a maintainer decision. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31). **Schema 13 → 14** — one-shot settings migration, see FQ-177 below. **F8 not yet run.**

### FQ-249 (#249): the item-level bound was too tight, and the fallback was misdescribed

The reporter's objection, verbatim: *"most items no matter the ilvl, usually cost the same, like glorious legplates… but only specific items with ilvl, that either change its look or color / design will vary in price… for now the best solution is to match ANY Ilvl to the item, not just a few ilvls away."*

Measured against the live 40-realm `AppData.lua` (16,928 item-realm pairs holding more than one level-form bucket, price taken as `marketValueRecent or minBuyout` — what we actually quote):

| | |
|---|---|
| Spread across one item's own buckets on one realm, median | **4.4x** |
| Within 2x | **35.2%** |
| Beyond 10x | **36.0%** |
| Liquid pairs (both buckets ≥2 auctions), median relative error from substituting | **94%** |
| …restricted to gaps >10 ilvls | **97%** median, 4522% p90 |
| Pairs off by both >50% and >100g | **73.6%** |

So the premise is right for about a third of gear and badly wrong for the rest. Matching any item level unconditionally reintroduces the 119k-vs-14k class of error that alpha2 fixed. **The bound stays.** Three changes instead.

**1. The "no price for that realm" claim was wrong, and the alpha2 player update repeated it.** Every variant item in the dataset also carries a plain base-item entry — 16,928 of 16,928 — so past the bound rung 3 always answers with that realm's own pricing. It is not a gap. That entry equals the *cheapest* recorded bucket 76.8% of the time and sits at the 9th percentile of the bucket range on average, which is the conservative end and the right bias for a sell-side estimate. What the reporter is actually seeing is a price labelled `Realm~` with no explanation of what it was borrowed from.

**2. `NEAREST_ILVL_TOLERANCE` 10 → 20.** Sized from the same dataset: the gap between adjacent recorded buckets of one item is a median of 10 ilvls and only 51.3% of adjacent gaps are within 10, so a bound of 10 declined about half of genuine neighbours. The p90 gap is 53, well clear of 20. Simulated over every bucket-as-target: the nearest-ilvl rung answers **58.5% → 77.4%** of variant misses, with base-item taking the remaining 22.6%.

**3. Spread discrimination.** Rather than guess which items have appearance-linked pricing, measure it. An item whose own recorded buckets on a realm cluster within a threshold is one where item level demonstrably does not move the price, so an approximate match needs no warning; one whose buckets diverge keeps the flag.

- `GetBatchPricing` accumulates per-base-ID min/max/count during the *existing* single walk — no extra pass. Attached to every rung, exact included, as `ilvlSpread` / `ilvlBucketCount` / `ilvlPriceLow` / `ilvlPriceHigh`.
- `GetAllRealmPricing` carries the same fields via the new `GetIlvlBuckets`.
- `TSMRealms:SpreadVerdict(pricing)` → `"tight"` / `"wide"` / `nil`. **`nil` must be read as "flag it"** — it is returned both when the check is off and when there is only one bucket to judge from.
- **Confidence only.** The ladder is untouched, so which price is chosen never changes; turning the check off shows the same numbers with the flag always on. `DealFinder` maps `tight` → `dataQuality = "perRealm"` with a new `spreadTight` marker, everything else → `perRealmApprox` as before. Of the nearest-ilvl matches at tolerance 20, **26.2%** clear the 2x check.
- Settings → **Pricing** (new section): `ilvlSpreadCheck` (default on) and `ilvlSpreadThreshold` (1.5x / 2x / 3x / 10x, default 2). A stored threshold ≤1 falls back to the default rather than classifying everything as interchangeable. New sections must also be added to `sectionOrder` in `UI/SettingsFrame.lua` or they are built and never positioned.

**Per-item evidence, not just a verdict.** `GetIlvlBuckets(baseID, realm)` returns every recorded level with its price and auction count, memoised per base+realm (it walks a multi-megabyte realm string and the tooltip re-asks on every mouseover; cleared with `queryCache`, including on AppData reload, which `ProcessPendingData` previously did not do). Surfaced in the Deal Finder detail tooltip — spread ratio, price range, per-level breakdown with the borrowed level marked — and in `/fq debug pricing` as `spread=20.0x/2/wide` per realm plus a per-level line and the current setting state.

**Also fixed:** `approxIlvl` was declared in `DealFinder` and passed to the UI but never assigned, so the detail tooltip's "matched at item level N" line — added in alpha2 specifically to make substitution visible — could not fire. The value was on the pricing entry as `matchedIlvl` the whole time.

Row label uses colour rather than a glyph (muted `Realm` for a sound borrow, amber `Realm~` for a flagged one): the default WoW font renders most symbol codepoints as boxes.

`test/tsmrealms_spec.lua` 39 → 65 assertions.

### FQ-252 (#252): Deal Finder ignored the priority order

Reported by Shylynce: prioritized "no competition", got recommended a realm with competition.

`ScoreRealm` sums one term per priority level with `weight` starting at `1000000` and falling 100× per level. That only orders the criteria if each term is bounded similarly — and only `noCompetition` was. `profit` contributed gold, `population` an auction count, `previousSales` a sale count, all unbounded. With `{noCompetition, profit}` the flag is worth `1e6` at tier 1 while profit is worth `gold × 1e4` at tier 2, so **101g of profit overturned it**. Reproduced against the exact source before touching anything:

```
  Quiet realm  noComp=true  profit=  200g  score= 3000000
  Busy realm   noComp=false profit= 5000g  score=50000000   -> BUSY wins
  competing realm at 100g profit beats the no-comp realm? false
  competing realm at 101g profit beats the no-comp realm? true
```

Only the shipped default `{profit, noCompetition, previousSales}` escapes, and only because profit leads and dominates regardless — which is why this survived. Every player who reordered the list got a broken ranking.

New `DealFinder:BuildScoreNorms(realms)` returns per-item ranges; `ScoreRealm` normalizes every criterion to `[0,1]` before weighting. Normalized spread ≤ 1.0 per tier against a combined lower-tier maximum of 0.0102 ⇒ strictly lexicographic. Ranges are per item — a 200g item and a 50k item share no scale.

- `population` uses `(1 + n) / (1 + max)`, preserving the original intent that a nil count (regional fallback, listings unknown) sorts *below* a realm known to have zero.
- `profit` uses min-max, so an all-losses item still ranks its least-bad realm first. Documented consequence: with a continuous criterion on top, min-max stretches the observed range across the full 0–1, so even a small edge settles it. That is the correct reading of "rank by profit".
- All terms are now ≥ 0, which incidentally repairs the `score = -1` outlier exclusion — it was not reliably below every real score once a nil population could drive a tier-1 term negative.

`test/dealfinderpriority_spec.lua`, 22 assertions.

### Deal Finder price provenance on hover

Requested as a usability improvement: a price should explain itself. Everything needed already existed and most of it never reached the UI.

New `UI/PriceTooltip.lua` — `UI:AddPriceProvenance(tt, ref, group)` renders the whole chain behind one number: which pool answered (this realm / close variant / regional), **which TSM column it is** (`marketValueRecent` vs `minBuyout`, shown side by side so a wide gap reads as "thinly traded"), listings on that realm, **how old TSM's download is** (coloured, with an explicit warning past 24h — the commonest reason a price disagrees with what's on screen in game), the item-level substitution and the per-level breakdown with the borrowed level marked, and the personal-sales blend broken out into TSM figure → your average → blended.

`DealFinder` now threads `priceField`, `rawMinBuyout`, `rawRecent`, `updateTime` and `tsmPriceRaw` onto each realm option; `updateTime` was on the pricing entry all along and was never copied.

Wired into both surfaces so they can't drift: the realm cards (replacing the inline block added earlier this build) and the Realm Comparison table, whose rows previously had no tooltip at all. Registered in `flipqueue.toc` — see FQ-228 for what happens when that step is missed.

### Credits

Shylynce added to Special thanks on the About page, on their own line — the existing line is projects FlipQueue builds on.

### FQ-177 (#177): FlippingPal price source defaults to Auto

The mechanism shipped in v0.13.0-alpha2 — `fpPriceSource` with Listing / Sale Avg / Auto, implemented in `ns:ResolveFPPrice` (`Import.lua:1922`). The issue stayed open because the default was still `"listing"`, which is the aggressive column the issue is *about*, so out of the box the reported symptom was unchanged. Maintainer decision taken this session: flip it.

`DB.lua` defaults to `"auto"`, but that line only ever fires on a fresh DB — it writes the default into the saved DB on first run, and afterwards a stored `"listing"` is indistinguishable from a deliberate choice. **Migration 14 is the half that reaches existing players**, flipping `nil`/`"listing"` → `"auto"` once and queueing `_fpPriceSourceMigrationMessage` for the login notice (same pattern as migration 12's `_ilvlBoundsMigrationMessage`, printed from `Scanner.lua`). A deliberate `"saleavg"` is left alone, and a player who switches back to Listing afterwards keeps it — the migration is version-gated, not value-gated.

`"auto"` cannot be worse than `"listing"` by construction: it keeps the Listing price unless it exceeds 10× `DBRegionMarketAvg`, and falls back to Listing on every missing input (no TSM, non-numeric listing, empty `saleAvg`, no usable itemKey). The visible cost is that newly generated tasks on outlier items price lower than players are used to, which is the point of the change and the reason it announces itself.

Dropdown reordered to put Auto first and labelled as the default; the `or "listing"` fallbacks in `ResolveFPPrice` and the settings refresh now read `"auto"` so a pre-DB read agrees with the stored value.

New `test/migration_fpsource_spec.lua`, 21 assertions — weighted toward what the migration must *not* do: not touch `saleavg`, not re-fire on schema 14, not silently override a player who switched back, not shadow migration 12 when both run in one pass.

### FQ-251 (#251): the diagnostic was lying

The reporter's alpha2 dump showed all 13 Syndicator characters resolving (0 skipped — the alias fallback works) while every character on file read `updated never`.

`/fq debug alts` read `inventory.lastUpdate`. Nothing in the addon writes that field; the projection writer stamps `inventory.lastScan` (`Scanner.lua:395`). Every character reported "never" regardless of how recently it had been projected, which made healthy alts look dead and sent the investigation at a phantom.

The dump also showed 13 Syndicator characters against 10 FlipQueue records — Codophy-Area 52, Eveena-Kargath and Snipermoong-Moon Guard resolve cleanly and contribute nothing. Resolving is not the same as being projected: `WriteProjectedInventory` silently returns for a tombstoned character (`Scanner.lua:385`), and one that has never been walked has no record either. Both printed a clean `OK`. Three of thirteen is 23%, which is the reporter's "about 25% the items it missed".

`/fq debug alts` now marks a resolved character `DELETED — tombstoned in FlipQueue, projection skipped` or `NO RECORD — resolves, but has never been projected`, and totals both under the resolve count. Same class of defect as the alpha2 fix — a skip that was real but invisible — one level further in.

## v0.13.2-alpha2

Patch-day build. WoW 12.1.0 and TSM v4.14.75 landed, and two live reports came in with them: prices disagreeing with TSM on roughly half of gear (FQ-249) and about a quarter of one account's inventory never refreshing (FQ-251). Both are root-caused and fixed here. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); **`## Interface` moves `120007` → `120100`** for the 12.1.0 client. **Schema stays at 13** — no migration. **F8 (in-game smoke test) not yet run** — cut for tester coverage tonight.

### FQ-249 (#249): FlipQueue and TSM disagreeing on gear prices

Two stacked defects, both on variant gear, which is why plain items and commodities looked fine while gear looked wrong about half the time.

`TSMRealms.ToLevelForm` rebuilt a WoW item string by splicing TSM's item string into WoW's field positions. The orderings do not agree. For the reporter's polearm — key `170112;6655:40:1678;9=50`, TSM string `i:170112::4:1:40:50:1678` — it produced `numBonusIDs=4` with bonuses `1/40/50/1678`: bonus `1` invented, the modifier *value* `50` promoted to a bonus ID, and the real bonus `6655` — the scaling bonus that sets the item level — dropped entirely. `GetDetailedItemLevelInfo` answered **19** for an item nearer 74.

The nearest-ilvl rung then made that error expensive. It had **no distance bound**, so a derived 19 matched a recorded bucket at 45 and reported that bucket's price as this item's: 119.4k on Illidan against a true value near 14k. Different realms hold different buckets, which is why one item quoted 450g on Dalaran and 119.4k on Illidan — those were never one item.

The reporter's dump carried the contradiction that confirmed it: on Illidan, TSM's `DBMinBuyout` said 14.2k while our per-realm lookup said 119.4k. Same realm, same item, two buckets.

- `ToLevelForm` now takes the `fqKey` and derives the level from a correctly built item string. The splice survives only for callers with no key to offer, documented as last-resort.
- `FindItemInRaw`, `GetAllRealmPricing` and `GetBatchPricing` thread the key through; `DealFinder`, `ItemResearch` and `/fq debug pricing` pass it.
- Nearest-ilvl is bounded by `NEAREST_ILVL_TOLERANCE = 10` in both the batch and single-item paths — enough to absorb scanner drift, not enough to answer with a different variant. Past the bound the coarser base-item rung answers.
- `/fq debug pricing` now names the matched bucket (`via=nearestIlvl@ilvl45`); the old output said only `via=nearestIlvl`, which never revealed the substitution.

**Shared-library defect underneath it.** Cogworks-1.0's `ItemKeyToItemString` (`Libs/Cogworks-1.0/Items.lua:97`) lays the bonus block one field early: its parts table stops at 12 entries, omitting `itemContext`, so the bonus *count* lands in `itemContext` (13) and the first real bonus lands in `numBonusIDs` (14). Its own layout comment lists 13 fields and is missing `itemContext` — written against a pre-Legion layout. `.pkgmeta` pulls Cogworks from pinned tag `v0.16.0` at package time, so a local library edit would not ship; `Core.lua` therefore carries a marked local override with a `ROLLBACK:` block naming the one-line delegation to restore. `test/itemstring_spec.lua` pins the layout and is the acceptance test for the upstream fix. **The off-by-one is verified arithmetically against the documented item-string layout but not yet in-client** — confirm before handing it upstream.

### FQ-251 (#251): a quarter of an account's inventory never refreshing

Syndicator keys characters by normalized realm (`Jimmy-EarthenRing`); FlipQueue keys by display realm (`Jimmy-Earthen Ring`). The only bridge was `ns.db.realmAliases`, which `RecordRealmAlias` populates with the realm the player is *currently* logged into and nothing else. A character on a realm not visited since that feature shipped had no alias, so `BulkProjectKnownAlts` skipped it — permanently, for as long as the player never logged in there.

`TranslateSyndicatorKey` now falls back to the characters FlipQueue already holds: an existing record tells us the display realm without needing a login. Matching folds accents, lowercases and strips non-alphanumerics on both sides, so `Earthen Ring`/`EarthenRing` and `Confrérie du Thorium`/`ConfrerieduThorium` compare equal. A successful resolve writes the alias back so the map heals and other characters on that realm take the fast path.

Genuinely unresolvable characters are still skipped rather than guessed — a guessed key splits that character's data across two records — but no longer in silence, which is the half that kept this hidden:

- the skip count and the skipped keys are always logged now, not only when the pass projected nothing (`Scanner.lua`);
- the Characters page banner reports `(N skipped)` instead of counting only the work it planned and showing a tidy `30 / 30` (`UI/CharactersPage.lua`).

New `/fq debug alts`: the alias map, every character on file with item count and last update, and every Syndicator character marked OK or SKIP. None of this was observable before, which is why the report had nowhere to go.

### FQ-250 (#250): no way to get an item link out of FlipQueue

Surfaced while gathering FQ-249 diagnostics — the reporter could see a wrong price but could not produce an item link for `/fq debug pricing`. No FlipQueue table inserted a link on shift-click (`DealFinderPage` had no hyperlink handling; `ScrollTable` bound shift to horizontal scrolling), and shift-click elsewhere is bound to *mutating* actions (`TodoPage` skips the task, `InventoryPage` marks do-not-track), so reaching for the standard affordance could silently change the player's list.

`ns:GetItemLinkFromKey` / `ns:InsertItemLinkToChat` in `Core.lua` sit beside `SetTooltipItem` and reuse the same itemKey→itemString path, so the link carries the actual ilvl variant. Wired into `ScrollTable` (any row carrying an item identity — its `OnMouseDown` is now attached unconditionally so read-only tables get it too) and the Deal Finder pinned item header. Bound to shift+**left** so the existing shift+right bindings are untouched. Uncached items print a hint rather than failing silently.

### Patch-day maintenance

`## Interface` moves `120007` → `120100` for WoW 12.1.0; Syndicator (276), Auctionator (334) and TSM (v4.14.75) all list it, so FlipQueue was the only cog in the suite still loading out-of-date.

TSM posting logic re-audited against **v4.14.75** (was v4.14.69). `MakePostDecision` still starts at line 417 and `IsAuctionFiltered` at 269 in `LibTSMSystem/Source/Operation/AuctioningOperation.lua`, with every branch identical to the v4.14.69 reading: no-competition normal, the three invalid-seller/blacklist early returns, the below-min `priceReset` tree, `isPlayer`/`matchWhitelist` matching, whitelist no-post, the `aboveMax` tree, plain undercut, and the reason-gated `max(buyout, minPrice)` clamp the blacklist branch bypasses. `AuctioningOperation.Load` registers no new setting `MakePostDecision` reads, and every name in `EXPECTED_OP_FIELDS` is still present. `matchWhitelist` remains schema-defaulted true (`Schema.lua:270`) and still keyed `global/auctioningOptions/matchWhitelist`, so `ReadMatchWhitelist` holds. `TSM_AUDITED_VERSION` bumped; no behaviour change.

### Specs

`test/itemstring_spec.lua` (24 checks, new) pins the item-string field layout. `test/altkeys_spec.lua` (17 checks, new) pins Syndicator key translation, the alias heal, and the cases that must still refuse to resolve. `test/tsmrealms_spec.lua` grows to 39 with five new checks on the ilvl bound. 17 spec files, all passing.

## v0.13.2-alpha1

First alpha on the v0.13.2 line. Four fixes and one feature off the improvement backlog, opened straight after promoting v0.13.1 to stable, plus one defect (FQ-248) filed from a reporter's dump the same day. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **Schema stays at 13** — no migration. **F8 (in-game smoke test) waived on maintainer direction** — shipped for tester coverage, on the strength of six spec files and 133 new assertions.

### FQ-235 (#235): commodities offered as cross-realm deals

Commodities trade on a region-wide auction house, so every realm quotes the same price by construction and a cross-realm "deal" on one is an invitation to mail ore across the account for nothing. TSM ships commodity pricing under `AUCTIONDB_COMMODITY_DATA` keyed `"US"` / `"EU"` rather than per realm, so `TSMRealms` never has a per-realm hit for one and every realm row came back on the FQ-230 regional-average fallback — the fallback working exactly as designed on an item that can never leave it.

`ns:IsCommodity` (`Core.lua`) is now the one answer: `C_AuctionHouse.GetItemCommodityStatus` first, max stack size as the proxy for the Unknown it returns until the client has loaded that item's AH data, cached per item ID. An API answer overwrites a stack-derived one and never the reverse, and **an Unknown is deliberately not cached** — pinning ignorance would hide real deals for the rest of the session, which is the same defect inverted. `AuctionPost:IsCommodity` (four call sites) now delegates, so posting and deal-finding cannot disagree about what a commodity is.

`ns:FilterPoolCommodities` returns `(kept, hidden)`. The Deal Finder applies it at both pool-build sites behind `dfExcludeCommodities` (default on), shows the hidden count in the inventory preview line, and prints an explanation rather than "No tradeable items" when the pool empties *because* all of it was region-wide.

Out of scope, deliberately: the buy side reads imported FlippingPal deals rather than this pool, and dropping a player's own imported data is a different decision from filtering our own suggestions.

`test/commodity_spec.lua` (26 assertions).

### FQ-217 (#217): the pinned TSM profile was never revalidated

`GetSelectedProfile` returned `db.settings.tsmProfile` whenever it was non-empty and nothing ever checked it still existed. A profile renamed or deleted inside TSM left every `GetGroupsDB` / `GetItemsDB` lookup reading a key that isn't there, and `TSMGroupTree:Refresh` returned silently on the nil — an empty tree, with nothing on screen naming the profile it had tried.

`TSM:GetProfileState` is the new single answer: `effective` / `pinned` / `active` / `stale` / `diverged`. **Staleness is only concluded from a non-empty profile list** — `TradeSkillMasterDB` is not populated at every point FQ asks, and reading silence as "your profile is gone" would drop a good pin on a load-order accident. `GetSelectedProfile` falls back to active on a dead pin and says so once per session.

The group tree gained a header naming the profile it rendered (and flagging a live pin that isn't what TSM is using), plus an explicit `Profile "X" has no TSM groups` state. The settings note distinguishes the dead pin from the deliberate divergence.

`test/tsmprofile_spec.lua` (23 assertions).

### FQ-219 (#219): toys were dispatched as bag items

A toy summon method was armed as `type = "item"` with the toy's name, which the secure handler resolves against your bags. A learned toy lives in the toy box, so the click resolved to nothing. The only visible response was the rollout the *hover* had already opened — hence "clicking opens the method menu instead of triggering the action". The menu was never the response; it was the absence of one.

`ApplySecureDispatch` grows a `"toy"` kind (`type = toy` + the numeric toy ID, the pattern retail addons use) and now clears the `toy` attribute on every call, so a pooled button can't fire the previous method. `EvalMethod` separates `dispatchValue` (what the secure attribute receives — an ID for toys, a name otherwise) from `dispatchName` (what the player is shown), which also keeps the localized toy name on the rollout row where a German client needs it.

`test/tooldispatch_spec.lua` (28 assertions).

### FQ-177 (#177): the price source is now pointed at from where the wrong price shows

Maintainer decision this round: **leave the default on Listing** rather than move every existing install, and close the gap that actually hurt — nothing on screen connected the inflated number to the setting that changes it.

`ns:FPPriceInflation(itemKey, priceStr)` compares against `DBRegionMarketAvg` at the same 10× threshold the `auto` source clamps at, so "why is this flagged" and "what would the setting do" have one answer. `ns:CountInflatedTasks` runs it over a list and keeps the worst as the example.

**Counted over tasks, never over imported deals.** A big import is thousands of deals and one TSM lookup each would land straight back on the hot generation path FQ-223 spent a release clearing; the surviving tasks are the only prices the player is ever shown. Surfaced at generator step 3 under the accounting line, as an orange marker plus tooltip on the to-do row, and in a settings description that explains each source instead of naming it.

`test/priceinflation_spec.lua` (21 assertions), most of them on the cases where the helper must decline to have an opinion.

### FQ-245 (#245): storage-only characters

The only way to say "never give this character work" was Hidden, which also removed its bags and bank from the account inventory — so FlipQueue would report an item as nowhere on the account while it sat in a storage character's bank.

**No gate needed rewriting.** Every role check is already one of two shapes — `role ~= "none"` (does this stock count) or `role == "both" or role == "sell"` (may this character be given work) — so `storage` falls out correctly on both sides by construction. What landed is the value, `ns:CharHoldsStock` / `ns:CharIsStorage`, and the surfaces: role cycle, status column, row tooltip, confirmation line, setup wizard. Storage sits between Buy Only and Hidden in the cycle deliberately — it is what most people reaching for Hidden actually wanted.

Open with the requester: whether a storage character should also be excluded from deposit-to-warbank work. It is included today, which is what makes the stock reachable.

`test/storagerole_spec.lua` (13 assertions) pins both sides at the generator, including the Hidden case as the bug this exists to fix and a control run with the same vault trading normally.

### FQ-248 (#248): "no character on that realm" for realms you have characters on

Second reporter on #228, same symptom (thousands of deals, almost no tasks), different cause — and this time the alpha13 accounting line pointed him confidently in the wrong direction. His `/fq state` shows 17 of 18 characters on `role=buy`, so `FindBestAssignment`'s `realmChars` comes back empty on every realm and every sell deal exits as `noCharacter` / `unassigned`. He has a character on all of them.

`FindBestAssignment` now returns `(nil, reason)` — `"noSeller"` when non-hidden characters exist on the realm but none may sell, `"noCharacter"` otherwise. **Hidden characters deliberately do not count as presence**: the player has said to ignore them, so "no character" is the honest answer there.

`accounting.noSeller` / `noSellerRealms` are a **breakdown, not a bucket** — they re-describe deals the sum already counts, and are excluded from the sum invariant on purpose. `test/storagerole_spec.lua` asserts exactly that, so nobody "completes" the bucket list later and quietly makes the arithmetic lie. The generator prints a second line naming the realms and the actual fix; `/fq state` carries `noSeller=` and a `GENS|` line.

Note the interaction with FQ-245: a storage character is also a non-seller, so the same line fires for a realm whose only character is a vault — which is correct, and is the readout that tells a player their storage-only realm needs a seller.

### Board

`#151` closed on verification (FQ-223's async sweep covers the auto-generate path it was filed against); `#215` closed as not-actionable (expired attachment, no error text, June test build). Player updates requesting confirmation on the now-stable fixes went to `#228`, `#240`, `#106`, `#210`, `#158`.

## v0.13.1

Public stable release. **Same code as `v0.13.1-alpha13`** — this promotion is the docs finalization plus the release tag, per the channel-semantics convention (promotion by re-tagging, a channel change is not new code). Embedded Cogworks-1.0 is `v0.16.0` (MINOR 31); `## Interface` is `120007` (WoW 12.0.7). **Schema 13.**

Since v0.13.0 this line shipped across alpha1–alpha13, all of it corrective:

- **Performance on large accounts (FQ-223, alpha1–alpha2)** — to-do generation moved onto a yielding coroutine and *every* call site rewired to it, the `RefreshTaskSteps` account-inventory walk hoisted into a prebuilt index, `AuctionScanCache` bounded in-session, TSM reconcile and full AH replicate scans made async, sales-log count cap defaulted to 10,000.
- **The FlippingPal paste crash (FQ-228, alpha3 → alpha10, five builds)** — in order: editbox drain (alpha3), streamed-paste coalescing (alpha4), the fixes landing in a file the client never loads (alpha6, PR #237), and finally the real mechanism — the client re-lays-out the whole editbox on every insert *inside* the paste burst, so the drain has to happen in `OnChar`/`OnTextChanged` gated on `GetNumLetters()`, never on the next frame (alpha10). Plus FQ-242 (connected-realm dedup was O(N²)), FQ-243 (empty `itemKey` collapsed unrelated deals), FQ-244 (second large paste of a session silently did nothing), and the non-terminating drain loop (alpha9).
- **FQ-240 (alpha8)** — a missed call site from the FQ-223 signature change killed `RefreshTaskSteps`, taking the entire bank chain (pulls, deposits, gold, the popup itself) and the AH-open notice with it, silently, for anyone with a cross-realm list.
- **FQ-230 (alpha6, PR #236)** — variant gear priced region-wide on every realm: exact-ilvl TSM lookups missed, fell back to region average. Now nearest-ilvl → base item → region average, with `~` provenance marking.
- **FQ-233 (alpha11)** — bank pulls planned against bag space they did not have; now one bag-sized wave, realm-ordered so a realm finishes.
- **FQ-238 (alpha11)** — uncached items exported to FlippingPal as `Unknown` with ilvl 0.
- **FQ-226 (alpha12)** — trapped / stale to-do classification, `/fq cleanup trapped`, schema 13 with a `createdAt` / `lastProgressAt` backfill migration.
- **FQ-228 follow-up (alpha13)** — generator deal accounting: every imported deal now exits through a counted bucket, shown at generator step 3 and in `/fq state`.
- **Smaller (alpha3–alpha7)** — FQ-227 (exact-ilvl Auctionator bounds hid real listings; now default off), FQ-229 (sibling variants cleared variant-pinned sell tasks), FQ-221 (Log Out threw `ADDON_ACTION_FORBIDDEN`), FQ-241 (the "Skip deals with no character" checkbox rendered unchecked after every reload), silent inventory right-clicks, copyable `/fq debug realms` / `/fq debug pricing` with commodity detection.
- **Process** — specs now run in CI on push and PR (Lua 5.1); `test/escapes_spec.lua` catches Lua 5.1's silent invalid-escape drop; nine issues carrying already-shipped fixes were closed off a changelog cross-reference.

F8 was waived by the maintainer on several alphas for tester coverage; the line has since had live tester exposure on alpha8–alpha13, and **F8 is confirmed for this stable tag**. Full engineering detail in the per-alpha sections below.

## v0.13.1-alpha13

The paste lands now — this is the next question it exposed. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **F8 (in-game smoke test) waived on maintainer direction.**

### FQ-228 follow-up (#228): where did 2,000 deals go?

The reporter's export imports without crashing on alpha10+, and he immediately asked the obvious next thing: FlippingPal gave him 2,000+ deals, the generator produced 94 tasks. Nothing in FlipQueue could answer it, and that is the defect — most deals leave the generator through exits that were counted nowhere at all.

Two specific gaps:

- **No character on the target realm.** `FindBestAssignment` returns nil when `#realmChars == 0`, and with `skipUnassigned` set the caller's `else` branch drops the deal outright. No counter, no preview row, one debug print. For a player whose import spans more realms than they have characters — which is every cross-realm setup — this is easily the largest bucket, and it was invisible.
- **`overflow` conflated two different answers.** `FindPoolMatch` returns nil both when the player doesn't own the item and when they do but every unit is already claimed by a higher-priced deal. Those are the two most common answers to "where did my deal go", and they were the same bucket.

`preview.accounting` now records each deal's exit — `tasks`, `deposits`, `unassigned`, `noCharacter` (plus `noCharacterRealms`, a per-realm breakdown that feeds directly into the "should I roll a character here" decision), `notOwned`, `noStock`, `tsmRejected`, `warbankFull`, `noQuantity`, `flipSkipped`. `other` is computed as `total - sum(named)` to close the arithmetic, so a branch added later that forgets to count gets absorbed honestly instead of making the figures quietly not add up.

`FindPoolMatch` now returns `(idx, exhausted)`. The exhaustion scan is a second pass that runs **only** for a deal that already produced no match, and **only** over pool entries with nothing left — the numeric `poolRemaining[idx] > 0` test still short-circuits every comparison on the common path, so FQ-223's hot loop is untouched.

Shown at step 3 of the generator, where the question is actually asked, and as a `GEN|` line in `/fq state`: imports are cleared on commit (`CommitList` → `ImportClearAll`), so after the fact that dump is the only surviving record of how many deals produced how few tasks. `GENR|` carries the per-realm breakdown.

`test/generator_accounting_spec.lua` (24 assertions) asserts the arithmetic invariant on every case — the buckets sum to the deals that came in — alongside the specific behaviours: the realm bucket counted whether the setting drops the deal or turns it into a create-a-character task, not-owned distinguished from stock-claimed, and the accounting surviving the `listMode = "separate"` split.

## v0.13.1-alpha12

To-do cleanup, plus a source lint prompted by a defect this session shipped. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **Schema bumps to 13.** **F8 (in-game smoke test) waived on maintainer direction.**

### FQ-226 (#226): trapped and stale to-do tasks

A to-do list only ever grows. Two tiers, separated by how certain we are:

- **trapped** — cannot resolve whatever the player does. Three reasons: `no-character` (assigned to a character that no longer exists), `item-gone` (deferred *and* the item is nowhere on the account), `buy-removed` (the orphaned sell half of a flip whose buy is gone). Purgeable, manually.
- **stale** — hasn't moved in `todoStaleDays` (default 14). Flagged only, never removed. "Old" is not "dead"; a list left alone over a holiday is entirely legitimate.

`TodoList:ClassifyTasks` is one O(n) pass sharing a character set, a buy index built the way `DeleteTask`'s cascade correlates flips, and a lazily-built `BuildAccountIndex` (a list of buy tasks never pays for it). Only `pending` tasks are considered. **Buy tasks are never trapped by absence** — a buy is *for* an item you don't own, so absence proves nothing there, and the opposite rule would purge the buy half of every cross-realm flip.

The result carries `unscannedChars`, which is load-bearing rather than decorative: "nowhere on the account" is decided from *stored* inventory, so a character that has never been scanned looks empty and its items look missing. Every surface reports the count instead of asserting a deletion is safe when it might not be.

Staleness needs a per-task clock. Tasks gain `createdAt` / `lastProgressAt`; `CommitList` stamps every path that commits a list (generate, regenerate, append, queue) rather than the generator, so coverage is by construction. `TodoList:StampProgress` fires on status change, step advance, buy-completion unblock, and each site in `RefreshTaskSteps` where a deferred item turns up again. **Migration 13** backfills both from the owning list's `createdAt` — without it every pre-existing task would have read as "no progress ever" and flagged stale the moment this shipped.

`TodoList:PurgeTrapped` removes descending, clears import links and emits `TDDEL` deltas exactly as `DeleteTask` does. `/fq cleanup trapped` previews with a per-reason breakdown; `/fq cleanup trapped confirm` removes. Nothing deletes on login (decided during the #223 triage) and the confirm word is required because task deletion has no undo. Bare `/fq cleanup` keeps its legacy-data behaviour and now appends the counts.

Surfaces: per-task `[trapped]` / `[stale Nd]` tags with inline `|T...|t` textures plus list-level counts in `UI/TodoPage.lua`, and a banner row in `UI/MiniView.lua` — a trapped task never appears as a current-character row there, so without a banner the pile grows entirely out of sight. `todoStaleDays = 0` disables the flag, guarded explicitly because `0` is truthy in Lua and a zero threshold would otherwise mark every task stale.

`test/cleanup_spec.lua` (33 assertions) is written from the false-positive side first — a missed trapped task is a row that stays in a list; a wrong one is a task the player deletes on our word. Covers the six "must never be trapped" shapes, name-as-well-as-key flip correlation, stale measured from progress rather than list age, and descending removal proven at a size where an index shift cannot hide.

### Invalid escape sequences — one shipped in alpha11

Two texture paths went out in v0.13.1-alpha11 as `"Interface\RaidFrame\..."` with single separators. **Lua 5.1 does not reject an unknown escape**: the lexer keeps the character and drops the backslash, so the string evaluates to `"InterfaceRaidFrameReadyCheck-Waiting"`. No error, no warning, `luac -p` passes, and a review reads it as correct because in nearly any other language it would be. The two FQ-233 note rows in the bank popup have been drawing with no icon since alpha11 — cosmetic, shipped, and ours.

The same hole swallowed `"\xe2\x86\x92"` (hex escapes are 5.2+), which has been rendering a player-visible regenerate note as `no inventory xe2x86x92 buy` since FQ-187. Fixed to a literal arrow.

`test/escapes_spec.lua` re-implements enough of the 5.1 string lexer to find these across every file the `.toc` loads. It tests itself first so a broken lint cannot pass vacuously — single-backslash paths and `\x` escapes must be caught, `\n` `\t` `\"` `\\` and decimal escapes must not, comments are ignored — and was verified non-vacuous against a deliberately broken file. Every WoW texture path in this addon needs doubled backslashes, so the mistake is one keystroke away and invisible once made.

## v0.13.1-alpha11

Two improvement-backlog items, plus a board correction. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **F8 (in-game smoke test) waived on maintainer direction.**

### FQ-238 (#238): uncached items were exported to FlippingPal as `Unknown`

`Scanner.lua:145` stores whatever `ItemLookup:GetItemMeta` returns, and that is `name = "Unknown"` for any item the client had not cached when the scan ran (the meta is deliberately not memoized in that state, but the projection keeps it). `Export:ExportSaved` then wrote it straight into the CSV players upload to FlippingPal, where a placeholder is indistinguishable from a real item name — one reporter's export carried it in 22 of the first 99 rows. `itemName or "Unknown"` at `Export.lua:265` never even fired: the placeholder arrived as a real string.

Quality and item level came off the same uncached `C_Item.GetItemInfo` call, so an affected row was wrong in three columns, not one. And `maxStack` being nil meant the `maxStack > 1` commodity skip failed open — uncached commodities went into the file too.

`ExportSaved` now treats the client's answer as authoritative and the stored name as the fallback, resolves cold pets through `C_PetJournal.GetPetInfoBySpeciesID` (`GetItemInfo` answers "Pet Cage" for caged pets), and keeps anything it cannot name **out** of the file. It returns `(csv, count, skipped, unresolvedIDs)`; `Export:RequestItemData` issues `C_Item.RequestLoadItemDataByID` for those IDs, capped at 500. `DoFilteredExport` (`UI/MainFrame.lua`) requests once, re-runs after 1.5s, and reports whatever is still missing instead of leaving it silently absent.

Behaviour change worth stating: a row with a real stored name but no client cache is now **excluded** rather than exported with `ilvl=0`. That is the trade the issue's own player summary promised — wrong data in a file the player hands to an external service is worse than a row that says it is missing.

`test/export_spec.lua` (23 assertions) states the invariant as an absolute — no emitted row may carry a placeholder name, an empty quality, or a zero item level — and covers request-then-retry landing the row, a stale stored name losing to the client's, and the existing bound/untradeable exclusions.

### FQ-233 (#233): pulls planned against bag space they did not have

Two pull planners, one bag-space check. `Tracker:AutoPullFromBank` counted free slots and truncated with a notice; **`Tracker:BuildPullOps` had none** — and it is the planner behind both the bank-open popup (`Tracker.lua:328`) and the manual Pull tool (`UI/ContextDrawer.lua:275`). The reporter's 304 pull tasks were all planned against 164 free slots. Execution's only defence is reactive: `BankQueue.lua:1099` drains the remaining ops on `ERR_INV_FULL`. Nothing corrupts, but the run dies partway with no warning and no account of what happened.

- **`ns:GetFreeBagSlots`** (`Core.lua`) is now shared by both planners, since the drift between them is what produced the bug. Empty-slot based, `INVENTORY_BAGS` only (pulls are not routed to the reagent bag), so it under-counts capacity for stackables — a conservative bound is the right error here. Note the corollary: a reagent-only pull with full normal bags now plans nothing, matching `AutoPullFromBank`.
- **`ns:PlanPullWave`** (`Core.lua`) orders before it truncates, and the order is the half that matters. Emission order is bank-scan order (bag index, then slot), which bears no relation to the to-do list — 164 arbitrary slots span every target realm and the player cannot close out one realm's posting. Now sorted realm → character → item name, with `_seq` (emission index) breaking ties because `table.sort` is not stable and a reshuffling popup between redraws is its own bug.
- **Reported at every exit.** Popup header reads `Pull tasks (164 of 304)` with a row naming what will not fit; completely full bags get their own `(0 of N)` section instead of the pull section silently vanishing; both entry points print the same line in chat, which is the only channel left when the popup has no section to carry it.

Design point 4 from the issue — planning deposits *before* pulls when bags are near-full — is **not** in this build. `ExecuteAllOps` runs pulls in phase 1, so the free-slot count is accurate as it stands; reordering the phases interacts with the FQ-132 failure-suppression path and wants its own change.

`test/pullwave_spec.lua` (19 assertions) covers realm-closing order under a cap, tie determinism across repeated calls, and the boundaries — exact fit, no room, nil and negative slot counts.

### Board correction

#213 (Clear Current vs Clear All) and #178 (MiniView buy/sell distinction) were both picked up from the improvement shortlist and found **already shipped in v0.13.0** — `ffbba92` and `713fda0` respectively, with the FQ-N comments in place. Both closed with player summaries, along with #179, #211, #212, #214, #218, #223 and #227: nine issues carrying shipped fixes that were never closed. A changelog cross-reference of the whole open board is what surfaced them; #177 also has a shipped fix but is deliberately still open (see below).

**#177 stays open on purpose.** The price-source preference shipped in v0.13.0-alpha2, but `DB.lua:199` defaults `fpPriceSource` to `"listing"` — the aggressive FlippingPal column the issue is *about*. The fix is real and opt-in, so the reported symptom persists out of the box. Defaulting to `"auto"` (TSM-clamped, falls back to Listing on any missing data, so no regression by construction) plus a migration for existing installs would close it properly — a live-player default change, so it wants the maintainer's call rather than an unattended one.

## v0.13.1-alpha10

FQ-228, the stage before every fix that came before it. The reporter answered the three-way diagnostic on #228 with the first branch — **the "Receiving paste... N KB" line never appears at all** — and attached a screenshot of the frozen client: alpha9, generator step 2, paste box **empty**, Windows' busy cursor over it, status bar still reading `0 deals imported`. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **F8 (in-game smoke test) waived on maintainer direction** — shipped for tester coverage.

### What that answer rules out

Capture, parse and import all run from `C_Timer.After(0, ...)` continuations. If any of them had been reached, the frame that scheduled them would have ended, and a frame that ends is a frame that draws — `onProgress` would have painted the KB line, or `HandleS2Text` would have painted "Parsing large paste...". Neither drew. The frozen screenshot is the pre-paste frame, which is the same conclusion from the other side: **the client never completed the frame the paste arrived in.** Everything shipped for #228 so far — the O(N²) dedup, the drain-loop fence, the paste gate — lives downstream of a frame boundary that is never reached. All real, none of them his crash.

### FQ-228 (#228): the widget carried the whole export through the paste

`UI:AttachPasteCapture` (`UI/Shared.lua:747`) drained the box from a `C_Timer.After(0, Drain)` continuation — i.e. **next frame**. A paste is delivered as a run of insert events that all land inside one frame, and no timer, `OnUpdate` or repaint can run until that frame ends. So for the entire duration of the paste the widget holds everything delivered so far, and the client re-lays-out a multiline `EditBox`'s full contents on every insert. That is C-side cost, quadratic in the paste, and on a 334 KB FlippingPal export (the attachment on this thread, truncated at that) it is a minute of frozen client and then death. The spec's own burst case (`test/pastecapture_spec.lua`, "the whole event storm inside ONE frame") proved the Lua side was clean and never asserted anything about what the widget was holding — 17,145 bytes, all of it, the entire time.

Capture now takes the text **inside the input event**:

- `OnChar` and `OnTextChanged` both route through one `OnInput`. The only per-event work is `GetNumLetters`, the one way to ask how much the widget holds without allocating the string to find out, so it is safe on every event.
- Past `WIPE_THRESHOLD` (4096) the box is read and cleared then and there. The widget's high-water mark is now 4 KB rather than the whole export — for a 334 KB paste that is ~82× less for the client to lay out per insert, and it turns the client's cost from quadratic in the paste into linear.
- A paste delivered whole in one event is cleared **before the frame it arrived in is ever drawn**, so the client never lays out or renders it at all. The spec asserts exactly that: `box._text == ""` before a single frame has run.
- Clients without `GetNumLetters` fall back to the old frame-driven drain, which is unchanged and still covered.

`Clear()` and `Take()` now factor out what `Drain` did inline. Clear verifies **every** clear rather than only the first — the confirming read is of an empty box when all is well, so it costs nothing, and it closes the hole where a widget that went un-drainable *mid*-burst (rather than at the start, which is all FQ-242 fenced) still looped forever. `Take` returns `stuck` **without** buffering, since the widget's copy is the authoritative one at that point; the caller appends it exactly once and finishes.

New spec coverage in `test/pastecapture_spec.lua` (45 assertions): the widget's high-water mark on every streaming shape, in-event clearing for a whole-paste delivery, and the no-`GetNumLetters` fallback. The mock `EditBox` now tracks `maxHeld` and `bytesRead`, so the client-side cost is a measured invariant instead of an unstated assumption.

### The progress line was 600px from where the player was told to look

`s2.statusLabel` is anchored `LEFT, s2 BOTTOMLEFT, 8, 22` — bottom of the frame, beside the Back button. The paste box ends around 640px above it. "Watch the line just under the paste box" named a line that does not exist there. Both generator paste steps now have `pasteStatus`, anchored under `editBg`, carrying receive progress, parse progress and the too-large error; the preview below shifts down 15px. `statusLabel` keeps the outcome (counts, "click Import & Next").

### Transform page had the same exposure

`UI/TransformPage.lua`'s paste box had no input handler at all — no Lua cost, but the same widget cost, and it accepts the same FlippingPal exports. It now uses the shared capture, holding drained text in `pasteCaptured`; `GetSourceItems` prefers the box (small input, left untouched) and falls back to the capture.

### Telemetry: `/fq state` now reports the last paste

`PASTE|bytes=…|events=…|chunks=…|maxHeld=…|inline=…|stuck=…`. `events` against `chunks` is how the client delivered the paste — one insert or thousands — and `maxHeld` is the most the widget ever had to lay out. If this build still dies, that line off a *smaller successful* paste says which delivery mode the client uses, which is the one thing no amount of local reasoning can settle.

### Residual risk, stated plainly

Clearing the widget mid-paste assumes the client keeps inserting the remainder into the now-empty box. If it instead drops the rest, the failure mode changes from a crash to a short import — visible, not silent, but worth checking: the received-KB figure and the parsed deal count are both on screen, and FlippingPal states its own count. Not reproducible locally at this size; the reporter's next run is the test. And if the client dies *inside* its own atomic insert, before any event reaches Lua, nothing in Lua can help and the answer becomes splitting the export.

## v0.13.1-alpha9

Import-path reliability. Three defects, all found while root-causing the crash still live on #228, plus the specs finally running in CI. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **F8 (in-game smoke test) waived on maintainer direction** — shipped for tester coverage.

### FQ-242 (#242): connected-realm dedup was O(N²)

`Import:Save` (`Import.lua:1597`), `Import:SaveChunked`, `Import:PreviewAdd` and `Import:PreviewAddChunked` each carried their own copy of the same dedup loop, and every copy compared each incoming deal against **every deal accumulated so far** via a full `pairs()` walk — with an `existItem.name:lower()` allocation on each pair.

FlippingPal exports are the worst possible input for it: the same item repeated across dozens of realms is exactly what arms the `nameMatch` arm. `SaveChunked` spread the work over frames at 100 items/frame, which converted "script ran too long" into a long silent freeze without reducing the total work or the churn.

`ns:RealmsOverlap` (`Core.lua:325`) was the expensive half of each comparison: it re-split both realm strings and ran `NormalizeAccents` (a `gsub` plus a `lower`) over every realm name on both sides, per call, unmemoized. A nine-realm cluster string cost ~18 normalizations per test, over a few hundred distinct cluster strings that recur across the whole export.

Fixed in three parts:

- **A shared `DedupIndex`** (`Import.lua`) buckets stored entries by `itemKey` and by lowered name. An entry can only satisfy `keyMatch or nameMatch` if it is in one of those two buckets, so the candidate set is exactly the old match set — no semantic change, just no scanning of entries that could never match.
- **`NormalizeAccents` is memoized** and **`RealmsOverlap` caches the parsed name/group set per realm string**, keyed on the raw string, dropped when `ns.REALM_LOOKUP` identity changes (RealmData.lua swaps it once the region resolves). Both caches are size-capped.
- **Four copies collapsed to two shared helpers**, `SaveOne` and `PreviewOne`, over a shared `PrepareItems`. Four divergent copies of one algorithm is how FQ-240 happened.

Measured on a FlippingPal-shaped fixture (real cluster strings from the reporter's export) under stock Lua 5.1:

| rows | before | after | |
|---|---|---|---|
| 500 | 0.027s | 0.008s | 3× |
| 1000 | 0.112s | 0.016s | 7× |
| 2000 | 0.465s | 0.043s | 11× |
| 4000 | 2.201s | 0.062s | 35× |

The before column quadruples per doubling; the after column roughly doubles.

One behavioural note: the old loop returned the first match in `pairs` order, which is arbitrary. The index returns the first match in insertion order, key bucket before name bucket. That only decides *which* existing entry absorbs a merge when several qualify — counts and the resulting deal set are unchanged, and the outcome is now deterministic where it was not.

`test/import_dedup_spec.lua` (62 assertions) reproduces the pre-fix loop verbatim as an oracle and asserts the index classifies identically, then measures both. The cost guard is non-vacuous by construction — the oracle's own numbers in the same run are the comparison: 800 rows go from 321,200 string comparisons to 4,400.

### FQ-243 (#243): an empty `itemKey` collapsed unrelated deals

Two places treated `""` as a real key, both because Lua considers the empty string truthy.

`ns:MakeImportKey` (`Core.lua:203`) read `local base = itemKey or itemName or ""`. `"" or itemName` is `""`, so the name fall-back never happened and every keyless deal at a given ilvl and realm derived the **same** key — `"|"`, or `":i50|"` — which `Save`'s exact-key branch then merged. Separately, `existItem.itemKey == item.itemKey` counted `"" == ""` and `nil == nil` as "same item", so two unrelated keyless deals on overlapping realms merged and one was lost.

`Import:ParsePBS` (`Import.lua:1196`) emits `itemKey = ""` for **every** row — the "filled by Enrich via name lookup" comment doesn't hold on this path, since `Transformer:Enrich` only runs on the Transform page and even there can only populate the key when the ID resolves. PBS rows also carry no `targetRealm`, and `RealmsOverlap("", "")` is true, so every row looked like every other row. A 30-item Auctionator/PBS list imported as 2 deals; the spec pins that number against the old loop and 30 against the new.

Fixed by falling back to the item name when the key is nil **or** empty, and by keeping keyless entries out of the index's key buckets so they match on name alone.

### FQ-244 (#244): the second large paste of a session silently did nothing

`UI/GeneratorPage.lua:1020` and `:1430` set `s2._lastLen = newLen` / `cr1._lastLen = newLen` from inside the parsed-continuation functions (`HandleParsedS2` at :976, `HandleParsedCR1` at :1403). `newLen` is a local of `HandleS2Text` (:1202) / `HandleCR1Text` (:1506) — a different function — so it resolved as a nil global and the gate was set to nil. The next paste hit `if s2._lastLen < 10`, threw `attempt to compare nil with number`, and died before the parse started. Only the preview-skipped branch is affected, so it takes a paste of `LARGE_THRESHOLD` (500) deals or more to arm — i.e. every full FlippingPal export. Set to `0`, matching the chunked branch directly above it.

### FQ-242 (#242), second part: the drain loop could not terminate

`UI:AttachPasteCapture` (`UI/Shared.lua`) assumes `SetText("")` empties the box. Nothing verified it. If the widget ever refused the clear, `Drain` re-read the same text every frame, appended it again, and grew `buf` without bound — a busy cursor, climbing memory, no error, and eventually a dead client. That matches the reporter's current symptom ("loading cursor then after a minute-ish it crashes") closely enough to be worth fencing whether or not it is his cause.

Two bounds, both in `Drain`:

- **The first clear is verified** with one extra `GetText`, taken only at the point the drain starts. A widget that won't drain won't start later, and the full text is already in hand at that moment, so the burst is finished on the spot instead of looping. Costs exactly one extra read per burst; `test/pastecapture_spec.lua`'s "reads bounded by frames, not events" invariant is now `frames + 1` for that reason (17,145 input events still produce 17,148 reads, not 17,145 allocations of the whole text).
- **`MAX_PASTE_BYTES` (8 MB)** caps a burst. Over it, capture resets and `opts.onError("too-large")` fires; both generator paste boxes now render a plain-language message instead of the player seeing nothing.

### CI

`.github/workflows/tests.yml` runs every `test/*_spec.lua` under Lua 5.1 on push and PR. The specs existed and passed; nobody ran them, which is precisely how FQ-240 shipped in four consecutive alphas behind a spec that would have caught it.

## v0.13.1-alpha8

Root cause found for #240 — bank operations have been dead for everyone with a cross-realm to-do list since v0.13.1-alpha1. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **F8 (in-game smoke test) waived on maintainer direction** — shipped for tester coverage.

### FQ-240 (#240): a missed call site killed `RefreshTaskSteps`, taking the whole bank chain with it

FQ-223 (`09fb8c0`, alpha1) hoisted the account-inventory walk out of the per-task helpers into a single prebuilt index, adding a leading `idx` parameter to `IsItemInAccountInventory` and `FindItemHolder`. Three of the four call sites were updated. **`TodoList.lua:1729` — the second loop, over other characters' tasks — was left on the old two-argument form**, so `idx` received the item key string and `itemKey` received the numeric ID.

That is a hard error every time it is reached, and the reason it went unnoticed for four alphas is that Lua 5.1 does not fail where you would expect. `("12345;;").presKey` resolves through the string metatable to `string.presKey` and yields **nil**, not an error; the throw lands one index later, on `nil[itemKey]`, as `attempt to index field 'presKey' (a nil value)`. Verified against stock Lua 5.1 — it fires for every key value including `""`, so no input dodges it.

The trigger is the ordinary cross-realm case: any pending non-buy task assigned to a *different* character whose item is not in that character's stored inventory or the warbank. `FindItemSource` returns nil, and the next line throws.

Blast radius is larger than the function, because `BANKFRAME_OPENED` runs this inside one timer closure (`Tracker.lua:1200-1215`):

```
RefreshLocations() → RefreshTaskSteps() → UI refresh → Tracker:ShowBankOpsPopup()
```

The throw at step 2 means `ShowBankOpsPopup` **never runs** — so a bank visit lost pulls, deposits, gold and extras simultaneously, which is exactly the report ("not depositing the items in the warbank and withdrawing on proper realms... its not depositing tasks either"). No caller wraps `RefreshTaskSteps` in `pcall`, and with retail's default "Display Lua Errors" off the player sees nothing happen at all. The same throw also degraded the `BAG_UPDATE_DELAYED` handler (`Tracker.lua:1180`) and the AH-open chain (`Tracker.lua:1110-1122`, hence no "N items ready to post!" and no TSM rejection handling).

Note the first loop completes before the throw, so the *current* character's step advancement kept working — which is why this presented as "deposits and pulls are broken" rather than "the addon is dead."

Fix is the missing `AccountIndex()` argument. New `test/todolist_acctindex_spec.lua` (10 assertions) asserts both helpers still declare `idx` first and that **every** call site passes `AccountIndex()` — verified non-vacuous by running it against the pre-fix source, where it fails 1/10. It also pins the Lua 5.1 string-metatable semantics that made the miss silent, so the next reader doesn't assume a wrong-type argument would have failed loudly.

Audited the rest of both FQ-223 commits for the same hazard: `FindItemHolder`'s two call sites are correct, and the renames (`InvHasQuantity`→`InvQuantity`, `HarvestReplicate`→`HarvestReplicateAsync`) have no stale references.

## v0.13.1-alpha7

One fix, plus the triage that split the FQ-230 thread. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **F8 (in-game smoke test) waived on maintainer direction** — shipped for tester coverage.

### FQ-241 (#241): "Skip deals with no character" rendered unchecked after every reload

Reported on #230 as *"logging in and out turns off the setting"*. It is a display bug, not a persistence bug, which makes it worse than it reads.

`CreateSettingsCheckbox`'s `OnClick` writes `ns.db.settings[settingKey] = self:GetChecked()` (`UI/SettingsFrame.lua:138-142`) and that write persists correctly — `DB.lua:307` only defaults `skipUnassigned` when nil, and nothing else in the codebase assigns it (`UI/SetupWizard.lua:33` is the recommended-defaults table, applied only on an explicit "Use Recommended Defaults" click). What was missing is the read-back: there is no generic refresh loop over `settingsWidgets`, every checkbox is restored by an explicit `:SetChecked` in the refresh pass, and `skipUnassigned` was **the only one of thirteen without one**. The widget therefore held its state for the life of a session and rendered unchecked on every fresh frame after a reload, while the generator kept honouring the real stored value.

Not cosmetic in effect: a player who sees it unchecked and clicks to "turn it back on" toggles a setting that was already on. Fixed with the one missing `:SetChecked` alongside the other twelve (`UI/SettingsFrame.lua:2333`). Present since the setting was added — not an alpha6 regression.

### Triage: #230 split into #240 and #241

The FQ-230 per-realm gear pricing fix is confirmed working by the reporter on alpha6 (*"the alpha 6 seems to have fixed majority of the items in the deal scan"*). Three unrelated defects then arrived in the same thread and would have been lost when #230 closed:

- **#240** — bank ops stop planning: no warbank deposits, no cross-realm pulls, with `manageItems` on. The obvious suspects are ruled out: FQ-218 (`c1ccf89`) and FQ-222 (`65fcd1b`) changed the Syndicator projection in `Scanner.lua`, while `Tracker:BuildPullOps` (`Tracker.lua:666`) and `Tracker:BuildDepositOps` (`Tracker.lua:765`) read live `C_Container` APIs and never touch it. The coupling is one layer up — both planners are driven by `task.depositFrom` / `assignedChar` / `source` / step type, all set by `TodoList:RefreshTaskSteps` via `FindItemSource` / `FindItemHolder`, which **were** rewritten in alpha1 (FQ-223, `09fb8c0`) onto a prebuilt `BuildAccountIndex` that reads `charData.inventory.items` — the very projection FQ-218 grew to include the character bank. Leading hypothesis, unverified. Alpha6's FQ-229 (`4f78dfd`) is the competing suspect on timing but explains stranded sell tasks, not missing pull ops. Needs `/fq state` + `/fq debug pulls`, requested on #230.
- **#241** — the settings checkbox above, fixed in this build.

## v0.13.1-alpha6

Four fixes, two of them root causes that earlier alphas had misdiagnosed. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`. **F8 (in-game smoke test) waived on maintainer direction** — shipped for tester coverage, so treat the two paste boxes and the Deal Finder price columns as unverified in the client.

### FQ-230 (#230): variant gear priced region-wide on every realm (PR #236)

Both hypotheses recorded in alpha5 are dead. The load-order miss is ruled out by the reporter's own log (`TSMRealms: loaded pricing for 12 realms`), and the commodity split (#235) is ruled out by the reporter: his items are transmog gear, which is non-commodity. Diagnosed instead against a live 40-realm `TradeSkillMaster_AppHelper/AppData.lua`:

- **TSM's per-realm AuctionDB stores variant gear only in level form.** Every quoted key in the dataset is `i:N::iN`, `p:N` or `p:N:iN` — there is not one bonus-form key anywhere in it. The bonus form `TSM_API.ToItemString` produces therefore never matches, and every gear lookup rode entirely on `ToLevelForm` (`TSMRealms.lua:188`).
- **That derived item level is one guess among many.** TSM records whatever ilvl each scanning client reported, and the AH reports item levels *scaled to the viewing character* — the FQ-227 pathology one layer down. **731 of 1,641 gear itemIDs (45%) occupy more than one bucket**; item 258955 alone spans ilvl 133/139/152/158/165/171/192/198/220 on a single realm.
- A miss fell straight to `DBRegionMarketAvg` (`DealFinder.lua:285-288`) for **every** sell realm — the reported symptom. The 2-3 items that did work for him are plain no-bonus items matched by numeric ID.
- `GetBatchPricing` registered a numeric ID only for keys with no bonus tail (`TSMRealms.lua:399`), so gear had no base-item fallback either — and **0 of 1,641** gear itemIDs are level-form-only, i.e. that rung always has something to return.

`GetBatchPricing` and `FindItemInRaw` now climb a ladder per realm — `exact` → `nearestIlvl` (closest recorded item level for the same base item) → `baseItem` → regional — recording the rung as `source` so approximate matches stay labelled. Measured on 12 realms × 400 gear items:

| scenario | per-realm coverage | items regional on every realm |
|---|---|---|
| derived ilvl hits a recorded bucket | 41.5% → 84.9% | 0% → 0% |
| ilvl scaled off the buckets | 19.8% → 84.9% | 69.5% → 0% |
| ilvl underivable | 0% → 84.9% | 100% → 0% |

Residual ~15% is items genuinely absent from that realm's data. A 2,500-item pool over 12 realms went from 34 per-realm hits to 12,375, at 0.071s → 0.211s once per scan. UI: approximate rows read `Realm~` (vs `Realm`/`Rgn`) and name their matched item level in the tooltip. `/fq debug pricing` now lists the item levels TSM actually holds and the rung each realm resolved through — alpha5's dumps could not have shown this, since they printed the level form we derive but never the ones TSM stores. New `test/tsmrealms_spec.lua` (34 assertions).

### FQ-228 (#228): the last two fixes went into a file the client never loads (PR #237)

**`UI/ImportPage.lua` was never listed in `flipqueue.toc`** — `git log -S "UI/ImportPage.lua" -- flipqueue.toc` returns nothing, and no loaded file referenced it. Both the alpha3 box-clear and the alpha4 streaming guard were written into orphaned dead code, which is why the reporter kept crashing on builds that were supposed to contain the fix. The file is deleted this build.

The live FlippingPal paste UI is the To-Do Generator wizard, and both of its boxes (`UI/GeneratorPage.lua` step 2 and the cross-realm import step) still ran the original handler: `GetText()` on every input event, behind the `_lastLen < 10` gate that a streamed paste outgrows by its 11th character, with no box clear at all. `UI/ExportPopup.lua:549` only reads on button click and is unaffected.

New shared `UI:AttachPasteCapture` (`UI/Shared.lua`), both live boxes moved onto it:

- Armed from **both** `OnChar` and `OnTextChanged`. The alpha4 guard keyed on `OnChar` alone, so a client streaming via `OnTextChanged` never armed it and paid the full per-event cost. Neither handler reads the box; a per-frame settle loop owns the single `GetText`.
- Past 4096 bytes the box is drained every frame (`GetText` then `SetText("")`), so the widget never holds more than one frame's worth — the half no amount of async Lua could fix, since the client re-lays-out a multiline EditBox's full contents while displayed.
- Draining the widget rather than buffering `OnChar`'s character argument is what makes this safe for FP's line-based formats: `OnChar` never delivers newlines, `GetText` returns literal contents, so `table.concat` reconstructs the paste exactly.
- Below the threshold nothing is drained, so typing keeps its text, cursor and selection.

Measured by `test/pastecapture_spec.lua` (30 assertions) on a 17 KB export delivered per character inside a single frame: **17,145 input events → 3 `GetText` calls**.

Also: `/fq state`'s first line led with the DB schema version, not the addon version (`UI/SlashCommands.lua:234`). Schema 12 covers alpha3, alpha4 and alpha5 alike, so asking a tester to paste that line to confirm their build could never work. It now leads with `ns.VERSION` and keeps the schema alongside.

### FQ-229 (#229): sibling variants cleared variant-pinned sell tasks (PR #231)

`CheckOwnedAuctions` phase 1 matched owned auctions to todo tasks at base-itemID only (`<itemID>;;` key → `ItemsMatch` Tier 2), so a posted *sibling variant* removed a variant-pinned task the moment the AH opened, while TSM still showed it postable. Variant-pinned todo keys now require normalized full-key equality (bonus IDs sorted, parsed from the auction itemLink via `ns:ParseItemLink` + `MakeItemKey`); a link that hasn't loaded yields no match (conservative). Plain keys and pets are unchanged.

### FQ-221 (#221): Log Out tool threw ADDON_ACTION_FORBIDDEN (PR #232)

The drawer's Log Out called protected `Logout()` from an insecure `PostClick`. The tool now carries `macrotext="/logout"`, and `ApplySecureDispatch` grew a `"macrotext"` kind (`type="macro"` + the `macrotext` attribute, cleared at both clearing sites).

## v0.13.1-alpha5

Diagnostics-only build for the FQ-230 reporter. No behaviour change to Deal Finder itself. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`.

### FQ-230 (#230): the debug dumps couldn't be copied, and couldn't tell the two causes apart

The reporter's own debug log kills the hypothesis recorded on the issue. `TSMRealms: loaded pricing for 12 realms` is the `#realmList > 0` branch at `TSMRealms.lua:161` — the `TSM_APPHELPER_LOAD_DATA` hook installed and AppData was captured, so this is **not** the load-order miss documented at `TSMRealms.lua:104-115`. He also couldn't send us `/fq debug realms` at all ("I couldn't copy the fp debug realms"), because both it and `/fq debug pricing` wrote through raw `print()` and WoW chat frames can't be selected. Both now route through `UI:ShowExportPopup`, the copyable box `/fq debug log` already uses.

Two causes remain live, and neither dump could distinguish them:

1. **Commodities.** Retail's commodity auction house is region-wide. TSM ships that data under `US`/`EU`, and `TSMRealms.lua:50` deliberately captures only `AUCTIONDB_NON_COMMODITY_DATA`, so `DealFinder.lua:285` correctly falls to `DBRegionMarketAvg` and every realm shows one price. For a commodity that is right. The real defect there is upstream: `GetFilteredItemPool` doesn't exclude commodities, so Deal Finder offers them as cross-realm deals that can never carry an edge — split out as #235.
2. **Sell-realm coverage.** A captured-realm count says nothing about whether the realms `GetSellRealms()` actually targets are among them. An uncovered sell realm takes the regional fallback for *every* item, producing the identical-price symptom no matter how many realms TSM handed us — and his remark about purged realms still appearing says his TSM realm set and his FQ character set have drifted apart.

Dump changes (`UI/SlashCommands.lua`):

- `/fq debug realms` now prints the **sell-realm → captured-TSM-realm mapping**, each marked `OK -> TSM:<realm>` or `NO TSM DATA -> regional fallback`, mirroring `FindRealmPricing`'s own lookup (exact key first, then `RealmMatches` for connected realms). Plus a footer explaining the region-wide commodity AH.
- `/fq debug pricing` now reports `commodity: YES/no/unknown` up front via `C_AuctionHouse.GetItemCommodityStatus`, lists missed realms by name instead of only counting them, and replays DealFinder's per-sell-realm resolution as `Per-Realm TSM (via <realm>)` / `REGIONAL FALLBACK`.
- Latent error fixed in the same function: the "TSM region fallbacks" block indexed `found.itemKey` unguarded, so a shift-clicked link that matched nothing in log/inventory/warbank errored out mid-dump — exactly the path a reporter takes when asked to paste an item link.

## v0.13.1-alpha4

Emergency follow-up: Crameroni retested and still crashed **at paste time, with no popup** — alpha3's fix was unreachable in the failing mode. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`.

### FQ-228 round 2: per-character streamed pastes crashed the client before detection ever ran

Headless timing on the reporter's actual 373 KB export (driven through the real `Import.lua` under the `test/wow_shim.lua` harness) killed the sync-parse theory for good: `Import:Parse` = **61 ms**, preview dup-scan = 850 ms (chunked in-game). The parse was never the freeze.

The real killer was `UI/ImportPage.lua`'s own `OnTextChanged` calling `GetText()` on **every input event**. The client can deliver a paste as a stream of per-character events; under that mode a 370 KB paste re-allocates the entire growing text hundreds of thousands of times — tens of GB of cumulative string churn → hard crash before any banner draws. The `importLastLen < 10` detection gate also never fires under streaming (it outgrows the check by the 11th character), which is why alpha3's clear-the-box fix never executed on this path, and why the crash predates 0.13 entirely.

Rework (`UI/ImportPage.lua`):

- `OnChar` (zero allocation) flags the burst and starts a per-frame settle loop.
- `OnTextChanged` goes dormant while a burst is active — **no GetText during the stream**.
- The settle loop does at most one `GetText()` per frame until the length stops changing, then runs the unchanged detection logic once against the complete snapshot (where the pre-paste `importLastLen` makes the `< 10` gate behave as designed).
- Single-shot paste delivery (one big OnTextChanged, no burst) still goes straight through the direct path.
- "Receiving paste... N KB" status shows during multi-frame streams.

If this build *still* crashes at paste, the remaining suspect is the client's own text insertion into the edit box, and the escalation is a WeakAuras-style import box that never lets text accumulate in the widget at all.

Also corrected in the alpha3 notes below: FP per-realm-group rows do **not** merge to one entry per item on import — `MakeImportKey` includes the normalized realm and the groups are disjoint, so all ~2k rows import as separate per-realm-group entries (2,137 parsed / 0 in-batch dups on his file).

## v0.13.1-alpha3

Two live-user regressions off the back of the FQ-223 line: a buy-list search filter that hid most gear listings (FQ-227), and the paste/right-click pair from FQ-228. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`.

### FQ-227: exact-ilvl bounds on Auctionator buy lists hid real listings — now default off

The regression window was clean: reporter rolled back to v0.12.0 and deals reappeared, and the only buy-path change in v0.12.0..HEAD was FQ-195's ilvl bounds (`BuildSearchString`, `BuyListSync.lua`), shipped v0.13.0-alpha2 with `auctBuyListIncludeIlvl` defaulted **on**.

The mechanism: FQ emits min=max=resolved-ilvl, and Auctionator's `ItemLevel` filter (`Source_ModernAH/Search/Filters/ItemLevel.lua`) compares that against `itemKey.itemLevel` from the browse results — which the client **scales to the viewing character's level** for level-scaling gear. FP cross-realm buyers shop on level-10 alts, so the recorded (unscaled) ilvl essentially never equals the scaled browse value and every gear listing fails the exact match. Items with no ilvl (recipes, pets, consumables) bypass the filter (`HasItemLevel` guard), which is why a couple of deals per character still surfaced — "16 deals, found at best 2."

- `auctBuyListIncludeIlvl` defaults **off** (`DB.lua`), restoring pre-0.13 search strings.
- **Migration 12** one-shot flips existing installs off, with a login notice through the Scanner `PLAYER_LOGIN` message path so anyone who enabled it deliberately knows where it went.
- Settings tooltip (`UI/AuctionatorFrame.lua`) rewritten: off-default documented, plus a caution about scaled browse ilvls on low-level characters.

### FQ-228: large-paste editbox freeze + silent inventory right-clicks

Reporter is on v0.13.0 stable, so the paste freeze is the known synchronous-parse family fixed in alpha1/2 — but his 334 KB FP CSV exposed a residual cost the async parse can't touch: the client re-lays-out the editbox's full multiline text while it's displayed. `UI/ImportPage.lua`'s large-paste path now captures the text and empties the box immediately (with the `importLastLen` reset so the next paste still trips the `< 10` detection gate).

His export, for the record: 2,036 rows, **422 unique itemIDs**, 10 sell-realm groups (FP emits one row per group; 79 items appear in all 10), every row the `Realm 0`/0g inventory-sell placeholder (FQ-208 shape). ~~Import keys collapse those to one entry per item~~ *Correction (alpha4): wrong — `MakeImportKey` includes the normalized realm, and the realm groups are disjoint, so all ~2k rows import as separate per-realm-group entries. Verified against his file with the headless harness: 2,137 parsed, 0 in-batch duplicates.*

The DNT half was a coverage gap, not a regression: `UI/InventoryPage.lua`'s right-click handler only acted on *Unknown / Unassigned / Check Mail* rows. Right after a big import most rows are **Assigned**, and those (plus *Posted*) ate the click silently. Now:

- **Assigned** plain right-click opens a `MenuUtil.CreateContextMenu` — *Remove from queue* / *Add to Do Not Track* (which also drops the matching queue entry so no dead import lingers, since DNT'd items generate no tasks). Shift-right-click keeps the quick remove, now with a warning toast when no queue entry matches instead of doing nothing.
- **Posted** right-click gets a warning toast naming the live auction as the blocker.
- `UI/ScrollTable.lua` passes the row frame to `onRowClick` as a trailing arg for menu anchoring (backward compatible).

### Housekeeping

Cogworks shared/ pool synced to 2026-05-07a (issue/PR templates, scripts, `.gitattributes`); standards-sync 2026-06-27a acknowledged (cross-repo-coordination runbook now tracked in `CLAUDE.md`).

## v0.13.1-alpha2

Second alpha on the v0.13.1 line, and a direct follow-up to alpha1: the reporter tested it and **still froze on import, with no progress banner at all**. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`.

The "no banner" detail was the whole diagnosis. alpha1 only converted the *import auto-generate* path and explicitly deferred the Generator-page callers ("stay synchronous for now (follow-up)" — see the alpha1 notes below). The reporter's `/fq state` shows `autoGen=0`: auto-generate is **off** for him, so `TryAutoGenerateTodo` (`UI/ImportPage.lua:147`) early-returns and the async path never ran. He imports, then clicks **Generate** manually — still the synchronous call. alpha1 fixed a path he had turned off.

His post-alpha1 `/fq debug perf` also showed FlipQueue at **21,052 ms CPU** (vs TSM's 8,261 ms) and addon memory at **438 MB**, up from 109 MB on v0.13.0.

### FQ-223: Every remaining to-do generation call site is now async

All interactive callers now route through `UI:GenerateTodoListWithLoading`:

- `UI/GeneratorPage.lua` — `AutoGenerate` (11 call sites: the Generate button, every filter toggle, TSM/Auctionator selection), `AutoRegenerate` (allocation-priority reorder), and the cross-realm step-3 build.
- `UI/MainFrame.lua:451` — the **Generate** action button (the reporter's actual path). Also fixed a latent nil-deref: the old code guarded `#preview.items` with `or 0` and then unguarded `ipairs(preview.items)` on the next line.
- `UI/DealFinderPage.lua` — preview generation.

Grep-verified: no `GenerateTodoList(` call sites remain outside the coroutine body and the legacy-core fallback in `UI/Shared.lua`.

Three non-obvious hazards this created, all guarded:

- **Supersede, don't drop.** alpha1's `_genInFlight` guard *ignored* a second request. With filter toggles now async, that would leave a preview that doesn't match the visible filter. `GenerateTodoListAsync` returns a handle with `Cancel()` (gating both `onProgress` and `onComplete`, and the inner `_asyncProgress` the generator calls mid-chunk), and `GenerateTodoListWithLoading` cancels the in-flight run and reuses its banner.
- **Render-triggered generation must not loop.** Both step-3 renders kick generation whose completion calls `UI:Refresh()`, i.e. re-renders. The inventory track is guarded by `UI:IsGeneratingTodoList()` plus a `UI._genAutoFailed` latch — without the latch, an *erroring* generation loops forever (nil preview → refresh → render → regenerate). The cross-realm track regenerates only when a config signature (`UI._crGenSig`) or the `dealFilter` identity (`UI._crGenFilter`) changes, stamped **before** the run so an error can't retry the same signature. It previously rebuilt the whole cross-realm list synchronously **on every render**, unconditionally. Its no-filter fallback closure was hoisted to a single shared `CR_ACCEPT_ALL_DEALS` upvalue — a per-render closure would fail the identity check every frame.
- **Sync completion ordering.** A small list finishes inside the first pump, i.e. before `UI._genRun` is assigned; the handle is only stored if the run didn't already complete.

`UI:InvalidateGeneratorPreview()` replaces the seven scattered `UI._generatorPreview = nil` writes so the derived dirty-check state can't outlive the preview.

### FQ-223: Full auction-house scans froze the client (and leaked ~330 MB)

`HarvestReplicate` (`AuctionScanCache.lua`) parsed the entire AH — 50k–200k auctions, per the code's own comment — **synchronously in the `REPLICATE_ITEM_LIST_UPDATE` handler**. FlipQueue never initiates this: any **Auctionator** full scan fires the event, and the reporter runs Auctionator. Cost scales with realm auction volume, which explains his "on some servers its better and on others its much worse".

- Now chunked across frames (`HarvestReplicateAsync`, 2,000 auctions/frame). Blizzard's replicate list is only valid until the next `ReplicateItems()`, so a fresh event mid-run bumps a run token and the stale run drops its work rather than committing data read across two snapshots.
- **Allocation hoist.** A `listing` table was built for every auction *before* `InsertListing` decided to discard it — on a full realm ~199k of every 200k were immediate garbage. New `WouldAcceptListing` pre-check. Verified equivalent with a Lua 5.1 harness: 120k randomized cases with heavy price ties, zero accept/reject mismatches, identical resulting arrays. `hasInvalidSeller` still latches for every ownerless auction regardless of acceptance, matching the old behavior.
- **The cache had no runtime cap.** `PERSIST_MAX_ENTRIES = 20000` was applied *only* at `PLAYER_LOGOUT`, so the live table grew unbounded all session (a busy realm has far more distinct variants than 20k). This is the 109 MB → 438 MB. Added counted accessors (`SetCacheEntry`/`DeleteCacheEntry`) with eviction at `RUNTIME_MAX_ENTRIES + EVICT_SLACK`, sweeping back to the cap so the sort amortizes to ~one pass per 4,000 inserts.
- **`FlipQueueDB.scanCache` is released at login.** It shares references with the live `cache`, so it pinned every *superseded* entry for the session — each rescan of a cached item leaked its previous listings. `PLAYER_LOGOUT` rebuilds it.
- **`TSM.lua` `keyCache` is capped** at 20,000. It's a pure-function memo (`fqKey` → tsmString) but was unbounded and never wiped — `InvalidateCache` only clears `priceCache`/`opCache` — so a replicate harvest parked 100k+ key/string pairs. Eviction only costs a recompute.

### FQ-223: TSM reconcile froze the client on AH open

`Tracker:ReconcileWithTSM` parses TSM's whole CSV corpus (three CSVs; the reporter's TSM DB is 195 MB) plus a full log walk, inline, 2s after `AUCTION_HOUSE_SHOW`. It's throttled to once an hour, but the throttle is deliberately reset on `PLAYER_LOGIN` (TSM rewrites `csvSales` on logout) — and **switching characters fires `PLAYER_LOGIN`**. With 69 characters across realms, he pays it on nearly every AH open. This matches "check mail and post using tsm" freezing, and the realm-to-realm variance.

New `ReconcileWithTSMAsync` runs the same logic in a coroutine; `MaybeYield()` (every 2,000 iterations, in the CSV row loop and the log loop) no-ops on the main thread via `coroutine.running() == nil`, so `/fq reconcile` keeps its synchronous behavior. There is no `pcall` anywhere in the file, so no yield-across-C-boundary hazard. The AH-open path uses the async form.

### FQ-223: Constant factors on the mail / posting paths

- **`inventoryLookupByName` (`Core.lua`) is indexed, not scanned.** Reached from any `ItemsMatch` with an unresolved itemID (pets, imports with stripped keys); every *miss* walked all characters plus the warbank (~120k rows, `:lower()` per row) with no memoization, and it sits inside per-task and per-auction loops — the single biggest constant factor here. Safe to index because, despite reading inventory, it's really a name → itemID dictionary, and that mapping is a property of the game's item database, not of what the player holds. `Scanner.lua` invalidates on both inventory and warbank writes.
- **`TrackerAuctions:UpdateLogExpiry:314`** passed `resolvedID = nil`, so `ItemsMatch` re-resolved *inside* the owned-auctions loop. Hoisted to one `ResolveItemID` per log entry, passed as `or false` — mirroring the correct pattern already at `:99`, which this function never got.
- **`AuctionPost:ScanBags`** re-walked all ~2,456 tasks for every bag slot (~490k matches/scan), re-checking status each time. Tasks are now filtered and their IDs pre-resolved once per scan, with the verdict memoized per item key.
- **`PruneStaleForItemIDs`** nested a full `pairs(cache)` inside the itemID loop and allocated a substring per entry via `k:sub`. `CheckTimeouts` calls it per timed-out item, so 150 timeouts × 20k entries was ~3M iterations and ~3M string allocations. Now one walk for the whole set, with an allocation-free `find(..., plain)` prefix test.
- **`CurrentRealm()` is memoized** — two string allocations per call, on every `Lookup`/`Forget`/`MarkEmpty` and every replicate iteration. Only cached once the API returns a real name, so an early nil can't poison the session's keys.
- **Debug strings are gated** at the three hot sites (`AuctionPost:ResolvePostPrice`, the scan-cache per-bucket dump, `AuctionAutoScan`'s per-query line — which also allocated a closure and walked `inflight` to count it). `ns:PrintDebug` always costs something with debug off: Cogworks records to its ring buffer regardless, and Lua has already built the argument string by the time it's called. New `ns:IsDebugEnabled()`; non-hot sites stay unconditional so their history stays in the ring.

### Hazards caught in review (fixed before ship)

The async conversion introduced several bugs of its own; an adversarial pass over the diff caught these:

- **`nameIndex` went stale on every Sync-delivered write.** The index's safety argument (a stale entry still maps a name to the right ID) covers *deletions* but not *additions*. `Sync.lua` writes partner-account characters (`:1689`, `:1925`) and the warbank (`:1730`, `:1955`) without invalidating, and the index memoizes on first use — which easily precedes BNet sync. Result: `ItemsMatch` returns nil where the old walk found the ID, so tasks for items on a synced character silently stop matching in `ScanBags` / `UpdateLogExpiry`. With 69 characters across two accounts this is a live path. All four sites now invalidate.
- **The replicate run token couldn't catch a mid-walk snapshot swap.** `ReplicateItems()` invalidates the list when it's *called*, but `REPLICATE_ITEM_LIST_UPDATE` (which bumps the token) only fires when the new data lands. Indices read across two snapshots would commit a mixed cheapest-10 marked fresh — silently wrong post prices, no error. `Step` now re-checks `GetNumReplicateItems() == n` and abandons on any change rather than committing half-truth.
- **`CurrentRealm()`'s fallback changed `"unknown"` → `"Unknown"`** by returning before the `:gsub():lower()`, so keys written during the early nil-realm window stopped matching entries persisted by prior builds. Restored.
- **Cross-realm step 3 could show a stale preview.** The dirty-check signature covered only config, while the old unconditional rebuild always saw fresh data — a new import landing while the player sits on step 3 wouldn't regenerate. The import count is now part of the signature.
- **A superseding banner kept its original parent**, so generating on the Deal Finder while a generator-page banner was up left the new work with no visible loading indicator. The banner is now reused only for the same parent.
- **`ReconcileWithTSMAsync` had no in-flight guard**, so a manual `/fq reconcile` could interleave with an in-flight async run over the same log with a separate claim set.
- **An erroring generation looped forever** on the inventory track (nil preview → refresh → render → regenerate, one error popup per frame). Latched via `UI._genAutoFailed`.

### Known gaps (deliberate)

- `Tracker:GetAuctionSummaryByCharacter` still walks the full log per `UI:Refresh` (up to 2×). It's ~17k *cheap* iterations — milliseconds, not a freeze — and it has side effects (auto-expiring entries) plus a time-relative `soonest`, so caching the result is wrong. Routing it through `SalesIndex`'s 10s TTL would make the summary bar's "active" count lag visibly after posting. Not worth the regression risk.
- `ScanMailForSales` still makes 3–4 full log passes per mailbox open (plus up to 3 retries). With retention now capped this is ≤40k cheap iterations.
- Cogworks' `Debug.lua` does an O(500) `table.remove(ring, 1)` per debug call and builds its timestamp/message even when disabled. That's a shared-library fix — cross-cog issue, not this rev.
- Cogworks' `Loading.lua` `ShowLoading` does a `CreateFrame` per call with no pool, and WoW frames can't be destroyed. Routing every filter toggle and priority reorder through it now orphans a frame per generation. Cross-cog pooling issue.
- Gating the three hot debug sites means those lines no longer reach Cogworks' ring buffer unless chat-echo is on (`cw:DebugPrint` records unconditionally and gates only the echo). The `ResolvePostPrice` line and the scan-cache bucket dump are the two used by the `/fq debug pricesource` FP-inflation workflow, so they become post-hoc unrecoverable. Accepted: the per-auction cost with debug off outweighed it.

## v0.13.1-alpha1

First alpha on the v0.13.1 line. Performance pass for large multi-character accounts (FQ-223): to-do generation, the per-refresh task-step pass, and the sales-log ceiling no longer let a big account freeze or bloat the client. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`.

Reported by a 69-character user whose FlippingPal import (thousands of cross-realm deals, a 17.5k-entry sales log) hard-froze the client on import and again while checking mail / posting with TSM — badly enough to need a game restart. Three independent hot paths, all synchronous and superlinear:

### FQ-223: To-do generation froze on large imports

`TodoList:GenerateTodoList` (`TodoGenerator.lua`) ran one synchronous pass over every deal, and per deal:

- **Repeated TSM lookups.** A cross-realm import lists one item once per target realm, so a single pool item recurs as many deals — each re-calling `GetItemAuctioningOp` + `IsBelowThreshold` (up to four TSM API calls). Now memoized by itemKey (`tsmOpCache` / `tsmThreshCache`) for the run, collapsing O(deals) → O(unique items). Behavior-preserving — results are stable within a generation.
- **O(#tasks × pool) post-pass.** The "which pool items got no deals" scan was a nested `for task × for pool` loop (~2,400 × 1,700 for the reporter). Replaced with a one-time `poolIdxByKey` / `poolIdxByID` hash index → O(#tasks). Semantics preserved (items/rejected match by key; overflow by key-or-id, lowest index wins).
- **Synchronous main loop.** Even optimized, a large import shouldn't block the frame. New `TodoList:GenerateTodoListAsync` runs the exact same generation inside a coroutine that yields every 150 deals via `C_Timer.After(0)`, with a determinate `cw:ShowLoading` progress banner. A guarded `coroutine.yield()` at loop-top (outside every pcall, so legal under WoW's Lua 5.1) makes the synchronous path a no-op. `UI:GenerateTodoListWithLoading` (`UI/Shared.lua`) centralizes the banner + async glue; the import auto-generate path (`UI/ImportPage.lua`) is converted. The interactive Generator-page callers stay synchronous for now (follow-up).

### FQ-223: Posting / mail froze on large accounts

`TodoList:RefreshTaskSteps` (`TodoList.lua`) called `IsItemInAccountInventory` and `FindItemHolder` **per task**, each re-walking every character's inventory (≈117k item entries for the reporter). It fires on `BAG_UPDATE_DELAYED` — which repeats continuously through a TSM post scan — and on `MAIL_SHOW`, so the cost was O(tasks × 117k) every tick. New `BuildAccountIndex()` builds the account inventory once per refresh into presence maps (`presKey/ID/Pet`) and per-item holder lists (`holdKey/ID/Pet`); both helpers become hash lookups. Built lazily — skipped entirely when every task's item is already on the acting character. O(tasks × 117k) → O(tasks + 117k). Verified equivalent to the old walk with a standalone Lua 5.1 harness: 400 randomized accounts plus fixed edge cases (numeric-ID variants, pets, `role="none"`, warbank-only, zero-quantity, `excludeChar`, consumed-exhaustion).

### FQ-223: Sales-log count cap now defaults to a finite value

The 30-day age prune only removes `collected` entries, so a heavy multi-character user accumulates an unbounded pile of active/recent rows (17.5k observed) that slows every log pass. `salesRetentionCount` (`DB.lua`) now defaults to **10,000** for installs that never chose a value. "Unlimited" is now stored as `0` rather than `nil` (`UI/SettingsFrame.lua` `retentionCountOpts`) so the default-init can distinguish a deliberate opt-out (kept) from a never-set install (capped once); the cap only prunes when `cap > 0`. Players who want everything can re-select Unlimited from Settings.

## v0.13.0

Public stable release. **Same commit as `v0.13.0-beta2`** — no code changes between the RC and stable, per the beta-as-RC convention; this promotion is the docs finalization plus the release tag. Embedded Cogworks-1.0 is `v0.16.0` (MINOR 31); `## Interface` is `120007` (WoW 12.0.7).

Since v0.12.0 this line shipped, across alpha1–alpha4 and beta1–beta2: the tools-drawer redesign on a registry model (FQ-005), Deal Finder posted-realm avoidance (FQ-205), the FlippingPal price-source preference and price-inflation diagnostic (FQ-177), the inventory-aware Regenerate track (FQ-187), item-level bounds in Auctionator exports (FQ-195), to-do list archiving (FQ-157), the SlashCommands/debug-console restructure onto Cogworks primitives (FQ-143), warbound-gear exclusion (FQ-173), FP inventory-scan classification (FQ-208), the sales-log pause/retention controls (FQ-214), the TSM v4.14.69 posting audit (FQ-215), the Interface 120007 bump, the beta1 UI fixes (FQ-211/212/213), and the beta2 posting-performance fix (FQ-222). Full engineering detail in the per-alpha/beta sections below.

## v0.13.0-beta2

Second release candidate on the v0.13.0 line. Single-issue rev: it fixes the posting-time lag regression reported on beta1 (FQ-222). Per the beta-as-RC convention this is the commit intended to ship as stable v0.13.0 once the perf fix is confirmed in the field. Embedded Cogworks-1.0 stays at **`v0.16.0`** (MINOR 31); `## Interface` stays at `120007`.

### FQ-222: Heavy lag while posting items

FQ-218 (beta1) correctly fixed character-bank visibility by folding `charData.bankTabs` into `ProjectCharacterInventory` (`Scanner.lua`). The side effect: the per-character projection now walks **bags + the entire character bank** instead of bags alone (the legacy `bank` field was wiped to `{}` on modern retail, so pre-218 the bank fold was a no-op). A TSM post scan fires `BAG_UPDATE` per posted auction → Syndicator emits `BagCacheUpdate` → FlipQueue's 0.3s-debounced `RefreshCurrentCharacterFromSyndicator` rebuilds the projection ~every 0.3s. Two costs scaled with the now-much-larger item set and ran every tick during a post burst:

- **Per-item info storm.** `FoldContainerSlots` rebuilt every item entry from scratch each pass, calling `C_Item.GetItemInfo` + `GetDetailedItemLevelInfo` (and a second `ParseItemLink`) per unique item — hundreds of API calls every 0.3s for a stocked flipper's bank, all returning identical results.
- **Quadratic enrichment.** `EnrichDealsFromInventory` ran on every refresh as `O(incomplete imports × scanned items)`, with "scanned items" now including the whole bank.

Fixes:

- **Memoized item metadata** (`ItemLookup.lua`): new `ItemLookup:GetItemMeta(itemKey, itemLink)` caches the stable fields (`name`, `ilvl`, `bindType`, parsed `itemID`/`bonusIDs`/`modifiers`) by itemKey. Cached only once item data has actually loaded — a cold `Unknown`/`ilvl=0` placeholder is returned but not cached, so a later pass re-resolves it (mirrors `ItemBindings:IsWarbound`). `FoldContainerSlots` now reads through it, so the `GetItemInfo`/`GetDetailedItemLevelInfo` calls fire once per item per session instead of once per item per refresh. `ItemLookup:ClearCache` wipes both caches. This also speeds the PLAYER_LOGIN bulk alt projection (FQ-137 lineage).
- **Enrichment early-out + index** (`Scanner.lua`): `EnrichDealsFromInventory` returns immediately when no import is missing bonus-ID data (the steady-state case), and when work is needed it indexes the scanned set by numeric ID and lowercased name for O(1) resolution — collapsing the old nested scan from `O(imports × items)` to `O(imports + items)`. Behavior is otherwise unchanged.

### Profiling instrumentation

- `Scanner._projPerf` counts current-char projection refreshes and the wall time spent in `WriteProjectedInventory` via `debugprofilestop()` (no `scriptProfile` CVar required), exposed as `Scanner:GetProjPerf` / `Scanner:ResetProjPerf`. Counters reset on `/reload`.
- `/fq debug perf` (`UI/SlashCommands.lua`) gains a `projection:` line reporting refresh count, total / avg / max ms since load. Protocol for a clean before/after: `/reload`, run a posting session, `/fq debug perf`. The existing per-addon `flipqueue` CPU line (via `GetAddOnCPUUsage`, requires `/console scriptProfile 1`) remains the apples-to-apples metric for comparing beta1 vs beta2 since both builds report it.

## v0.13.0-beta1

Release candidate for **v0.13.0** — the first beta on this line, consolidating alpha1–alpha4 plus seven fixes landed for the beta. Per the beta-as-RC convention this is the commit intended to ship as stable v0.13.0 after small-group testing. Embedded Cogworks-1.0 is bumped from `v0.13.2` to **`v0.16.0`** (library MINOR 19 → 31) — additive-only across that range (new primitives such as `CreateAppearanceTab`, `CreateTaskProgress`, `CreateStepper`, `ShowLoading`; no removals). FlipQueue's UI already calls several v0.14.x-era primitives, so this also realigns the pin with the code's actual dependency surface. This is the Cogworks build the beta was smoke-tested against.

The `## Interface` in `flipqueue.toc` moves from `120005` to **`120007`** for the WoW 12.0.7 client (suite-wide chronoforge CF-12 bump).

### FQ-208: FP inventory sell-deals no longer misclassified as cross-realm flips

FlippingPal's inventory-scan CSV uses a `Buy Realm = Realm 0` / `Buy Price = 0g` placeholder for "sell what you already own" deals (no buy leg). `Import.lua` was reading that placeholder as a genuine cross-realm flip, so the deal got a bogus buy step on the non-existent "Realm 0". The parser now treats the `Realm 0` / zero-buy placeholder as `dealType = "sell"` with no `buyRealm`, while real cross-realm rows (positive buy price + real realm) still classify as `"flip"` with `buyRealm` preserved. Covered by a headless harness (`test/import_spec.lua`, 8 assertions) that loads the real `Import.lua` against a WoW-API shim. *(Confirmed against the FQ-216 field data: every returned row in that report carried the `Realm 0`/`0g` placeholder — a textbook inventory scan, not a flip.)*

### FQ-211: Deal Finder priority controls no longer overlapped

The deal-priority list rendered into a fixed 120px frame while `RenderAllocList`'s returned content height was discarded, so once enough priority rows showed, the Outlier Detection section (anchored to the frame's bottom) drew over them. `RenderPriority` now sizes `prioFrame` to the y-offset `RenderAllocList` returns (`UI/DealFinderPage.lua`), so downstream sections reflow for any row count.

### FQ-212: ScrollTable scroll-bar strip reclaimed when hidden

`ScrollTable` reserved a fixed 22px right inset for the vertical scroll bar but only toggled the bar's alpha on visibility changes — leaving a dead 22px gap on every short list. `UpdateScrollBarVisibility` now re-anchors the scroll frame's right edge (full inset when shown so the bar sits flush, a small margin when hidden), via a guarded `SetScrollbarInset` that can't recurse through `OnSizeChanged`. Shared widget: the change is edge-inset only and applies uniformly to all consumers.

### FQ-213: Clear Current vs Clear All split

The single "Clear All Lists" button called `ClearCurrent()` (which auto-promotes the next queued list into active) and *then* wiped `upcoming`, so the just-promoted list survived — "clear all" left a list behind, exactly as reported. Two explicit actions now: **Clear Current** (`ClearCurrent()`, next queued promoted) and **Clear All** (new `TodoList:ClearAll()`, which archives every queued list and empties the queue *before* clearing active, so nothing is promoted). Both confirm; cleared lists remain recoverable via the archive (FQ-157). `UI/MainFrame.lua`, `TodoList.lua`, `UI/TodoPage.lua`.

### FQ-214: Sales-log pause toggle + configurable retention

New `salesLoggingEnabled` (default true), `salesRetentionDays` (default 30, `0` = never prune by age), and `salesRetentionCount` (default nil = unlimited) settings. Append sites gated on the toggle — `AuctionPost` post-logging and `TrackerAuctions` orphan recovery (`else`→`elseif` so the log isn't repopulated when logging is off). `DB.Cleanup` reads `salesRetentionDays` instead of the hardcoded 30 and applies `salesRetentionCount` as a newest-kept cap. New **Sales Log** settings section (enable toggle + retention-days / max-entries dropdowns) with state restore. Defaults preserve existing behavior.

### FQ-215: Posting logic audited against TSM v4.14.69

Re-audited `AuctionPost:ResolvePostPrice` against TSM v4.14.69's `MakePostDecision` (lines 417-512) and `IsAuctionFiltered` (269-285): both unchanged from v4.14.66 — identical line numbers, identical branch structure, no new required operation fields in `Load`. The local port remains accurate, so this is a constant bump (`TSM_AUDITED_VERSION` → `v4.14.69`) with the audit date recorded, not a logic change. The diagnostics blob (`UI/AboutPage`) now prints a `TSM posting audit: running=.. audited=.. status=..` line so a pasted report carries the version-drift signal even when the player missed the one-time chat warning.

## v0.13.0-alpha4

Single feature: the Deal Finder now accounts for auctions the player already has posted (FQ-205 / #205). No other changes. Embedded Cogworks-1.0 stays at `v0.13.2`; no Phase B progress this cycle.

This alpha ships without a maintainer in-game smoke test — the F8 gate was waived by the maintainer and the alpha is published for tester coverage.

### FQ-205: Deal Finder avoids realms with an active auction

The Deal Finder scored realms purely on TSM per-realm pricing and never consulted the active-auction log, so it could auto-assign a deal to a realm where the player was already posted. The duplicate was only caught at AH time by `TrackerAuctions:CheckOwnedAuctions` — after the warbank pull and the flight out — wasting the trip. The data to prevent it already existed in `ns.db.log`; the scan just wasn't reading it.

`SalesIndex.lua` gains the index + query:

- `BuildIndex` now also builds `activeByItem` — base itemID → set of posted target-realm display strings — from `auctionStatus == "active"` entries. The realm is kept as its raw display string (not normalized) so connected-realm matching works at query time.
- `BaseItemID` (new local) mirrors `TrackerAuctions`' `EntryItemID`: `pet:<speciesID>` for battle pets, base itemID otherwise. Matching at this level keeps the "already posted" check in agreement with the AH-time reconciliation that removes the task across bonus/modifier variants.
- `SalesIndex:HasActiveAuction(itemKey, targetRealm)` resolves the base ID and returns true if any posted realm shares a connected-realm AH with `targetRealm` via `ns:RealmsOverlap`.

`DealFinder.lua`:

- Each realm option built in `ScanChunked` now carries `hasActiveAuction` (`DealFinder.lua:311`).
- `ApplyPriority` tracks the best *clean* (non-posted) realm alongside the best overall, and selects the clean one when `dfAvoidPostedRealms` is set — falling back to the best posted realm only when every candidate is posted. Deals are demoted, never dropped, and the player can still override. `group.selectedPosted` flags the all-posted fallback.

`DB.lua` seeds `db.settings.dfAvoidPostedRealms = true` (default on — matches the behavior players already expect from inventory analysis).

`UI/DealFinderPage.lua` adds the **"Avoid realms where I already have an auction posted"** checkbox to the Deal Finder config (with state restore). `UI/DealFinderDetail.lua` adds a `POSTED` flag and a two-line tooltip to each posted realm row in the selection grid; rows stay clickable so the player can deliberately add to an existing listing.

## v0.13.0-alpha3

Third alpha on the v0.13.0 line. A single feature: the tools-drawer redesign (FQ-005 / #115), rebuilt around a declarative registry model. No other changes. Embedded Cogworks-1.0 stays at `v0.13.2`; no Phase B progress this cycle.

This alpha ships without a maintainer in-game smoke test — the F8 gate was waived by the maintainer and the alpha is published for tester coverage.

### FQ-005: tools drawer rebuilt on a registry model

The tools drawer was a hardcoded button list. It is now driven by a declarative registry so tools can be shown, hidden, reordered, and extended without touching drawer code.

`UI/ToolRegistry.lua` (new, ~700 LOC) owns the model:

- **Tool defs** — Service / Action / Macro kinds. `DEFAULT_ORDER` (`ToolRegistry.lua:202`) is `logout, reload, ah, vendor, warbank, hearthstone, mailbox, bank`; `DEFAULT_HIDDEN` (`:203`) starts mailbox + bank off.
- **Per-service summon-method pools** — each service carries an ordered list of methods (item / toy / mount / spell). `TR:EvalMethod` (`:585`) resolves ownership + cooldown, `TR:ClassifyEval` (`:608`) buckets the result, `TR:ApplySecureDispatch` (`:618`) wires the secure attributes.
- **Smart default `TR:ResolveTool`** (`:645`) — active mount wins, else highest-priority ready method, else the method off cooldown soonest.
- **Native-macro enumeration** — `TR:ListWoWMacros` (`:272`) feeds the macro picker; `AddMacro` / `RemoveMacro` (`:387` / `:398`).
- **Account-wide config accessors** — order / hidden / methodPriority / macros via `GetTools`, `IsHidden`, `MoveTool`, `GetOrderedMethods`, `MoveMethod`.

`UI/ToolDrawer.lua` rewritten on the registry: mixed tool rows, a hover-opened **float** rollout sub-drawer (chosen over inline), a per-service find button that drops a quest-arrow waypoint to the nearest learned location. Location learning, the public API, and the `ns._serviceState` export are preserved.

`UI/SettingsFrame.lua` adds a `toolbox` collapsible section after `miniview`: show/hide + reorder, per-service method priority, native-macro picker. `RefreshToolboxSection` rebuilds via pooled rows.

`DB.lua` seeds `db.settings.toolbox` and single-sources its defaults from `ns.ToolRegistry.DEFAULT_ORDER` / `DEFAULT_HIDDEN`. `flipqueue.toc` loads `UI/ToolRegistry.lua` before `UI/ToolDrawer.lua`.

A `/simplify` pass is included: closed-drawer early-return in `RefreshToolDrawer`, a 0.1s `C_Timer` event debounce (`ScheduleRefresh`), a per-frame bag-scan cache (`GetBagSet`), per-refresh closure churn removed (handlers set once in `CreateToolButton`), and `ClassifyEval` / `ApplySecureDispatch` dedup.

## v0.13.0-alpha2

Second alpha on the v0.13.0 line. Three originally-scoped follow-ups (FQ-177 / FQ-178 / FQ-179) plus three substantial features that landed during the FQ-177 investigation: the player-facing FlippingPal price-source preference, a new Regenerate Generator track for rebuilding existing lists, and the start of FQ-157 archive-don't-delete behavior. The Regenerate track wiring also surfaces a per-task ilvl bound through to the Auctionator shopping-list export (FQ-195).

Embedded Cogworks-1.0 stays at `v0.13.2` for this alpha. The Phase B file swaps deferred in alpha1 are still waiting on upstream primitive work; no Phase B progress this cycle.

### FQ-178: MiniView visually differentiates buy vs sell rows

Sell rows previously had no action prefix while buy rows carried `[BUY]` / `[CHECK MAIL]` / `[DEPOSIT]` in their respective lifecycle colors. On a character with a sell row sandwiched between buy rows, the sell visually disappeared into the buy stack — surfaced by the maintainer's own 2-buys + 1-sell + 4-buys reproducer where the sell never got posted. Every MiniView row now carries a colored verb prefix: sell rows get `[POST]` in green, mirroring the `priceStr` color. `UI/MiniView.lua:707` adds the else branch; no other touchpoints.

### FQ-179: TSM-skipped sell tasks auto-clear from the active list

`TodoList:HandleTSMRejections` already wrote a `auctionStatus="skipped"` log entry for each below-threshold task, but it left the task in `active.tasks` with `status="skipped"` instead of removing it. UI surfaces filter `status=pending` for display, so visibility was correct — but the persistent state grew with TSM-skip residue across sessions, and partner-account sync never saw the skip.

Fix: collect skip indices during the iteration, then `table.remove` in reverse order after the loop so indices stay valid. Each skip cleans up its `ns.db.imports` source record (matches `MoveTaskToLog`) and emits a `TDLOG` delta to the linked partner (re-uses the existing delta type that inserts the log entry on the partner side and removes the task — same shape used by `MoveTaskToLog`). `CheckAutoComplete` runs at the end so a list whose last pending tasks all TSM-skip now archives cleanly.

The reassign-to-alt-char branch is untouched (those tasks legitimately stay pending).

### FQ-177: FlippingPal price-source preference + diagnostic

The investigation started as "diagnostic only, defer the fix" but the reproducer evidence (`/fq debug pricesource`) attributed the inflation cleanly: FP's "Listing price" column on thin items can run 50–150× above region market avg. The parser, `FormatGold`, and `FormatGoldPrecise` paths were all verified correct — the column itself is the problem.

`UI/SlashCommands.lua` adds `/fq debug pricesource <itemName or itemID or shift-clicked link>`. Per matching active to-do task, dumps: raw `expectedPrice` + `ParseGoldValue` round-trip, `priceSource` + age, the `importSource` bucket the task came from with that bucket's raw price fields, live TSM `DBMinBuyout` / `DBRegionMarketAvg` / `DBRegionSaleAvg`, inflation-ratio flag when stored ≥10× or ≤0.1× region market, and the task's `ilvl` (stored + resolved via `TodoList:ResolveTaskIlvl`).

Player-facing fix is a new Settings dropdown — Settings → Imports → "FlippingPal price source":

- **Listing price** (default; preserves prior behavior, no regression for existing installs) — FP's aggressive recommendation
- **Sale Avg** — FP's conservative historical median; falls through to Listing when Sale Avg is absent
- **Auto (TSM-clamped)** — Listing unless it's >10× `DBRegionMarketAvg`, then Sale Avg

`Import.lua` adds `ns:ResolveFPPrice(deal)` as the single resolver. `TodoGenerator.lua` replaces all 7 `expectedPrice = deal.expectedPrice` sites with `ns:ResolveFPPrice(deal)` (same site set as the FQ-195 ilvl propagation). Parsers already preserve `saleAvg` on the import record, so the setting applies retroactively on the next `/fq generate` — no re-import needed.

### FQ-187: Regenerate Generator track

New 4th Generator track for rebuilding an existing list from saved data without re-pasting FlippingPal. Pairs with the FQ-177 setting: change the setting, regenerate, see the new prices flow through.

3-step wizard:

1. **Pick List** — sources from `TodoList:GetRegenSources()`: active list, queued lists, favorited templates (data model in place; populate-UI deferred to follow-up #189), and archived lists (FQ-157)
2. **Edit Tasks** — task grid with remove-only X/+ toggle per row
3. **Refresh & Save** — radio between two refresh modes: "Use FP saved data" (re-resolve via `ns:ResolveFPPrice` against the original import bucket; picks up the current `fpPriceSource` setting) and "Use my TSM op" (evaluates the player's Auctioning operation `normalPrice` expression via the new `TSM:GetOpNormalPrice`, falls back to `DBRegionMarketAvg` only when ungrouped). Preview shows count summary "X post | Y buy | Z skipped" + per-row visual treatment.

`UI/GeneratorRegenerateTrack.lua` (new file, ~490 LOC) owns the three step containers and per-step render. `UI/GeneratorPage.lua` registers the 4th card, dispatcher delegation, nav-button wiring.

**Inventory awareness.** `RegenerateList` builds an inventory pool via `BuildItemPool` (any char's bags + warbank; indexed by `itemKey` AND numeric `itemID` so a bonus-id variant in bags counts against the base sell task). Sell tasks whose item is no longer in inventory get auto-converted: cross-realm flip → reuse preserved `buyRealm` + `buyPrice`; otherwise scan `fpCrossRealm` for the cheapest realm carrying that itemID; no data → `status=skipped` + `failReason = "No inventory and no known buy source"`. The cross-realm scan is intentionally ad-hoc; a proper `PriceResearch` layer tracks at #192 and will replace this loop.

**Underwater filter.** Sell tasks where the regenerated `expectedPrice` would be below TSM's reject threshold (`TSM:IsBelowThreshold`, which already routes through `op.minPrice`) commit as `status=skipped` with `failReason = "Below TSM min (...)"`. They show in the preview marked "below market" and live in the log post-commit, but don't pop the active list or mini-view.

Step states reset *after* any action flip so converted buy tasks correctly get the `browse/buy/collect/deposit` chain instead of the sell chain.

### FQ-195: Auctionator shopping-list export carries ilvl bounds

`BuyListSync.lua:BuildSearchString` builds the 14-field Auctionator advanced-search string. Pre-fix `minIlvl` / `maxIlvl` were emitted empty so every ilvl variant came back from the AH — a buy task for an ilvl-220 Tarnished Dawnlit Band would surface ilvl-200 base variants right next to it.

Wire-up:

- `TodoGenerator.lua` — `ilvl = deal.ilvl` added to all 7 `taskEntry` constructors (same site set as the FQ-177 price replacements)
- `BuyListSync.lua:BuildSearchString` — fills fields 3+4 with the task's ilvl when the toggle is on and the task carries a non-zero ilvl; reads the new `opts.includeIlvl`
- `DB.lua` — new `auctBuyListIncludeIlvl` setting, defaults TRUE
- `UI/AuctionatorFrame.lua` — third checkbox in the Auctionator settings panel alongside `includeQuality` / `includeTier`, with the standard `BuyListSync:Rebuild(true)` hook

Three follow-up fixes consolidated under this entry:

1. **Field-shift bug**: dropped one semicolon between `maxIlvl` and `maxPrice` shifted `priceStr` from field 10 (`maxPrice`) to field 9 (`minPrice`), reversing Auctionator's filter from `buy <= price` to `buy >= price` and breaking the ilvl emit silently (broken field count threw off the parser entirely). Fix is +1 semicolon. Comment above the return now spells out the field-position expectation.

2. **`TodoList:ResolveTaskIlvl` helper**: lazy ilvl resolution for tasks that predate the TodoGenerator propagation. `BuildSearchString` calls it when `item.ilvl` is missing so existing tasks heal at push-time without re-regenerating. Chain (first hit wins): stored `task.ilvl` → import record `deal.ilvl` → `importKey` `:iNNN` suffix (FP encodes the scanned ilvl there) → `ns:ItemKeyToItemString` + `GetDetailedItemLevelInfo` (bonus-id-aware via the WoW API).

3. **Regenerate eager backfill**: `RegenerateList` runs the same chain so newly regenerated tasks carry `ilvl` on disk. Runs once after price refresh, independent of `refreshMode` (an earlier iteration coupled it to `fpsaved` only). `/fq debug pricesource` shows `(resolved: 220)` next to `(unset)` when the stored value is missing but the resolver finds one.

### FQ-157: Old to-do lists archive instead of disappearing

Lists that complete, get manually discarded, or get replaced by a new preview now snapshot into `db.todoLists.archive`. The per-task log already captured task-level history; the list-level shape (name, the specific set of tasks, who owned what realm) is now preserved too.

- `TodoList:ArchiveList(list, reason)` pushes a snapshot. `reason` is `"completed"` / `"discarded"` / `"replaced"`. Cap 50, FIFO trim on overflow.
- `ClearCurrent(reason)` archives the active list before nulling it; reason flows from the call site (`CheckAutoComplete` → `"completed"`, manual x-button → `"discarded"`).
- `DeleteQueuedList(index)` archives before removing.
- `CommitList(preview, "replace")` archives the displaced active list before replacement.
- `GetRegenSources` appends archive entries with `kind = "archive"` and a label suffix `"(reason age)"` so they surface in Regenerate Step 1 sorted newest-first.

Dedicated history view (browse / restore / delete archived) deferred to follow-up #157 itself.

### Settings cleanup

`db.settings.fpPriceSource` (FQ-177) and `db.settings.auctBuyListIncludeIlvl` (FQ-195) are new defaults. A new collapsible "Imports" section in `UI/SettingsFrame.lua` houses the FP price-source dropdown between General and Item Management; `sectionOrder` updated to include `"imports"`.

### Open follow-ups

- #189 — Regenerate Phase 2: save-as-template UI (data model already shipped; surface affordance deferred)
- #192 — Proper price-research layer to replace the ad-hoc fpCrossRealm cheapest-loop in Regenerate
- #157 — Dedicated archive-browser view (archive data model ships now; UI to browse / restore / delete deferred)
- COG #37 / #50 / #51 / #52 / #53 / #54 — Cogworks-side primitives needed to resume Phase B page-by-page swaps

## v0.13.0-alpha1

First alpha on the v0.13.0 line. Adopts Cogworks v0.13.x primitives across the addon surface (FQ-143 Phase A complete, Phase B partial), fixes a critical warbound-gear leak into the auto-generated AH list (FQ-173), and removes a redundant manual-refresh button (FQ-140). Phase B remainder (page-by-page swaps for MainFrame / SettingsFrame / MiniView / SetupWizard / BankPopup / TSMFrame / ScrollTable) is gated on Cogworks-side primitive work; tickets filed at COG#37 / #50 / #51 / #52 / #53 / and pending sidebar-sections ticket.

Embedded Cogworks-1.0 stays at `v0.13.2` for this alpha.

### FQ-173: Exclude Warbound / Warbound-until-Equipped gear from auto-generated AH lists (#174)

`C_Item.GetItemInfo`'s `bindType` reports `2` (BoE) for Warbound-until-Equipped gear — indistinguishable from a regular tradeable BoE. Syndicator's `slot.isBound` only flips true once an item is fully soulbound to a character, so warbound stacks sitting in bags or warbank slipped through `TodoGenerator`'s tradeable filter and ended up in auto-generated AH lists.

New `ItemBindings.lua` tooltip-scans for the localized account-bound strings (`ITEM_ACCOUNTBOUND`, `ITEM_ACCOUNTBOUND_UNTIL_EQUIP`, `ITEM_BIND_TO_ACCOUNT`, `ITEM_BIND_TO_BNETACCOUNT`, and the `_UNTIL_EQUIP` variants), mirroring Syndicator's `Search/CheckItem.lua:579-594`. Cache key is the full `itemKey` since bonus-ID variants can flip the binding (crafted reagent quality). `Scanner.lua` stamps an `isWarbound` flag at fold time; `TodoGenerator.lua` tradeable filter rejects on it in both the inventory and warbank passes (lines 88-92, 112-114).

`C_Item.IsBoundToAccountUntilEquip` would have been faster but needs a live `ItemLocation` — Syndicator's cached slot data (`BagCache.lua:370-374`) drops bag/slot indices, so the API can't help with projected alt inventory. Existing entries from before this change have no `isWarbound` field; the filter treats `nil` as not-warbound. Stale entries refresh on the next bag/bank/warbank update — no migration needed; the auto-gen list improves incrementally.

### FQ-143 Phase A1 (#169): Item-key + format helpers delegated to Cogworks

`Core.lua`'s `ns:MakeItemKey`, `ns:ItemKeyToItemString`, and `ns:ParseItemLink` now thin-shim through `ns.cw` (Cogworks `Items.lua`); ~95 LOC of duplicated parsing logic gone. `UI/Shared.lua`'s `QualityColorName` + `FormatGoldValue` shim onto `cw:QualityColorName` + `cw:FormatGoldValue`. `UI/MinimapButton.lua` strips the dead Cogworks-absent fallback (Cogworks is a vendored .pkgmeta external; the soft-degrade branch was unreachable).

### FQ-143 Phase A2 (#170, #171, #172): Resolve helpers + slash + toast

- **#170**: `ns:ResolveItemID` and `ns:ItemsMatch` delegate to `cw:ResolveItemID` / `cw:ItemsMatch` (Cogworks `Items.lua:136`, `:164`) via callback-bridge for FlipQueue's inventory walks. -76 / +23 on `Core.lua`.
- **#171**: `UI/SlashCommands.lua` wholesale restructured onto `cw:RegisterSlashCommands` (Cogworks `Slash.lua:134`). Old hand-rolled `SlashCmdList.FLIPQUEUE` dispatcher (-1349) replaced with a registry of subcommand handlers (+1444 structurally) plus auto-help rendering. Behavior deltas: garbage args (e.g. `/fq clear foo`) print a usage hint instead of falling through; unknown subcommands print hints; slash-handler errors flow through `cw:PrintError` (yellow chat line) instead of raw Lua errors via the WoW error frame. `SLASH_FLIPQUEUE1` and `SLASH_FLIPQUEUE2` values swap (now 1=`/fq`, 2=`/flipqueue`); nothing in the codebase reads the specific globals so the swap is functionally invisible. Two trailing right-click hint lines from the hand-rolled help text drop out.
- **#172**: 23 confirmation prints across 7 files (`Sync.lua`, `Tracker.lua`, `TrackerBank.lua`, `UI/MiniView.lua`, `UI/GeneratorPage.lua`, `UI/InventoryPage.lua`, `UI/TodoPage.lua`) swapped from `ns:Print` to `ns.cw:Toast` for Posted / Pulled / Deposited / Imported / Saved / Linked / Unlinked confirmations. Errors / warnings stay on chat.

### FQ-143 Phase B partial (#176): DebugConsole adopts cw:CreateDebugConsole

Replaces the hand-rolled debug console (frame chrome, action grid, log scroll, status row, toggle button) with a thin wrapper around Cogworks' debug toolkit. `UI/DebugConsole.lua` net -207 LOC.

- `UI/DebugConsole.lua` registers FlipQueue's actions via `cw:RegisterDebugAction` and shows `cw:CreateDebugConsole({ cog = "FlipQueue", savedvars = ns.db.debugConsole })` on `/fq debug`. The cw console owns tabs (Actions/Inspectors/Profile/Log), resize, persistence, and the debug-echo toggle.
- `ns:PrintDebug` forwards to `cw:DebugPrint("FlipQueue", msg)`; local `ns._debugLog` ring buffer dropped (Cogworks owns the ring now).
- New `ns:SetDebugEnabled(b)` helper keeps `ns.db.settings.debugMessages` and `cw:SetDebugEnabled` in sync across sessions. `/fq debug` toggle and the in-console toggle button both flow through it (the latter via `OnHide` writeback).
- `UI:RegisterDebugAction` stays as a backward-compatible alias.

Behavior deltas: debug chat-echo line now reads `[FlipQueue debug]` instead of `FlipQueue [debug]:` (closest the cw API permits without a custom prefix hook); console title bar reads `FlipQueue — Debug` instead of `FlipQueue Debug Console — v<ver>` (version still on `/fq state` and Copy Debug Log); the hand-rolled "Toggle debug mode" action drops (cw built-in toggle button covers it).

### FQ-140 (#175): Remove redundant 'Refresh Auctionator Buy List' MiniView button

`BuyListSync:Rebuild` auto-fires on AH open, on post, on buy, when toggling the Auctionator-enable switch (`UI/AuctionatorFrame.lua:189`), and after list deletion (`UI/AuctionatorFrame.lua:257`). The MiniView button was a manual trigger for the same path — and on busy realms with >17 rows the button got pushed below the visible row count, which made it look like auto-refresh was broken (zpectre's report on issue #140). Net -27 LOC; cleaner mini surface.

### Phase B deferrals (tracked in COG repo)

| File | Why deferred | Cogworks ticket |
|---|---|---|
| `UI/BankPopup.lua` | `cw:CreatePopup` is modal+centered+dim-overlay; BankPopup is anchored+non-modal floating panel | gezmodean-wow/cogworks#50 (anchored non-modal popup primitive) |
| `UI/SetupWizard.lua` | Welcome step has dual-CTA (Apply Defaults / Customize) inside a card layout; `cw:CreateWizard` has a fixed Cancel/Prev/Next/Finish footer | gezmodean-wow/cogworks#53 (per-step custom footer buttons) |
| `UI/MainFrame.lua` | `cw:CreateThemedMainFrame` lacks sidebar sections + sidebar scroll; pushing through would lose the WORK/DATA/TOOLS/INTEGRATIONS sidebar organization | gezmodean-wow/cogworks#37 (sidebar scroll) + sidebar sections ticket pending |
| `UI/SettingsFrame.lua` | Tri-state action toggles + dynamic row height stay FQ-local; partial fit (-100 net) not worth swap risk while parallel cogworks work in flight | (filed when concrete primitive shape is known) |
| `UI/MiniView.lua` | `cw:CreateMiniView` covers the shell but partner-row + task-row inner primitives don't exist; shell-only swap is net -10 LOC | gezmodean-wow/cogworks#51 (MiniView inner-row primitives) |
| `UI/ScrollTable.lua` | 13 consumer pages depend on column-resize, h-scroll, and `EnableRowActions` — none in `cw:CreateScrollTable` | gezmodean-wow/cogworks#52 (column-resize + h-scroll + row-action buttons) |
| `UI/TSMFrame.lua` | `cw:CreateDropdown` is text-only; FQ's price-source dropdown wants icon + label + sublabel cells | gezmodean-wow/cogworks#54 *(filed alongside #53)* |

Each ticket lands the missing primitive on the cog side; FQ's per-page swap resumes in v0.13.0-alpha2 (or later) once the upstream is mergeable.

### Cogworks-suite tickets filed during this alpha

Concurrent with FQ-side work, a parallel cogworks session is closing the deferred-primitive gaps. Tickets currently open against `gezmodean-wow/cogworks`:

- #37 — ThemedMainFrame sidebar scroll *(pre-existing)*
- #50 — Anchored non-modal popup primitive (BankPopup-shaped use case)
- #51 — MiniView inner-row primitives (partner strip + task row + action buttons)
- #52 — ScrollTable: column-resize + horizontal-scroll + row-action buttons
- #53 — Wizard: per-step custom footer buttons (welcome-step opt-out for SetupWizard)
- #54 — Dropdown: support icon + multi-line label cells (TSM-shaped use case)

### Open FlipQueue issues filed during this alpha (deferred to alpha2+)

- #177 — To-do view shows wildly inflated expected prices vs actual market (likely German thousands-separator misparse on FP CSV import OR DealFinder `blendedPrice` unit mixup; engineering hypotheses in issue body)
- #178 — MiniView should visually differentiate buy vs sell tasks (player missed a sandwiched sell row)
- #179 — TSM-skipped sell tasks should auto-clear from active to-do (currently stay as `status=skipped` with `>post:pending` in steps)

## v0.12.0

Stable cut from the beta3 commit (`3547f14`). Beta1 → beta2 → beta3 went through tester soak; the package the public release ships is identical to beta3's content. Storefront `description.md` refreshed and pasted to CurseForge + Wago dashboards as part of the release; first screenshot set captured per `docs/storefront/screenshots/README.md` v0.12.0 capture checklist.

Cumulative shape vs. v0.11.x:

- **Architecture rebuild** (alpha14, #155): Auto / Manual / Disabled tri-state per action class. Schema #11.
- **Bag-taint mitigation arc** (alpha11 → alpha13 → alpha17 + Cogworks v0.13.1, v0.13.2).
- **Live Auctionator buy-list sync** + buy-task lifecycle relabel (beta2).
- **Deposit-planner correctness** (beta2): four bugs around purchase detection, gold-withdraw inflation, sell-task-only deposit ops, and binary myPostingKeys dropping surplus stacks.
- **Generator-wizard chunked-parse** (beta3, FQ-131 reopen): the alpha13 retrofit missed the wizard paste boxes.
- **Loosened Auctionator search defaults** (beta2, FQ-135 root cause): quality / tier off by default — bonus-IDed gear was getting filtered by exact-quality match.
- **`ParseGoldValue` invisible-character hardening** (beta1, FQ-135 long-tail).
- **TSM postCap clamp** (alpha16, FQ-117 reopen).
- **Import-pipeline chunking** for FP CSV / FP semicolon / tab-delimited routes (alpha13, #131).
- **AH-with-TSM coexistence**: opt-in auto-scan, FQ-initiated post-flag separation (alpha10, FQ-138).
- **DealFinder ilvl-variant pricing** + tooltip / log variant preservation.
- **About page** + version surfacing (alpha13, #146).
- **MiniView instance-hide** setting + restore-bug fix.

The detailed engineering notes for each iteration live in the per-tag sections below (v0.12.0-beta3 → v0.12.0-beta1 → alpha17 → ...).

## v0.12.0-beta3

Beta3 supersedes beta2 (which was tagged 2026-05-06 but never released to the soak crew). Same buy-flow + deposit-planner package as beta2, plus a Generator-wizard chunked-parse fix that closes the FQ-131 reopen zpectre hit on alpha13. Bundles the two work streams since both target the same v0.12.0 stable RC.

Cumulative shape vs. beta1: live Auctionator buy-list sync replaces the one-shot export flow, MiniView / TodoPage relabel buy rows through the lifecycle (`[BUY]` → `[CHECK MAIL]` → `[DEPOSIT]`), four deposit-planner correctness fixes free items that were getting stranded in bags, and the Generator-wizard paste handlers now route through the chunked parser like the dedicated Import page already does.

### FQ-131 reopen: Generator-wizard paste handlers were never chunked

Alpha13 added chunked parsers for the FP comma-CSV / FP semicolon / tab-delimited / FP-website routes and wired them into `UI/ImportPage.lua`'s paste handler via the new `Import:ParseChunked` dispatcher. The dedicated Import page got the freeze-free path. The two paste handlers in `UI/GeneratorPage.lua` (wizard step 2 — `s2.editBox`; cross-realm wizard step 1 — `cr1.editBox`) still ran `ns.Import:Parse(text)` synchronously on whatever the player pasted. zpectre's 4509-deal full-region paste re-froze on the wizard route — same symptom alpha13 was meant to close, just on a code path the alpha13 retrofit missed.

Both wizard handlers now mirror `UI/ImportPage.lua`'s pattern:

- Extract the post-parse pipeline into a local `HandleParsedS2(items)` / `HandleParsedCR1(items)` continuation that owns the existing preview-build / auto-import-save / status-update logic.
- `OnTextChanged` gates by 50KB threshold (same constant as ImportPage). Above that, route through `ns.Import:ParseChunked` with a per-chunk progress callback that updates the wizard status label (`Parsing %d / %d items...`); below that, sync-parse and dispatch immediately so small pastes still preview without latency.
- Re-entry guard via `s2._busy` / `cr1._busy` — additional `OnTextChanged` events fired during the async parse window are dropped so we don't kick off a second parse mid-flight.

Other sync `Import:Parse` callers found during the audit but **not** fixed in this pass (lower freeze risk because they fire on explicit user click, not paste-detect):

- `UI/ExportPopup.lua:612` — Import button on the export popup.
- `UI/TransformPage.lua:1034` — Transform page paste source. Async-converting these would cascade through the preview/build pipeline; deferred for a future pass.

Audit-only / known: `TodoList:GenerateTodoList` (`TodoGenerator.lua:729`) is still synchronous. The auto-generate-after-import branch in the wizard still hits this — when the player checks "Auto-import" + the importer fires `AutoGenerate()`, generation is sync. Tracked separately at #151 for v0.13.x.

### Live Auctionator buy-list sync — single rebuilt list, purchase auto-clear

Replaces the prior one-shot "Create Buy List" flow (`UI.CreateBuyTaskShoppingList` in `UI/Shared.lua`, removed) with `BuyListSync.lua` — a self-contained module that owns the lifecycle of the player's FlipQueue-managed Auctionator shopping list(s).

**Default behavior:**

- One list named **`FlipQueue - Buy`**, scoped to the *current character's* outstanding buy tasks (mirrors how the player thinks: "what does this character need to buy right now").
- Rebuilt destructively (Auctionator's `CreateShoppingList` API replaces same-named lists per `Auctionator/Source/API/v1/ShoppingLists.lua:86-89`) on:
  - `AUCTION_HOUSE_SHOW` with a 0.5s settle delay (matches Profession Shopping List's pattern at `ProfessionShoppingList/modules-old/AuctionHouse.lua:23`)
  - `BAG_UPDATE_DELAYED` while the AH is open (debounced 0.5s)
  - Manual button: `BuyListSync:Rebuild(true)`
- Tasks where `bagCount >= task.quantity` are excluded from the rebuild — that is the purchase-detection mechanism. Once the player has bought enough, the item drops off Auctionator's panel naturally on the next bag-settle. We never mutate `task.status`; the to-do list still owns task lifecycle (player still mails / transfers / posts).

**Quality and tier are off by default in the search string.** Forcing exact-quality match silently filtered out bonus-IDed gear that appeared on the AH at a higher quality bracket than the FP-imported task carried — the most likely root cause for Zong's #135 "items below my price won't show" report. The settings panel now exposes both as opt-in toggles for players who want strict matching (e.g. crafted reagents where tier 1/2/3 are very different items).

**Per-realm mode** (opt-in setting) restores the pre-existing per-realm split: `FlipQueue - Buy - <Realm>` per buyRealm. In this mode, when a realm's slice goes empty, that realm's list is deleted via `Auctionator.Shopping.ListManager:Delete(name)` (the internal mgr call PSL uses; no v1 public delete exists). The single-mode `FlipQueue - Buy` is the persistent contract and is never auto-deleted — empty list means "no buys right now".

**New settings (`ns.db.settings`):**

- `auctBuyListEnabled` (bool, default true)
- `auctBuyListAutoUpdate` (bool, default true)
- `auctBuyListMode` ("single"|"perRealm", default "single")
- `auctBuyListIncludeQuality` (bool, default false)
- `auctBuyListIncludeTier` (bool, default false)
- `auctBuyListAutoDelete` (bool, default true; only applies in perRealm mode)

**UI changes:**

- `UI/AuctionatorFrame.lua` rewritten — the prior queue/inventory export form is gone (that flow was the misconfigured "send raw item names to `CreateShoppingList`" path that triggered FQ-135). Page now shows: detection status, settings panel, manual refresh button, list of all Auctionator shopping lists with FQ-managed lists highlighted.
- `UI/MiniView.lua` and `UI/MainFrame.lua` "Buy List" button text changed from "Create" to "Refresh"; both now call `BuyListSync:Rebuild(true)`.
- `BuildAuctionatorSearchString` (formerly local in `UI/Shared.lua`) reimplemented in `BuyListSync.lua` with options table for quality/tier inclusion. The 0.9999g maxPrice headroom that captured listings priced just under the next whole gold is preserved unchanged.

**MiniView + TodoPage row labels follow the buy lifecycle.**

The `PlaceBid` / `ConfirmCommoditiesPurchase` hooks in `Tracker.lua:1184-1219` already advance buy tasks `browse → buy → collect` at the moment of purchase (matching the buyout sound), and bag detection later advances `collect → deposit` once the item arrives in bags. The MiniView and TodoPage row formatters previously used `task._isBuy` alone to pick the `[BUY]` prefix, so rows stayed labeled "buy" through every step until the task fully completed.

Now the prefix swaps with the current step so each row tells the player what action to take next:

- `[BUY]` (cyan) — `browse` / `buy` step → AH
- `[CHECK MAIL]` (yellow) — `collect` step → mailbox (item won via bid, or just-purchased commodity in flight)
- `[DEPOSIT]` (orange) — `deposit` step → warbank (item in bags, needs to move so the sell character can retrieve)

`UI/MiniView.lua` threads the step into row data (`_buyStep`) and splits the per-character title counter four ways: `X to post, Y to buy, Z in mail, W to deposit`. Each is countable and visible independently. Rows are never hidden; the deposit step (which still requires the player to physically open the warbank) needs a UI nudge, not silent automation.

`UI/TodoPage.lua` mirrors the same prefix in both the main row name (line 191) and the grouped/character-row name (line 925), and updates the existing step-aware `sourceStr` location column to include the previously-missing `collect` step.

`BuyListSync.lua` got the same step gate — tasks past the `buy` step are excluded from the Auctionator shopping list even when bags don't yet contain the item. Without this, bid-won purchases (item in mail, not yet collected) would persist in the shopping list until mail arrival because bag-count alone would never satisfy.

`TodoList:OnItemPurchased` now also kicks `BuyListSync:Rebuild(false)` after advancing the step, so the Auctionator list updates within the same frame as the row relabel — no waiting for the next bag-settle.

**Two ordering bugs surfaced by the lifecycle relabel:**

1. **`Tracker:CalculatePurchaseCosts`** (`TrackerBank.lua:352`) walked every pending buy task regardless of step, so the auto-withdraw target kept counting gold for items the player had already paid for. The wallet would withdraw more cash to "buy" stuff already in bags. Now skips tasks past the `buy` step (purchase already happened, gold already spent).
2. **`Tracker:AutoDepositToWarbank` + `Tracker:BuildDepositOps`** built `myPostingKeys` from every pending task on the current character, including the buy task at the deposit step. The buy task's own itemKey was then used to *exclude* the matching bag item from the deposit set — so the bought item never moved to the warbank, the buy task stayed stuck at deposit, and the cross-realm flip stalled forever. Now buy tasks are excluded from `myPostingKeys`; only post / sell tasks legitimately keep items local.

3. **Deposit planner only walked sell tasks.** `BuildDepositOps` and `AutoDepositToWarbank` only added a task to `depositTasks` when `depositFrom == charKey and assignedChar != charKey` — i.e., a sell task expecting THIS character to drop the item. If the paired sell task was missing (unassigned, no compatible sell char on the target realm), the buy task at the deposit step had no driver: 0 deposit ops planned, item sits in bags forever, buy task stuck. Both planner and executor now also walk buy tasks assigned to this character at the `deposit` step and emit deposit-to-warbank ops directly from them. Real-world reproducer (gezmo log 17:18:41): seven `[gold] buy skip (already purchased)` lines confirm the buy tasks are at deposit step, but the popup reports `0 pulls, 0 deposits, 0 extras, 0 reagents` — no driver tasks existed because no sell-side counterpart was generated.

All three fixes are step-aware via `ns.TodoList:GetCurrentStepType` (already used by the MiniView prefix swap). Same lifecycle, no new state.

**Quantity-aware post reservation in the deposit planner.**

`Tracker:BuildDepositOps` and `Tracker:AutoDepositToWarbank` previously used a binary `myPostingKeys` set: any item the current character had a post task for was excluded from the deposit set entirely, regardless of quantity. With a stack of 5 in bags and a 1-qty post task, all 5 stayed in bags — the surplus 4 only got cleared via the extras-deposit fallback (which can't credit the matching `depositFrom` sell task on another character).

Now both walk an additive `myPostingQty` table (itemKey → qty needed) plus a `myPostingNames` fallback for bonus-ID drift, and reserve units slot-by-slot via `consumedByPost` / `consumedByName` counters. Only the units this char actually needs to post stay reserved; surplus is eligible for matching deposit tasks. Mirrors the established `keepKeys` pattern in `AutoDepositExtraItems` (`TrackerBank.lua:830-843`).

**Files:**

```
A  BuyListSync.lua
M  CHANGELOG.md
M  DB.lua
M  RELEASES.md
M  TodoList.lua
M  Tracker.lua
M  TrackerBank.lua
M  UI/AuctionatorFrame.lua
M  UI/GeneratorPage.lua
M  UI/MainFrame.lua
M  UI/MiniView.lua
M  UI/Shared.lua
M  UI/TodoPage.lua
M  flipqueue.toc
```

## v0.12.0-beta1

**Release candidate for v0.12.0.** Bundles two surgical fixes from alpha17 review (MiniView restore-bug + FQ-135 parser hardening) and stamps the cumulative line as ready for stable pending tester verification.

If beta1 soaks cleanly across the test crew — TLY-47 retest from lucasdalsgaard, niduin retest on #144, Zong/toeknee retest on #110, no new bag-taint reports — the same commit tags as `v0.12.0` stable and `docs/storefront/description.md` gets refreshed and hand-pasted to the CurseForge + Wago dashboards. Per `feedback_release_artifacts` storefront updates only happen on public releases.

Cumulative shape of v0.12.0 (delta from v0.11.x):

- **Architecture rebuild** (alpha14, #155): Auto / Manual / Disabled tri-state per action class (Tasks / Extras / Reagents for items; Withdraw / Deposit for gold). Schema #11. Closes the bool/trigger conflation that produced silent skips (#110), the "Pause hides drawer buttons" bug, and the executor/planner divergence that #148 only partially fixed.
- **Bag-taint mitigation arc** (alpha11 → alpha13 → alpha17): combat / pet-battle gates on `BankQueue:ProcessSync` (alpha11, FQ-147 / #144 niduin), Cogworks v0.13.1 ESC-key taint fix (alpha13, COG-26 / #150), call-site + batched-Process gates + instance-aware auto-pause + ADDON_ACTION_BLOCKED diagnostic listener (alpha17, FQ-147 follow-up / TLY-47).
- **Cogworks library** to v0.13.2 (alpha16, COG-30 / #156 — knowledge-tome right-click taint).
- **TSM postCap clamp** (alpha16, FQ-117 reopen — gold-pull inflation when TSM `postCap` was being read as per-task quantity).
- **Import-pipeline chunking** for FP CSV / FP semicolon / tab-delimited routes (alpha13, #131 — zpectre 4509-deal freeze).
- **AH-with-TSM coexistence**: opt-in auto-scan, FQ-initiated post-flag separation (alpha10, FQ-138).
- **DealFinder ilvl-variant pricing** + tooltip / log variant preservation (multiple alphas).
- **About page** + version surfacing (alpha13, #146).
- **MiniView instance-hide setting + restore-bug fix** (alpha17 + beta1).
- **`ParseGoldValue` invisible-character hardening** (beta1, FQ-135).

### MiniView instance-hide: don't restore mini that user hid manually

### MiniView instance-hide: don't restore mini that user hid manually

Alpha17's new `hideMiniInInstance` setting tracks `hiddenForInstance` so `PLAYER_ENTERING_WORLD` knows when to restore on instance exit. The `else` branch on `:1356-1360` set `hiddenForInstance = true` whenever the mini was already hidden, regardless of *why*. If a player closed the mini manually (close button) before entering an instance, my restore branch then force-shows it on instance exit because the flag claims instance was responsible.

Concrete trigger: user hides mini → enters raid → leaves raid → mini reappears unbidden. Only fires when `hideMiniInInstance = true` (default off), so the blast radius is narrow — but anyone who turns the new toggle on hits it the first time they manually close the mini and zone.

Fix: in the else branch, only set `hiddenForInstance = true` when `hiddenForCombat == true` (combat hid it; instance just piggybacks so combat-end inside the instance won't restore prematurely). When the mini is hidden for some other reason — user click, `showMini = false`, login-time decision — leave `hiddenForInstance` untouched. We shouldn't restore something we didn't hide.

`UI/MiniView.lua:1351-1372`.

### `ParseGoldValue`: strip invisible whitespace + UTF-8 zero-width characters (FQ-135)

FQ-121 (alpha4) added locale-aware thousands-separator parsing so `"2.000g"` (German EU dot-thousands) resolves to 2000g. Olli's reproducer confirmed it landed correctly. Zong's reproducer kept failing on alpha4 / 5 / 6+ even after `/reload`, which narrowed the suspect set to: hidden bytes in the source string from FlippingPal's web copy-paste path.

Hardened the parser at `DB.lua:594` to strip — *before* matching:

- ASCII whitespace (`%s`) — leading / trailing / internal spaces and tabs.
- UTF-8 NBSP (`\194\160`, U+00A0) — the most likely culprit; FP's HTML output occasionally renders ` ` between the digits and the `g` suffix on EU locales, and copy-paste preserves the byte.
- Narrow NBSP (`\226\128\175`, U+202F) — used by some browsers in localized number formatting.
- Zero-width space / joiner / non-joiner / LRM / RLM (`\226\128[\139\140\141\142\143]`) — invisible bidi / joining marks that sometimes leak from copy-paste of right-to-left or mixed-direction text.
- BOM (`\239\187\191`, U+FEFF) — UTF-8 byte-order-mark prefix some clipboards add.

Lua's `%s` whitespace class doesn't match the multi-byte UTF-8 invisibles, so the literal byte-sequence gsubs are required. After stripping, the existing matchers (`^([%d,.]+)m`, `^([%d,.]+)k`, `([%d,.]+)g`) work unchanged.

This is a defensive fix; we still don't have Zong's `/fq debug parsegold` output to confirm which exact byte was breaking him, but covering the realistic candidates closes the case without blocking on him for a second diagnostic round-trip.

`DB.lua:589-619`.

### Files

```
M  CHANGELOG.md
M  DB.lua
M  RELEASES.md
M  UI/MiniView.lua
```

No schema change. No new settings. Pure fix.

## v0.12.0-alpha17

Five-part hardening pass on FQ-147's bag-taint mitigation, prompted by TLY-47 (a Tally bug report whose symptoms — "can't click bags in raids", "after some spells used" — match the same vector that bit niduin in #144). Tally only appears in the symptom because the player has FQ + Tally + Cogworks loaded; once the bag UI is tainted, every addon's bag interactions break and the player blames whichever UI is most visible. Cogworks library is clean (zero `C_Container.*` references); FQ's `BankQueue` is the origin.

The original FQ-147 mitigation gated `BankQueue:ProcessSync` and the per-op `IssueOne` inside it. Two paths weren't covered, plus three adjacent items wanted closing.

### Call-site gate on the move primitives

`CursorMove` (`BankQueue.lua:464`) and `ShiftMove` (`:497`) now bail with `IsLockdownActive()` at function entry. Belt-and-suspenders against any future caller path that doesn't gate at the dispatcher level — the protected call (`C_Container.PickupContainerItem` / `UseContainerItem`) cannot fire from non-secure context regardless of how it got reached. Required a forward-declaration of `IsLockdownActive` at the top of the file since the move primitives sit above the lockdown-gate section.

### `BankQueue:Process` entry gate + per-batch + per-op gates

The batched async path is what `TrackerBank.lua`'s auto-deposit flows (extras, reagents, warbank tasks) and the auto-pull batched dispatch call into. It had no gates of its own — a queue started from a clean state could continue firing `UseContainerItem` from `C_Timer.After` continuations after the player aggroed mid-deposit. Three layers now mirror what `ProcessSync` already had:

- **Entry gate** at `BankQueue:Process(:1083)` — defers via `DeferUntilLockdownClear` if locked at call time. Same shape as the `ProcessSync` gate (`:1180-1192`).
- **Per-batch gate** at `ProcessNextBatch` — re-checks lockdown at every batch boundary; if locked mid-execution, stuffs `ProcessNextBatch` itself into the deferred queue so the remaining batches resume cleanly when lockdown clears (combat ends, pet battle closes, instance exits).
- **Per-op gate** at `HandleOp` — mirrors `IssueOne`'s `:1287-1289` gate. Re-queues the op for the next pass if lockdown started between batches; the per-batch gate then defers correctly.

### Instance-aware auto-pause (new `pauseAutoOpsInInstance` setting)

`IsLockdownActive()` consults a new defaulted-on setting that treats raid / dungeon / arena / battleground / scenario as locked, alongside the existing combat + pet-battle checks. Banks aren't reachable inside an instance, so legitimate FQ ops would never start there — the gate exists as defense-in-depth against any pre-queued op or sibling-cog API entry that fires `Process` while the player is in one. `_lockdownFrame` now also subscribes to `PLAYER_ENTERING_WORLD` so `DrainDeferred` runs on instance exit and resumes any queued work automatically.

`LOCKED_INSTANCE_TYPES` set (raid / party / arena / pvp / scenario) is module-local; `IsInInstance()` returns the type string this matches against.

Settings UI: new checkbox "Pause bank ops in raids and dungeons" in the Item Management section, alongside the batch-size slider.

### Hide MiniView in instances (new `hideMiniInInstance` setting)

`MiniView.lua`'s combat-hide frame now also handles `PLAYER_ENTERING_WORLD` and tracks two independent hide reasons (`hiddenForCombat`, `hiddenForInstance`). Both can fire concurrently — combat starting inside a raid keeps the mini hidden after combat ends but the raid still runs; the explicit reason flags prevent the restore handler from racing the wrong condition. Default off (independent of `hideMiniInCombat`, which stays default on).

`INSTANCE_HIDE_TYPES` mirrors the bank-ops set.

Settings UI: new checkbox "Hide mini view in raids and dungeons" alongside the existing "Hide mini view in combat" toggle.

### `ADDON_ACTION_BLOCKED` / `_FORBIDDEN` diagnostic listener

New module-scoped frame in `BankQueue.lua` that listens for protected-call violations blamed on `flipqueue` and emits a one-line state snapshot (event name + function name + `BankQueue.processing` + lockdown reason + instance type). Rate-limited to one emit per 2s — taint cascades fire dozens of these per second otherwise. Every event also goes into a 10-entry ring buffer at `BankQueue._lastTaintEvents` for `/dump` extraction during triage.

`AuctionPost.lua:119-122` had a similar logger for `ADDON_ACTION_BLOCKED` only; the new one covers `_FORBIDDEN` too and snapshots more state.

### Files

```
M  BankQueue.lua
M  CHANGELOG.md
M  DB.lua
M  RELEASES.md
M  UI/MiniView.lua
M  UI/SettingsFrame.lua
M  UI/SetupWizard.lua
```

No schema change. The two new defaulted settings (`pauseAutoOpsInInstance = true`, `hideMiniInInstance = false`) backfill on first load post-upgrade.

## v0.12.0-alpha15

UX follow-ups to alpha14's architectural rebuild from in-game testing.

### Characters table column readability

The action-mode columns (Tasks / Extras / Reagents) were 30px wide with full-word labels (`Auto` / `Manual` / `Off`); `Manual` overflowed and rendered cramped or truncated.

- Bumped column widths 30 → 50px to leave room for the longest label.
- Renamed column headers from the legacy `Pull` / `Dep` / `All` to the new action-class names: `Tasks` / `Extras` / `Reag.` — matches the model the underlying data now stores.
- Cell label `Manual` shortened to `Man` so the cell renders cleanly inside 50px without clipping. `Auto` and `Off` unchanged.

`UI/MainFrame.lua` (column defs) and `UI/CharactersPage.lua` (`FormatModeColumn`).

### Defaults bar: tri-state buttons replace mode-key checkboxes

The Character Defaults bar at the top of the Characters page had checkboxes for every action class — but checkboxes only have two states, so the defaults bar couldn't represent the third tri-state value (`disabled`). The bar's checkbox-shaped widgets toggled auto ↔ manual; players who wanted "off" had to drill into the per-character config panel.

New `MakeGlobalModeBtn(anchor, label, settingKey, tooltip)` helper builds a clickable backdrop button that displays the current mode (`Auto` green / `Man` yellow / `Off` red) and cycles `auto → manual → disabled → auto` on click. Tooltip surfaces the cycle order so players don't have to discover it by trial.

Replaced for the five action-class settings: `todoMode`, `extrasMode`, `reagentsMode`, `goldWithdrawMode`, `goldDepositMode`. The two master toggles (`manageItems`, `manageGold`) stay as checkboxes — they're bool, not tri-state.

`MakeGlobalCB`'s mode-key special case (the `if settingKey:sub(-4) == "Mode"` branch from alpha14) is now dead code for the defaults bar but stays in the helper for any future bool-keyed callers; harmless.

### Anchor + Show/Hide plumbing

The new mode-button widget is structurally a label fontstring + clickable button (sibling, not child, so the label can extend left of the button bounds). The surrounding code chains widgets via `widget.text:RIGHT` and the (disabled)-overlay code spans `widget:LEFT` / `lastWidget.text:RIGHT`. To keep both patterns working without breaking callers:

- `widget.text` aliases to the **button** (rightmost edge of the widget) — chained-anchor pattern places the next widget past the button, not overlapping it.
- `widget.labelStart` exposes the **label** fontstring — the (disabled) overlay anchors `LEFT` here so it spans the label too, not just the button.
- `widget:Hide()` / `widget:Show()` are overridden to chain visibility into `labelStart` so callers toggling visibility on the widget hide both pieces together.

### Bank-ops popup: Execute button gets a dedicated footer band (closes #153)

The Execute button visually crowded — and at certain row counts overlapped — the last row in the bank-ops list. Pulled forward from #153 (originally slated for v0.13 polish) since it's adjacent to the alpha14 popup work and bothered testers in-game on alpha14.

- New footer frame anchored to the popup's bottom edge, height `FOOTER_HEIGHT = 40` (room for the 26px button plus 7px padding above and below).
- Footer has its own backdrop (matching the popup's dark color) so any row content scrolled past the visible area is occluded — the button area never paints over content even at frame-level edge cases.
- Top edge of the footer is a 1px separator line, visually severing the row list from the action band.
- Footer's frame level is `popup_level + 5` so it always renders above the scroll content.
- Execute button reparented from the popup root into the footer, anchored `CENTER` (no longer relies on `BOTTOM, f, BOTTOM, 0, 10` which left only an 8px implicit gap).
- `ResizePopup` updated: `bottomHeight` now uses `FOOTER_HEIGHT` instead of the hardcoded 36; the footer is shown only when a button is being shown so auto-mode popups don't carry an empty footer band.

### Batched-deposit heartbeat covers the verify-await window + skip empty inter-batch wait

Two adjacent fixes from the same in-game session, both about idle time the player perceives between batches and at end-of-deposit.

**Verify-await heartbeat.** `BankQueue:Process` (batched path) issues a batch then waits for `ITEM_LOCK_CHANGED` events to settle, debounced by `VERIFY_DELAY = 0.5s` quiet (capped at `BATCH_TIMEOUT = 5s` if no events arrive). During this window no heartbeat fired, so the popup went silent — testers reported "big gap after the batch, nothing happens, then the animation plays super fast" (the "super-fast animation" being the subsequent `INTER_BATCH_DELAY` 0.3s "Next batch" heartbeat firing AFTER the silent verify gap). Now `onWait("Verifying moves", BATCH_TIMEOUT, "variable")` fires when the verify-await begins; either the debounced timer or the BATCH_TIMEOUT fallback calls `onWaitEnd` before invoking VerifyBatch. Variable kind because events typically resolve us well under the ceiling — the `≤` countdown prefix makes that explicit.

**Empty-queue inter-batch skip.** When the verify completes a batch and the queue is empty, the previous flow still played the 0.3s "Next batch" heartbeat + 0.1s wait inside `ProcessNextBatch` before reaching `Finish`. That stacked with the post-action settle for a multi-second perceived idle after the popup ticked `N/N`. Now `VerifyBatch` checks `#queue > 0` and bypasses the inter-batch heartbeat / delay when no more work remains, calling `Finish` on the next frame.

`BankQueue.lua` only.

### Bank-ops post-completion idle reduced from ~3s to ~0.3s

Each Auto* deposit / pull subphase ended with a hardcoded `C_Timer.After(1, ...)` before its `onComplete` callback fired. The 1-second wait predates the `BankQueue:VerifyBatch` flow that already settles bag state via container-state diff with a `SYNC_VERIFY_DELAY = 0.4s` gate; by the time we hit the 1s timer the moves are already verified and bag state is stable, so the additional second was redundant defense from an earlier era of the queue.

With the alpha14 split into to-do / extras / reagents subphases, the cumulative idle stack at the end of a typical 3-subphase deposit was ~3 seconds of nothing happening after the popup ticked `N/N`. Reduced to `C_Timer.After(0.1, ...)` (one-frame settle) on all four sites:

- `TrackerBank.lua:174` `AutoPullFromBank`
- `TrackerBank.lua:762` `AutoDepositToWarbank`
- `TrackerBank.lua:953` `AutoDepositExtraItems`
- `TrackerBank.lua:1108` `AutoDepositReagents`

`BankQueue.SYNC_VERIFY_DELAY` (0.4s, the verify gate) and `Tracker.lua:476`'s 0.3s inter-phase chain delay are unchanged — both are functional, not redundant.

### Files

```
M  BankQueue.lua
M  CHANGELOG.md
M  TrackerBank.lua
M  UI/BankPopup.lua
M  UI/CharactersPage.lua
M  UI/MainFrame.lua
```

No schema change. No behavior change beyond the polish surface — alpha14's underlying tri-state model is unchanged.

## v0.12.0-alpha16

Two bug fixes from in-game testing on alpha15: TSM postCap inflating gold-pull estimates by orders of magnitude (#117 reopen), and the Cogworks library taint blocking right-click on knowledge consumables (#156). Plus the `/fq debug gold` diagnostic gets per-task math so future "gold pull is wrong" reports become a one-command triage.

### Bank-ops gold-pull inflated by TSM postCap (closes #117 reopen)

Mort and Zong reported the addon trying to pull "wildly high" amounts from the warbank — Mort's worst case was 344.7k for a darkmoon deck and a recipe; a separate test hit 150k for two enchant scrolls and two recipes; Zong saw 1.5M+ on enchant-heavy queues. All three traces back to the same line in the posting-fee estimator.

`Tracker:CalculatePostingFees` looked up the player's TSM Auctioning op for each task and lifted `op.postCap` directly into the per-task quantity:

```lua
if op.postCap then
    local tsmQty = tonumber(op.postCap)
    if tsmQty and tsmQty > 0 then
        postQty = tsmQty   -- ← wrong: replaces the queue/default qty
    end
end
```

`postCap` is a *ceiling* on total posted quantity (TSM's "never have more than N posted across all listings"), not a per-task target. Players using `postCap=50000` for high-volume trade goods saw the deposit estimate explode by a factor of 50,000 — `vendor=5g × 50000 × 30% = 75,000g` per such item. Replaced with a clamp:

```lua
postQty = math.min(postQty, tsmQty)
```

Now the existing `postQty = max(queueItem.quantity, defaultSellQty)` baseline is kept and only narrowed by `postCap`, which matches `postCap`'s actual semantic. The fee estimate also drives the actual `AutoWithdrawGold` withdraw amount — not just the popup display — so this is a real-money fix not just a UX one. (Mort's `maxWithdrawGold` was unset, so his bogus pulls went through; the maintainer's repro had `maxWithdrawGold=1000g` which capped the bogus 85.2k withdraw target at 1k, masking how bad it would have been on a less-defensive setup.)

`TrackerBank.lua:260-272`.

### `/fq debug gold` per-task breakdown

The previous `/fq debug gold` printed only aggregates: total posting fees, total need, target balance. To see the per-task `vendor / qty / duration / mult` math (the actual signal needed to localise an inflated total) testers had to flip `/fq debug toggle`, open the bank, let the popup compute, and pull lines from the debug log — a multi-step round trip that gated triage of every "gold pull is wrong" report on getting the player to reproduce live.

`Tracker:CalculatePostingFees` and `Tracker:CalculatePurchaseCosts` already returned `details[]` as their third value; `/fq debug gold` was discarding both. The command now receives them and prints a `--- Per-task fee breakdown ---` block above the aggregate, mirroring the format `AutoWithdrawGold` writes to the debug log when the popup runs:

```
[POST] Refulgent Copper Ore: vendor=0g x65 @ 24h (30%) = 2g
[POST] Sienna Ink:           vendor=5g x138 @ 24h (30%) = 207g
```

This is the line that would have made the FQ-117 reopen a one-message diagnostic instead of a multi-day back-and-forth. `/fq debug gold` is now self-contained — no bank visit, no toggle dance, no log file required.

`UI/SlashCommands.lua:838` (the existing aggregate block, unwrapped to also render `postDetails` and `buyDetails`).

### Cogworks-1.0 bump to v0.13.2 (closes #156)

A reporter (and a maintainer repro on the same character class) hit `ADDON_ACTION_FORBIDDEN` on right-click of profession knowledge tomes — `Glimmer of Midnight Jewelcrafting Knowledge`, `Flicker of Midnight ...`, etc. Equipment, tradegoods, and other right-clickable items were unaffected. The error blamed `cogworks` calling protected `UseContainerItem` from non-secure context.

Upstream root cause (Cogworks COG-30, [d46a07e](https://github.com/gezmodean-wow/cogworks/commit/d46a07e)): a defensive `StaticPopupDialogs = StaticPopupDialogs or {}` line at the top of `Cogworks-1.0/Scaling.lua`'s profile-popup block tainted the global. Any protected Blizzard call that later consulted `StaticPopupDialogs` (notably `UseContainerItem` on consumables, which checks for a "use this?" StaticPopup confirmation) inherited the taint. Items with no confirmation popup didn't traverse that path — explaining the asymmetry.

Cogworks dropped the global rebind; the per-key assignments below it (`StaticPopupDialogs["COGWORKS_NEW_PROFILE"] = …`) stay — that's the supported pattern. Bumped Cogworks library MINOR 18 → 19, `lib.version` 0.13.1 → 0.13.2.

FlipQueue picks up the fix via the `.pkgmeta` external pin bumped from `tag: v0.13.1` to `tag: v0.13.2`. The packager fetches the upstream library at build time, so no `Libs/Cogworks-1.0/` is committed to the FlipQueue repo. Two files differ between the pinned tags: `Cogworks-1.0.lua` (version bumps) and `Scaling.lua` (the rebind removal + comment).

### Files

```
M  .pkgmeta
M  CHANGELOG.md
M  RELEASES.md
M  TrackerBank.lua
M  UI/SlashCommands.lua
```

No schema change. No FQ-side behavior change beyond the postCap clamp + diagnostic improvement — Cogworks change is library-internal taint surface only.

## v0.12.0-alpha14

Architectural rebuild of the manage / automate model (#155). Closes the recurring class of bugs that #148 partially fixed (FQ-110 toeknee silent-skip, the alpha13 player-debug "Execute does nothing when triggers are off"), drops the bool/trigger conflation entirely, and adds a third action class for reagents that was previously folded into extras via a separate `depositIncludeReagents` bool.

### The new model

```
manageItems  (per-char tri-state override of global, existing — unchanged)
    │
    ├── todoMode      [auto / manual / disabled]   ← pull + deposit-to-do paired
    ├── extrasMode    [auto / manual / disabled]
    └── reagentsMode  [auto / manual / disabled]   ← split out from extras

manageGold   (same shape)
    │
    ├── goldWithdrawMode  [auto / manual / disabled]
    └── goldDepositMode   [auto / manual / disabled]
```

Action-mode semantics:

| Mode      | Drawer button | Popup section | Auto-fires on bank open |
|-----------|---------------|---------------|-------------------------|
| `auto`    | shown, works  | shown         | ✓                       |
| `manual`  | shown, works  | shown         | ✗                       |
| `disabled`| hidden        | hidden        | ✗                       |

Master `manageItems = false` forces all three sub-modes to behave as `disabled` regardless of stored value.

### Pause-vs-master split

`ns._automationPaused` no longer collapses `Tracker:InScope` to false. Pause is now a runtime override that forces every action's effective mode `auto → manual` without changing stored values; drawer buttons stay visible, popup sections still appear, manual Execute still works. The previous behavior (Pause hides every drawer item / gold button) was the un-numbered "Pause Automation disables manual access" bug.

### Schema #11 migration

`Migration.lua:RunMigrations` derives the new mode strings from the legacy bool flags so existing installs preserve their behavior:

| Old bool                                    | New mode key            | Mapping policy                                         |
|---------------------------------------------|-------------------------|--------------------------------------------------------|
| `autoPullBank` ∨ `autoDepositWarbank`       | `todoMode`              | either true → `"auto"`; both false → `"manual"`        |
| `autoDepositAll`                            | `extrasMode`            | true → `"auto"`; false → `"manual"`                    |
| `depositIncludeReagents`, `autoDepositAll`  | `reagentsMode`          | reagents=false → `"disabled"`; reagents=true ∧ autoAll=true → `"auto"`; reagents=true ∧ autoAll=false → `"manual"` |
| `autoWithdrawGold`                          | `goldWithdrawMode`      | true → `"auto"`; false → `"manual"`                    |
| `autoDepositGold`                           | `goldDepositMode`       | true → `"auto"`; false → `"manual"`                    |

Per-char overrides migrate the same way. Old keys are dropped post-derive so legacy code reads return nil rather than stale conflicting state. One chat line on first post-upgrade load explaining where to find the new controls.

### Code changes

- **`Tracker.lua`** — new `Tracker:GetActionMode(charKey, actionClass)` resolves master + per-char + global + pause-override into a single tri-state. `Tracker:InScope` reverted to master-only (no pause check). Planner gates (`BuildPullOps` / `BuildDepositOps` / `BuildExtraDepositOps` / new `BuildReagentDepositOps`) gate on `GetActionMode != "disabled"` instead of trigger bools. `WalkBagsInScope` now takes opKind = "extras" or "reagents" with proper Tradegoods filtering on each side. `ShowBankOpsPopup` payload includes per-section auto flags computed from action modes; reagents section added to the popup. The "FQ-132 suppress-after-pull-failures" guard now also clears reagent ops.
- **`TrackerBank.lua`** — executor trigger-gate drops. `AutoPullFromBank` / `AutoDepositToWarbank` / `AutoDepositExtraItems` / `AutoWithdrawGold` / `AutoDepositGold` all gate on `GetActionMode != "disabled"` only. Manual paths (popup Execute, drawer button) work without the save-restore bool-toggle hacks. New `Tracker:AutoDepositReagents` mirrors `AutoDepositExtraItems` for the reagents action class; same warbank-free-slot interrupt + scan refresh shape.
- **`UI/BankPopup.lua`** — new "Deposit reagents (N)" section. "Deposit to warbank" header renamed to "Deposit tasks" (matches the new "Tasks" terminology). Manual-Execute button label "Execute All (N)" — primary path runs everything; per-section Execute buttons deferred to a polish follow-up.
- **`UI/ContextDrawer.lua`** — drawer button visibility now keyed off `GetActionMode != "disabled"` per action class instead of master-only `InScope`. New `bankButtons.reagents` ("Deposit Reagents") drawer button next to "Deposit Extras"; row-1 layout grew from 4 to 5 columns. "Pull Items" → "Pull Tasks" / "Deposit Items" → "Deposit Tasks" rename. The DoPullGold / DoDepositGold save-restore-toggle hacks against the autoWithdrawGold / autoDepositGold gates removed (executor no longer needs the override). New `DoReagents` handler for the new button.
- **`UI/SettingsFrame.lua`** — new `CreateSettingsTriMode(parent, y, title, desc, key)` widget renders a 3-button segmented control (Auto / Manual / Off) for mode keys. Replaces the bool checkboxes for `goldWithdrawMode`, `goldDepositMode`, `reagentsMode`. The dim-when-master-off ApplyRowState wiring updates to use `:SetAlpha` directly on the tri-mode rows.
- **`UI/CharactersPage.lua`** — `FormatModeColumn` renders Auto / Manual / Off badges in the table. Per-char config drilldown's 5 action-mode rows now use a new `SetupModeBtn` 4-state cycler (nil / auto / manual / disabled) — Tasks / Extras / Reagents / Withdraw Gold / Deposit Gold. The Character Defaults bar's sub-checkboxes track `mode == "auto"` (auto ↔ manual toggle); reaching the disabled state from this bar isn't supported — players use the per-char drilldown.
- **`UI/SetupWizard.lua`** — RECOMMENDED defaults now use mode strings (`todoMode = "auto"`, etc.). New `BuildTriMode` setting type renders as a checkbox during setup (checked = auto, unchecked = manual); disabled is reachable post-install.
- **`UI/SlashCommands.lua`** — `/fq autopull` / `/fq gold` toggle the mode keys auto ↔ manual instead of the dropped bool keys. `/fq debug perf` and `/fq debug gold` print the new mode field names.
- **`UI/MainFrame.lua`** — Pull Bank action button drops the save-restore-`autoPullBank` hack now that AutoPullFromBank no longer gates on the trigger.
- **`DB.lua`** — defaults updated for the new mode keys; `depositIncludeReagents` / `autoWithdrawGold` / `autoDepositGold` constructor blocks removed (replaced by per-mode keys); `bankPopupCollapsed.reagents` backfill for installs predating the new section.
- **`Migration.lua`** — schema #11 migration as described above.

### Closes

- **FQ-110** — executor gate alignment closes the toeknee deposit-extras silent-skip and the alpha13 player-debug "Execute does nothing when triggers are off" symptom.
- **FQ-129** — settings architecture for gold management parity collapses into this rebuild's gold action classes.
- The un-numbered "Pause Automation hides drawer buttons" bug from the same player-debug session.
- **#155** is the implementation reference for this work.

### Files

```
M  CHANGELOG.md
M  DB.lua
M  Migration.lua
M  RELEASES.md
M  Tracker.lua
M  TrackerBank.lua
M  UI/BankPopup.lua
M  UI/CharactersPage.lua
M  UI/ContextDrawer.lua
M  UI/MainFrame.lua
M  UI/SettingsFrame.lua
M  UI/SetupWizard.lua
M  UI/SlashCommands.lua
```

### Known follow-ups (deferred to alpha15+)

- Per-section Execute buttons on the bank popup (each section gets its own Execute control beside the section header). The architectural wiring is in place — `Tracker:ShowBankOpsPopup` builds the per-section ops cleanly — the UI just needs the buttons added.
- True 4-state widget on the Characters page Defaults bar so the disabled state is reachable from there too (today the per-char drilldown is the only way to hit "disabled").
- Mixed-mode auto-fire in the popup (auto sections fire automatically on bank open, manual sections wait for click). Today the popup auto-fires only when ALL sections are auto.

## v0.12.0-alpha13

Republish of alpha12. The alpha12 tag (`ad5553f`) was correct in code but never reached CurseForge / Wago — the cogworks reusable verify-package workflow that gates our `release` job choked on Windows-style backslashes in `flipqueue.toc` path lines (`Libs\LibStub\LibStub.lua` etc.) when running on the Linux runner. WoW accepts both separators in TOC paths on every platform, so this never affected in-game testing — it's purely a CI script gap. Alpha13 ships the same content as alpha12 plus a `flipqueue.toc` forward-slash conversion that side-steps the gap defensively even now that cogworks-side `COG-29` (`d305d02 fix(COG-29): normalize backslash separators in TOC/XML path checks`) has landed on cogworks main and the `@main`-pinned verify workflow auto-picks it up.

### `flipqueue.toc` separator hygiene

All `Libs\X\X.lua`, `UI\X.lua`, and `IconTexture` `Interface\AddOns\…` references converted to forward slashes. Pure mechanical change — verified via `diff <(git show HEAD:flipqueue.toc | tr '\\' '/') flipqueue.toc`, no content or load-order drift. WoW's TOC parser handles both, so no behavior change in-game.

### Content carried forward from alpha12

(See alpha12 section below for the full breakdown — that tag's content is what alpha13 actually ships.)

- **#150 / COG-26** — Cogworks v0.13.1 bump (preventive game-menu-taint hotfix; closes the niduin pet-battle vector that alpha11's BankQueue gates couldn't reach).
- **#131** — Import-pipeline chunking finish (FP comma CSV / FP semicolon / tab-delimited chunked variants, plus `FPWebsiteScan` stage 1 chunking; closes zpectre's 4509-deal CSV freeze).
- Audit-only: `TodoList:GenerateTodoList` synchronous freeze on multi-thousand-deal auto-generate (tracked at #151 for v0.13.x).

### Files

- `flipqueue.toc` — `\` → `/` everywhere.
- `CHANGELOG.md` — alpha13 entry.

No other code changes from alpha12. The alpha12 tag remains on origin as a historical reference but has no published artifact.

## v0.12.0-alpha12

Twelfth alpha of v0.12. Two encapsulated changes share this release window: the **#150 / COG-26 Cogworks bump** (preventive game-menu-taint hotfix that also covers the niduin pet-battle vector that alpha11's own BankQueue gates couldn't reach), and the **#131 import-pipeline chunking finish** that closes zpectre's 4509-deal CSV freeze.

### #150 — Cogworks v0.13.1 bump (preventive, COG-26)

Niduin's 2026-05-03 fresh `v0.12.0-alpha11` log on #144 reproduced the pet-battle bag-click error with FlipQueue idle (only background Syndicator refreshes — no `BankQueue` activity in the visible 5-minute window). Conclusion: alpha11's `IsLockdownActive` gates closed the FlipQueue-originated taint path, but a separate vector remained — Cogworks v0.13.0's `ThemedMainFrame` / `Drawer` primitives installed an `OnKeyDown` handler that called `SetPropagateKeyboardInput(false)` on ESCAPE, tainting Blizzard's secure `ToggleGameMenu` path. Symptom: `ADDON_ACTION_FORBIDDEN AddOn 'cogworks' tried to call the protected function 'ClearTarget'`, plus silent breakage of game menu / logout / quit until `/reload`.

Upstream fix shipped as Cogworks v0.13.1 — drops the OnKeyDown handler in favor of `UISpecialFrames` registration, which Blizzard's secure code handles as a first-class consumer. Tracked at `gezmodean-wow/cogworks#26`.

`.pkgmeta` external bumped from `tag: v0.13.0` → `tag: v0.13.1`. Local `Libs/Cogworks-1.0/` synced from cogworks HEAD (which equals the v0.13.1 tag) so source installs (`vdev`) pick up the fix without waiting on a rebuild. New library files: `Debug.lua`, `Drawer.lua`, `Scaling.lua`, `SegmentedControl.lua`, `Slash.lua`, `ThemedMainFrame.lua`, `Toast.lua` — XML manifest at `Libs/Cogworks-1.0/Cogworks-1.0.xml` updated to reference all of them.

FlipQueue is not yet calling `cw:CreateThemedMainFrame` / `cw:CreateDrawer` (its own `UI/MainFrame.lua` still hand-rolls chrome), so the bump is preventive in the strict sense — but every install ships the buggy primitives via the bundled library, and a sibling cog (Tally) shipping v0.13.1 first would supersede the broken methods at LibStub load time only if it loaded first. Bundling v0.13.1 directly removes that ordering dependency.

### #131 — Import-pipeline chunking for all parse formats

zpectre's 2026-05-01 retest with a 4509-deal FlippingPal CSV froze the client past the watchdog window. Root cause: `Import:ParseChunked` (the async parse entry point used by `OnTextChanged` for inputs over 50KB at `UI/ImportPage.lua:177`) only routed FP-website pastes to a chunked variant. Every other format — FP comma CSV, FP-extractor semicolon CSV, tab-delimited — fell through to synchronous `Import:Parse`. zpectre's CSV path hit `ParseFPCommaCSV`'s synchronous loop over 4509 rows × `ParseCSVLine` (per-character regex) × `MakeItemKey` × `ParseGoldValue`. Single-frame execution → freeze.

#### Parse-stage chunking

Three new format-specific chunked variants in `Import.lua`, all yielding via `C_Timer.After(0)` between batches of `Import.CHUNK_SIZE` (100) rows:

- **`Import:ParseFPCommaCSVChunked`** — FP "Download CSV" route. Refactored `ParseFPCommaCSV` to use new file-locals `BuildFPCommaColMap` (header → column index map) and `ProcessFPCommaCSVRow` (per-line parse). Both sync and chunked variants share the row processor. Header / colMap parsing runs sync (cheap, O(1)).
- **`Import:ParseFPFormatChunked`** — FP-extractor semicolon CSV route. Refactored `ParseFPFormat` around new file-local `ProcessFPSemicolonRow`. The extractor format has no header to pre-parse, so the chunked version splits text into lines synchronously then loops in chunks.
- **`Import:ParseTabFormatChunked`** — Excel / table export route. Refactored `ParseTabFormat` around new file-locals `BuildTabColMap` and `ProcessTabRow`.

`Import:ParseChunked` dispatcher updated to mirror `Parse`'s full format-detection chain — PBS check, FP-website check, Auctionator-text check, FP-comma-CSV check, Auctionator-inline check, FP-semicolon check, tab-delimited check, generic-comma-CSV-with-known-headers check, plain-name fallback. Each check routes either to a chunked variant (yields per chunk) or, for naturally-bounded formats (PBS, Auctionator text/inline, plain names), to the sync parser wrapped in a uniform `CompleteSync(items)` helper that still fires `onProgress(total, total)` + `onComplete(items)` so the UI gets a consistent progress contract.

#### FPWebsiteScan stage 1 chunking (defense-in-depth)

The FP-website chunked path was already fixing the per-block `ProcessFPWebsiteBlock` loop (stage 3), but stage 1 of the scan — `FPWebsiteScan`'s line-classification loop — ran sync before chunking started. For a 45k-line / 4500-item full-region paste, ~6 regex matches per line × 45k lines = ~270k regex calls in one frame: tens to hundreds of ms of pre-roll before the first progress tick fires.

Refactored `FPWebsiteScan` into:

- File-local `FPWebsiteFindBlocks(allLines, allTypes)` — stages 2 + 4 (block finding + header-word filter), pure-Lua O(n) cheap loops, no regex. Stays sync.
- File-local `FPWebsiteScanChunked(text, onComplete)` — stage 1a (gmatch line split, sync — C-implemented and fast) + stage 1b (per-line classify in chunks of `SCAN_CHUNK_SIZE = 500`, yielding via `C_Timer.After(0)`), then chains into `FPWebsiteFindBlocks` sync at the end.
- `Import:ParseFPWebsiteChunked` updated to call `FPWebsiteScanChunked` first, then chunk per-block stage 3 inside the scan's `onComplete` callback.

Net: FP-website chunked parse now yields across both regex-heavy stages. Sync `Import:ParseFPWebsite` continues to use the sync `FPWebsiteScan` path for small inputs (`Parse` direct entry).

#### Audit: `TodoList:GenerateTodoList` (deferred)

`TodoGenerator.lua:729` `GenerateTodoList` runs synchronously after auto-import when "Auto-generate To-Do" is checked. Audit findings on a 4500-deal input:

- Pre-loop: `BuildItemPool()` iterates inventory; `CountInventoryForDeal` per-deal pre-compute when `lowInventory` / `highInventory` allocation key is in play.
- Main loop (~478 lines, runs N times for N deals): `FindPoolMatch(pool, deal, poolRemaining)` is O(pool); `FindBestAssignment` iterates characters; 2–3 separate `for charKey, charData in pairs(ns.db.characters)` lookups per deal in cross-realm branches; per-deal TSM API calls (`GetItemAuctioningOp`, `IsBelowThreshold`).

For 4500 deals × ~500 pool × ~15 chars × multiple per-deal lookups + TSM internals, estimated tens of seconds of synchronous CPU work. **Not in zpectre's reproducer's path** (he hits the parse-side freeze first; auto-generate is opt-in), so deferred to follow-up #151 — slated for v0.13.x scope alongside the cogworks primitives migration umbrella (#143).

### Files

- `.pkgmeta` — Cogworks external `tag: v0.12.0` → `tag: v0.13.1`.
- `Libs/Cogworks-1.0/*` — synced from cogworks v0.13.1 (MINOR 18). New files: `Debug.lua`, `Drawer.lua`, `Scaling.lua`, `SegmentedControl.lua`, `Slash.lua`, `ThemedMainFrame.lua`, `Toast.lua`. Updated: `Cogworks-1.0.lua`, `Cogworks-1.0.xml`, plus minor refreshes to `API.lua`, `Forms.lua`, `MiniView.lua`, `ReorderableList.lua`, `Tree.lua`.
- `Import.lua` — `ParseFPCommaCSVChunked`, `ParseFPFormatChunked`, `ParseTabFormatChunked` added. `FPWebsiteScanChunked` + `FPWebsiteFindBlocks` added (split out from `FPWebsiteScan`). `ParseFPCommaCSV`, `ParseFPFormat`, `ParseTabFormat` refactored around new row helpers (`ProcessFPCommaCSVRow`, `ProcessFPSemicolonRow`, `ProcessTabRow`). `Import:ParseChunked` dispatcher rewritten to mirror full `Parse` format detection.
- `CHANGELOG.md` / `RELEASES.md` — alpha12 entries.

No schema migration. No save-data shape change.

## v0.12.0-alpha11

Eleventh alpha of v0.12. Three encapsulated features bundled into one alpha — they share a release window. The big one is **#148** (settings architecture rebuild with the scope-vs-trigger split), which closes FQ-110's toeknee branch as a side effect by unifying the planner and executor on a single `Tracker:InScope` predicate. **#147** adds combat / pet-battle lockdown gates to BankQueue to address niduin's #144 taint report. **#146** ships the About page + version-surfacing pass for tester triage.

### #146 — About page + version surfacing

New `UI/AboutPage.lua` standalone sidebar tab (between Settings and Tutorial) with banner, version (large, prominent), Cogworks-1.0 MINOR + WoW build sub-line, credits, four selectable URL boxes (GitHub / Discord / CurseForge / Wago), and a "Copy diagnostics" button that pipes through the existing `UI:ShowExportPopup`. Replaces the old in-settings credits/version block (`UI/SettingsFrame.lua:1709-1764` removed).

`/fq version` slash command added — chat-prints `FlipQueue v0.12.0-alpha11 (Cogworks-1.0 MINOR <N>)`. Every `/fq debug *` output dump now prefixes with `=== FlipQueue v… — <command> ===` via the new `DumpHeader` helper at the top of `UI/SlashCommands.lua`. SV backups (`_debugLogSearch`, `_debugPerf`, etc.) capture the version line in their first row. The DebugConsole window's title bar reads `FlipQueue Debug Console — vX`, and its **Copy debug log** button now prefixes the export with version + timestamp so bug-report pastes self-identify.

`Core.lua:7-15` strips a leading `v` from the toc-substituted version (some packager toolchains include it from the git tag). Display code can now always prepend `v` cleanly without producing `vv0.12.0-alpha10`. Source installs (where `@project-version@` substitution didn't run) show `vdev` and the About page surfaces a yellow warning.

### #147 — Pet-battle / combat lockdown gates in BankQueue

Niduin reported (#144) `[ADDON_ACTION_FORBIDDEN] AddOn 'flipqueue' tried to call protected function 'UNKNOWN()'` chained through `ContainerFrameItemButton_OnClick` → `UseContainerItem` after a pet battle. Root cause: `pcall(C_Container.UseContainerItem, srcBag, srcSlot)` at `BankQueue.lua:499` runs in non-secure timer continuation context. `UseContainerItem` is a protected function — calls from non-secure code taint downstream state even when wrapped in `pcall`. Pet battles raise UI lockdown sensitivity, so the latent issue surfaced on the first hardware-event bag click after battle exit.

New `IsLockdownActive()` helper (`InCombatLockdown` + `C_PetBattles.IsInBattle`), a deferred-call queue, and an event listener frame for `PLAYER_REGEN_ENABLED` + `PET_BATTLE_CLOSE`. Drains on clear with a chat banner. Two gates installed:

- **ProcessSync entry-gate** — defers the entire call when locked, re-fires from the head once both lockdowns clear.
- **IssueOne mid-flight gate** — aborts ops if lockdown begins during execution; the existing retry mechanism handles re-issue when lockdown clears within the retry window.

Path (a) chosen — NOT a `SecureActionButtonTemplate` migration (would require a hardware-event click per move and break the auto-bank-open chain). Cursor hardening (`pcall(ClearCursor)` immediately before `UseContainerItem`) was already at `BankQueue.lua:498` and stays.

### #148 — Settings architecture rebuild: Manage Items / Manage Gold masters with scope/trigger split

The recurring class of bugs FQ-117 / FQ-110 / FQ-110-toeknee all stem from a single architectural seam: the per-action `auto*` flags were asked to mean both "is FlipQueue allowed to manage X for this character?" (scope) and "should it auto-fire on bank open?" (trigger). The two axes are independent — players want master scope ON with selective auto-fire — but the legacy model conflated them, producing the recurring "FlipQueue did something I didn't expect" reports.

#### Two masters

```
manageItems  — Authority for FQ to move items between bag and warbank/bank
manageGold   — Authority for FQ to move gold between bag and warbank
```

Per-character override on the Characters page tri-state. Per-action triggers (`autoPullBank`, `autoDepositWarbank`, `autoDepositAll`, `autoWithdrawGold`, `autoDepositGold`) become independent toggles under their parent master.

#### Combination matrix

| Master | Trigger | Behavior |
|---|---|---|
| OFF | n/a | Action does not exist. Section hidden from popup. Drawer button hidden. |
| ON | OFF | Action available — appears in popup, requires manual Execute. Drawer button works. |
| ON | ON | Action auto-executes on bank open. Drawer button still available. |

#### Architectural consolidation

- **`Tracker:InScope(charKey, kind)`** — single predicate, single source of truth. Both planners and executors funnel through it. Cannot disagree.
- **`Tracker:WalkBagsInScope(opKind, cb)`** — single bag-walk helper. Both `BuildExtraDepositOps` (planner) and `AutoDepositExtraItems` (executor) walk the same bag set under the same reagent / soulbound rules. The previous mismatch (`ALL_PLAYER_BAGS = {0,1,2,3,4,5}` vs `INVENTORY_BAGS = {0,1,2,3,4}`) is structurally impossible — closes FQ-110 toeknee root cause.
- **Per-section auto-fire** — `Tracker:ShowBankOpsPopup` computes `itemsAuto` and `goldAuto` separately, passes them in the popup payload alongside combined `isAuto`. (Separate per-section Execute buttons deferred to alpha12 polish.)

#### Migration #10

```lua
manageItems = (autoPullBank or autoDepositWarbank or autoDepositAll) and true or false
manageGold  = (autoWithdrawGold or autoDepositGold) and true or false
```

Existing per-action flags preserve their values — they become the trigger toggles under their master. One chat line on first post-upgrade load: `[FlipQueue] Settings layout updated — see /fq settings or /fq about for details — your existing behavior is unchanged.`

#### Settings page restructure

Old "FlipQueue manages…" section + "Bank & Warbank" section removed. Replaced with:

- **General** (existing) — gains the relocated "Show Tutorial Again" + "Run Setup Wizard" buttons.
- **Item Management** (new) — Manage my items master at top → Move reagents → Deposit to bank when warbank is full → Combine partial stacks → Items moved per batch.
- **Gold Management** (new) — Manage my gold master at top → Warband Miser banner (when applicable) → Withdraw gold from warbank → Maximum gold to withdraw → Deposit extra gold → Default gold per character.

`sectionOrder` updated to `{ "automation", "items", "gold", "auctionhouse", "notifications", "miniview", "data", "deletedchars", "multiaccount" }`. New `items` and `gold` sections default to expanded.

When a master is OFF, every row in its section dims to 0.4 alpha and becomes non-interactive. Master toggles trigger immediate refresh of the drawer, characters page (when visible), and settings page.

#### Characters page Global Defaults bar rebuild

Renamed "Global Defaults:" → "Character Defaults:" so it isn't conflated with global settings page. Layout:

```
Character Defaults: [☑ Items | Pull Deposit Dep.All]  [☑ Gold | Withdraw Deposit]  …  Show Hidden Show Deleted
```

Items group sits behind a soft-blue backdrop with a light-blue accent line. Gold group sits behind a soft-amber backdrop with a brass accent line. Vertical light-grey separator between the two groups. When a master is OFF, sub-checkboxes hide and a centered `(disabled)` label appears in the colored space.

Per-character config panel (per-character row click-through) gets two new tri-state rows above the existing per-action overrides — Items master + Gold master — with the existing five rows (Pull / Deposit / Dep. All / Withdraw Gold / Deposit Gold) nested beneath.

#### Drawer button visibility

Item buttons (Pull / Deposit / Pull Saleable / Deposit Extras) hide when `manageItems` is OFF. Gold buttons (Withdraw / Deposit gold) hide when `manageGold` is OFF. Hide, not disable — keeps the drawer surface clean for players who turned a master off intentionally.

### Bonus polish from in-game testing

- `vv0.12.0` doubled-v fix in version display: `Core.lua` strips any leading `v` so all `"v" .. ns.VERSION` display sites produce a single `v` prefix.
- DebugConsole title bar shows version (`FlipQueue Debug Console — vX`).
- DebugConsole's "Copy debug log" export prefixes with version + capture timestamp.
- The settings sectionOrder bug (`manage` not in `sectionOrder` list) that caused the masters block to overlay "General" — fixed by adding the new section keys to the order.

### Files

- New: `UI/AboutPage.lua` (~280 LOC).
- Touched: `Core.lua`, `DB.lua`, `Migration.lua`, `Scanner.lua`, `Tracker.lua`, `TrackerBank.lua`, `BankQueue.lua`, `UI/CharactersPage.lua`, `UI/ContextDrawer.lua`, `UI/DebugConsole.lua`, `UI/MainFrame.lua`, `UI/SettingsFrame.lua`, `UI/SlashCommands.lua`, `flipqueue.toc`.
- Schema bumped to v10 (silent migration).

### Issues opened during the alpha11 cycle

- #145 — bundle item-reference cache to bootstrap name→itemID resolution (greenlit for v0.13.0).
- #149 — per-character custom gold balance overrides in character settings (slated for v0.13.x alongside FQ-129 Phase 5/6).

## v0.12.0-alpha10

Tenth alpha of v0.12. Two correctness fixes surfaced from player triage on alpha9: the bank popup planner was queueing "Deposit Extras" ops even when the player had that setting turned off (FQ-110 root cause for Zong's repeat reports), and the Transform page's AAA JSON output was silently dropping items whose names hadn't resolved to IDs (the never-fully-closed FQ-109 partial-output symptom, now filed as FQ-141).

### FQ-110 extras planner gated against `autoDepositAll`

`Tracker:ShowBankOpsPopup` was unconditionally calling `BuildExtraDepositOps` regardless of the per-character `autoDepositAll` setting. The executor's `AutoDepositExtraItems` correctly skipped when the setting was off, but the planned extras still flowed into the popup's `totalOps` — so `ShowCompletionSummary`'s tally-drift detector saw `completed << total` and force-filled the bar to "complete" without the player ever knowing the planned ops never ran.

Zong's 2026-05-02 log gave the clean reproducer:

```
Bank popup: 1 pulls, 1 deposits, 7 extras, withdraw=0 deposit=0
... 1 pull executes, 1 deposit executes ...
ShowCompletionSummary: tally drift completed=2 failed=0 total=9 — forcing bar full
```

He had `autoDepositAll` explicitly off; the 7 extras were planner ghosts.

Fix mirrors the FQ-117 alpha3 pattern (`autoWithdrawGold` / `autoDepositGold` gating on the gold ops) — when `autoDepositAll` is off, `extraOps` becomes `{}` at planner time and never enters `totalOps`. The same drift could affect pulls / deposits if `autoPullBank` / `autoDepositWarbank` disagree with planner output, but no current report shows that mode — leaving those gates for if/when reproducers surface (toeknee's older `completed=0 failed=1 total=2` shape may be that case).

The manual "Deposit Extras" button on the bank tool drawer is a separate code path that calls `BuildExtraDepositOps` directly and is unaffected by this gate.

### FQ-141 AAA dropped-item count surfaced

`Transformer:OutputAAAJSON` resolves each item's numeric ID via `resolveItemID`; items where neither `item.itemID` is numeric nor `item.itemKey` starts with a numeric token were silently skipped from the output map. The AAA output area showed "Items (N)" with no indication that more items were lost — the original FQ-109 "only transforms some of the items" report from 2026-04-26 was hitting exactly this. The alpha5 metadata-preservation fix (`618daea`) routed Auctionator imports through `Import:ParsePBS` so per-item metadata survived, but the drop in `OutputAAAJSON` itself was never surfaced.

Adds `droppedItems` / `droppedPets` counters to `OutputAAAJSON`'s return tuple. `DoTransform` renders "X dropped" in red next to the item / pet count labels when non-zero. When drops exist AND the existing Deep Search button is currently visible (TSM realm data or Auctionator DB present), the item label appends "click Deep Search to resolve" so the player can connect the AAA drop count to the existing remediation.

The Deep Search button itself was already wired for paste-source unresolved items — it works the same for Auctionator sources. This fix is purely about visibility: surfacing what was previously silent and tying the drop count to the existing one-click fix.

Other callers of `OutputAAAJSON` (`PresetTSMToAAA`, `PresetInventoryToAAA`) ignore the new return values, so the signature change is backward-compatible.

## v0.12.0-alpha9

Ninth alpha of v0.12. Headline fix is the deeper FQ-131 chunked-parse rewrite — alpha8's prior chunking covered SAVE / PREVIEW but left the parse itself synchronous, and zpectre confirmed that 4509 FP-website items still froze the client. Plus a `/fq debug log` diagnostic for ledger-discrepancy triage and a Cogworks-1.0 library bump that pulls in the Phase A/B/C UI primitive set and Phase D suite-settings persistence.

### FQ-131 chunked parse for full-region FP-website pastes

Earlier work (`1524cee`) chunked the SAVE and PREVIEW stages of the FP-website import path. Stage 3 (per-block field extraction, the heaviest stage) was still O(N) synchronous and continued to freeze the client on full-region pastes. zpectre reported 4509 items still crashed alpha8.

Refactor (`cafb213`):
- Extract `FPWebsiteScan` (line classification + block finding) and `ProcessFPWebsiteBlock` (per-block field extraction) as internals shared by sync and chunked entry points.
- Add `Import:ParseFPWebsiteChunked` which yields between batches of `CHUNK_SIZE` blocks via `C_Timer.After(0)`. Stages 1-2 still run synchronously (cheap, ~22k regex iterations); stage 3 gets chunked.
- `Import:ParseChunked` top-level dispatcher detects FP-website format and routes to chunked, falls back to sync `Parse` for other formats.
- `ImportPage.OnTextChanged` switches to `ParseChunked` when input exceeds `PARSE_CHUNK_THRESHOLD = 50000` chars (~330 FP-website items). Status banner reads "Parsing N / M items..." and the progress bar ticks per chunk so the player has feedback during the multi-second parse window.

Smaller pastes keep the synchronous path so preview shows up instantly without a progress-bar flash.

### `/fq debug log <name|itemID>` for ledger-discrepancy triage

New diagnostic slash command (`0c87153`). Dumps every `ns.db.log` entry whose itemKey/itemID/name matches the search term, with full metadata: itemKey, charKey, targetRealm, auctionStatus + saleOutcome + endReason, postedAt + qty + price, soldAt + soldPrice, collectedAt, expiresAt, `_tsmReconciled` flags, isRecovered, failReason, postAttempts, totalFeesSpent.

Use case: Item Research shows N sales, the player believes N is wrong. Run `/fq debug log <name>` to dump the actual entries Item Research counted, then compare against memory / TSM accounting CSV to figure out whether the entries are real posts, reconcile phantoms, sync-replay duplicates, or recovered AH state. Output saved to `FlipQueueDB._debugLogSearch` as backup if the export popup is closed before copy.

### Cogworks-1.0 library bump v0.10.0 → v0.12.0

Two MINOR releases of the shared core library landed since FlipQueue last pinned its external. `.pkgmeta` external pin moves from `v0.10.0` to `v0.12.0`, and `flipqueue.toc` declares `## SavedVariables: CogworksSharedDB` per the v0.12.0 suite-settings persistence model. FlipQueue continues to own `FlipQueueDB`; Cogworks owns `CogworksSharedDB`.

What this pulls in (no FlipQueue-side consumption yet — these unblock future migrations):
- **Phase A/B/C UI primitive set** (cogworks v0.11.0): Forms, Sections, TabPanel, MiniView, Wizard, Tree, ReorderableList, plus per-module load guards so older vendored copies in sibling cogs no longer clobber newer methods.
- **Phase D suite-settings persistence** (cogworks v0.12.0): `CogworksSharedDB` shared SV with profile system, `lib:RegisterScalingFrame` for automatic position/size persistence (the FQ-139 unblock), `lib:CreateUIScalingSettingsBlock` drop-in scaling settings panel.

No behavior change visible from the bump alone. Migrations of FlipQueue's existing UI scaffolding onto these primitives will land in subsequent alphas.

## v0.12.0-alpha8

Eighth alpha of v0.12. The headliner is the FQ-138 fix — TSM's posting queue no longer occasionally skips items when FlipQueue is loaded. Plus a coordinated improvement to the FQ-137 cluster (smart defaults for the auto-scan setting), a relog-hitch fix, a loading banner on the Characters page, and the dual changelog / storefront restructure for a sustainable CurseForge / Wago workflow.

### TSM post-skip fixed (FQ-138)

TSM Post Scan was occasionally jumping over items in its queue when FlipQueue was loaded. Disabling FlipQueue made the skipping stop. Root cause: FlipQueue's post-result frame fired `RequestOwnedAuctionsRefresh` on every `AUCTION_HOUSE_AUCTION_CREATED` event — including TSM-initiated posts. The forced `QueryOwnedAuctions({})` 1 second later competed with TSM's expected event sequence, consuming a slot in Blizzard's AH server throttle and producing a delayed/duplicate `OWNED_AUCTIONS_UPDATED` that confused TSM's posting state machine into thinking the next item was already posted.

Fix: a new `_fqInitiatedAction` flag set right before our `PostItem` / `PostCommodity` calls, cleared by the matching server event. The post-result frame's listener only fires the requery for FlipQueue's own posts now. TSM-initiated posts pass through silently. A 3-second safety timer clears the flag if the post fails without firing either `AUCTION_HOUSE_AUCTION_CREATED` or `AUCTION_HOUSE_SHOW_ERROR`.

The Cancel path is unaffected — `RequestOwnedAuctionsRefresh` after `AuctionPost:CancelAuction` is FlipQueue-initiated by construction, and TSM's Cancel Scan calls `C_AuctionHouse.CancelAuction` directly without going through our flow.

### Auto-scan smart default + cache-aware skip (FQ-137 cluster, continued)

Three coordinated changes targeting the root cause of the FQ-137 reports — players running TSM, Auctionator, *and* FlipQueue all issuing `SendSearchQuery` calls in parallel against Blizzard's shared global rate limit, stacking delays into the minutes range.

- **Schema migration #9** — when TSM or Auctionator is loaded at the time of migration, force `ahAutoScanOnOpen = false`. One-shot, so players who explicitly re-enable later won't get reset on subsequent migrations. Surfaces a chat note explaining the change so the player isn't surprised that their setting flipped.
- **AuctionAutoScan AH_SHOW path** now passes `math.huge` as the freshness ceiling to `ScanQueue`. The auto-scan only queries items with NO cache entry — persisted scan-cache entries from prior sessions count as good-enough for the auto path, instead of re-querying everything older than `DEFAULT_FRESH_AGE_SEC = 1800`. TSM/Auctionator's passive scans naturally refresh stale entries when the player runs their own scans, and the manual Scan To-Do / Scan All buttons keep the original 30-min freshness behavior.
- **Settings tooltip** rewritten to flag the parallel-scan cost prominently in red — "Strongly recommended OFF if you also use TradeSkillMaster or Auctionator" — and explain that the passive listener still reads prices from other addons' scans.

Combined, these eliminate the cold-cache storm that hit Niduin on every relog: even with the setting on, persisted cache entries skip the `SendSearchQuery` queue, and new installs / fresh players with TSM see the setting default to off automatically.

### Relog hitch fix: yielded bulk-project + halved `C_Item.GetItemInfo` calls

A player with many alts pays a multi-second frame hitch on every character switch / `/reload` as `BulkProjectKnownAlts` walks every Syndicator-known character and projects each one's full inventory synchronously. Two changes:

1. **`BulkProjectKnownAlts` now drains its work list one alt per frame** via `C_Timer.After(0, ...)` instead of looping synchronously. Each alt's projection still walks bags/bank, calls `C_Item.GetItemInfo` per unique item, runs `EnrichDealsFromInventory`, and emits a Sync delta — but spreading the work across frames keeps the relog snappy. The full alt picture lands a fraction of a second later instead of in one giant hitch.

2. **`FoldContainerSlots` was calling `C_Item.GetItemInfo` twice per unique slot** (once for `bindType` at index 14, once for `name` at index 1). Combining into one call halves the API hit count during projection, compounding with #1 for relog cost.

The existing 30s `lastBulkProjectAt` debounce is preserved — a relog within 30s still skips the bulk pass since Syndicator's data hasn't changed.

### Characters page: loading banner during bulk-project

Surfaces async work the player would otherwise not see. With the yielded `BulkProjectKnownAlts` draining one alt per frame, the Characters page would show partial / stale alt inventory data with no indication anything was happening. Now an amber banner with a progress fill sits above the Global Defaults bar reading "Loading inventory data: X / Y characters" while the pass runs, and clears when it completes.

`Scanner` exposes status via `ns.Scanner._bulkProjectStatus` and a public `GetBulkProjectStatus()` accessor. After each alt projection, Scanner calls `UI:RefreshCharactersLoadingBanner()` so the banner ticks per-frame without rebuilding the whole table. When idle, the bar pins back to the container top so non-loading sessions look unchanged.

Establishes the precedent for surfacing async work elsewhere — same pattern will apply to the mini view eventually.

### Sustainable CurseForge / Wago workflow

Three structural changes for keeping project-page artifacts in sync without per-release manual labor:

1. **`RELEASES.md` — new player-facing changelog.** Plain language, no commit references or file paths. Replaces `CHANGELOG.md` as the `manual-changelog` source in `.pkgmeta`, so the project-page changelog tab stops getting engineering jargon bled into it.

2. **`CHANGELOG.md` stays as-is** — full alpha-by-alpha engineering record, internal terminology, file:line references. Used during development; not pushed to project pages.

3. **`docs/storefront/`** — versioned source of truth for project-page materials that have no API to push them: `description.md`, `short-description.md`, `screenshots/`, future `faq.md`. CurseForge has no description-update API ([CF-I-6366](https://curseforge-ideas.overwolf.com/ideas/CF-I-6366) in "Future consideration" since 2024-06), Wago similarly. Hand-pasted to dashboards on **public releases only** — alphas leave the project page on whatever the last public release described.

`CLAUDE.md` and the working memory get a `Release artifacts` block documenting the convention so future sessions know which file to update when.

## v0.12.0-alpha7

Seventh alpha of v0.12. Hardening pass after alpha6 — small fixes and a new diagnostic command for triaging player-reported slowness.

### Better diagnostics for "FlipQueue feels slow" reports

A new `/fq debug perf` slash command bundles everything we need to triage a perf complaint into one copy-pasteable text dump: per-addon CPU and memory (when WoW's script profiler is on), FlipQueue's internal scale numbers (character / inventory / log / to-do / scan-cache / inflight scan counts), the perf-relevant settings (`ahPostingEnabled`, `ahAutoScanOnOpen`, `autoScan`, `tsmEnabled`), the current runtime state (AH open, Syndicator ready, TSM API available, multi-account sync linked), and a list of which AH-adjacent addons are loaded.

To capture a CPU profile, the player runs `/console scriptProfile 1`, `/reload`, reproduces the slowness for ~30 seconds, then `/fq debug perf`. The resulting export tells us whether FlipQueue is actually the hot path or whether another addon is — without us having to guess. Output is also saved to `FlipQueueDB._debugPerf` as a backup if the popup is closed before copying.

### TradeSkillMaster stays optional, even mid-session

The auction-house posting price resolver had a defensive gap — the inner `EvalLevel` and `EvalCanonical` closures indexed `TSM_API.GetCustomPriceValue` *before* `pcall` wrapped the call, so if TSM unloaded mid-session the index would throw past pcall instead of getting caught. Hardened the closures to early-exit on a nil `TSM_API`. The intended invariant — TSM is `OptionalDeps`, never required at runtime — is now properly enforced.

### Install: dependency relations registered with CurseForge / Wago

A player reported installing FlipQueue and getting a "Missing Dependencies" error from the WoW client. The toc has always declared `## Dependencies: Syndicator`, which is what blocks the load — but we never told CurseForge to register Syndicator as a required dependency on the project page, so the CurseForge App didn't auto-install it alongside FlipQueue. Now declared in `.pkgmeta` (`required-dependencies: syndicator`, `optional-dependencies: auctionator`, `tradeskill-master`) so future uploads register those relations automatically. The CurseForge project page Relations were also set manually so existing alpha6 builds get auto-install retroactively.

### Interface version: current retail only

Dropped 12.0.1 from the supported Interface set; FlipQueue now targets 12.0.5 only. 12.0.1 was the initial War Within launch and is no longer relevant. Subsequent versions will keep the toc Interface line at the current retail patch.

## v0.12.0-alpha6

Sixth alpha of v0.12. The big fix is auction house performance when running alongside TSM. Plus a shopping-list ceiling fix for FlippingPal-imported buy tasks.

### AH scanning and posting: FlipQueue stays out of TSM's way

Players running FlipQueue with TSM reported AH scanning and posting were "very slow" — to the point that disabling FlipQueue alone made the slowness go away. The problem was that FlipQueue was doing its own work in parallel with TSM's: every time you opened the AH, FlipQueue ran its own price scan on top of TSM's, and every post or cancel triggered redundant rescans of your bags and to-do list. Two addons hammering the AH at the same time made both of them feel sluggish.

The fix is to step back. FlipQueue now does the minimum on AH open — just the things its own UI needs — and leaves TSM alone unless you specifically ask FlipQueue to scan. Posting and cancelling no longer kick off duplicate work in the background, and your inventory only gets re-broadcast to your other accounts when something actually changed.

If you liked the old behavior — FlipQueue auto-scanning the AH the moment you opened it — flip **Settings → Auction House → "Auto-scan inventory when the Auction House opens"** back on. It's *off by default* because it makes a real perf trade-off when running with TSM, but it's there for players who want it. With auto-scan off, the **Scan To-Do** and **Scan All** buttons in the AH drawer are your manual "give me fresh AH prices now" triggers — use them whenever you want a refresh.

The auction house also opens faster now — the per-character to-do refresh and TSM-rejection check happen a fraction of a second after the AH window comes up instead of blocking it.

### Shopping-list max price: inclusive of the gold value you typed

A buy task with a target price of 200g was generating an Auctionator search with `maxPrice` set to a strict ≤200g. That excluded any listing priced at 200g 0s 1c through 200g 99s 99c — exactly the listings you'd want to snipe at a 200g ceiling. The shopping-list export now treats the entered gold value as inclusive of "anything below the next whole gold," so a 200g target accepts up to 200g 99s 99c but won't bleed into 201g.

### New debug command

- **`/fq debug parsegold <string>`** (or no arg for a self-test) — trace how FlipQueue parses a gold string. Covers German/EU thousands separators (`1.500g`, `2.000g`), k/m abbreviations, color codes, and degenerate inputs. Useful for diagnosing locale-specific buy-task parse failures without needing an EU client.

## v0.12.0-alpha5

Fifth alpha of v0.12. One fix, narrow scope: the Transform page's "Auctionator" output produces a format Auctionator can actually import again, and Auctionator-imported lists round-trip correctly through TSM-info enrichment.

### Auctionator → Transformer → Auctionator now actually round-trips

Two long-standing bugs in the Auctionator-list path were biting the same workflow:

- **The "Auctionator" output format was a plain-text list** (`--- ListName\nName\nName`) that Auctionator could not import. The real wire format is `ListName^"Item1";;;;;;;;;;;;;qty^"Item2";;;;;;;;;;;;;qty` (14 semicolon-separated fields per item, `^` between items). Rewrote `OutputAuctionatorList` to emit the valid wire format, preserving the exact-match flag and quantity from imported metadata. For full constraint round-trip (ilvl filters, quality, tier), use the `PBS` output instead.

- **Auctionator-imported items were stripping per-item metadata** during the import step — the parser only captured the name and threw away quantity, exact-match, ilvl filters, and quality. The discarded data was a problem in two ways: (a) the round-trip lost everything except the name, and (b) the resulting `itemKey` was set to the item name as a string, so downstream TSM price lookups (which expect an itemID-prefixed key like `12345;...`) silently fell through, leaving items without TSM info even when TSM had data for them.

Now the import path routes the Auctionator search strings through `Import:ParsePBS`, which already knew how to parse all 14 fields. The full per-item metadata flows into the items' `_pbs` field, name resolution fills `itemKey` from the resolved itemID via the name→ID map (which includes TSM's persistent item DB), and TSM prices populate as expected.

## v0.12.0-alpha4

Fourth alpha of v0.12. Bank operations get a determinate countdown timer between moves, deposit progress finally ticks per move (previously stuck for ~1s per batch), large pulls no longer "lose" tail items to a verify race, and a cross-session safety net keeps auto-deposit from undoing a failed-pull retry. Plus a Cogworks minimap canary, opt-in profit-% abbreviation in DealFinder, locale-aware gold parsing for German FlippingPal, and a chunked importer that handles full-region pastes without freezing the client.

### Bank operations: countdown timer instead of cycling animation

The thin sub-bar under the main progress bar used to fill 0 → 100% over the wait, repeatedly cycling for fast pulls. It now shows a numeric countdown (`0.4s Verifying moves`) and disappears immediately when the wait resolves early — no more cycling for waits under 150 ms. For variable-duration waits (the inter-move bag-update wait), the countdown shows as a maximum (`≤ 0.1s Waiting for bag update`); for fixed waits (verify, retry, panel-settle, inter-batch), it shows the exact remaining time.

### Bank operations: deposit bar updates per move, not per batch

The deposit phase used to look frozen for ~1 second between batches, then jump 5 items at once when verify settled. Now each successful move ticks the bar individually, matching how the pull phase already worked. A heartbeat fires for the inter-batch delay too, so the gap between batches has visible "Next batch" feedback instead of dead air.

### Long pulls: tail-of-pull items no longer "vanish"

Pulling 80+ items at once could end with `1 pull(s) failed: <item>` reported even though the item actually moved — most often surfacing as a repeatable failure on a specific item near the end of the queue. The cause was a verify race: the last few items were issued, but Blizzard's bag cache hadn't caught up to their `BAG_UPDATE_DELAYED` events before our 0.4s verify deadline ran. The verify saw "didn't move" and queued a retry; on retry, the source slot was empty (proving the move did go through), but the addon's old code treated empty-on-retry as "vanished" — uncounted in either successes or failures, leaving a permanent tally drift.

Now empty-on-retry is recognized as a delayed success and counted accordingly. The completion summary lands at the right total without the "forcing bar full" workaround, and items at the tail of large pulls no longer falsely show as failed.

### Cross-session retry: auto-deposit suppressed after a partial pull failure

If a pull op fails (rare, usually Blizzard's rate limiter on very high-volume sessions), the to-do task stays pending and your next bank reopen retries it automatically. But the auto chain ALSO ran the deposit phase on reopen, which silently shoveled newly-pulled-but-not-yet-listed items back to the warbank before the player could intervene.

After a session ending with any pull failures, FlipQueue now suppresses auto-deposit on the next bank open and prints a yellow chat banner: `"N pull(s) failed last session — auto-deposit suppressed for this open so retries can finish first."` One-shot — clears on that reopen so subsequent visits behave normally.

### Per-character gold management overrides

The Characters page now has two new tri-state rows for gold management — **Withdraw Gold** and **Deposit Gold** — mirroring the existing item-flag toggles (Pull, Deposit, Deposit All). Each character can override the global gold settings independently, so you can let FlipQueue manage gold for the account but turn it off for a specific alt without touching the global flags. Defaults to "use global" — no behavior change for existing setups.

### DealFinder profit %: opt-in abbreviation for crazy-high values

For cheap items where DealFinder finds extreme deal multiples (`+12,500%`), the percentage was technically accurate but visually overwhelming. A new opt-in setting under DealFinder's config (`Abbreviate large profit %`) collapses 4-digit-plus values to `1.5k%`, `25k%`, `2.5M%` form. Off by default; flip it on if you sell deep-value items where the percentages routinely run into the thousands.

### Posted item logs: bonus IDs preserved

When an item with bonus IDs (most modern gear) was posted via the FlipQueue button, TSM, or the Blizzard UI, the log entry was storing the stripped base form (`itemID;;`) instead of the full variant key (`itemID;bonusIDs;modifiers`). This collapsed all variants of the same item into one log row — a Nullstrider's Boots ilvl 253 sale and an ilvl 44 base-form sale would share the same accounting. DealFinder lookups for posted items also missed per-variant pricing because they used the stripped form. Now the bag item's full key flows through to the log, preserving variant data going forward. (Existing entries aren't migrated; this is a going-forward fix.)

### Pet auto-scan: multiple pets in one bag now work

If you had two or more different battle pets in your bag queued to post (Cruncher + Lab Rat, etc.), the first one would scan and post correctly but every subsequent pet stayed in `scan pending` forever, even after re-running TSM's Post Scan. Three pet-specific gaps in the auto-scan path:

- The Blizzard search query was malformed for pets (it was always asking for species 0, not the actual species), so the server returned nothing
- The scan queue was de-duping on itemID — but every pet shares the same Pet Cage itemID, so only the first pet ever got queued
- The scan-cache fallback regex was digit-prefixed and never matched pet keys

All three fixed; multiple pets in one bag now scan and post like any other item.

### FlippingPal in German EU: gold parsing handles dot-thousands-separator

If you played on a German client and FlippingPal showed prices like `1.500g`, FlipQueue parsed them as `500g` — the regex only allowed comma as a thousands separator, not dot. So a 1,500g import would silently land in your buy-task list as a 500g target. Now both dot and comma are accepted as thousands separators on `g`-suffixed values, and as decimal markers on `k`/`m` abbreviations (`1.5k` and `1,5k` both correctly parse to 1500g). Auctionator shopping lists created from buy tasks will show the correct max price.

### Importer: full-region FP pastes no longer crash

Importing a very large FlippingPal dump (5,000+ items, e.g. a full-region paste covering every realm) would freeze the client long enough to crash. The synchronous parser was burning the entire UI thread without yielding. The importer now batches input over 500 items into 100-item chunks separated by frame-yields, with a status-line progress message during the run. Existing small-paste behavior is unchanged — the chunked path only kicks in for genuinely huge inputs. Can't be cancelled mid-stream from a UI button (use `/reload`).

### Cogworks gear-border minimap (canary)

The minimap button is now wrapped with the brass gear-border chrome shipped by the Cogworks suite library, replacing the default circular tracking border. First concrete validation of the Cogworks-as-hard-dep integration story for FlipQueue. Visual change only — click and drag behavior unchanged.

### New debug command

- **`/fq debug pulls`** (alias `/fq debug ops`) — toggle a per-op trace of bank-queue decisions during pulls and deposits. Off by default for performance. When on, every issue, skip, lock, recovery, and verify-fail decision logs a structured line to the debug ring buffer. Use to diagnose item-specific bank-op failures: re-run the failing flow with trace on, the decision branch that ate the move shows up in the log.

## v0.12.0-alpha3

Third alpha of v0.12. Bank operations popup feels alive during long pulls instead of looking frozen, DealFinder resolves real per-realm prices for ilvl variants instead of falling back to a single flat regional value, and the phantom "N expired auction(s) to collect — check mail!" login nag finally clears.

### Bank operations popup: move-by-move feedback

The progress bar used to sit at 0% during a 97-item Pull Saleable for the full 36 seconds, then jump straight to the final count when the move finished. Now it advances move-by-move as each item issues, so the bar reads "Pulling 32 / 97" while you're watching it and feels alive during the long pulls.

A new thin heartbeat sub-bar under the main progress bar fills 0 → 100 % over each timed wait, with a label telling you what FlipQueue is waiting for: `Waiting for bag update`, `Verifying moves`, `Retrying 4 failed move(s)`, `Switching bank panel`. The pauses are now legible — you can see they're intentional and how long they'll be.

When something does fail (rare, usually Blizzard's rate limiter), the completion summary lists each failed item by name in red instead of just saying "1 pull(s) failed" — you know exactly which items to chase down.

### Internal Bag Error: addon backs off automatically

When Blizzard's per-frame container rate limiter trips with `[15] Internal bag error` during a high-volume pull, FlipQueue now slows the inter-move delay to 500 ms (from 100 ms) for the rest of that bank visit. Resets to normal on bank close. Previously kept hammering the limiter at the same rate after the first failure, leaking 4-of-97 final-failed moves on long Pull Saleable runs; the adaptive backoff catches most of those before they fail.

### Phantom "expired auction(s) to collect" — fixed

If you got the orange login nag `N expired auction(s) to collect — check mail!` but had no mail, this is the fix. Three real causes were all collapsed into one symptom:

- **Mail UI never scanned an empty inbox.** When you opened a mailbox with nothing in it, the addon returned early without running its cleanup pass, so any expired entries in the log that should have been finalized stayed stuck. Now opening any mailbox — even an empty one — runs the cleanup and clears those orphans.
- **Pet auctions never matched.** Returned battle-pet auctions arrive as `[Pet Cage]` in mail, never as `[Lab Rat]` or whatever the species name was, so name-based matching missed every pet auction. Now matched by the species ID embedded in the mail item's hyperlink, which uniquely identifies the species regardless of the cage's display name.
- **Stale entries past the 30-day mail TTL** are auto-finalized at login. After 30 days the mail evaporates server-side anyway, so an entry stuck "awaiting mail collection" past that point is unrecoverable and shouldn't keep nagging.

If you have phantom entries you want to flush manually, `/fq debug expired` lists them and `/fq debug expired clear` finalizes them.

### TSM reconcile picks up expired and cancelled auctions

`/fq reconcile` previously only matched against TSM's sales records (`csvSales`). It now also reads `csvExpired` and `csvCancelled`, finalizing entries TSM saw end without depending on the mail-side path having run. Each match also fills in `postHistory` and `totalFeesSpent` for the attempt, so accounting reflects the real fee even when TSM was your only source of truth. Failure analytics in Item Research now break down by real cause (expired vs cancelled) instead of collapsing both into "expired."

### DealFinder: per-realm prices for ilvl variants

For gear with bonus IDs (most modern equipment), DealFinder used to show the same regional-average price for every realm — for example the same 43k for Greatlock Girdle on every realm, when the actual realm prices range from 19k to 198k. The cause: TSM stores variant gear under a level-form key (`i:260371::i253`) in its per-realm AuctionDB, but FlipQueue was looking up the bonus-form key TSM uses for general item identity. Bonus-form lookups missed every realm and fell through to the regional fallback.

DealFinder now derives the level-form key and looks up against it, so per-realm prices now reflect each realm's actual market for the variant ilvl. The realm-row tooltip's `Data Source` line shows whether you're seeing `Per-Realm TSM` (TSM has data for that ilvl on that realm) or `Regional Fallback` (TSM doesn't have that exact variant on that realm — rare).

### Tooltips show the right item

Hovering an item in Item Research, Inventory, Log, Generator, Todo, or DealFinder now resolves the tooltip to the actual ilvl variant — so an ilvl 253 ring with bonus IDs shows up as ilvl 253 instead of ilvl 44 (its base form). Two latent bugs were behind this: the WoW item string FlipQueue built was off by one positional field (bonus IDs landed in the wrong slot and the tooltip rendered base/garbage), and per-row metadata like realm/price footnotes was being silently dropped on item tooltips because the append code only ran for text-only tooltips. Both fixed; ilvl labels in Item Research are now correct.

### Bank gold operations: no false-failure reports

If you have `Auto deposit gold` disabled or are using Warband Miser to handle gold, the bank operations popup used to count the no-op as a failure — pop up `1 operation failed` even though nothing went wrong. Now the gold-op estimate respects both settings and the Warband Miser handoff, so the popup doesn't queue a phantom op for something it knows it won't run.

### New debug commands

- **`/fq debug expired`** / **`clear`** — list uncollected expired/cancelled log entries for the current character; the `clear` form finalizes them. Each row also reports whether TSM has a matching expired/cancelled record so you can identify which path orphaned the entry.
- **`/fq debug realms`** — show whether TSMRealms captured per-realm AuctionDB pricing data, with the per-realm update times. Use to diagnose "DealFinder shows the same price for every realm."
- **`/fq debug pricing <name|id|link>`** — trace per-realm AuctionDB lookup for one item. Shows the TSM string we built, the level form we'd use as fallback, and per-realm hit/miss with prices. Shift-click an item from your bag for the most accurate result.

## v0.12.0-alpha2

Second alpha of v0.12. Two fixes, two UX improvements — small but visible. Builds on alpha1.

### Gold withdrawal: stops getting stuck after the first withdrawal of a session

If you opened the bank, withdrew gold (say 8.4k to top up to your minimum), then went and posted auctions or otherwise spent the gold, the next time you opened the bank the addon would refuse to withdraw — silently, marked as "failed" in the operations summary. The cause: the addon was tracking session withdrawals to avoid double-withdrawing within one execution, but never reset the tracker between bank visits. So gold you'd already spent still counted toward "you already withdrew enough." Now the tracker resets every time the bank opens, so each visit is fresh accounting.

### Manual drawer buttons now show the bank operations popup

The four manual buttons in the drawer below the mini view — **Pull Items**, **Deposit Items**, **Deposit Extras**, **Pull Saleable** — used to bypass the bank operations popup and run silently the moment you clicked. They now show the same preview popup the auto chain shows: a list of what's about to move, with an Execute button. Click Execute to perform the moves. This makes the manual flow consistent with the auto flow and gives you a confirmation step before the items actually move.

### Manual gold buttons (Withdraw Gold / Deposit Earnings)

- Clicking a gold button when there's nothing to do now prints a chat message ("Already at or above target balance — nothing to withdraw" / "At or below target balance — nothing to deposit") instead of silently doing nothing.
- The button labels (which display the calculated amount, e.g. "Withdraw Gold: 8.4k") now update after a successful withdrawal or deposit, so they reflect your new balance instead of staying stale.

## v0.12.0-alpha1

First alpha of v0.12. Focused on TSM posting parity — closes a cluster of cases where FlipQueue's post price diverged from TSM's view, plus a working "Pull Saleable" button.

### Posting price parity with TSM

Fixes for items where FlipQueue's "below min", "undercut", or "no competitors" decision didn't match what TSM showed in its posting view:

- **Live cache no longer stomps real listings.** When the auto-scan kicker timed out, it would overwrite real listings the browse listener had just captured with a synthetic "empty" sentinel — making the row sit at "no competition" while TSM correctly saw a competitor. Both paths now leave real data alone.
- **Stack listings read at the right price.** Non-commodity items (gear, recipes, etc.) sold as a multi-unit stack were stored at per-unit price internally — so a 3-stack at 12k showed as a 4k competitor and tripped the "below min" branch falsely. Now stored at the full listing buyout, matching TSM's posting comparison.
- **Op price queries use the right item-string form.** TSM's `AuctioningOpMin/Max/Normal` price sources resolve through the canonical (group-keyed) form, not the level form FlipQueue had been using. For some items (designs, recipes), querying with the level form returned ~half the canonical value, silently flipping decisions from "below min, skip" to "undercut, post". Now uses canonical for op-derived sources, level form for raw DB sources.
- **Pets resolve to their actual TSM group.** TSM's group-lookup API errors out for battle-pet item strings even when the pet is grouped — so grouped pets always dropped to the `#Default` fallback op. New direct items-DB lookup catches what the API misses; pets now use their real op (Boophie's Battle Pets, etc.) instead of #Default.

### Drawer: see your TSM op at a glance

Every row in the post drawer now shows the TSM Auctioning op as a small inline tag after the decision rule. Custom ops in soft blue, `#Default (fallback)` in muted gray with an explanatory tooltip — TSM's posting view often doesn't show competitors for fallback-op items, so when you see the gray tag, FlipQueue's prices may differ from TSM's "no competition" view. Add the item to a TSM group for parity.

### Pull Saleable: real warbank walk

The "Pull Saleable" button used to require an active to-do list and would refuse otherwise. Now walks the warbank for every TSM-Auctioning-grouped item that isn't soulbound, pulling up to `postCap` (or your default sell quantity) of each, capped by what's already in your bags. Independent of the to-do list — this is the "I want one of everything I can sell" button. Reagent inclusion is gated by a new `trackReagents` master setting (default off, matching the existing "reagents aren't tracked for sales or to-dos" rationale) plus a per-flow sub-toggle. UI checkboxes for both are coming in a follow-up alpha; current surface is SavedVariables-only.

### New debug commands

- **`/fq debug post <fqKey>`** — significantly more output. TSM string + level-form values + price source comparison + TSM operation flags + per-listing cache dump (price, quantity, seller, time-left, isPlayer, hasOwner) + profile chain + group-lookup result. Use this whenever a post price looks wrong; the answer is almost always in here.
- **`/fq debug gold`** — walks the gold-required calculation per task with verbose printing. Surfaces every filter / skip / cap that AutoWithdrawGold applies, so when withdraw "doesn't appear to work" or pulls a wildly wrong amount, the dump shows exactly which task contributed what (or why it was skipped).
- **`/fq debug bagprices`** now skips soulbound items (Hearthstone, quest items) so the output is signal-only.

## v0.11.0

The first stable release since v0.9.8. The alphas between the two shipped a lot of new stuff — mini-view drawers, multi-account sync, a from-scratch bank and posting engine, TSM cross-checking, PBS support — and this release wraps all of it up plus fixes the posting regression that held v0.11.0 back. Compatible with WoW 12.0.5 shipping alongside this release.

### New: drawers on the mini view

- **Tools drawer.** Left side of the mini. Summon your warbank, mailbox, or auction house directly from there using toys, mounts, or items you already own. FlipQueue picks the right one based on what you have, and the **Find Nearest** button routes you to the closest service — your learned locations (where you've actually used a bank/mailbox/AH before) are preferred over static capital-city defaults, and the ranking respects your faction and current continent.
- **Context drawer.** Bottom of the mini. When you're at the bank, it gives you manual controls for pulls and deposits. When the AH is open, it turns into a posting panel — scan your bags, see what FlipQueue would post at what price, and post it one click at a time without leaving your current view. Also shows your owned auctions with an **undercut detector** that flags listings below the current AH min and a **Cancel Undercuts** button to clear them in one click.

### New: multi-account sync

- **BattleNet-linked accounts share inventory and tasks in real time.** Link a second WoW account via the Multi-Account section of Settings and both accounts see each other's characters, bags, warbank, and to-do list. Works with both trial and paid accounts on the same BattleNet. Uses Syndicator as the shared inventory backbone, so anything Syndicator knows (bags, bank, warbank across all your characters on both accounts) is immediately available to FlipQueue on either side.
- **Bulk-project alts.** On login, FlipQueue automatically projects inventory data for every character on the other account into your local view so you can plan against them without having to log in to each one.
- **Whisper fallback.** If BattleNet is unavailable (friend limits, same-BNet-account pairs), FlipQueue falls back to whisper-based sync so link-ups still work.

### New: posting and canceling from FlipQueue

- **Post items directly from the Context drawer.** Open the AH, open the drawer, click any scanned item to post it at the price FlipQueue computed (TSM Auctioning operation or your configured fallback source). Commodities use Blizzard's commodity API; individual items use the item API. Prices are rounded to silver so the server accepts them.
- **Cancel Undercuts button.** One-click cancel of every auction currently below the market min. Cancelled items go back to your mailbox; FlipQueue tracks the pending cancels and reconciles them correctly on the next owned-auction refresh.
- **TSM, Auctionator, and FlipQueue all refresh immediately after a post or cancel.** No more closing and reopening the AH to see new listings in TSM.

### New: ledger accuracy via TSM cross-check

- **`/fq reconcile`** — FlipQueue now reads TSM's sales history and upgrades any log entry that TSM knows was sold (missed session, looted without FlipQueue running, mail scan missed the match) from "expired" to "sold" with the real sale price and timestamp. Runs automatically on first AH open each session; the slash command forces a manual pass.
- **`/fq reconcile reset`** — clear the checked flag on every entry and re-run from scratch. Useful if you imported new TSM data or want to re-check a mis-attribution.
- **Active-auction count no longer drifts.** The "N active auctions" badge on the character list used to show the wrong number after cancels, variant posts, or missed mail events. The reconciliation engine was rewritten to match by variant (bonus IDs and item level) rather than bare item ID, and the cleanup and orphan-recovery phases run in the right order, so the badge now stays aligned with what's actually on the AH.
- **Uncounted "collected" entries are finalized.** Any auction that's been closed for more than 49 hours with no sale signal is finalized as expired, so your success-rate stats stop under-counting.

### New: PBS (Point Blank Sniper) integration

- **Import PBS shopping lists.** Paste a PBS export into Transform → Paste and FlipQueue auto-detects the format and round-trips every field (item-level ranges, price caps, quality, tier) byte-for-byte.
- **Export to PBS.** Any FlipQueue list or TSM group can be exported to PBS format.
- **Warm Cache button.** PBS lists usually contain items you don't own and WoW's item cache doesn't know about. Click **Warm Cache (N missing)** and FlipQueue walks TSM's item database plus Auctionator's historical price database to resolve the names, filling in the missing IDs so you can actually use the list.
- **AAA JSON output respects PBS max prices.** When exporting PBS imports to AAA format, FlipQueue uses the PBS snipe-ceiling price as-is instead of applying a TSM discount modifier.

### New: other features

- **Character deletion + restore.** Settings → Characters → Delete removes a character from FlipQueue cleanly (inventory, log entries, to-do items all cascaded out). If you change your mind, Settings → Deleted Characters brings them back with a single click. Tombstones prevent auto-detection from silently re-adding a character you deleted.
- **First-run setup wizard.** New installs walk through a short interactive wizard covering gold settings, bank automation, TSM/Auctionator integration, and posting. Returning users can re-run it from Settings any time.
- **`/fq debug` console.** In-game debug window with a live log and action buttons for common diagnostics (copy state, toggle debug chat output, test bank popup overflow). Captures the last 500 debug messages automatically.
- **Click-to-copy in Next Queue.** Click a character or realm name in the Next queue to copy it straight to your clipboard, with a separate setting for which one is copied by default.
- **Item detail popup.** Left-click any task in the mini view for a popup with full location, pricing, assignment, and research details.
- **TSM Market Data in Item Research.** Sold/day, sale rate, regional avg sale, historical price, market value, and TSM Accounting cost basis. Computes estimated margin when both cost and sale reference are available.
- **TSM fallback operation.** For items without an assigned TSM Auctioning operation, FlipQueue uses a configurable fallback op (dropdown selector in TSM Integration).
- **Gold buffer is now a floor, not an addition.** `goldBuffer` used to mean "extra gold beyond AH fees." It now means "minimum balance to keep on the character." If fees are lower than your buffer, the buffer wins; if fees are higher, fees win. Settings label and Setup Wizard wording updated.

### Fixes: banking

- **Deposits no longer silently swap items.** A warbank-full scenario with overflow disabled used to dump items into your personal bank anyway; a stale container cache on warbank tabs used to cause the deposit to land while an unrelated item got displaced out of the bank. Both paths are fixed — FlipQueue now claims each destination slot before issuing the move, validates the source item on every retry, and rejects cursor drops when the target slot has a different item than expected.
- **Warbank gets disabled after bulk deposits, fixed.** Async deposits were firing container ops too fast and tripping Blizzard's per-frame rate limit, which silently broke warbank on the next character. All async moves now serialize with a short spacer between them.
- **Bank tab filter respected.** Items are now routed to the most specific matching tab (Blizzard's Equipment / Reagents / Tradegoods filters), falling back to general tabs only when no specific one accepts the item. Item classes Blizzard's filter doesn't know about (Gems, Glyphs, Battlepets, Profession, etc.) no longer get rejected by every tab and pushed to the personal bank.
- **Bank pulls reliable.** Multi-item pulls no longer hit "Internal bag error." One move per frame with auto-retry, plus delta verification (the source slot count actually went down) before declaring a pull successful.
- **Bank popup progress matches reality.** Status bar now reaches 100% on completion instead of stopping partway, and deposits/extras run sequentially so the popup knows when each phase is really done.
- **Reagent bag no longer invisible.** Deposits from the reagent bag used to be silently dropped; they're now included.
- **Soulbound items excluded from deposits.** Equipped BoE gear, BoP tokens, and quest items no longer leak into the warbank deposit list.

### Fixes: posting and inventory

- **Posting works.** Three underlying bugs were fixed as the posting engine landed: prices weren't rounded to silver (server silently rejected), commodities were using the wrong API (PostItem instead of PostCommodity), and bid was being set equal to buyout (server rejects that with `ItemNotFound`). Post now succeeds reliably on both individual items (pet cages, gear) and commodities (crafted mats, consumables).
- **Post prices now match what TSM's Post Scan would choose.** The first pass at the posting engine listed items at the Auctioning operation's `normalPrice` — which is TSM's "no competition" baseline, typically around 2× market average. Whenever the AH actually had listings, FlipQueue posted well above market and the auctions sat unsold. Prices now follow TSM's full decision tree: undercut the current market lowest when it's between your min and max; match your own price when you're already the lowest (so reposts don't ratchet the ceiling down every cycle); use the operation's `priceReset` or `aboveMax` when a simple undercut would cross the thresholds; fall back to `normalPrice` only when the market is empty. The tooltip on each scanned row shows the reason FlipQueue picked the price ("undercut", "match own", "reset", etc.).
- **Operations that post in batches of 1 actually post 1.** The `postCap` setting was read with `tonumber()`, which returned nothing for expression-valued caps (anything beyond a literal like `"5"` or `"1"`). The scan fell through to "no cap" and grabbed the whole stack. Caps now evaluate through TSM's price engine, and when evaluation fails the scan defaults to 1 item per auction rather than "post everything" — fees are yours to pay, so the safer default wins.
- **Drift guard for future TSM updates.** FlipQueue now tracks which TSM version its posting logic was last audited against. When you load a newer TSM, FlipQueue prints a one-time chat notice so you know the decision tree should be re-verified against TSM's source. Same guard catches Auctioning operations that are missing fields FlipQueue expects (TSM renamed or removed a setting).
- **Profession tools no longer silently skipped as "below threshold."** The to-do generator had a dual-key fallback that used the base item's price for high-ilvl crafted variants, declaring them below TSM minimum when they weren't. Variants are now checked against their own variant-specific TSM price.
- **Cancelled auctions marked correctly.** Items returned via mail from a cancel used to end up in a "neither sold nor failed" limbo state in stats. They now track as unsold for success-rate purposes.
- **Mail scan records repeat-listing history again.** The number of times each item has expired without selling (plus total fees spent across attempts) was being dropped by an over-eager mail-open handler; it's now recorded correctly.
- **Unknown item names resolved on login.** Tasks showing "Unknown" as the item name used to stay stuck that way until you encountered the item; FlipQueue now requests the item data from the server on login and updates the UI when it arrives.

### Fixes: general

- **FP parsing edge cases.** Lists whose "Name" column header was being parsed as an item, cross-realm CSVs where the source-string "Player Inventory" triggered false cross-realm detection, and dedup after a "..." suffix on realm names — all fixed.
- **Mini view double-list.** When the current character had no tasks, the mini view used to render a duplicate summary in a different sort order. Now there's a single Next Steps section.
- **Performance.** Deal Finder used to freeze the game for multi-second stretches on large realm pricing scans — those now complete in a single frame. Bag-update handler is debounced to collapse bursts of events.
- **Stale imports cleared on list commit.** Imports used to persist across sessions even after being committed to a to-do list; they now clear automatically.
- **Drawer visual polish.** Context drawer backdrop is now a complete rounded rectangle even when collapsed. Tool drawer thumb tracks the mini view's height when you resize with the grip.

### Game compatibility

- **Works on both WoW 12.0.1 and 12.0.5.** FlipQueue's .toc lists both client versions, so it won't be flagged out-of-date on either the current live client or after the 12.0.5 patch rolls out.

## v0.10.2-alpha1

### New Features
- **PBS (Point Blank Sniper) import + export**: FlipQueue now recognizes and produces the Auctionator shopping-list wire format that PBS exports use. Paste a PBS export into the Transform → Paste textarea and the format auto-detects; select the new **PBS** output button to round-trip back out. PBS lists are stored by Auctionator as `listName^entry^entry^...` where each entry is the 14-field `searchString;categoryKey;minItemLevel;maxItemLevel;minLevel;maxLevel;minCraftedLevel;maxCraftedLevel;minPrice;maxPrice;quality;tier;expansion;quantity` string from `Auctionator.Search.ReconstituteAdvancedSearch`. Every field is preserved in a per-item `_pbs` metadata table so round-tripping is byte-identical for items that came from PBS; items from other sources (TSM groups, to-do lists, FP imports) synthesize their PBS output fields from `name` / `ilvl` / `quality`. The preview table's **Detail** column surfaces the most-useful PBS filter (`ilvl≥279`, `≤5000g`, `R3`, etc.) so imported search constraints are visible at a glance.
  - **Input**: `Import:ParsePBS(text)` in `Import.lua`, auto-detected by a hybrid `LooksLikePBS` probe that fast-paths on the `;;#;;` tier-placeholder substring and falls back to a structural "first entry has ≥13 semicolons after `^`" check for edge-case lists that have a real tier value set on every entry.
  - **Output**: `Transformer:OutputPBS(items, listName)` reconstructs the wire format. List name prefers the imported `_listName` over the default so round-trip preserves the original.
  - **Name → itemID resolution via TSM + PBS caches**: PBS shopping lists are typically filled with items the user does NOT own (rare mounts, high-ilvl crafted gear, snipe targets) — which means WoW's `C_Item.GetItemIDForItemInfo(name)` can't resolve them because they're not in the client item cache, and FlipQueue's own inventory/warbank/imports data sources miss them too. First-pass testing showed ~6 items out of ~100 resolving through the existing name→ID chain. `GetNameToIDMap()` in `TransformPage.lua` now walks two additional data sources:
    - `PointBlankSniper.ItemKeyCache.State.orderedKeys` (plus the in-session `newKeys` staging area): catches PBS files the user generated themselves, since their PBS cache contains every item PBS has seen via AH searches.
    - `_G.TSMItemInfoDB` (LongString-decoded `names` / `itemStrings` parallel arrays with `\002` separator, split into 1000-entry chunks per `LibTSMUtil/BaseType/LongString.lua`): catches PBS files authored by OTHER players, since TSM's persistent item-info database is populated from every auction scan and item lookup TSM has ever done across the user's TSM lifetime — typically tens of thousands of items covering most rare mounts, crafted gear, and niche items that end up on snipe lists even when the user has never personally searched for them.
  - **Per-source resolution breakdown in the preview status line**: shows where each resolved item came from — `(inv=2 pbs=4 tsm=58 cache=30)` — so users can see at a glance which data source is actually contributing. Items that failed to resolve are surfaced as `N unresolved` (previously they were silently dropped from the output, making "paste 100 items, see 64" mysterious). `item._resolvedFrom` metadata powers the breakdown, populated during `ProcessItems` as each item flows through the resolution chain.
  - **Warm Cache button** (new): when the preview detects unresolved items AND either TSM's per-realm pricing data or Auctionator's price database is loaded, a **Warm Cache (N missing)** action button appears next to Preview Source. Clicking it walks every unique item ID from the union of `TSMRealms.realmRaw` (items currently on any tracked realm's AH) *and* `AUCTIONATOR_PRICE_DATABASE` (items Auctionator has ever seen on any realm — historical, persists forever, critical for rare snipe targets like TCG mounts that aren't currently on the AH). Auctionator dbKey formats are parsed per `Auctionator/Source/Utilities/DBKeyFromLink.lua`: bare numeric for most items, `g:id:ilvl` for modern gear, `gr:id:suffix` for legacy gear, `p:speciesID` skipped (pets use a separate resolution path). Typical warming pool is 30-80k unique item IDs. Each ID is proactively forced into WoW's client item cache via batched `C_Item.RequestLoadItemDataByID` calls (250 IDs / 0.05s, well under any realistic rate limit). A listener on `GET_ITEM_INFO_RECEIVED` matches incoming item names against the unresolved PBS names, folds matches into the name map with `source = "cache"`, and re-runs the preview after all responses have had 1.5s to land. Progress is shown live in the status text (`Warming cache: 12000/30000 sent, 14/36 resolved`). This is the fix for the expert-authored PBS list workflow — users take a list from an expert, paste it, warm the cache, and get near-complete coverage even on items they've never personally encountered. New `TSMRealms:CollectAllItemIDs()` public API exposes the TSM ID set; the Auctionator pool is collected inline via `CollectWarmingPool()` in `TransformPage.lua`. The warming session state (listener frame, ticker, progress counts) is cancelled cleanly when the source mode changes or the preview is rebuilt.
  - **Recorded-price fallback for unpriced AAA output**: when an item resolves to an ID but TSM has no price data for it (common for rare mounts, old gear, niche consumables), `OutputAAAJSON` now falls back to the item's *recorded* price — `_pbs.maxPrice` from a PBS import first (the snipe ceiling the user explicitly set), then generic `expectedPrice` from other import sources. **No discount modifier is applied** to recorded prices: the user set them explicitly as their target, and applying the TSM discount would change the meaning. Previously the fallback was `expectedPrice × modifier`, which silently discounted user-entered prices and produced the "why is my 5000g entry showing 4500g in AAA" confusion. Works in both `tsm` and `imported` price modes.
  - **AAA price mode toggle**: new row on the Transform page (visible when AAA JSON is the output format) lets users pick between **TSM discount** (the existing behavior — TSM price × discount modifier) and **Imported** (uses PBS `maxPrice` or `expectedPrice` raw, no discount applied). Imported mode is the useful default for PBS → AAA handoffs where each item's AAA threshold should be exactly the max-price the user pasted from their PBS file. Persists via `db.settings.transformPriceMode`.
- Paste-mode auto-detect instruction updated to list PBS alongside FP / CSV / TSM / Auctionator / item names.

### Bug Fixes
- **Profession tools (and other high-ilvl crafted gear) silently rejected from to-do generation as "below TSM min price"**: `TodoGenerator.lua:891-894` had a dual-key fallback that fired whenever the first `IsBelowThreshold` call returned `false` — which happens in two distinct cases the code couldn't tell apart: *(a)* the variant's price is genuinely above threshold (correct), and *(b)* TSM has no data for the key (undecided). The fallback then called `IsBelowThreshold(deal.itemKey)` where `deal.itemKey` was typically the base-item key from an FP import (no bonus IDs). For a high-ilvl profession tool variant, this resolved to the base-item `DBMinBuyout` — dramatically lower than the actual variant's market value — and returned `true`, overriding the correct "above threshold" result and causing the to-do item to be silently skipped. When the user manually posted the item, it sold fine at the variant's real price. Fixed by gating the fallback on `not ahMin` (i.e., only fall back when the first call had no TSM data) and reassigning all four return values so the `failReason` message isn't stale. Full audit of the five `IsBelowThreshold` call sites confirms this was the only buggy one — `TSM:GetPrice`, `TSM:ItemKeyToTSMString`, `DealFinder`'s batch + per-item lookups, and `TSMRealms:GetBatchPricing` are all correctly bonus-keyed.

## v0.10.1-alpha3

### Bug Fixes
- **Bank Operations popup showing "Operations complete" with a partial progress bar**: the popup's row content correctly transitioned to the completion summary, but the status bar would land on `0`, `2/N`, or some partial state instead of full. Three independent bugs feeding the same symptom:
  - **Optimistic deposit progress reports**: `Tracker.lua`'s `DoDeposits` reported `depCount = #depositOps` and `extCount = #extraOps` (the *requested* counts) directly to `BankOpProgress`, never threading the actual `successNames`/`errorCount` returned by `BankQueue:Process`. Refactored to await `AutoDepositToWarbank` and `AutoDepositExtraItems` sequentially via callbacks that pass through the real counts. The two sub-phases now run in series instead of fire-and-forget.
  - **`AutoDepositExtraItems` was fire-and-forget** — no `onComplete` callback at all. The popup chain would proceed to `BankPopupComplete` while the extras' `BankQueue:Process` was still mid-batch. Added an `onComplete(successNames, errorCount)` parameter that fires from every early-return path and from the final `Process` callback after Scanner refresh settles, so the chain can actually wait for extras before declaring completion.
  - **Reagent bag silently dropped from `AutoDepositToWarbank`**: `Tracker:BuildDepositOps` (the popup builder) iterates `ALL_PLAYER_BAGS = {0..5}` which includes the reagent bag, but `Tracker:AutoDepositToWarbank` was iterating `INVENTORY_BAGS = {0..4}` which excludes it. So a deposit task whose source item lived in slot 5 would appear in the popup but get silently skipped during execution. Now both call sites iterate `ALL_PLAYER_BAGS` and stay in agreement.
- **Defensive `ShowCompletionSummary`**: even with the three fixes above, any future regression in the running tally would resurface the partial-bar symptom. `ShowCompletionSummary` now reconciles the running `completed` count up to `totalOps - failed` on transition to "Complete" (preserving the failed count so the orange/green color logic still reflects whether anything failed), and emits a `[bank-popup]` debug line whenever drift is detected so the underlying drift remains diagnosable.

### Diagnostics
- **`[bank-popup]` debug log**: `BeginBankExecution`, `BankOpProgress`, `ShowCompletionSummary`, and `BankPopupComplete` now each emit a one-line debug entry into the in-game debug ring buffer (visible regardless of the `debugMessages` print setting). Records the operation, the running `completed`/`failed`/`total`, and any guard hits (popup not shown, execState nil). Use this to diagnose any future "popup state out of sync" reports — the entire execution timeline lives in the debug console after the bank visit.

## v0.10.1-alpha2

### Bug Fixes
- **Deposits overflowing into personal bank with overflow disabled**: `AutoDepositExtraItems` builds non-soulbound deposits with `destType = "any"`, and both `ProcessNextBatch` and `Attempt`'s `IssueOne` handled `"any"` by *merging* warbank+bank into the picker's primary bag list — which silently bypassed the overflow gate inside `PickDepositSlot`. A user with a full warbank, locked bank tabs, and overflow off would still see items land in their bank tabs because the picker never even consulted the overflow flag. Both call sites now treat `"any"` the same as `"warbank"`: warbank as primary, bank as secondary, gated by `overflowEnabled`.
- **Items leaking to personal bank even when warbank tabs had open slots**: `ItemMatchesTabFlags` only knows about a handful of item classes (Weapon/Armor/Consumable/Tradegoods/Recipe/Questitem/Junk). Items in any other class — Gem, ItemEnhancement, Glyph, Miscellaneous, Battlepet, Profession, etc. — get rejected by every tab that has *any* `depositFlags` set, even when those tabs have empty space. Combined with the overflow bug above, the picker would declare warbank "full" and dump the item into the personal bank. `PickDepositSlot` now has a filter-bypass fallback path: if no filter-matching primary tab can take the item, walk every primary tab ignoring filters before falling back to overflow. Tab filters are now treated as a routing *preference*, not a hard wall. (`FindStackTarget` and `FindEmptyAcceptingSlot` gained an `ignoreFilters` parameter.)
- **Warbank getting disabled after bulk deposits / between characters**: `ProcessNextBatch` (the async path used by `AutoDepositExtraItems`) issued every op in a batch (`pullBatchSize`, default 5) inside a single tight Lua loop with no inter-move spacing — only `INTER_BATCH_DELAY = 0.3s` *between* batches. Five container ops in a single frame is exactly what trips Blizzard's per-frame rate limit, and the resulting backoff manifests as the warbank being unresponsive on the next character. The async path now serializes ops the same way `ProcessSync` does — `WaitForBagUpdate(INTER_MOVE_DELAY=0.1, …)` between every real container move, with skip-cases yielding via `C_Timer.After(0, …)` so big batches don't blow the Lua call stack.

### Diagnostics
- **Deposit slot picker debug log**: every call to `PickDepositSlot` now emits one line into the debug ring buffer (visible in the in-game debug console regardless of the `debugMessages` print setting). Each line discloses the item, the picked destination, *which branch picked it* (`stackTarget(primary)`, `emptySlot(primary,filter-bypass)`, `emptySlot(secondary,overflow)`, etc.), and the full candidate list for both primary and secondary bag groups with each tab's `depositFlags`, specificity, and accept/reject decision. Use this to diagnose "wrong tab" reports — it makes it obvious whether the picker chose tab N because of an existing partial stack, a higher-specificity Blizzard filter, or fall-through into the filter-bypass / overflow paths.

## v0.10.1-alpha1

### Bug Fixes
- **Deposits silently swapping items between bag and warbank**: when the client container cache lagged the server — especially for warbank tabs that hadn't been actively viewed — `PickDepositSlot` would target an "empty"-looking slot that was actually occupied, and the resulting `CursorMove` performed a server-side swap: the deposit landed at the destination while an unrelated item was displaced out of the bank. The delta verification, which only tracks the deposited itemID's count, saw `+1` and declared success. The user was left with items in the wrong inventory.
  - **Allocation ledger** (`allocatedSlots`), scoped per sync attempt and per async batch — each deposit claims its destination slot *before* the `CursorMove` is issued, and `FindStackTarget` / `FindEmptyAcceptingSlot` skip claimed slots so two ops in the same sweep can never collide. Same mechanism Baganator's `BankTransferManager` uses.
  - **`BAG_UPDATE_DELAYED` wait between sync moves**: the fixed 100ms spacer was a best-effort guess; the event is the deterministic signal that the container cache reflects the last server response. Still enforces the 100ms minimum for Blizzard's container-op rate limit, with a 600ms hard ceiling if the event never arrives (rejected move).
  - **`C_Item.DoesItemExist` empty-slot probe**: `FindEmptyAcceptingSlot` now prefers the `ItemLocation`-based API over `C_Container.GetContainerItemInfo`, which is more reliable for warbank tabs the player hasn't opened in this session.
  - **Source-item validation (`op._expectedItemID`)**: `IssueOne` records the source item on first issue and compares on retries — if a prior swap or external move replaced the original item at the source slot, the retry aborts instead of moving an impostor.
  - **`CursorMove` destination guard**: rejects place attempts when the destination holds a different itemID than what's on the cursor. Belt-and-suspenders for the fresh-cache case.

## v0.10.0-a3

### Bug Fixes
- **BankQueue crash on some clients**: `GetBankTypeForBag` used `Enum.BagIndex.BankBag_*` constants that don't exist on every client, causing "compare nil with number" — now uses numeric ranges with nil-safety
- **Deposits silently going to character bank instead of warbank**: `UseContainerItem` on inventory slots ignores `BankPanel:SetBankType` and defaults to character bank — pulls keep shift-click, deposits now use cursor moves with explicit destination so warbank-bound items can never silently misroute
- **Deal Finder game lockup**: TSMRealms was doing O(items × realms × stringSize) string scans on multi-megabyte realm pricing data. New `GetBatchPricing` does a single pass per realm; cost drops from gigabytes to megabytes of byte comparisons for typical pools — multi-second freezes now resolve in a single frame
- **Imports growing unbounded**: imports were meant to be ephemeral working state for the import → generate phase but persisted across sessions. Now auto-cleared in `TodoList:CommitList` so the to-do list becomes the single source of truth once a list is committed
- **Chronic micro-lag during AH/mailbox activity**: `BAG_UPDATE_DELAYED` handler is now debounced — collapses bursts of bag updates into a single Scanner+RefreshLocations+RefreshTaskSteps+UI:Refresh+RefreshMini chain instead of running it N times
- **Mini view double-list bug**: when the current character had no tasks, the mini view rendered a duplicate per-character summary above "Next Steps" in a different sort order. Removed the duplicate render — Next Steps is now the single source of truth for that view
- **Single sale hidden in Item Research**: `RenderSaleHistory` required `> 1` sales; now shows even a single transaction so the "yes this thing has sold once, here's what for" data point isn't lost
- **Soulbound items in deposit extras**: `BuildExtraDepositOps` was routing soulbound items to the character bank; now skips them entirely (matches `BuildDepositOps`)
- **Reagent bag invisible to deposits**: `CountInBags`, `BuildDepositOps`, and `BuildExtraDepositOps` weren't iterating bag 5; new `ALL_PLAYER_BAGS = {0..5}` constant covers it
- **Bank tab filter ignored**: Blizzard's per-tab `depositFlags` (Equipment / Reagents / etc. assignment) wasn't honored. New `ItemMatchesTabFlags` checks each tab's filter and `TabSpecificity` ranks accepting tabs so the most-specific match wins over catch-all
- **Bank popup overflow**: long pull/deposit lists overflowed off-screen; now wrapped in a `ScrollFrame` with mouse wheel support
- **"Internal bag error" during multi-item pulls**: `ProcessSync` now issues one move per frame with auto-retry, pre-sets the bank panel with a settle delay, and uses a configurable inter-move delay to stay above Blizzard's container-op rate limit
- **Debug message leaks in live mode**: audited and fixed several `ns:Print` calls that were debug-style: Scanner iLvl logging (also fixed wrong settings field name), ExportPopup SimpleHTML status, CharactersPage character reorder messages, Export scan summary, Import deduplication count

### Features
- **TSM Market Data section in Item Research**: surfaces sold/day, sale rate, regional avg sale, historical price, market value, and TSM Accounting cost basis. Computes estimated margin when both cost and a sale reference are available, so players can make "should I keep posting?" decisions even when their personal log has zero sales
- **Smart deposit stacking**: `FindStackTarget` merges deposits into existing partial stacks before opening new slots
- **Deposit overflow setting** (off by default): when the warbank has no room, optionally fall back to the character bank. Sub-toggle for combining partial stacks across both banks. Global default with per-character override support
- **Reagent deposit toggle**: new "Move reagents to warbank when depositing all" setting (off by default — reagents aren't tracked for sale because they're not cross-region)
- **Collapsible bank popup sections**: Pulls / Deposits / Gold / Extras can each be collapsed independently; state persists across popups
- **Mail icon on mini view**: small envelope icon shown on the header only when `HasNewMail()` returns true
- **`/fq debug` console**: in-game debug window with action button grid + live debug log view. Buttons for bank popup overflow tests, FQ state export, copy debug log to clipboard, toggle debug mode. Status indicator shows whether chat-output debug mode is on. Captures the last 500 debug messages to a ring buffer regardless of toggle so the console always has recent context
- **`UI:RegisterDebugAction(label, fn)`**: public API for other modules to register their own debug console buttons without editing `DebugConsole.lua`

### Settings reorganization
- **New "Bank & Warbank" section**: bank, gold, reagent, overflow, and batch-size rows moved here from "Scanning & Automation". The remaining section is renamed "General"
- **TSM behavior moved to TSM Integration page**: `tsmSkipOnGenerate` and `tsmAutoSkipRejected` no longer live in the Settings frame; they're under a new "Behavior" sub-header on the TSM Integration page
- **Multi-Account section framing**: "Real-Time Sync (recommended)" header in green with a clear description of what it does (BattleNet-linked, real-time inventory + task sync, unified to-do list). "External Accounts" relabeled to "External Accounts (legacy — use Real-Time Sync above)" in muted gold with an inline deprecation notice
- **Plain-language labels** throughout: e.g. "Withdraw gold from the warbank to cover listing fees", "Deposit to bank when warbank is full", "Move reagents to warbank when depositing all"

## v0.10.0-a2 — BankQueue reliability rewrite

### Bug Fixes
- **Pull verification false positives**: auto-pull was reporting success for items that never moved. The old verification only checked "is the source slot empty?", which gave false positives when a server-rejected destination placement bounced the item to a different slot. New `CountItemsInBags` snapshots stack counts by itemID before/after each batch; an op only counts as moved when the destination's count of that itemID actually went up. Applied to both `ProcessSync` (popup path) and the async `VerifyBatch`
- **"Internal bag error" during pulls**: replaced the `PickupContainerItem` + `PickupContainerItem` cursor dance with single-call `C_Container.UseContainerItem` (shift-click semantics). Half the rate-limit pressure, no cursor state to leak between back-to-back moves, server picks the destination including auto-stacking onto partial stacks. Gated behind `IsBankOpen()` so it can't fall through to "use the item"
- **Failed moves in `ProcessSync` weren't retried**: added auto-retry up to 4 times, matching what the async `Process` path already did

### Features
- **One move per frame**: each pickup is scheduled via `C_Timer.After(0, IssueNext)` so it lands on its own frame, avoiding the 16ms-too-fast tight loop that tripped Blizzard's container-op rate limit
- **Local bank panel tracking**: `SetBankType` is only called when the type actually changes, with a small settle delay after a switch — eliminates redundant panel rebuilds inside a batch

## v0.10.0-a1 — BankQueue rewrite, unified sales tracking, item detail popup

### Bug Fixes
- **Warbank ops blocked by taint**: removed the previous taint workaround (which was causing taint, not fixing it) and rewrote `BankQueue` with explicit `EnsureBankType` mode-setting before warbank operations
- **Deposit/extra slot overlap**: `BuildExtraDepositOps` now excludes slots already claimed by deposit ops
- **Mini view deposit visibility for non-logged-in characters**: deposit tasks for items not in inventory are now hidden in the mini view to avoid stale rows
- **Warbank source verification**: `RefreshLocations` now properly checks warbank inventory for deposit tasks — clears `depositFrom` and updates `source` to "warbank" when the item is found

### Features
- **Unified sales tracking (`SalesIndex.lua`)**: new module with canonical `IsSold` / `IsFailed` / `IsActive` predicates and a cached index exposing `GetSalesSummary`, `GetSalesForRealm`, `GetLogStats`, and `GetUncollectedForChar`. Single source of truth for all views; removed ~130 lines of duplicate sales indexing in `DealFinder.lua`
- **Item detail popup**: left-click a task in the mini view to open a popup showing location, assignment, pricing, and research summary
- **Bank popup with unified progress bar**: color-coded across all phases (pull / deposit / gold), completion summary persists until the bank closes. Anchors to the mini view with configurable position
- **Bank progress rollout on mini view**: when the popup isn't visible, the mini view shows a compact progress indicator instead
- **Collapsible settings sections**: collapse with summaries shown in the collapsed state, persisted across reloads
- **Deferred tasks hidden from mini view**: reduces visual clutter for tasks that aren't actionable right now
- **Canonical item matcher (`ns:ItemsMatch`) adopted in ItemResearch** and other modules

## v0.9.8 — Setup wizard, bank progress, soulbound/warbound fixes

### Features
- **First-run setup wizard**: step-by-step interactive wizard with a "Use Recommended Defaults" fast path. Steps: Welcome, Gold, Bank Automation, TSM (if detected), Pricing, Posting, Display. Steps are dynamic based on TSM/Auctionator detection. Auto-triggers for new installs; existing users skip. Re-runnable from Settings via the "Run Setup Wizard" button
- **Bank progress bar**: status bar overlay during pull/deposit operations showing X / Y progress, updated per batch, hides on completion
- **Pricing model split**: separated "Deal Price" (imported) from "Blended" (TSM + personal sales history) as distinct options across Deal Finder, the TSM page, and the wizard. New `blendedPrice` field on Deal Finder imports

### Bug Fixes
- **Soulbound deposit filter**: deposit allowlist now only includes BtA / BtW items when `isBound=true` (was letting equipped BoE through to the deposit list)
- **Warbank pool builder included untradeable items**: BtW / BtA items were being added to the sell pool; now filtered out
- **Character inventory tradeable check**: also excludes Quest / BtA / BtW bind types

### Default Changes (fresh installs only)
- `autoWithdrawGold`: false → true
- `maxWithdrawGold`: 0 → 500
- `goldBuffer`: 0 → 50
- `autoDepositGold` remains off (players keep earnings by default)

### Settings & Tutorial cleanup
- Sync log toggle now reflows the content below it using a container frame
- Tutorial: removed Export step (page no longer in nav); generator step uses banners instead of anchor-dependent callouts; fixed text overlap on center-type callouts; reduced from 5 to 4 steps

## v0.9.7

### Bug Fixes
- **FP website "Name" header parsed as item**: When FP paste lacks a "/" separator, the column header "Name" was misidentified as an item — now filtered out along with other known header words
- **TSM skip blocks post detection**: Items marked "skipped" by TSM threshold on AH open were invisible to post detection and owned auction matching — posts for skipped items are now detected and the skip is cleaned up automatically
- **Bank over-pull**: Auto-pull recalculated quantity from TSM postCap independently of the task, pulling e.g. 6 when the task needed 1 — now uses the task's own quantity directly
- **Deal Finder quantity set to total inventory**: Per-realm deals stored the full inventory count as quantity, causing over-allocation for items without TSM groups (especially pets) — now stores 1 as baseline, with actual post qty determined by TSM postCap / defaultSellQty during generation
- **Mini view missing quantity**: Mini view task rows now show "x3" etc. when quantity > 1, matching the To-Do page display

### Debug
- **Generation debug logging**: When debug messages are enabled, the to-do generator now logs reasons for dropped deals: no pool match, no character assignment, pool exhausted, and TSM threshold skip
- **Deal Finder debug logging**: Logs items skipped during scan (no TSM key, no market data, below min price)

## v0.7.0

### Bug Fixes
- **Deposit refresh race condition**: BAG_UPDATE_DELAYED no longer runs stale RefreshLocations during active pull/deposit operations — prevents to-do list from flickering or showing incorrect state
- **Mini view action buttons persist**: Action buttons, OnEnter/OnLeave scripts now explicitly cleaned up during row refresh

## v0.7.0-alpha.7

### Bug Fixes
- **Auction cancellation detection**: New `AUCTION_CANCELED` event tracking distinguishes cancelled vs sold auctions — cancelled shows "collect items" (orange), sold is detected via mail invoice data only. Fixes false "collect gold" messages on cancel.
- **Stale reconciliation**: Auction entries no longer on AH are silently marked "collected" instead of falsely "sold". Actual sales detected only by `ScanMailForSales`.
- **TSM false rejection removed**: No longer skips items when TSM has no AH price data — TSM posts using normalPrice, so missing `DBMinBuyout` is not a rejection.
- **Skipped tasks un-skip**: Items returning to bags now un-skip ALL skipped tasks (removed TSM-skip exception that prevented recovery).
- **Mail clears sold entries**: Opening mailbox now sets `collectedAt` on sold entries and clears cancelled/expired, so "Check Mail" tasks resolve immediately.
- **Mini view task indices**: Grouped summary now annotates `_taskIndex` before building display groups, fixing bulk actions on character/create-char groups.

### Features
- **Bulk group actions**: Complete/skip/delete all tasks in a character group — hover action buttons on group headers in both To-Do page and Mini View, including "Create character" groups.
- **Dismissible mail tasks**: Right-click "Check Mail" rows in To-Do page or Mini View to dismiss stuck entries.
- **Gold text offset**: Price/gold text on to-do item rows moved left to avoid overlap with action buttons.
- **Log: Cancelled status**: Log page shows "Cancelled" (orange) for cancelled auctions.
- **Sidebar cleanup**: Removed Export and Import from sidebar, renamed "FlippingPal" section to "Tools", updated Transform icon.

## v0.7.0-alpha.6

### Bug Fixes
- **Warbank deposit scan** (#101): After depositing items to warbank, the addon now scans warbank (not just personal bank) so deposit tasks are properly resolved
- **Buy tasks say "to post"** (#102): Mini view and to-do page now correctly label buy tasks as "to buy" instead of "to post" everywhere — title, group headers, next steps, status bar
- **TSM detected chars overflow** (#66): Detected characters section now caps at 8 visible rows with scroll instead of overflowing the window
- **Auto-pull grabs just-deposited items**: Bank open now runs RefreshLocations before auto-pull, preventing items just deposited to warbank from being pulled back out
- **Auto-pull ignores buy tasks**: Buy tasks are no longer pulled from bank — they need to be purchased from the AH
- **Deposit tasks stuck after warbank deposit**: RefreshLocations now checks warbank inventory for deposit tasks — clears depositFrom and updates source to "warbank" when item is found
- **Buy task browse step stuck**: Browse step now auto-advances when item appears in bags (bought from AH + collected from mail), double-advancing through buy step
- **Gold auto-withdraw for buy tasks**: hasTasks check now matches buy tasks on buyRealm; CalculatePostingFees skips buy tasks; CalculatePurchaseCosts implemented with actual buy prices

### Features
- **Auctionator shopping lists from buy tasks** (#103): Creates per-realm shopping lists ("FQ Buy - RealmName") in Auctionator search format with price filters — button on To-Do page and Mini View when Auctionator is installed
- **To-Do list selector** (#104): Compact bar at top of To-Do page showing active list name + task count; dropdown to switch between active and queued lists
- **Mini view: auto-width**: Frame automatically stretches to fit content text (200-500px range)
- **Mini view: resizable**: Drag grip in bottom-right corner to set preferred width (persisted)
- **Mini view: collapsible**: Collapse/expand button in header — collapsed shows first 2 rows only
- **Mini view: buy task display**: Buy tasks shown with [BUY] prefix, correct price/realm, waiting icon
- **Mini view: deferred task filtering**: Deposit tasks for items not in inventory are hidden
- **Max withdrawal setting**: New "Max withdrawal per visit" gold input in Settings — caps auto-withdraw amount per bank visit (0 = no limit)

### Closed Issues
- #69 (To-Do scroll), #68 (auto-import reset), #67 (hidden char tasks), #38 (TSM rejection), #105 (generator save nav) — all previously fixed

## v0.7.0-alpha.4

### Bug Fixes
- **Deposit task stuck**: Buy task deposit step no longer gets stuck when item is posted on AH instead of deposited — fixed race condition where RefreshLocations clobbered task.source before RefreshTaskSteps could check it
- **Hidden character shared AH**: Hidden/ignored characters no longer cause other characters on the same realm to show "Shared AH" status
- **TSM/Auctionator/Realm filter checkboxes**: Checking a filter checkbox now immediately refreshes the UI to show the filter content (was requiring a page navigation first)
- **Realm filter "create char" tasks**: "Only show realms with characters" now correctly filters by sell realm — no longer passes deals where only the buy realm has a character
- **Save returns to track selection**: Saving a generated list now returns to the track selection screen instead of step 1 of the same track

### Task Management
- **Mouseover action buttons**: Hover over any task row in the To-Do page or Mini View to see complete/skip/delete buttons on the right side
- **DeleteTask**: New function to remove a task entirely without logging

### Import Performance
- **Async chunked import**: Large imports now process in batches of 50 with a progress bar — UI no longer freezes during import
- **Progress bar**: Shows "Importing... X / Y (Z%)" with a green fill bar during processing

### Generator Improvements
- **Side-by-side buy/sell lists**: Separate mode now renders buy and sell preview lists in left/right columns instead of vertical stacking
- **Side-by-side priorities**: Buy and Sell priority lists shown horizontally in Step 3
- **Per-list naming**: Separate mode has individual name inputs for buy and sell lists above each column
- **Sell list includes planned buys**: Cross-realm flips not yet purchased now generate both a buy task and a deferred sell task
- **Removed import button**: Superfluous Import button on Generator cross-realm Step 1 removed — use Import tab instead

## v0.7.0-alpha.1

### Generator Wizard (#84)
- **Two-track wizard**: Generator page redesigned as a step-by-step wizard with track selection
- **Inventory Scan track**: Build Inventory → Import FP Deals → Configure & Generate (3 steps)
- **Cross-Realm Import track**: Import Deals → Filter Deals → Configure & Generate (3 steps)
- **Buy priorities**: New priority system for cross-realm buys — profit, population, low inventory, high inventory, discount
- **List modes**: Generate separate buy/sell lists or a single integrated list (most profitable / best deal / prioritize buys)
- **Realm filter**: Filter cross-realm deals by realms where you have characters
- **Auto-generate**: Preview auto-updates on every config change — no more Generate button
- **Save with name**: Prompt for list name when saving; wizard returns to step 1 after save
- **FP Premium note**: Import steps indicate FlippingPal Premium requirement

### Transformer Pipeline (#32)
- **New Transform page**: Input → Transform → Output pipeline for item data conversion
- **4 input adapters**: TSM groups, imports, inventory, Auctionator lists
- **5 transforms**: SplitPets, PriceModify, FieldMap, Filter, MergeByKey
- **4 output adapters**: AAA JSON, FP CSV, TSM group string, Auctionator list

### Cross-Realm Import (#60)
- **Cross-realm flipping**: Import FP cross-realm flip data (website, CSV, Auctionator formats)
- **Buy to-dos**: Generate "buy" tasks with browse → buy → deposit steps
- **Format support**: FP website copy-paste, FP comma CSV, Auctionator inline (^-separated), Auctionator text export, tab-delimited with buy/sell columns

### Sale vs Expiry Tracking (#70, #71)
- **Sold vs expired**: Mail scan distinguishes sold (gold received) from expired (item returned)
- **Failed sale tracking**: Tracks post attempts, total fees spent, per-attempt history with TSM price data
- **Login message**: Splits sold vs expired counts with distinct colors
- **Log page**: Shows Sold (green) vs Unsold (orange), failed sale count, per-attempt tooltip, total fees lost

### QoL Improvements
- **Characters page**: Heading style fix (#72), auto-expand table when no "create" section (#76), overflow into TSM section fixed (#92)
- **Inventory page**: AH-posted items show correct owner/location (#73), "Unassigned" replaces "Unknown" for tracked items (#74)
- **Scroll tables**: Horizontal scroll bars (#77), auto-hide when nothing to scroll (#78)
- **Empty states**: Generator button on empty To-Do page (#75) and Mini view (#79)
- **Sidebar**: Wider default width (#80)

### Bug Fixes
- **New character auto-assign**: Unassigned tasks automatically assigned when a new character logs in (#83)
- **Warbank deposit batching**: Uses event-driven batch system instead of one-at-a-time timer
- **Bank/warbank transfers**: Now trigger to-do step refresh in both directions (#91)
- **Expired auction cycle-back**: Collected expired items cycle task back to "post" step (#94)
- **TSM rejection step check**: Only checks tasks on "post" step, not retrieve/collect (#95)
- **Battle pet detection**: 4-tier matching (key/ID/species/name) across all inventory lookups and mini view (#82)
- **No more auto-skip**: Tasks defer instead of skip when item not found in stale inventory DB
- **Auto un-skip**: Skipped tasks re-check and un-skip when item reappears
- **Auto-complete lists**: Lists auto-archive when all tasks are done/skipped (#88)
- **Active list auto-promote**: Deleting active list promotes next queued list (#88)
- **Import [XR] prefix**: Fixed inventory imports incorrectly showing cross-realm indicators (#85)
- **Cross-realm CSV parsing**: FP source strings (Player Inventory) no longer trigger cross-realm detection
- **EditBox focus**: Click anywhere on paste area background to focus (#93)

## v0.6.2

### TSM Rejection Handling (#38)
- **Auto-skip below threshold**: When opening the AH, items below TSM's min price are automatically detected and handled
- **Realm-mate reassignment**: Below-threshold items are reassigned to another character on the same realm when available, based on priority settings
- **Skip + log**: When no alternate character exists, items are skipped with full TSM reason (price, threshold, operation name) and logged
- **Log entries for rejections**: Skipped items appear in the Log page with "Skipped" status and TSM reason in tooltip
- **Setting**: "Auto-handle TSM rejections" checkbox in Settings (on by default)

### Bug Fixes
- **Multi-post quantity inflation**: Fixed CheckForPosts logging inflated posted quantities when multiple to-do tasks share the same item type (#54)

## v0.6.2-alpha.4

### Bug Fixes
- **TSM detected characters overflow**: section now scrollable with max height — no longer spills below the window (#66)
- **TSM detected characters persist between tabs**: properly hidden on tab switch; TSM profile dropdown menu also cleaned up (#66)
- **Hidden characters still get to-do tasks**: Generator now skips ignored characters in both item pool building and task assignment (#67)
- **Auto-pull fails for shared AH realm-mate**: tasks route to the visible character instead of the hidden one, so auto-pull works correctly (#67)
- **Auto-import checkbox resets after logout**: setting now persisted to SavedVariables like Auto-generate (#68)
- **To-Do overview cannot scroll**: added explicit mouse wheel handling for TWW compatibility (#69)

## v0.6.1

### To-Do System (replaces Queue)
- **To-Do Generator**: two-column page — left column shows your item pool with filters (All, TSM Group, Auctionator List), right column builds your task list with priority controls and sort modes
- **To-Do List**: replaces the old Queue as the single source of truth for what to post, where, and in what order — tasks track steps (retrieve → post → collect) and advance automatically based on game events
- **Task deferral**: items not currently accessible (e.g., on another character's bank) are deprioritized — deferred groups sort to the bottom so you stop cycling through characters with nothing to do
- **Deposit subtasks**: tracks which character holds items that need depositing to warbank, shows "via CharName" source tags
- **Smart character ordering**: Next Steps sorts depositors before receivers
- **Auto-generate on import**: option to skip the Generator and auto-build a to-do list when importing deals
- **Import type tags**: to-do lists show their data source (Inventory Scan, Cross-Realm Flip, TSM Import, Auctionator Import) in headers

### TSM Integration
- **TSM settings page**: profile selector, per-item Auctioning operation resolution (postCap, duration, minPrice threshold)
- **TSM group filtering**: Generator "What to Sell" column filters items by TSM group tree with profile selection
- **TSM price columns**: AH Price column in To-Do and Generator tables with auto-update option
- **TSM threshold skip**: items below TSM minPrice are auto-skipped with reason shown in red
- **TSM character detection**: auto-detects characters from TSM data on login — add or dismiss on the Characters page

### Auctionator Integration
- **Auctionator settings page**: shopping list viewer with item counts
- **Auctionator list filtering**: Generator filters items by Auctionator shopping list

### Inventory & Scanning
- **Enhanced statuses**: Assigned (green) / Posted (yellow, shows "AH: realm") / Check AH (orange, expired) / Unknown (gray) / Ignored (red) — replaces old Queued/Posted/Untracked/DNT labels
- **Live inventory tracking**: inventory DB updates in real-time on every item movement
- **Bank quantity reconciliation**: fixes inflated item counts from stale location data
- **Battle pet detection**: proper handling via |Hbattlepet: pattern and C_PetJournal lookup

### Export
- **Export page**: inline tab with live scan (Bags/Bank/Warbank/All) and Saved All from DB
- **Export filters**: filter by Everything, TSM Group, or Auctionator List
- **Export formats**: FlippingPal CSV and AAA JSON output

### Characters & Realms
- **AH cluster grouping**: characters on connected realms show "Shared AH" with tooltip listing the full cluster and other characters — replaces the old "Dupe" label
- **Character ignore**: click to hide characters from task routing — visible O/X toggle
- **Manual sort order**: Shift+Right-click and Ctrl+Right-click to reorder
- **TSM character detection**: "Detected from TSM" section with Add/Dismiss/Add All buttons

### Automation
- **Auto-deposit to warbank**: new setting — when opening bank, deposits items needed by other characters
- **Gold withdrawal refactor**: fee calculation extracted into reusable functions (CalculatePostingFees, CalculateRequiredGold) for future buy-task support
- **Configurable bank tabs**: choose which bank/warbank tabs to scan and pull from

### UI & Polish
- **Sidebar navigation**: TSM-style dark theme with section headers (To-Do, Tools, Integrations, System)
- **Sortable scroll tables**: click column headers to sort ascending/descending
- **Mini overlay**: compact draggable overlay with deposit/mail detail, expiring auction timers
- **Custom artwork**: addon icon, banner, and logo
- **Import preview**: shows new/update/duplicate with reasons (same realm, connected realm, duplicate in paste)
- **Text overflow fix**: table cells clipped to column bounds

### Under the Hood
- **Consolidated item matching**: unified 4-tier matching (key → ID → name → fuzzy) across all systems
- **Schema versioning**: migration framework for SavedVariables upgrades
- **Error handling**: all C_Item/C_Container calls wrapped in pcall
- **Accent-insensitive realm matching**: handles German/EU realm names
- **Diagnostic export**: `/fq state` for support conversations

---

## v0.5.0
- Partial post detection: posting fewer than queued quantity keeps remainder in queue
- Mail scan updates: detects expired/cancelled auction returns, marks as collected
- State recovery: discovers pre-existing AH auctions not tracked by the addon
- Live auction expiry timer: 60s ticker auto-marks expired auctions, chat notifications
- Consolidated item matching: unified 4-tier matching (key → ID → name → fuzzy)
- Configurable batch size: settings slider for warbank auto-pull batch size
- Accent-insensitive realm matching: handles German/EU realm names
- Warbank batching rewrite: event-driven 5-item batches with error detection
- Configurable bank tab selection: choose which bank/warbank tabs to scan and pull from
- Error handling hardened: all C_Item/C_Container calls wrapped in pcall
- Release channels: alpha/beta/release via tag naming convention

## v0.4.1
- Custom addon icon and banner artwork
- Credits section in Settings page
- Settings redesigned: inline descriptions below each setting, section dividers, improved spacing
- Import preview shows dupe reason (same realm, connected realm, duplicate in paste)
- Import preview detects price changes as "update" instead of "duplicate"
- Queue:Add now applies updated prices on re-import
- Sold item tracking via AH mail scanning (invoice-based, no false positives from cancels)
- Log table Status column: Active, Sold, Expired, Done with color coding
- "Check AH" next step clears when AH is opened on that character
- Login message shows expired auction alerts
- Next Steps gold values match "realms needing a character" counts (warbank-backed only)
- Realm "..." suffix from FP website no longer causes false dedup
- Gold values sort numerically (1.3k, 22.8k, 1.3m handled correctly)
- Hide mini view in combat (toggle in Settings, on by default)
- Mini view shows FQ icon in header
- Minimap button uses custom FQ icon
- AH fee estimate updated: 60% of vendor price (48h post), cap raised to 200g
- Dead code cleanup: removed Rows.lua, Sections.lua, LogPage.lua, trimmed UntrackedSection.lua
- DNT key fix: /fq dnt add now resolves item IDs from inventory

## v0.4.0
- Skip/unskip queue items: Shift+Right-click to skip items where AH price is too low (auto-unskips after 24h)
- Character tracking: gold, last login, class/level per character
- Auction expiry tracking with login alerts for soon-expiring auctions
- Characters page redesigned: Gold, Tasks, Auctions, Last Login, Status columns
- Multi-account support: add external realm coverage in Settings to exclude from "Create char" suggestions
- Mini view shows next steps (top 3 + "more" link)
- Post Now summary view with next steps when done posting
- Do Not Track dialog restyled to match dark theme
- Auto-pull from bank now prints which items were pulled
- Warbank rescanned on bank open for accurate task counts
- Gold withdrawal capped at 100g max (was overestimating AH fees)
- Click handlers use OnMouseDown for reliable modifier key detection
- CurseForge/Wago automated releases via GitHub Actions
- Version auto-detected from .toc (dev builds show "dev", releases show tag version)

## v0.3.0
- TSM-style UI overhaul: dark theme, side navigation, sortable scroll tables
- New pages: Post Now, Queue, Log, Inventory, Characters, Settings
- Characters page with scanned character overview and "realms needing characters"
- Settings integrated as in-window page (consistent styling)
- Minimap button with left-click (toggle) and right-click (settings)
- Queue table "Found On" column shows storage locations (bags, bank, warbank)
- Class-colored character names in Characters page

## v0.2.0
- Collapsible sections in queue view
- Posted items log with price comparison
- Do Not Track list for excluding inventory items
- Untracked inventory section (excludes soulbound/warbound)
- Mini view compact overlay with action icons
- FlippingPal comma CSV parser with RFC 4180 quoted field support
- Item ID column support for FP CSV exports
- Battle pet detection (name extraction, warbank scanning)
- Bind-type detection via tooltip scanning (Warbound Until Equipped)
- Sort by realm or item name
- Auctionator shopping list import
- Auto-pull queued items from bank
- Auto-scan bags on login

## v0.1.0
- Initial release
- Import from FlippingPal website copy-paste
- Import from semicolon CSV and tab-delimited formats
- Queue management with character routing
- Inventory scanning (bags, bank, reagent bag, warbank)
- Automatic post detection via AH bag monitoring

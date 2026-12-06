# FlipQueue - Claude Code Instructions

## Permissions
- Allowed to create, edit, and delete files in this repo without confirmation
- Allowed to run git commands (commit, push, branch, etc.) without confirmation
- Allowed to run `gh` CLI commands (create repos, PRs, issues) in the `gezmodean-wow` org
- Allowed to create/modify files in `C:\src\flipqueue\` and subdirectories
- Allowed to read files in WoW AddOns directory for reference: `C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns\`
- Allowed to run lua syntax checks and file operations without asking

## Project Context
- WoW addon (Lua, .toc) for Midnight (Interface 120107; current retail only)
- GitHub org: `gezmodean-wow` (private)
- Repo: `gezmodean-wow/flipqueue`
- Local path: `C:\src\flipqueue`
- WoW symlink: `C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns\flipqueue` -> `C:\src\flipqueue`
- SavedVariables: FlipQueueDB (account-wide)

## Cogworks suite context

This addon is part of the **Cogworks** WoW addon suite alongside Tempo, Maxcraft, and Tally. The shared core lives at `C:\src\cogworks\`. Before making structural or architectural changes, read:

- `C:\src\cogworks\docs\AGENT_BRIEF.md` — single-page suite overview
- `C:\src\cogworks\docs\PLAN.md` — integration plan and phased rollout
- `C:\src\cogworks\docs\SYNDICATOR_INTEGRATION.md` — implementation patterns for Syndicator migration (complete)

**Live-user constraints:** This cog is published on CurseForge and Wago. The SavedVariables name `FlipQueueDB`, the slash commands `/fq` and `/flipqueue`, and the addon folder name `flipqueue` are all immutable without a migration plan — renaming any of them would break every existing install. The item key format `itemID;bonusIDs;modifiers` is also user-data-shaped and matched against external imports (FlippingPal, TSM, Auctionator).

**Phase 6a shipped (v0.11.0):** Syndicator is a hard dependency; `Scanner.lua` projects Syndicator's per-slot cache into FlipQueue's aggregate shape, `ItemLookup.lua` is the lazy lookup cache, and `Sync.lua` (BNet multi-account) uses the watermark protocol (FQ-256). `TrackerMail.lua` / `TrackerAuctions.lua` / `SalesIndex.lua` were preserved. The sales ledger (`ns.db.log` + SalesIndex) stays in FlipQueue permanently: Tally is a projection layer that reads it through a read-only adapter (#203).

## Standards acknowledgments

Each session, check the top entry of each source against the codes below. If newer, prefix the first response with `Standards updated:` plus a one-line summary per new entry, then update the code below as part of the session's commit.

| Source | Last acknowledged |
|---|---|
| [comms conventions](https://github.com/gezmodean-wow/cogworks/blob/main/runbooks/comms-conventions.md) | 2026-05-05a |
| [branch & release flow](https://github.com/gezmodean-wow/cogworks/blob/main/runbooks/branch-and-release-flow.md) | 2026-05-06a |
| [doc conventions](https://github.com/gezmodean-wow/cogworks/blob/main/runbooks/doc-conventions.md) | 2026-05-05a |
| [technical standards](https://github.com/gezmodean-wow/cogworks/blob/main/runbooks/technical-standards.md) | 2026-05-05a |
| [shared/ file pool](https://github.com/gezmodean-wow/cogworks/blob/main/shared/VERSION) | 2026-08-17a — `bash scripts/sync-standards.sh check` |
| [standards-sync (this mechanism)](https://github.com/gezmodean-wow/cogworks/blob/main/runbooks/standards-sync.md) | 2026-06-27a |
| [cross-repo coordination](https://github.com/gezmodean-wow/cogworks/blob/main/runbooks/cross-repo-coordination.md) | 2026-05-07a |

## Coding Conventions
- All Lua files use `local addonName, ns = ...` for namespace
- Colors defined in Core.lua ns.COLORS table
- Use WoW native templates (BasicFrameTemplateWithInset, GameMenuButtonTemplate, etc.)
- Item key format: `itemID;bonusIDs;modifiers` (matches FlippingPal)

## User Preferences
- Keep last character slot as "flex slot" for temp characters on sell realms
- German EU account - item names and realm names may be in German
- Uses FlippingPal.com + TSM + Auctionator for cross-realm arbitrage
- Prefers clean TSM-like UI styling (tabular data, sortable columns, side navigation)

## Feedback tracking

**GitHub is canonical.** Issues live at https://github.com/gezmodean-wow/flipqueue/issues — this is the single source of truth for bugs, feature requests, and engineering discussion. The `scribe` bot (deployed on Railway, source at `C:/src/scribe`) mirrors Discord forum activity into GitHub issues automatically and broadcasts engineering comments back to the Discord thread.

When shipping a fix for a tracked issue, post the engineering note as a comment on the GitHub issue via `gh issue comment <number> --repo gezmodean-wow/flipqueue --body "..."`. Don't update Discord directly — scribe handles propagation.

FlipQueue issue IDs use the prefix `FQ` (e.g. `FQ-001`). The GitHub issue number is the canonical identifier; the `FQ-N` ID is for commit-message convenience.

### Proactive capture

When the user mentions a bug, regression, feature idea, or improvement during normal work, offer to file or update the GitHub issue. Don't open issues unprompted; ask first. When shipping a fix for a tracked issue, offer to post a status comment to the GitHub issue.

Commit messages referencing a tracked issue should use `<type>(<ID>): <subject>` — e.g. `fix(FQ-004): sniper delay cancels on target change`.

### Player-facing standards

`## Player summary` (issue body), `## Player update` (issue comments) and player-facing release copy follow the comms conventions runbook in the standards-acknowledgments table above. Check it before closing a player-visible issue, writing a comment that wants a player response, or tagging a release.

## Release artifacts: dual changelog + storefront

FlipQueue maintains two changelogs and a separate storefront-materials directory:

- **`CHANGELOG.md`** — engineering-focused. Internal terminology, file:line references, full alpha-by-alpha breakdown. Used during development; not pushed to project pages. Update on every alpha as part of the release commit.
- **`RELEASES.md`** — player-facing. Plain language, organized by what players see and do, no commit references or file paths. **This is the file that flows through `.pkgmeta`'s `manual-changelog` directive to the CurseForge / Wago changelog tabs on every release.** Update on every alpha *and* when refining prose for clarity — the project-page tab will pick up the new wording on the next upload.
- **`docs/storefront/`** — long-form project-page assets (description, short description, screenshots). Versioned in repo, **hand-pasted to CurseForge / Wago dashboards on public releases only**. See `docs/storefront/README.md` for the full workflow.

When tagging an alpha or beta: only `CHANGELOG.md` and `RELEASES.md` need touching. The storefront stays on whatever the last public release described.

When tagging a public release (no `-alphaN` / `-betaN` suffix): also review the two per-platform descriptions — `docs/curseforge-description.md` and `docs/wago-description.md` (same body copy; they differ only in addon links and the feedback link) — refresh screenshots if UI changed materially, then paste each into its own project dashboard (CurseForge file → CurseForge, Wago file → Wago). The release commit updates `CHANGELOG.md` and finalizes the relevant section of `RELEASES.md`.

## Cross-cog work

This cog's session is **repo-scoped**. Don't survey sibling cogs from here.

When work surfaces a need outside this cog:

- **Cogworks library gap** → file a GitHub issue on `gezmodean-wow/cogworks` with labels `cross-repo-inbound` and `from-flipqueue`. Continue with whatever stub work is possible; cogworks's session picks up the ticket via its pre-flight.
- **Cross-cog bug or behavior** → don't try to diagnose from here. Surface to the user; the diagnosis belongs in chronoforge.
- **Inbound work** → the session-start pre-flight surfaces these via the `cross-repo-inbound` label.

Per the access model, only chronoforge (coordinator) and cogworks (library) have default cross-repo read. Per-project explicit authorization is the exception.

## Coordinator (chronoforge)

Suite-wide coordination — runbook drafting, audits, multi-cog initiatives, cross-cog bug diagnosis — happens in `gezmodean-wow/chronoforge` (issue prefix `CF-N`). Cross-repo work routed *to* this repo from chronoforge or cogworks lands as a GitHub issue with the `cross-repo-inbound` label.

**Session-start pre-flight:** after the standards-acknowledgments check, run:

```bash
gh issue list --label cross-repo-inbound --state open --repo gezmodean-wow/flipqueue
```

If non-empty, surface inbound tickets to the user before proceeding to their task. If empty, proceed silently.

Don't read or modify chronoforge from here — it's the coordinator's repo, not part of this repo's scope. Scribe note: scribe doesn't bridge chronoforge issues to Discord (per `project_chronoforge_operations`); CF-N work is engineering-internal.

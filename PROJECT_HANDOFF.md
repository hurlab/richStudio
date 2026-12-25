# richStudio Project Handoff

## 1. Project Overview

Last updated: 2026-10-30 20:43 CDT. Last coding CLI used: **Codex**.
R Shiny application for enrichment, corrected richCluster clustering, scientific
visualization, saved sessions and exports. Conversation Korean; artifacts English.

- Authoritative worktree: `/home/juhur/.moai/worktrees/projects/richStudio/compact-workspace-layout`, branch `WT-compact-workspace-layout`.
- Pushed verification/docs baseline: `db3bd42d4fc1b3eea3cab5150644a34d3e2ba0a3`; session-close docs follow.
- Original entry: `/home/juhur/PROJECTS/20_libs/richStudio`. Its tracked handoff is historical; machine-local NEXT_SESSION.md points here. Do not switch/reset/stash the primary checkout.
- Superseded handoff is preserved in Git at db3bd42; history lives in PROJECT_LOG.md and archives. Do not dispatch completed work from historical pending lists.

## 2. Current State

Updated 2026-12-24.

- `origin/main` = `9f4cd8c1993189f414e0d1acdce3091bf015d6e9` (PR #8, fast-forward; plain wording for Run app-log outcomes).
- **Not yet deployed:** live is still `4a659f6`, release directory `richStudio-4a659f68…-20261107T204421Z` under `/opt/richStudio/releases/`; previous release `e22b285` kept. Server preflight passed for `9f4cd8c`; the owner runs the sudo deploy.
- Site https://hurlab.med.und.edu/richStudio/ ; SSH juhur@100.94.67.89.
- Shipped since 2026-10-30: reconciliation of the deployed compact-layout line with the workspace line (SPEC-WS-001..008), the UI restructure (SPEC-WS-013), species annotation packages with deploy-time library and runtime install (SPEC-WS-014), a custom-background self-check fix, per-species default gene ID type, and Run messages with gene-list selection kept after a run.
- richStudio pins richR 0.1.6. richR v0.2.1 is released (tag commit `1f10a29646e546047634de4426dedfcbfa9982b7`) and is not adopted.
- Records: SPEC-WS-001..008, 013 and 014 are marked completed. SPEC-WS-009..012 are unchanged.

## 3. Execution Plan Status

Statuses last updated 2026-12-24.

| Phase | Status | Current note |
|---|---|---|
| SPEC-WS-001..008 and reconciliation | Completed | On main |
| SPEC-WS-013 UI restructure (M0-M8) | Completed | Deployed at 141e095; owner-run unfamiliar-user sessions still open (OD-7) |
| SPEC-WS-014 annotation packages (M1, M2) | Completed | Deployed; live yeast runtime install observed |
| Follow-ups: gene ID default, Run messages | Completed | Deployed at e22b285 and 4a659f6 |
| Log-wording change 9f4cd8c | Merged, not deployed | Owner sudo deploy, then live check |
| richR 0.2.1 adoption (SPEC-WS-015) | Planned, SPEC not written | Measured 0.1.6-vs-0.2.1 comparison in progress; owner policy decision pending |
| SPEC-WS-009, 010, 012, 011 | Not completed | Order in section 4 |

## 4. Outstanding Work

All entries updated 2026-12-24, in order; reference PROJECT_LOG.md Session 2026-12-24.

1. Deploy `9f4cd8c` (owner sudo) and run the live check.
2. richR 0.2.1 adoption (SPEC-WS-015, not written yet).
3. SPEC-WS-009: figure controls, provenance-aware export.
4. SPEC-WS-010: clustering chooser, named run comparison.
5. SPEC-WS-012: legacy session bridge; starts with a proceed/hold measurement.
6. SPEC-WS-011, last: integrated usability, accessibility and release verification, including the owner-run unfamiliar-user sessions (SPEC-WS-013 OD-7, umbrella AC-012).

Known small items:

- Dot-plot title is clipped on the left at 1440 px.
- `design-system.spec.ts:803` zoom tests fail only under WSL.
- GitHub Actions stays disabled by owner decision; the local gate is used instead.
- Merged remote `WT-*` branches are not yet deleted (owner decision).
- SPEC-COMPACTUI-001 record reconciliation and its two local native-zoom launch failures (recorded 2026-10-30) have no later resolution in these records.

## 5. Risks, Open Questions, Assumptions

- **Open, 2026-12-24:** adopting richR 0.2.1 changes results in ways an argument cannot undo (adjusted p-value family, Reactome gene sets and ids, KEGG names/levels). This comes from a source-level analysis; the measured comparison is not finished.
- **Open, 2026-12-24:** owner decision on the adoption policy.
- **Open:** default gene ID types for the twelve species that were not installed on 2026-11-06 were not measured; they rely on the Run-time keytype check.
- **Open:** the cause of the one observed first Run click with no message was not determined. A silent exit on empty selection was found and now shows a message (4a659f6).
- **Note:** rolling back to a release without the annotation library (`141e095` or earlier) restores the "Package 'org.Hs.eg.db' is not installed" failure (`docs/quality/ws014-m1-deploy-record.md` section 6).
- **Standing:** agent prepares and verifies the deployment script; owner executes sudo on the server. Do not request, poll or wait for GitHub CI as a deployment gate. `.rds` session upload stays refused.

## 6. Verification Status

Evidence recorded 2026-11-05 to 2026-12-24; earlier runs are carried from their records, not re-run.

- `9f4cd8c`: full testthat from a clean export on richR 0.1.6, 4862 passed, 0 failed, 0 errors (4 NOT_CRAN-gated tests rerun with NOT_CRAN=true, passed). Server preflight PASS.
- Last recorded full browser gate (`94d6e6f`, SPEC-WS-014 M2): 189 passed, 3 failed (two WSL zoom cases and one timeout that passed on rerun).
- Live checks: WS-014 human GO/Reactome runs and yeast runtime install; `e22b285` yeast gene ID default; `4a659f6` empty-selection message, selection kept after run, app-log lines.
- Reports: `docs/quality/ws014-m1-deploy-record.md`, `docs/quality/ws014-m2-record.md`, `docs/quality/ux-review-2026-11-04-reconciled.md`.
- Retained local evidence: `~/PROJECTS/20_libs/richStudio_worktree_evidence_20261105/` and `..._20261107/`.
- Unobserved: live check of `9f4cd8c` (not deployed), a full browser gate on the follow-up commits (none recorded), measured richR 0.2.1 comparison results, unfamiliar-user sessions.

## 7. Restart Instructions

Last updated: 2026-12-24. Say **resume**. Read project-root NEXT_SESSION.md,
summarize in one line, CONFIRM before execution, verify its preconditions and
report drift.

Work from `origin/main` in a new worktree. The primary checkout's local main is
behind origin (do not switch/reset/stash it), and the compact-workspace-layout
worktree named in section 1 was removed on 2026-11-05. Read this handoff and the
newest log entry, then take section 4 in order. Do not deploy without the owner,
run GitHub CI, or repeat completed work as a default resume action.

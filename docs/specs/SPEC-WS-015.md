---
id: "SPEC-WS-015"
title: "Result-preserving adoption of richR 0.2.1"
version: "0.2.4"
status: in-progress
created: "2026-12-24"
updated: "2026-12-24"
author: "workspace planning team"
priority: P1
phase: "v0.1.7 target"
module: "R/, scripts/, tests/"
lifecycle: spec-anchored
tier: M
tags: "dependency, enrichment, reproducibility, deployment"
---

# SPEC-WS-015 — Result-preserving adoption of richR 0.2.1

Planning-only draft (Tier M; this single leaf document carries the requirements, plan and acceptance contract, as in [SPEC-WS-014](SPEC-WS-014.md)). No implementation or test completion is claimed. Related: SPEC-WS-014 (annotation library, cache, host preflight), [SPEC-WS-005](SPEC-WS-005.md) (background record), [SPEC-WS-013](SPEC-WS-013.md) (figure goldens).

**Revision note (v0.2.0, 2026-12-24).** Resolves plan-audit iteration 1 (FAIL 0.74, S1-S21; `/home/juhur/.moai/reports/richStudio/SPEC-WS-015/plan-audit-iter1.md`). Main changes: the Reactome golden is captured from the frame shape 0.1.6 really used; column names and `Term` are compared; the baseline order is enforced by file identity, a recorded commit and a no-squash merge; the host check covers annotation membership; every accepted difference has a scenario; the `renv.lock` header stays historical; `deploy-dependency-update.sh` is left untouched and documented as unusable. REQ-016, REQ-017 and AC-016 to AC-021 are added; existing ids keep their numbers.

**Revision note (v0.2.1, 2026-12-24).** Resolves plan-audit iteration 2 (PASS-WITH-DEBT 0.88, N1-N6; `plan-audit-iter2.md` in the same folder) and the lead addition N7. Main changes: the documents that recommend `renv::restore()` are named and get a note; M0 must record the 0.1.6 result for a missing `Pvalue`; M0 assertions are fixed; the host checks are more exact; and the host comparison now runs on the pushed branch commit before `main` moves, so an unlisted difference blocks the merge as well as the deploy.

**Revision note (v0.2.2, 2026-12-24).** GitHub Actions stays disabled by owner decision and is not a gate (`PROJECT_HANDOFF.md:54,65`). Every criterion that relied on a CI run now uses the local gate defined under Milestones.

**Revision note (v0.2.3, 2026-12-24).** Finding from the SPEC-WS-010 plan audit, confirmed in source (B13): a Legacy Kappa clustering run that combines an old and a new KEGG result stops with an R error when a renamed pathway is in both. D1 is corrected per engine, REQ-018 and OD-8 are added, and AC-002 and AC-017 now cover the engine calls. **OD-8 needs an explicit owner answer before M1.**

**Id convention.** Requirement and scenario ids appear in short form (`REQ-004`, `AC-004`); the full form in other documents is `REQ-WS-015-004` and `AC-WS-015-004`. File and line references are to `origin/main` `ad9bce2`.

## Problem and observable outcome

richStudio pins richR 0.1.6. richR 0.2.1 is released, but it changes the default significance rule and the set of terms over which p-values are adjusted. Moving the pin alone would silently change user results: on the mouse demo lists, one GO run drops from 112 rows to 0 and another from 1881 to 1197. Restoring the old cutoffs by argument is not enough, because adjusted p-values still shift.

After this leaf, richStudio runs on richR 0.2.1 and only that line, and the same input gives the same enrichment table as on 0.1.6: columns, rows, row order, numbers, gene strings and term keys. The known visible differences are named in this document, and each has an acceptance scenario. The equality is shown for the synthetic goldens and for the real-data combinations measured on the host; the combinations not measured are listed under OI-7.

## Measured baseline

Evidence files (outside the repository, on the lead's machine):

- **[IMPACT]** `/home/juhur/.moai/reports/richStudio/richr-021-impact-20261224.md` — source-level impact analysis; nothing executed.
- **[MEASURED]** `/home/juhur/.moai/reports/richStudio/richr-021-measured-20261224/` — `measure.R`, `compare.log` and the result tables `out/measure-0.1.6.rds`, `out/measure-0.2.1.rds`; run 2026-12-24 on the production host against the live release library and annotation library, mouse, SYMBOL, lists `deg_mouse1/2/3`.

**(source read)** marks an item read from source and not executed.

| # | Fact | Source |
|---|---|---|
| B1 | With its new defaults 0.2.1 returns fewer rows: GO(BP) 112 -> 0, 93 -> 41, 1881 -> 1197; KEGG 8 -> 0, 4 -> 3, 33 -> 20; Reactome 7 -> 0, 5 -> 5, 150 -> 47. | [MEASURED] `compare.log` |
| B2 | Passing only `pvalue = 0.05, padj = NULL` still loses GO terms (112 -> 99, 93 -> 91, 1881 -> 1766) and shifts `Padj` on every route (largest shift 0.175). | [MEASURED] `compare.log` |
| B3 | The **preserving call** reproduces 0.1.6 on all 9 route/list pairs: call with `pvalue = 0.05, padj = NULL, minGSSize = 1, maxGSSize = .Machine$integer.max`, then keep rows where `Pvalue < 0.05 & Annotated <= 500 & ((Significant >= 2 & Annotated >= 10) \| RichFactor == 1)`; for Reactome pass `annot[, c("GeneID","Annot")]`. `Annot`, `Annotated`, `Significant`, `RichFactor`, `FoldEnrichment`, `zscore`, `Pvalue`, `Padj` and `GeneID` are identical element by element, in the same row order. | [MEASURED] result tables. `compare.log` itself reports only row membership, `Pvalue`, `Padj` and term text; the other columns and the order were checked for this SPEC by reading both `.rds` files. |
| B4 | One KEGG row of 45 differs in label text: `04145` `Term` "Phagosome" -> "Phagocytosis", and the same row's `Level3`. | [MEASURED] result tables |
| B5 | Small terms matter: 13, 2 and 115 of the reported GO rows have fewer than 10 annotated genes (fully rich terms). 0.2.1 excludes them before adjustment; 0.1.6 kept them. | [MEASURED] result tables |
| B6 | **(source read)** Why: 0.1.6 adjusts over every overlapping term and then filters by size; 0.2.1 filters by size first. The default `padj` moved from `NULL` to `0.05`, "raw or adjusted" became "raw and adjusted", and `<` became `<=`. `minSize = 2`, `maxSize = 500` and `keepRich = TRUE` are unchanged defaults on the three methods the app calls. | [IMPACT]; richR `R/utils.R`, `R/richGO.R`, `R/richKEGG.R`, `R/enrich.R` at both tags |
| B7 | **(source read)** Reactome annotation: 0.1.6 `buildAnnot` returns `GeneID, Annot` (name); 0.2.1 returns `GeneID, Term` (R-HSA style id), `Annot` (name). Given a three-column frame, 0.1.6 would key by the second column, the id, so only the two-column shape represents 0.1.6 behaviour. In 0.2.1 pathways sharing a name are separate gene sets; NEWS gives 2845 human pathways versus 2836 gene sets in 0.1.x (18 pathways share 9 names). | [IMPACT]; richR `R/makeAnnot.R`, `R/utils.R` |
| B8 | **(source read)** `ggnetwork` in 0.2.1 also defaults to `padj = 0.05`, and with `padj = NULL` keeps `Pvalue <= 0.05` where 0.1.6 kept `Pvalue < 0.05`. App-computed tables never hold exactly 0.05, but uploaded tables can. A missing `Pvalue` is dropped by 0.2.1 at any cutoff; in 0.1.6 it became an all-`NA` row, which appears to stop the figure with a row-name error. Both versions keep at most 50 terms and draw only terms that share genes. | richR `R/ggnetwork.R` at both tags |
| B9 | **(source read)** App call sites: `R/deg_enrich.R:57` (`richGO`), `:59` (`richKEGG`), `:61` (`enrich`); `R/rr_network.R:26` and `scripts/measure-workspace-resources.R:106` (`ggnetwork`). The self-check at `R/enrichment_background.R:85-87` already states its cutoffs. The app reads only `@result` and `enrichmentInfo()` from an enrichment object. | re-read at `ad9bce2` |
| B10 | richR 0.2.1 declares `Depends: R (>= 4.6)` and adds `digest` and `jsonlite` to Imports (richStudio already imports both, and `renv.lock` has both). The workflow file names R 4.6.1 (`workspace-quality.yml:47`) and the development library mirrors it; the host runs R 4.6.2 with Bioconductor 3.23. | [IMPACT]; SPEC-WS-014 B1 |
| B11 | Identity: v0.2.1 is commit `1f10a29646e546047634de4426dedfcbfa9982b7`; the archive `richR_0.2.1.tar.gz` used in the host run has sha256 `69342d3f790e4e9c58ddc6cf7432c9094394791741326f6f1022b63fef11ddab`. | `git rev-parse`; [MEASURED] `status.log` |
| B12 | **(source read)** Saved results join new ones by text: `add_custom_gs` (`R/rr_hmap.R:54`) and `add_topterm_gs` (`:171`) merge by `Annot` and `Term`; `merge_genesets` (`R/rr_cluster.R:176`) merges by `Term` alone. | re-read at `ad9bce2` |
| B13 | **(source read, no run)** Effect of a renamed pathway on clustering. **Merge:** `merge_genesets` joins by `Term` and then builds `Annot` per row, so the pathway gives two rows with the same `Annot`. **Legacy Kappa:** `cluster_rich_r` calls `richR::richCluster` without `useTerm`, and richR runs `rownames(x) <- x$Annot`; R refuses duplicate row names, so the whole run stops with "Clustering failed: ...". The file is the same blob in both tags, so the cause is the changed label and not the engine. **Hierarchical and DAVID-style:** richCluster gets the separate inputs, joins them by `Term` and works by row position, so no error is expected. The pathway then counts as **two terms** with much the same genes, each with one dataset's p-value: it can enlarge a cluster, and with the hierarchical default of 2 minimum terms the pair can form a cluster on its own. | `R/rr_cluster.R:176, 203-216, 379-385, 475, 597`; richR `R/kappa.R:84-88` (`bbc364c` in v0.1.6 and v0.2.1); richCluster `a0d1f63` `R/merge_enrichment_results.R:140`, `R/cluster.R:163-176`, `R/david_cluster.R:59-71` |

**Not measured, therefore not assumed:** every species except mouse; GO CC and MF; gene ID types other than SYMBOL; a custom background through the preserving call; network figures on 0.2.1; the small-term clause on real KEGG and Reactome rows (no such row in the sample); which existing tests fail after the pin moves. M1 covers the custom background, network and small-term clause with synthetic goldens. M2 measures human, rat and mouse with SYMBOL and GO BP only. The rest stays unmeasured and is disclosed in OI-7.

## Recorded decisions

Lead defaults of 2026-12-24. The owner can override any row at kickoff.

| ID | Decision | Status |
|---|---|---|
| OD-1 | Result-preserving adoption. For the same input, results equal the 0.1.6 results (rows, order, numeric columns, keys). The new significance defaults and `Padj` family are not adopted. | Lead default, owner-overridable |
| OD-2 | One supported richR line: floor `richR (>= 0.2.1)`, pin per B11. No dual-version code paths. | Lead default, owner-overridable |
| OD-3 | Baseline first: goldens produced on 0.1.6 land in their own commit before any pin or code change. `main` is moved by fast-forward only, to the same commit that passed the host checks; the branch is never squashed or rebased, so the commit graph keeps the order and the tested commit is the released one. | Lead default, owner-overridable |
| OD-4 | Accepted visible differences are listed (next section), and each has a scenario. The R floor rises: `DESCRIPTION` `R (>= 4.0.0)` -> `R (>= 4.6.0)`. The `renv.lock` header (R 4.5.2, Bioconductor 3.22, five 3.22 repository URLs) stays as it is: the Bioconductor package records are 3.22 records, so a 3.23 header would contradict them. Only the richR record changes. The cost is that `renv::restore()` no longer works as an install route, although `README.md` and `DEPLOYMENT.md` recommend it; both get a note (REQ-017, OI-4). | Lead default, owner-overridable. **Owner confirmation needed at kickoff for D1**, together with OD-8. |
| OD-5 | Reactome keeps name keys. The adapter runs in the enrichment route and is never written into the annotation cache. | Lead default, owner-overridable |
| OD-6 | Both `ggnetwork` call sites pass `padj = NULL`. REQ-006 adds the strict `Pvalue < 0.05` boundary in the app, because `padj = NULL` alone does not restore it (B8). | Lead default, owner-overridable; the boundary is added by this SPEC |
| OD-7 | `scripts/deploy-dependency-update.sh` is not bumped. It is left untouched and documented as unusable on R 4.6; its own check at line 202 already refuses any R other than 4.5.2. This is the smaller change: one documentation note, no script edit. | Lead decision |
| OD-8 | What happens when a Legacy Kappa run combines KEGG results with old and new labels (B13)? Options and cost are in the next table. | **Open: needs an explicit owner answer before M1.** Lead default: (a) |

| OD-8 option | What the user gets | Cost |
|---|---|---|
| **(a) Stop with a clear message** (lead default) | Before the Kappa call the app checks the merged table for repeated `Annot`. If it finds any, the run stops with a message that names the pathways and says to run the old gene list again on the current version. | One small check in `cluster_rich_r` (`R/rr_cluster.R:370-385`) and tests. The user must still have the old gene list. Hierarchical and DAVID-style runs still count the pathway twice. |
| (b) Join rows that share an `Annot` | The run works and the pathway is one term. | Changes the scientific merge for every engine and every input with a repeated `Annot`. `merge_genesets` alone is not enough: richCluster joins the separate inputs by `Term` itself, so those would need changing too. Needs its own goldens and a rule for which label to show. SPEC-WS-010 OD-6 suggests a separate SPEC for this. |
| (c) Leave the R error | The run stops with a raw R message about duplicate row names. | No code. The user cannot tell what is wrong or what to do. |

**Files and SPEC-WS-010.** `R/rr_cluster.R` is shared with SPEC-WS-010, which lists the same regions (read at its v0.3.0, `024186e`). This leaf, M1, option (a): `cluster_rich_r` (370-385) only. SPEC-WS-010, M2: the filter in `cluster_hierarchical` (481-498) and `get_clustering_methods` (844-911). The regions do not overlap. Either leaf may merge first; the second one takes in the first and reruns the clustering tests of both. If the owner picks option (b), the merge itself changes, so OD-6, the card counts and AC-001a of SPEC-WS-010 are revised before its M2 starts.

### Accepted visible differences

| # | Difference | Effect on users | Scenario |
|---|---|---|---|
| D1 | KEGG label text (`Term`, `Level3`, `Level2`) follows richR's refreshed names: 12 pathways renamed, 11 `Level3` values and 1 `Level2` value changed. A pathway new to the bundled table (21 added) shows its name instead of its bare id, and one missing from the table (including `03269`, removed) shows the annotation's own label instead of its id. | The new label is shown. The numbers of one enrichment result do not change. The effect shows when a saved pre-adoption KEGG result is **combined** with a new one and a pathway whose `Term` changed is in both (B12, B13; source read, to be observed in M0 and M1). **Heatmap:** two rows for that pathway. **Hierarchical and DAVID-style clustering:** the run completes, but the pathway counts as two terms, which can change clusters. **Legacy Kappa clustering:** the run cannot complete; without handling it ends in an R error (OD-8). This failure is not accepted as a silent difference: REQ-018 gives it a defined outcome. | AC-011, AC-017 |
| D2 | Annotation cache entries are rebuilt once: the key contains the richR version (`R/annotation_cache.R:82`). | None after the deploy, which pre-warms the five pre-installed species. The first run of another species builds its annotation again. | AC-018 |
| D3 | The recorded engine version in result provenance and saved projects reads 0.2.1. | Intended. | AC-018 |
| D4 | R below 4.6 is no longer supported, and `renv::restore()` can no longer install the project as a whole (OI-4). | Local installs need R 4.6 and another install route, which the notes in `README.md` and `DEPLOYMENT.md` name. The development library and the host already use R 4.6 and do not restore the lock. | AC-009, AC-021 |
| D5 | Network figure for an uploaded table with missing `Pvalue` values. 0.2.1 drops those rows at any cutoff, so 0.1.6 behaviour cannot be reproduced through `ggnetwork`. | The figure is drawn from the remaining rows. By source reading 0.1.6 failed on such a table; M0 records what it really does. | AC-019 |

## Design

**One place for the old rule.** One internal helper in `R/deg_enrich.R` owns the preserving arguments and the row filter of B3. All three calls in `shiny_enrich` go through it. It returns the richR object with `@result` filtered, so `enrichment_background_record()` keeps working. A comment states that other slots stay as richR returned them, and that the constants (0.05, 500, 10, 2) reproduce richR 0.1.6.

**Reactome adapter.** In `shiny_enrich`, when `anntype` is Reactome and the annotation has all of `GeneID`, `Term` and `Annot`, the annotation data is reduced to `GeneID` and `Annot` before the call. For an `Annot` object this replaces its `@annot` slot and keeps the object, so species, key type and provenance survive; the host measurement of B3 used the plain data-frame form, so the goldens and AC-013 cover the object form. An annotation without a separate label column (existing fixtures) passes unchanged. The cache keeps what `buildAnnot` returned.

**Network.** `rr_network()` removes rows with `Pvalue >= 0.05` before calling `ggnetwork(..., padj = NULL)`; rows with a missing `Pvalue` are then dropped by richR itself (D5). The gene list is still derived from the full table, as today.

**Combined KEGG labels (OD-8 (a)).** `cluster_rich_r` checks the merged table for repeated `Annot` before it calls richR, whatever the cause of the repeat. The job panel shows only the first line of an error and at most 300 characters (`workspace_jobs_error_summary`, `R/workspace_jobs.R:219-265`), so the message is one line, gives the advice first, then the first two pathways with both labels and the number of others. The merge, the other two engines and richR stay unchanged.

### Pin and version sites

All verified at `ad9bce2`.

| File | Lines | Change |
|---|---|---|
| `DESCRIPTION` | 25, 33, 76 | R floor, richR floor, Remotes commit |
| `renv.lock` | 6209-6266 | richR record only, regenerated from the 0.2.1 `DESCRIPTION` (version, title, `Depends`, `Imports` with `digest` and `jsonlite`, no `LazyData`, `RemoteRef`, `RemoteSha`); the header at 1-33 is unchanged |
| `inst/application/app.R` | 83, 88, 89, 92 | minimum version, message text, two install commands |
| `R/home_tab.R` | 231 | "richR (0.1.5+)" -> "richR (0.2.1+)" |
| `.github/workflows/workspace-quality.yml` | 82 | archive URL and sha256; the file stays correct although Actions is disabled |
| `scripts/build-dev-rlib.sh` | 13, 14 | archive URL and sha256 |
| `scripts/deploy-r46-release.sh` | 30, 31, 278, 281, 286, 330, 347 | URL, sha256, four file names, expected version |
| `docs/DEPENDENCY_RUNTIME.md` | 3, 9, 13, 29, 33, 49 | current pin, identity table, historical-lock note (OI-4), download URL and asset size (29, 33) and dev library text (49), which still say 0.1.5 |
| `docs/DEPENDENCY_DEPLOYMENT.md` | top of file | note of OD-7: the script is unusable on R 4.6; use `scripts/deploy-r46-release.sh` |
| `README.md` | 28-34, 50, 154 | "Using renv" is no longer the recommended route: a note at both `renv::restore()` places says that the lock cannot be restored as a whole and what to use instead. On Linux that is `scripts/build-dev-rlib.sh` with `scripts/dev-r.sh`; elsewhere it is "Manual Installation" on R 4.6. Line 50, which that section uses, gets the B11 commit |
| `DEPLOYMENT.md` | 13; top of file; 51, 74, 103, 122, 209 | R floor text; one note at the top, before the first section: the `renv::restore()` steps below and `scripts/deploy.sh` belong to the older route and cannot be used from this release on; use `scripts/deploy-r46-release.sh`. The listed steps stay as they are |
| `.lintr` | 15 | R floor text |
| `tests/testthat/test-baseline-native-coverage.R` | 5 | version string |
| `tests/testthat/test-dependency-integration.R` | 131, 132, 178, 180, 184, 202, 203, 268, 290, 291; 294, 302, 305, 307 | version strings; the synthetic "wrong version" moves from `0.1.7` to a version above the new floor (`0.2.2`), otherwise the package loader rejects it before the identity check runs |
| `tests/testthat/test-workspace-navigation.R` | 212 | UI text |

Left alone on purpose: `scripts/deploy-dependency-update.sh` (OD-7); `scripts/deploy.sh`, whose restore step (line 134) stops the deploy and puts the snapshot back when it fails (documented, OI-4); `test-annotation-packages.R:461` and `test-project-manifest.R:18,65,112,365` hold version strings of saved older records; `docs/DEPENDENCY_DEPLOYMENT.md:9` and dated reports describe past work.

## Milestones

| Milestone | Priority | Scope | Files | Acceptance |
|---|---|---|---|---|
| M0 Goldens on 0.1.6 | High | Synthetic annotation fixtures, golden tables and network values, the 0.1.6 behaviour for a missing `Pvalue` (D5), the clustering behaviour of each engine on combined KEGG results (B13), the comparison helper, and the test that reproduces the goldens on 0.1.6. Own commit; no change under `R/`, `inst/`, `scripts/`, `.github/` or any pin. **M0 commit: not yet created** (the lead writes its 40-character SHA here in a SPEC patch before M1 starts). | New: `tests/fixtures/richr-adoption/` (annotation frames, queries, goldens as TSV and JSON, README with the capture command), `tests/testthat/helper-richr-adoption.R`, `tests/testthat/test-richr-adoption.R` | AC-001, AC-002, AC-016 (a) |
| M1 Pins, code and tests on 0.2.1 | High | Preserving helper, adapter, network, the Legacy Kappa check (OD-8), every pin site, changed tests, host comparison script. | Every file in the pin table; `R/deg_enrich.R`, `R/rr_network.R`, `R/rr_cluster.R` (`cluster_rich_r` only), `scripts/measure-workspace-resources.R`; `NEWS.md`; `tests/testthat/test-enrichment-background.R` (288-296), `test-richr-adoption.R`, new `tests/fixtures/richr-adoption/accepted-label-changes.tsv`; new `scripts/measure-richr-adoption.R` | AC-003 .. AC-012, AC-016 (b), AC-017 .. AC-019, AC-021 |
| M2 Host checks, merge and deploy record | High | On the pushed branch commit: preflight, refusal checks and 0.1.6-versus-candidate comparison on the host. Then fast-forward `main` to that same commit, the owner's separate sudo deploy, and the record. | New: `docs/quality/ws015-deploy-record.md`; `PROJECT_HANDOFF.md`, `PROJECT_LOG.md` | AC-013 .. AC-015, AC-016 (c), AC-020 |

**M0 commit (recorded by the lead, 2026-12-24):** `207078a71a86fb651a83d3c30aaa6ce6b789d422`, parent `797dbbb`, `tests/` only; captured on richR 0.1.6 (full suite 4979 passed, 0 failed, 0 errors, 4 skipped). OD-8 answered by the owner at kickoff: option (a). `origin/main` advanced to `246a37a` (session JSON parser fix) after the branch base; it is merged into this branch before M1 so that `main` can be fast-forwarded to the candidate.

M1 starts after the M0 commit exists, its SHA is recorded above and the owner has answered OD-8 (an answer other than (a) first changes REQ-018 and AC-017 in a SPEC patch); M2 starts when M1 is complete on the pushed branch, the local gate (below) has passed on that commit, the independent review has passed and AC-016 (c) holds. No step requests, polls or waits for a GitHub Actions run. **The candidate** below means this commit. Any later commit before the merge, including a fix, an owner decision written into this document or a merge of a newer `main`, makes a new candidate, and the M2 checks run again on it; the local gate is repeated too unless the new commit changes only `docs/` or `*.md` files. One implementer owns the leaf in its own worktree; the reviewer is someone else. **Frozen after M0:** everything in `tests/fixtures/richr-adoption/` except `accepted-label-changes.tsv`, and `helper-richr-adoption.R`. In `test-richr-adoption.R`, M1 only adds lines: M0 assertions are not changed or removed (REQ-012), so they are written to hold on both versions. The helper therefore supports the accepted-label file from the start and treats a missing file as empty.

Local libraries: `~/.local/share/richStudio/rlib-r46-ci-richr016` (0.1.6) for M0 and `rlib-r46-ci-richr021` (0.2.1) for M1, selected with `RICHSTUDIO_DEV_RLIB`. The default `rlib-r46-ci` still holds 0.1.5 and must not be used for either.

**Local gate.** It has two parts, run by the lead on one commit; the record names the commit, the `dev-r.sh` identity line and the totals. `<rlib>` is the library above for the milestone and `<lib>` an empty scratch library.

1. **R suite** (M0 on 0.1.6, M1 on 0.2.1), from a clean export and not from the worktree:
   - `git archive <sha> | tar -x -C <export>`, then in `<export>`, with `RICHSTUDIO_DEV_RLIB=<rlib>`: `scripts/dev-r.sh R CMD INSTALL --no-docs --library=<lib> .`
   - `scripts/dev-r.sh env R_LIBS=<lib>:<rlib> R_LIBS_USER=<lib>:<rlib> Rscript --vanilla -e 'testthat::test_dir("tests/testthat", package = "richStudio", load_package = "installed")'`. The inner `env` is needed because `dev-r.sh` sets both variables to `<rlib>` alone.
   - The tests that start processes are skipped by default (`test-annotation-cache.R:315,375,400`, `test-annotation-packages.R:475`). The same command with `NOT_CRAN=true` added to `env` and `filter = "annotation-(cache|packages)"` runs them.
   - Pass: 0 failed and 0 errors in both runs, and no skip in the second. Every skip in the first run is one of those four.
2. **Browser gate** (M1): `bash scripts/test-workspace.sh browser` in a clean checkout of the commit after `npm ci`. This installs the package, runs the render measurement and then `npx --no-install playwright test` (`playwright.config.ts`, specs in `tests/e2e/`). As in the browser step of `workspace-quality.yml`, the inherited R variables are unset first; `R_LIBS_USER` and `WORKSPACE_DEPENDENCY_LIBRARIES` are `<rlib>`; `RENV_CONFIG_AUTOLOADER_ENABLED=FALSE`; `WORKSPACE_ARTIFACTS` is a scratch folder; and `TMPDIR` is a real subfolder of `WORKSPACE_RUNS_ROOT`.
   - Pass: no failure except `design-system.spec.ts:803` (native zoom) in the two projects, which cannot start its browser under WSL; it is recorded as a gap, never as a pass. Any other failed test must pass when its spec file is rerun on the same commit, and both results are recorded.

## GEARS requirements

### M0

- **REQ-001** The M0 commit shall contain golden enrichment tables and network figure values produced on richR 0.1.6 through the app's own functions, shall precede every commit that changes a richR pin or a richR call, and shall keep that position and its frozen files up to and including the commit that becomes `main`.
- **REQ-002** The golden inputs shall cover, for each of GO, KEGG and Reactome, terms with fewer than 10 annotated genes (fully rich and not), terms with more than 500, a single-gene fully rich term, and rows whose `Padj` exceeds 0.05; one input shall use a custom background; and the Reactome input shall be stored as two frames from one source with real R-HSA identifiers and names, two identifiers sharing a name: the three-column frame `GeneID, Term, Annot` that 0.2.1 builds, and its `GeneID, Annot` projection, which is what 0.1.6 built and from which the golden shall be captured.

### M1

- **REQ-003** When an enrichment runs, the enrichment route shall return the same column names and order, rows, row order, numeric values, `GeneID` strings and `Annot` keys as richR 0.1.6 returned for the same input on GO, KEGG and Reactome, and the same `Term` text on GO and Reactome.
- **REQ-004** The old significance and term-size rule shall be defined in exactly one internal helper, used by all three richR enrichment calls.
- **REQ-005** When the user supplies a custom background, the enrichment route shall return the 0.1.6 table for that background and shall record the same background counts.
- **REQ-006** When a network figure is drawn, the network function shall select terms by raw `Pvalue < 0.05` alone, excluding a value of exactly 0.05, and both `ggnetwork` call sites shall pass `padj = NULL`.
- **REQ-007** When a Reactome annotation carries separate identifier and name columns, the enrichment route shall key results by pathway name, and the annotation cache shall store the annotation as richR built it.
- **REQ-008** The project shall support one richR line: every site in the pin table shall name 0.2.1 with the identity of B11, and no code shall branch on the richR version to change results.
- **REQ-009** The package metadata shall state `R (>= 4.6.0)` in `DESCRIPTION` and the 0.2.1 richR record in `renv.lock`, and shall leave the `renv.lock` header unchanged.
- **REQ-010** The deploy, CI and development-library scripts shall refuse a richR archive whose sha256 differs from the pinned value, and the deploy shall refuse a release whose installed richR is not 0.2.1.
- **REQ-011** Where a KEGG label differs from the golden, the test suite shall accept it only when the pathway, column, old text and new text are listed in the accepted-label file.
- **REQ-012** The existing test suite shall pass on richR 0.2.1 with no assertion removed or loosened, except the changes named in the pin table and the `shiny_enrich` contract test, which shall compare against the preserving call instead of a bare richR call. The assertions that M0 puts in `test-richr-adoption.R` shall stay unchanged; later work shall only add to that file.
- **REQ-016** The test suite shall demonstrate each accepted difference D1, D2, D3 and D5 as described in this document, and the user-facing note for D1 shall be in `NEWS.md` and shall state the effect for heatmaps and for each clustering engine.
- **REQ-018** When a Legacy Kappa run receives a merged table in which two or more rows share an `Annot`, the app shall stop the run before the richR call with a message that names the affected pathways with their labels and tells the user to run the older gene list again on the current version, and shall leave previous results unchanged. (OD-8 (a))
- **REQ-017** The deployment documentation shall state that `scripts/deploy-dependency-update.sh` cannot run on R 4.6 and shall name `scripts/deploy-r46-release.sh` instead; the script itself shall stay unchanged. `README.md`, `DEPLOYMENT.md` and `docs/DEPENDENCY_RUNTIME.md` shall state that `renv.lock` cannot be restored as a whole and shall name the install route to use instead.

### M2

- **REQ-013** Before `main` is moved, the host verification shall compare 0.1.6 with the candidate on the production host, against one annotation library, for human, rat and mouse on GO BP, KEGG and Reactome with SYMBOL ids, plus one human custom-background run: both the annotation membership and the tables returned by the app's enrichment route.
- **REQ-014** When the host comparison finds a difference other than an accepted difference, including a different order among rows with equal p-values, the verification shall exit non-zero, and the candidate shall be neither merged to `main` nor deployed until the owner accepts that named difference in the decisions table, or a fix is committed to the branch, and the checks pass on the new candidate.
- **REQ-015** The deploy record shall contain the release commit, archive sha256, preflight result, comparison output and rollback target, and shall mark the sudo deploy as an owner step.

## Binary acceptance scenarios

"0.1.6 library" and "0.2.1 library" are the two development libraries named under Milestones.

### M0

**AC-001** (REQ-001) Given the M0 commit and the 0.1.6 library, when `tests/testthat/test-richr-adoption.R` runs, then it passes with no skips and the `dev-r.sh` identity line reads `richR 0.1.6`; and `git show --stat <M0>` lists only paths under `tests/`; and part 1 of the local gate passes on the M0 commit with the 0.1.6 library.

**AC-002** (REQ-002) Given the fixtures on 0.1.6, when the coverage block of `test-richr-adoption.R` runs, then it asserts that each class named in REQ-002 is present; that the two-column Reactome frame equals the three-column frame reduced to `GeneID, Annot`; that the Reactome golden's `Annot` holds names, with the shared name as exactly one row; and that every KEGG fixture pathway is in the label table of both richR versions (the id list is committed), with `04145` among them. The frozen fixture README holds the observed 0.1.6 result of `rr_network` for the golden network table with one added row whose `Pvalue` is missing: the figure values or the verbatim error text, with the command that produced it. This result is recorded there and not asserted in a test, because it does not hold on 0.2.1.

The fixtures also hold three small KEGG result tables for clustering: list A with old labels, list B with old labels, and list B again with the new label of `04145` and nothing else changed. A and B both contain `04145`, and their p-values and genes let every engine return at least one cluster containing `04145` for A plus B with old labels. On 0.1.6, `workspace_cluster_compute` runs with each of the three engines on "A + B old" and on "A + B new". The "A + B old" cluster tables are goldens, asserted by the test. The "A + B new" outcomes (cluster table or verbatim error text) go into the README, with the command, and are not asserted. If Legacy Kappa does not fail there, B13 is wrong: the work stops and OD-8 is reopened.

**AC-016** (REQ-001) Checked in three parts: (a) closes M0, (b) closes M1, (c) must hold before M2 starts. Given `BASE` = `ad9bce2` and the recorded M0 SHA: (a) when `git diff --exit-code BASE <M0> -- DESCRIPTION renv.lock R inst scripts .github` runs, then it exits 0, and `git log --format=%H BASE..<M0> -- <same paths>` prints nothing, and the SHA in the milestone row equals `<M0>`; (b) at the M1 head, `git diff --exit-code <M0> HEAD -- tests/fixtures/richr-adoption tests/testthat/helper-richr-adoption.R ':!tests/fixtures/richr-adoption/accepted-label-changes.tsv'` exits 0; (c) with `<candidate>` the pushed branch head, `git merge-base --is-ancestor <M0> <candidate>` exits 0.

### M1

**AC-003** (REQ-003) Given the 0.2.1 library and the frozen M0 files, when `test-richr-adoption.R` runs `shiny_enrich` for each route (Reactome with the three-column frame), then `expect_identical` holds for column names and order, row count, row order, `Annot`, `Annotated`, `Significant` and `GeneID`, and for `Term` on GO and Reactome; on KEGG `Term`, `Level1`, `Level2` and `Level3` are identical except for rows in the accepted-label file; `RichFactor`, `FoldEnrichment`, `zscore`, `Pvalue` and `Padj` are equal within 1e-12; and an input with no reportable term returns a zero-row table with the golden's column names and types. As a negative control, a call with only `pvalue = 0.05, padj = NULL` differs from the golden on every route.

**AC-004** (REQ-004) Given the M1 tree, when `git grep -nE 'richR::(richGO|richKEGG|enrich)\(' -- R` runs, then it prints exactly four lines: three inside the helper in `R/deg_enrich.R` and the self-check in `R/enrichment_background.R`; and in `R/deg_enrich.R` each of `integer.max`, `<= 500`, `>= 10`, `>= 2` and `Pvalue < 0.05` occurs on exactly one line, inside the helper.

**AC-005** (REQ-005) Given the custom-background golden, when `run_enrichment_jobs` runs on 0.2.1, then the table equals the golden under the AC-003 rules and the background record equals the golden record in every field except the richR version (`test-richr-adoption.R`).

**AC-006** (REQ-006) Given a golden table of at most 50 terms that all share genes, with rows at `Pvalue` 0.049 and exactly 0.05, rows with `Padj` above 0.05 and no missing value, when `rr_network` runs on 0.2.1, then the drawn terms are exactly those with `Pvalue < 0.05`, and node and edge values equal the M0 golden; `test-ui-baseline.R` passes against the unmodified `figure-values.json`; and `git grep -n 'ggnetwork(' -- R scripts` shows `padj = NULL` on both calls.

**AC-007** (REQ-007) Given the three-column Reactome frame of M0, as a data frame and as an `Annot` object, when `shiny_enrich` runs on 0.2.1, then the table equals the golden captured from the two-column frame, `Annot` and `Term` hold pathway names, the shared name is one row, joining the result with the golden as a saved table through `add_topterm_gs` and `merge_genesets` gives one row per pathway, and a cached copy of the annotation still has its three columns (`test-richr-adoption.R`).

**AC-008** (REQ-008) Given the M1 tree, when `git grep -nE 'cd058a6|a88cfa6d|richR_0\.1\.6|richR = "0\.1\.6"|richR \(>= 0\.1|richR \(0\.1|"richR"\) >= "0\.1|richR 0\.1\.5 or' -- . ':!docs' ':!PROJECT_*' ':!logs' ':!tests/testthat/test-annotation-packages.R' ':!tests/fixtures/richr-adoption' ':!scripts/deploy-dependency-update.sh'` runs, then it prints nothing; the same check over `docs/DEPENDENCY_RUNTIME.md` shows 0.1.6 only as the previous pin; and `git grep -n 'packageVersion("richR")' -- R inst` shows no use that selects between result paths.

**AC-009** (REQ-009) Given the M1 tree, when the reviewer parses `DESCRIPTION` and `renv.lock`, then `Depends` is `R (>= 4.6.0)`; the lock's richR record has `Version` `0.2.1` and `RemoteSha` equal to the B11 commit; and the lock's `R` and `Bioconductor` entries equal those at `ad9bce2`.

**AC-010** (REQ-010) Given the scripts, when `bash -n` runs on the two edited shell scripts, then it exits 0; `sha256sum` of the archive downloaded from the pinned URL equals B11; running `build-dev-rlib.sh` with one character of the digest changed in a temporary copy exits non-zero naming the mismatch before any install; and `.github/workflows/workspace-quality.yml` names the same URL and sha256 as the two scripts (compared as text; no workflow run is needed).

**AC-011** (REQ-011) Given a KEGG golden that includes `04145`, when the test runs on 0.2.1, then the changed `Term` and `Level3` match the accepted-label file and pass; and a test-local copy of that file without the row makes the comparison report a failure.

**AC-012** (REQ-012) Given the M1 head and the 0.2.1 library, when both parts of the local gate run, then both pass and the identity line reads `richR 0.2.1`; `test-enrichment-background.R` asserts that `shiny_enrich` equals the preserving call; and the reviewer lists every changed existing assertion from `git diff <M0> HEAD -- tests/testthat` and finds each one named in REQ-012 or the pin table; and `git diff --numstat <M0> HEAD -- tests/testthat/test-richr-adoption.R` shows 0 deleted lines.

**AC-017** (REQ-016, REQ-018, D1) Four checks in `test-richr-adoption.R` and `NEWS.md`:

- **(a) Joins.** Given a saved KEGG table with `04145` "Phagosome" and a new one with "Phagocytosis", when they are combined through `add_topterm_gs` and through `merge_genesets`, then there are two rows for that pathway, each with its own dataset's unchanged values, and one row for a pathway whose label did not change.
- **(b) Legacy Kappa.** Given the "A + B new" tables of AC-002, when `workspace_cluster_compute` runs with method `richR` on 0.2.1, then it stops with the REQ-018 message; richR's `richCluster` is not called (shown with a mock); and after `workspace_jobs_error_summary` the text still contains the advice, `04145`, "Phagosome" and "Phagocytosis". With "A + B old" the result equals the M0 golden.
- **(c) Hierarchical and DAVID-style.** Given the same tables, when each engine runs on 0.2.1, then neither stops with an error; the engine's merged table has two rows for `04145` with "A + B new" and one with "A + B old"; "A + B old" equals the M0 golden; and the observed clusters for "A + B new" are asserted and agree with the M0 README. If an engine does fail, the work stops and D1 is corrected first.
- **(d) Note.** `NEWS.md` says that when old and new KEGG results are combined, a renamed pathway appears twice in a heatmap, counts as two terms in Hierarchical and DAVID-style clustering, and stops a Legacy Kappa run with a message; and that running the older gene list again on the current version avoids all three.

**AC-018** (REQ-016, D2 and D3) Given the richR version seam of the cache tests, when the key is computed for 0.1.6 and for 0.2.1, then the two hashes differ and an entry written under the first is not read under the second; and a result produced on 0.2.1 records `richR` `0.2.1` in its background record and in a saved project, while a project recorded with 0.1.6 still opens with equal data.

**AC-019** (REQ-016, D5) Given the AC-006 table with one added row whose `Pvalue` is missing, when `rr_network` runs, then on 0.2.1 it draws the same terms and values as without that row; and the D5 row of this document agrees with the 0.1.6 result that M0 recorded in the fixture README (AC-002).

**AC-021** (REQ-017) Given the M1 tree, when `git diff --exit-code ad9bce2 HEAD -- scripts/deploy-dependency-update.sh` runs, then it exits 0; and `docs/DEPENDENCY_DEPLOYMENT.md` states before its first section that the script cannot run on R 4.6 and names `scripts/deploy-r46-release.sh`. When the reviewer reads the `renv` notes, then `README.md` at both `renv::restore()` places, `DEPLOYMENT.md` before its first section and `docs/DEPENDENCY_RUNTIME.md` each say that `renv.lock` cannot be restored as a whole and name the replacement; `README.md` no longer calls renv "Recommended"; and the `DEPLOYMENT.md` note names `scripts/deploy.sh` as not usable for this release.

### M2

**AC-013** (REQ-013) Given the candidate, not yet on `main`, and its passed preflight, when the lead runs `scripts/measure-richr-adoption.R` on the host as `juhur`, once with the live 0.1.6 release library and once with the preflight build library, both against the live annotation library read-only and with `RICHSTUDIO_ANNOTATION_LIB` unset (so the annotation cache is off), then:

- each side loads the `richStudio` installed in its own library, never the checkout, and prints its path and version with the richR version. The 0.1.6 side is therefore the live release's own code, and the script calls only functions with the same signature in both (`shiny_enrich`, `richstudio_build_annotation`);
- the versions of `org.Hs.eg.db`, `org.Rn.eg.db`, `org.Mm.eg.db`, `reactome.db` and `GO.db` are printed and equal on both sides;
- for each species and route, the sets of (gene, term key) pairs, with Reactome after the adapter, are compared and both sizes and both set differences are printed;
- for each species, route and gene list there is one line with both row counts and a per-column equality result. The lists are the three demo lists (upper-cased for human) and the 20-gene human fixture;
- one human Reactome list is all genes of a shared-name pathway with 10 to 500 genes, chosen as the first such name in alphabetical order, and that pathway is reported on the 0.1.6 side. If no shared name has 10 to 500 genes, the first one with fewer than 10 is used, which the `RichFactor == 1` rule can still report. If that is not reported either, or none exists, the script prints "shared name not exercised in a table", the membership comparison stands alone for this case, and the deploy record says so;
- one human custom-background line per route is present. The query is the `deg_mouse3` list, upper-cased. The background is that query plus every second entry of the sorted (C locale), unique `SYMBOL` keys of `org.Hs.eg.db`; it is written to a file once and both sides read that file. At least the GO BP line has one or more rows on the 0.1.6 side; and
- every species and route has at least one list with one or more rows on the 0.1.6 side. A combination with none makes the script exit non-zero as "not exercised".

**AC-014** (REQ-014) Given that script, when it compares equal inputs, then it exits 0; when a copy of one result has an altered `Padj`, a dropped row, two swapped rows, or an edited `GeneID`, then each case exits non-zero naming the route, list and kind of difference; two swapped rows with equal `Pvalue` are reported as their own class, "tie order"; and the host run on the candidate exits 0 before `main` is moved, or each reported difference has a dated owner decision in this document. KEGG label changes are printed and must all fall in the label columns of D1.

**AC-015** (REQ-015) Given `docs/quality/ws015-deploy-record.md`, when the reviewer reads it, then it contains the verbatim `PREFLIGHT PASS` line, the comparison output, the release commit, which is the candidate that was checked and equals `git rev-parse origin/main` right after the fast-forward, the archive sha256 and the current live release path as rollback target; the sudo deploy reads "not run" until the owner has run it; and after the deploy it contains one live GO run and one live Reactome run whose tables equal the tables saved from the live app before the swap (rollout step 4).

**AC-020** (REQ-010) Given the candidate on the host, when the lead runs the preflight from a temporary copy of `scripts/deploy-r46-release.sh` with one character of the richR digest changed, then it stops with `richR archive SHA256 mismatch` before any package is installed; and when the version check of `verify_release`, extracted verbatim, runs against the live 0.1.6 release library, then it exits non-zero and its error is the version assertion, `as.character(packageVersion(p)) == expected[[p]] is not TRUE`, and not a library-path or package-location error (richR is the first package in the loop, so it is the one refused); and the same check on the preflight build library passes. The message text is derived from `scripts/deploy-r46-release.sh:347-350`, not yet observed.

## Requirement-to-acceptance traceability

| Requirement | Primary | Secondary |
|---|---|---|
| REQ-001 | AC-001, AC-016 | AC-003 |
| REQ-002 | AC-002 | AC-003, AC-007, AC-011 |
| REQ-003 | AC-003 | AC-007, AC-013 |
| REQ-004 | AC-004 | AC-012 |
| REQ-005 | AC-005 | AC-013 |
| REQ-006 | AC-006 | AC-019 |
| REQ-007 | AC-007 | AC-013 |
| REQ-008 | AC-008 | AC-012 |
| REQ-009 | AC-009 | AC-012 |
| REQ-010 | AC-010, AC-020 | AC-012 |
| REQ-011 | AC-011 | AC-014 |
| REQ-012 | AC-012 | AC-006 |
| REQ-013 | AC-013 | AC-014 |
| REQ-014 | AC-014 | AC-015 |
| REQ-015 | AC-015 | AC-013 |
| REQ-016 | AC-017, AC-018, AC-019 | AC-011 |
| REQ-018 | AC-017 (b) | AC-002 |
| REQ-017 | AC-021 | AC-008 |

## Risks and open items

| ID | Item | Handling |
|---|---|---|
| OI-1 | Reactome outside mouse may not be exactly reproducible, for two reasons. **Membership:** 0.1.6 matches the species name anywhere in the pathway name and uses every name of a multi-name identifier; 0.2.1 matches the prefix and keeps the first name. **Tie order:** rows with equal p-values keep the order in which the annotation lists the terms, and the two versions list Reactome pathways in different orders. Gene order inside `GeneID` follows the query and is not at risk. Mouse matched, including 22 tied rows (audit). | AC-013 measures it for human and rat. Neither kind is accepted in advance: REQ-014 stops the merge and the deploy until the owner decides. An adapter cannot restore a name that 0.2.1 dropped. |
| OI-2 | **Owner answer needed at kickoff: D1 and OD-8.** Combining old and new KEGG results gives two heatmap rows, double counting in two clustering engines, and a stopped Legacy Kappa run. The double counting gives no warning in the app. Joining by identifier would fix all of it but changes the heatmap and clustering input. | D1 stands under OD-4 unless the owner overrides it. OD-8 has no silent default: M1 waits for the answer. Observed by AC-002 and AC-017. |
| OI-3 | `scripts/deploy-dependency-update.sh` keeps its 0.1.6 pins and can no longer be used (OD-7). | Documented by REQ-017. Deleting it is a separate decision. |
| OI-4 | `renv.lock` is a historical R 4.5.2 / Bioconductor 3.22 record. Its one 0.2.1 record needs R 4.6, so after M1 the lock cannot be restored as a whole (derived from the version requirement; no restore was tested). The workflow file, `scripts/deploy-r46-release.sh` and the development library do not use it. **These do:** `README.md:33,154` and `DEPLOYMENT.md:51,74,103,122,209` tell people to run `renv::restore()`, `scripts/deploy.sh:134` runs it, and `INSTRUCTION.md:30` lists it. | Notes in `README.md`, `DEPLOYMENT.md` and `docs/DEPENDENCY_RUNTIME.md` (REQ-017, AC-021). `scripts/deploy.sh` and `INSTRUCTION.md` are not edited. A full lock refresh is out of scope. |
| OI-5 | Which existing tests move on 0.2.1 is predicted, not observed. | If a failing test is not named in REQ-012, stop and report it before editing the test. |
| OI-6 | `install_dependencies.R:114` and `DEPLOYMENT.md:155` install richR without a pin, so they give whatever the default branch holds. | Not changed here; noted for the owner. `README.md:50` had the same problem and is pinned in M1, because the new README note sends people there. |
| OI-7 | **Unmeasured residual risk.** Real-data equality is not shown for GO CC and MF, gene ID types other than SYMBOL, or any species except human, rat and mouse (zebrafish and C. elegans are pre-installed; the others install at run time). | Disclosed in the deploy record. By source reading the preserving rule does not depend on ontology, id type or species; the Reactome risks of OI-1 do depend on species. |

## Rollout and rollback

The order is: host checks on the branch commit, then `main` to that same commit, then the deploy.

1. (lead) Push the branch. Its head is the candidate once the local gate has passed on it, the independent review has passed and AC-016 (c) holds. Record its 40-character SHA and the M0 commit.
2. (lead, host, as `juhur`, no sudo) With the candidate SHA, run the preflight, the refusal checks of AC-020 and the comparison script; keep the outputs for the record. Nothing live changes. If a check fails, stop here: `main` has not moved.
3. (lead) Fast-forward `main` to the candidate SHA and push it without force; check that `origin/main` equals it. If `main` has moved in the meantime, merge it into the branch and go back to step 1.
4. (lead, live browser) Before the swap, run one GO and one Reactome analysis in the live app, download both tables, and note their sha256 for the record.
5. (owner, plain terminal on the host or over SSH, any directory) `sudo bash scripts/deploy-r46-release.sh --run-id <token> --release-sha <candidate sha>`. Reason: builds the root-owned release and swaps the live symlink. Without `sudo` it aborts.
6. (lead, live browser) Repeat the two runs and compare the tables (AC-015); close the browser before any SSH tunnel. The deploy record and the project log are committed to `main` after step 3 as documentation-only commits; the release commit stays the candidate.

**Rollback** is the previous release symlink, as in SPEC-WS-014. That release has its own sealed library with richR 0.1.6, so nothing is reinstalled, and its cache entries have a different key and cannot mix with the new ones. Projects saved after the deploy keep the same format and hold the same numbers; only the recorded engine version and D1 labels differ. Before step 3 there is nothing to undo on `main`; between steps 3 and 5, reverting the M1 commits is enough, and the M0 goldens can stay.

## Exclusions

### Out of Scope — Product scope

- Adopting richR 0.2.x significance defaults or its `Padj` family, and any user-facing choice between policies; that is a separate later item.
- New richR features: `writeRich`/`readRich`, `bindRich`, `mappingAudit`, `richSensitivity`, `richThemes`, `richReport`.
- Keying Reactome results by R-HSA identifier, and migrating labels or keys in saved projects.

### Out of Scope — Technology and format

- Any edit to richR; supporting richR 0.1.x and 0.2.x side by side.
- A full `renv.lock` refresh or restore, and deleting or repairing `scripts/deploy-dependency-update.sh`.
- Project file format, annotation cache design, and R or Bioconductor upgrades on the host.

## HISTORY

- 2026-12-24 (v0.2.4): Coordination note under OD-8 aligned with SPEC-WS-010 v0.3.0 (shared file, regions, merge order, effect of option (b)). No requirement or criterion changed.
- 2026-12-24 (v0.2.3): Legacy Kappa failure on renamed KEGG labels (found by the SPEC-WS-010 plan audit, confirmed in source): B13, OD-8 and REQ-018 added; D1, REQ-016, AC-002, AC-017 and OI-2 corrected to state the effect per clustering engine.
- 2026-12-24 (v0.2.2): GitHub CI removed as a gate, following the standing owner decision; the local gate (R suite from a clean export, plus the browser gate) replaces it in AC-001, AC-010, AC-012, the M2 start condition and rollout step 1.
- 2026-12-24 (v0.2.1): Revision after plan-audit iteration 2 (PASS-WITH-DEBT 0.88, N1-N6) and the lead addition N7. All seven are addressed; no requirement or scenario id added.
- 2026-12-24 (v0.2.0): Revision after plan-audit iteration 1 (FAIL 0.74, S1-S21) and lead decisions of the same day. All 21 findings are addressed; REQ-016, REQ-017, AC-016 to AC-021, OD-7, D5 and OI-7 added.
- 2026-12-24 (v0.1.0): Planning-only draft from the source-level impact analysis and the host measurement of 2026-12-24. Line references verified at `ad9bce2`. Added while drafting: the strict network boundary (B8), the KEGG rename effect on joins (D1, OI-2), the loader constraint on the synthetic wrong version, and the R 4.5.2 guard conflict (OI-3).

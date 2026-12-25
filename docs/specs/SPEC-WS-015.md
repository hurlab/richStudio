---
id: "SPEC-WS-015"
title: "Result-preserving adoption of richR 0.2.1"
version: "0.1.0"
status: draft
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

**Id convention.** Requirement and scenario ids appear in short form (`REQ-004`, `AC-004`); the full form in other documents is `REQ-WS-015-004` and `AC-WS-015-004`. File and line references are to `origin/main` `ad9bce2`.

## Problem and observable outcome

richStudio pins richR 0.1.6. richR 0.2.1 is released, but it changes the default significance rule and the set of terms over which p-values are adjusted. Moving the pin alone would silently change user results: on the mouse demo lists, one GO run drops from 112 rows to 0 and another from 1881 to 1197. Restoring the old cutoffs by argument is not enough, because adjusted p-values still shift.

After this leaf, richStudio runs on richR 0.2.1 and only that line, and the same input gives the same enrichment table as on 0.1.6: rows, row order, numeric columns, gene strings and term keys. The few visible differences are named in this document and tested as such.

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
| B7 | **(source read)** Reactome annotation: 0.1.6 returns `GeneID, Annot` (name); 0.2.1 returns `GeneID, Term` (R-HSA style id), `Annot` (name). In 0.2.1 pathways sharing a name are separate gene sets; NEWS gives 2845 human pathways versus 2836 gene sets in 0.1.x. | [IMPACT]; richR `R/makeAnnot.R` |
| B8 | **(source read)** `ggnetwork` in 0.2.1 also defaults to `padj = 0.05`, and with `padj = NULL` keeps `Pvalue <= 0.05` where 0.1.6 kept `Pvalue < 0.05`. App-computed tables never hold exactly 0.05, but uploaded tables can. | richR `R/ggnetwork.R` at both tags |
| B9 | **(source read)** App call sites: `R/deg_enrich.R:57` (`richGO`), `:59` (`richKEGG`), `:61` (`enrich`); `R/rr_network.R:26` and `scripts/measure-workspace-resources.R:106` (`ggnetwork`). The self-check at `R/enrichment_background.R:85-87` already states its cutoffs. The app reads only `@result` and `enrichmentInfo()` from an enrichment object. | re-read at `ad9bce2` |
| B10 | richR 0.2.1 declares `Depends: R (>= 4.6)` and adds `digest` and `jsonlite` to Imports (richStudio already imports both, and `renv.lock` has both). CI uses R 4.6.1 (`workspace-quality.yml:47`); the host runs R 4.6.2 with Bioconductor 3.23. | [IMPACT]; SPEC-WS-014 B1 |
| B11 | Identity: v0.2.1 is commit `1f10a29646e546047634de4426dedfcbfa9982b7`; the archive `richR_0.2.1.tar.gz` used in the host run has sha256 `69342d3f790e4e9c58ddc6cf7432c9094394791741326f6f1022b63fef11ddab`. | `git rev-parse`; [MEASURED] `status.log` |
| B12 | **(source read)** Saved results join new ones by text: `R/rr_hmap.R:171` merges by `Annot` and `Term`, `R/rr_cluster.R:176` merges by `Term`. | re-read at `ad9bce2` |

**Not measured, therefore not assumed:** human and every other non-mouse species; human Reactome (B7); a custom background through the preserving call; network figure output on 0.2.1; which existing tests fail after the pin moves. REQ-005, REQ-006, REQ-013 and REQ-014 close these.

## Recorded decisions

Lead defaults of 2026-12-24. The owner can override any row at kickoff.

| ID | Decision | Status |
|---|---|---|
| OD-1 | Result-preserving adoption. For the same input, results equal the 0.1.6 results (rows, order, numeric columns, keys). The new significance defaults and `Padj` family are not adopted. | Lead default, owner-overridable |
| OD-2 | One supported richR line: floor `richR (>= 0.2.1)`, pin per B11. No dual-version code paths. | Lead default, owner-overridable |
| OD-3 | Baseline first: goldens produced on 0.1.6 land in their own commit before any pin or code change, so the commit graph shows the order. | Lead default, owner-overridable |
| OD-4 | Accepted visible differences are listed (next section) and tested, not hidden. The R floor rises: `DESCRIPTION` `R (>= 4.0.0)` -> `R (>= 4.6.0)`; `renv.lock` header R `4.5.2` -> `4.6.1` and Bioconductor `3.22` -> `3.23`, the versions CI runs. Other lock records are not refreshed, and no `renv::restore()` is claimed (see OI-4). | Lead default, owner-overridable; the version values are this SPEC's proposal |
| OD-5 | Reactome keeps name keys. The adapter runs in the enrichment route and is never written into the annotation cache. | Lead default, owner-overridable |
| OD-6 | Both `ggnetwork` call sites pass `padj = NULL`. REQ-006 adds the strict `Pvalue < 0.05` boundary in the app, because `padj = NULL` alone does not restore it (B8). | Lead default, owner-overridable; the boundary is added by this SPEC |

### Accepted visible differences

| # | Difference | Effect on users |
|---|---|---|
| D1 | KEGG label text (`Term`, `Level3`, `Level2`) follows richR's refreshed names. NEWS counts 12 renamed pathways, 11 changed `Level3` values and 1 changed `Level2` value. | A renamed pathway shows its new name. Because of B12, that pathway appears as **two rows** when a saved pre-adoption KEGG result is combined with a new one in a heatmap or clustering. Numbers do not change. |
| D2 | Annotation cache entries are rebuilt once: the key contains the richR version (`R/annotation_cache.R:82`). | None after the deploy, which pre-warms the five pre-installed species. The first run of another species builds its annotation again. |
| D3 | The recorded engine version in result provenance and saved projects reads 0.2.1. | Intended. |
| D4 | R below 4.6 is no longer supported. | Local installs need R 4.6; CI and the host already have it. |

## Design

**One place for the old rule.** One internal helper in `R/deg_enrich.R` owns the preserving arguments and the row filter of B3. All three calls in `shiny_enrich` go through it. It returns the richR object with `@result` filtered, so `enrichment_background_record()` keeps working. A comment states that other slots stay as richR returned them, and that the constants (0.05, 500, 10, 2) reproduce richR 0.1.6.

**Reactome adapter.** In `shiny_enrich`, when `anntype` is Reactome and the annotation has all of `GeneID`, `Term` and `Annot`, only `GeneID` and `Annot` are passed on. An annotation without a separate label column (existing fixtures) passes unchanged. The cache keeps what `buildAnnot` returned.

**Network.** `rr_network()` keeps only rows with a non-missing `Pvalue < 0.05` before calling `ggnetwork(..., padj = NULL)`. The gene list is still derived from the full table, as today.

### Pin and version sites

All verified at `ad9bce2`.

| File | Lines | Change |
|---|---|---|
| `DESCRIPTION` | 25, 33, 76 | R floor, richR floor, Remotes commit |
| `renv.lock` | 3, 32, 6209-6266 | header versions; richR record regenerated from the 0.2.1 `DESCRIPTION` (version, title, `Depends`, `Imports` with `digest` and `jsonlite`, no `LazyData`, `RemoteRef`, `RemoteSha`) |
| `inst/application/app.R` | 83, 88, 89, 92 | minimum version, message text, two install commands |
| `R/home_tab.R` | 231 | "richR (0.1.5+)" -> "richR (0.2.1+)" |
| `.github/workflows/workspace-quality.yml` | 82 | archive URL and sha256 |
| `scripts/build-dev-rlib.sh` | 13, 14 | archive URL and sha256 |
| `scripts/deploy-r46-release.sh` | 30, 31, 278, 281, 286, 330, 347 | URL, sha256, four file names, expected version |
| `scripts/deploy-dependency-update.sh` | 17, 18, 276, 303, 384, 425 | URL, sha256, file name, three expected versions (see OI-3) |
| `docs/DEPENDENCY_RUNTIME.md` | 3, 9, 49 | current pin, identity table, dev library text (line 49 still says 0.1.5) |
| `DEPLOYMENT.md`, `.lintr` | 13; 15 | R floor text |
| `tests/testthat/test-baseline-native-coverage.R` | 5 | version string |
| `tests/testthat/test-dependency-integration.R` | 131, 132, 178, 180, 184, 202, 203, 268, 290, 291; 294, 302, 305, 307 | version strings; the synthetic "wrong version" moves from `0.1.7` to a version above the new floor (`0.2.2`), otherwise the package loader rejects it before the identity check runs |
| `tests/testthat/test-workspace-navigation.R` | 212 | UI text |

Left alone on purpose: `test-annotation-packages.R:461` and `test-project-manifest.R:18,65,112,365` hold version strings of saved older records; `docs/DEPENDENCY_DEPLOYMENT.md:9` and dated reports describe past work.

## Milestones

| Milestone | Priority | Scope | Files | Acceptance |
|---|---|---|---|---|
| M0 Goldens on 0.1.6 | High | Synthetic annotation fixtures, golden tables and network values, and the test that reproduces them on 0.1.6. Own commit; no change under `R/`, `inst/`, `scripts/` or any pin. | New: `tests/fixtures/richr-adoption/` (annotation frames, queries, goldens, README with the capture command), `tests/testthat/helper-richr-adoption.R`, `tests/testthat/test-richr-adoption.R` | AC-001, AC-002 |
| M1 Pins, code and tests on 0.2.1 | High | Helper, adapter, network, every pin site, changed tests, host measurement script. | Every file in the pin table; `R/deg_enrich.R`, `R/rr_network.R`, `scripts/measure-workspace-resources.R`; `tests/testthat/test-enrichment-background.R` (288-296), `test-richr-adoption.R`, new `tests/fixtures/richr-adoption/accepted-label-changes.tsv`; new `scripts/measure-richr-adoption.R` | AC-003 .. AC-012 |
| M2 Host preflight and deploy record | High | Preflight of the merged commit, 0.1.6-versus-candidate comparison on the host, record, then the owner's separate sudo deploy. | New: `docs/quality/ws015-deploy-record.md`; `PROJECT_HANDOFF.md`, `PROJECT_LOG.md` | AC-013 .. AC-015 |

M1 starts after the M0 commit exists; M2 starts after M1 is merged with CI green. One implementer owns the leaf in its own worktree; the reviewer is someone else.

Local libraries: `~/.local/share/richStudio/rlib-r46-ci-richr016` (0.1.6) for M0 and `rlib-r46-ci-richr021` (0.2.1) for M1, selected with `RICHSTUDIO_DEV_RLIB`. The default `rlib-r46-ci` still holds 0.1.5 and must not be used for either.

## GEARS requirements

### M0

- **REQ-001** The M0 commit shall contain golden enrichment tables and network figure values produced on richR 0.1.6 through the app's own functions, and shall precede every commit that changes a richR pin or a richR call.
- **REQ-002** The golden inputs shall cover, for each of GO, KEGG and Reactome, terms with fewer than 10 annotated genes (fully rich and not), terms with more than 500, a single-gene fully rich term, and rows whose `Padj` exceeds 0.05; one input shall use a custom background; and the Reactome input shall use real R-HSA identifiers and names, including two identifiers that share a name.

### M1

- **REQ-003** When an enrichment runs, the enrichment route shall return the same rows, row order, numeric columns, `GeneID` strings and `Annot` keys as richR 0.1.6 returned for the same input, on GO, KEGG and Reactome.
- **REQ-004** The old significance and term-size rule shall be defined in exactly one internal helper, used by all three richR enrichment calls.
- **REQ-005** When the user supplies a custom background, the enrichment route shall return the 0.1.6 table for that background and shall record the same background counts.
- **REQ-006** When a network figure is drawn, the network function shall select terms by raw `Pvalue < 0.05` alone, excluding missing and exactly-0.05 values, and both `ggnetwork` call sites shall pass `padj = NULL`.
- **REQ-007** When a Reactome annotation carries separate identifier and name columns, the enrichment route shall key results by pathway name, and the annotation cache shall store the annotation as richR built it.
- **REQ-008** The project shall support one richR line: every site in the pin table shall name 0.2.1 with the identity of B11, and no code shall branch on the richR version to change results.
- **REQ-009** The package metadata shall state `R (>= 4.6.0)` in `DESCRIPTION`, and R 4.6.1 and Bioconductor 3.23 in the `renv.lock` header.
- **REQ-010** The deploy, CI and development-library scripts shall refuse a richR archive whose sha256 differs from the pinned value, and the deploy shall refuse a release whose installed richR is not 0.2.1.
- **REQ-011** Where a KEGG label differs from the golden, the test suite shall accept it only when the pathway, column, old text and new text are listed in the accepted-label file.
- **REQ-012** The existing test suite shall pass on richR 0.2.1 with no assertion removed or loosened, except the changes named in the pin table and the `shiny_enrich` contract test, which shall compare against the preserving call instead of a bare richR call.

### M2

- **REQ-013** Before the deploy, the host verification shall compare 0.1.6 with the candidate on the production host for human GO, KEGG and Reactome, plus one further non-mouse species and one custom-background run, all through the app's enrichment route.
- **REQ-014** When the host comparison finds a difference other than an accepted difference, the verification shall exit non-zero, and the release shall not be deployed until the owner accepts that named difference in the decisions table or a fix is merged and re-verified.
- **REQ-015** The deploy record shall contain the release commit, archive sha256, preflight result, comparison output and rollback target, and shall mark the sudo deploy as an owner step.

## Binary acceptance scenarios

"0.1.6 library" and "0.2.1 library" are the two development libraries named under Milestones.

### M0

**AC-001** (REQ-001) Given the M0 commit and the 0.1.6 library, when `tests/testthat/test-richr-adoption.R` runs, then it passes with no skips and the `dev-r.sh` identity line reads `richR 0.1.6`; `git show --stat <M0>` lists only paths under `tests/`; and `git merge-base --is-ancestor <M0> <first M1 commit>` exits 0.

**AC-002** (REQ-002) Given the fixtures, when the coverage block of `test-richr-adoption.R` runs, then it asserts that each class named in REQ-002 is present. The negative control needs 0.2.1, so M1 adds it: there, a call with only `pvalue = 0.05, padj = NULL` differs from the golden on every route, which shows the goldens can detect the defect.

### M1

**AC-003** (REQ-003) Given the 0.2.1 library and the unmodified M0 goldens, when `test-richr-adoption.R` runs `shiny_enrich` for each route, then `expect_identical` holds for row count, order, `Annot`, `Annotated`, `Significant` and `GeneID`, and `RichFactor`, `FoldEnrichment`, `zscore`, `Pvalue` and `Padj` are equal within 1e-12; an input with no reportable term returns a zero-row table with the same column names and types; and `git diff --exit-code <M0> HEAD -- <golden files>` exits 0.

**AC-004** (REQ-004) Given the M1 tree, when `git grep -nE 'richR::(richGO|richKEGG|enrich)\(' -- R` runs, then the only matches are the helper's call sites in `R/deg_enrich.R` and the self-check at `R/enrichment_background.R`; and `git grep -n 'integer.max' -- R/deg_enrich.R` returns one line.

**AC-005** (REQ-005) Given the custom-background golden, when `run_enrichment_jobs` runs on 0.2.1, then the table equals the golden under the AC-003 rules and the background record equals the golden record in every field except the richR version (`test-richr-adoption.R`).

**AC-006** (REQ-006) Given a table with rows at `Pvalue` 0.049, exactly 0.05 and `NA`, and rows with `Padj` above 0.05, when `rr_network` runs on 0.2.1, then the drawn terms are exactly those with `Pvalue < 0.05`, including those with `Padj` above 0.05, and node and edge values equal the M0 golden; `test-ui-baseline.R` passes against the unmodified `figure-values.json`; and `git grep -n 'ggnetwork(' -- R scripts` shows `padj = NULL` on both calls.

**AC-007** (REQ-007) Given a three-column Reactome annotation with R-HSA identifiers in `Term` and two identifiers sharing a name, when `shiny_enrich` runs, then `Annot` and `Term` hold pathway names, the shared name is one row equal to the golden, joining the result with a saved 0.1.6 table through the function around `R/rr_hmap.R:171` gives one row per pathway, and a cached copy of the annotation still has its three columns (`test-richr-adoption.R`).

**AC-008** (REQ-008) Given the M1 tree, when `git grep -nE 'cd058a6|a88cfa6d|richR_0\.1\.6|richR = "0\.1\.6"|richR \(>= 0\.1|richR \(0\.1|"richR"\) >= "0\.1|richR 0\.1\.5 or' -- . ':!docs' ':!PROJECT_*' ':!logs' ':!tests/testthat/test-annotation-packages.R'` runs, then it prints nothing; the same check over `docs/DEPENDENCY_RUNTIME.md` shows 0.1.6 only as the previous pin; and `git grep -n 'packageVersion("richR")' -- R inst` shows no use that selects between result paths.

**AC-009** (REQ-009) Given the M1 tree, when `DESCRIPTION` and `renv.lock` are parsed, then `Depends` is `R (>= 4.6.0)`, the lock header is R `4.6.1` and Bioconductor `3.23`, and the lock's richR record has `Version` `0.2.1` and `RemoteSha` equal to the B11 commit (assertions in `test-richr-adoption.R` where the source tree is available; otherwise the reviewer runs the same parse).

**AC-010** (REQ-010) Given the scripts, when `bash -n` runs on the three edited shell scripts, then it exits 0; `sha256sum` of the archive downloaded from the pinned URL equals B11; running `build-dev-rlib.sh` with one character of the digest changed in a temporary copy exits non-zero naming the mismatch before any install; and CI's archive step reports `digest_outcome: verified` for richR.

**AC-011** (REQ-011) Given a KEGG golden that includes `04145`, when the test runs on 0.2.1, then the changed `Term` and `Level3` match the accepted-label file and pass; and a test-local copy of that file without the row makes the comparison report a failure.

**AC-012** (REQ-012) Given the M1 head, when CI runs, then every job is green on R 4.6.1 with richR 0.2.1; `test-enrichment-background.R` asserts that `shiny_enrich` equals the preserving call; and the reviewer lists every changed existing assertion from `git diff <M0> HEAD -- tests/testthat` and finds each one named in REQ-012.

### M2

**AC-013** (REQ-013) Given the merged commit, when the lead runs `bash scripts/deploy-r46-release.sh --preflight --release-sha <sha>` as `juhur` and then `scripts/measure-richr-adoption.R` against the live 0.1.6 release library and the preflight build library, then the output has one line per combination of species (human, rat), route (GO, KEGG, Reactome) and gene list, plus one human custom-background line, each with both row counts and a per-column equality result. Gene lists are the three demo lists (upper-cased symbols for human) and the 20-gene human fixture; each species has at least one list with 50 or more rows on GO.

**AC-014** (REQ-014) Given that script, when it compares equal inputs, then it exits 0; when a `Padj` value is altered in a copy of one result, then it exits non-zero naming the route, list and column; and the host run used for the deploy exits 0, or each reported difference has a dated owner decision in this document. KEGG label changes are printed and must all fall in the label columns of D1.

**AC-015** (REQ-015) Given `docs/quality/ws015-deploy-record.md`, when the reviewer reads it, then it contains the verbatim `PREFLIGHT PASS` line, the comparison output, the release commit, the archive sha256 and the current live release path as rollback target; the sudo deploy reads "not run" until the owner has run it; and after the deploy it contains one live GO run and one live Reactome run whose tables equal the pre-deploy tables for the same input.

## Requirement-to-acceptance traceability

| Requirement | Primary | Secondary |
|---|---|---|
| REQ-001 | AC-001 | AC-003 |
| REQ-002 | AC-002 | AC-007, AC-011 |
| REQ-003 | AC-003 | AC-002, AC-013 |
| REQ-004 | AC-004 | AC-012 |
| REQ-005 | AC-005 | AC-013 |
| REQ-006 | AC-006 | AC-001 |
| REQ-007 | AC-007 | AC-013 |
| REQ-008 | AC-008 | AC-012 |
| REQ-009 | AC-009 | AC-012 |
| REQ-010 | AC-010 | AC-013 |
| REQ-011 | AC-011 | AC-014 |
| REQ-012 | AC-012 | AC-006 |
| REQ-013 | AC-013 | AC-014 |
| REQ-014 | AC-014 | AC-015 |
| REQ-015 | AC-015 | AC-013 |

## Risks and open items

| ID | Item | Handling |
|---|---|---|
| OI-1 | Human Reactome may not be exactly reproducible. 0.1.6 matches the species name anywhere in the pathway name and uses every name of a multi-name identifier; 0.2.1 matches the prefix and keeps the first name. Gene order within `GeneID` may also differ for merged names. Only mouse is measured. | AC-013 measures it; REQ-014 stops the deploy on a difference. An adapter cannot restore a name that 0.2.1 dropped. |
| OI-2 | D1 splits up to 12 renamed KEGG pathways into two rows when old and new results are combined. Joining by identifier would fix it but changes the heatmap and clustering code. | Accepted by OD-4 as written; the owner should confirm at kickoff. |
| OI-3 | `scripts/deploy-dependency-update.sh:202` requires R 4.5.2 and richR 0.2.1 requires R 4.6, so this one-time script cannot succeed after the bump (the host's R 4.6.2 already stops it today). | Pins are updated for consistency only. Retiring the script is a separate decision. |
| OI-4 | `renv.lock` package records date from R 4.5.2 and Bioconductor 3.22. Changing only the header and the richR record makes the stated runtime true but does not make the lock restorable; no restore was tested. | Stated in `docs/DEPENDENCY_RUNTIME.md`. A full refresh is out of scope. |
| OI-5 | Which existing tests move on 0.2.1 is predicted, not observed. | If a failing test is not named in REQ-012, stop and report it before editing the test. |
| OI-6 | `install_dependencies.R:114` and `DEPLOYMENT.md:155` install richR without a pin, so they already give whatever `main` holds. | Not changed here; noted for the owner. |

## Rollout and rollback

1. (lead) Merge M1 to `main` after independent review and green CI; record the 40-character commit.
2. (lead, host, as `juhur`, no sudo) Run the preflight and the comparison script; write both outputs into the record. Nothing live changes.
3. (owner, plain terminal on the host or over SSH, any directory) `sudo bash scripts/deploy-r46-release.sh --run-id <token> --release-sha <sha>`. Reason: builds the root-owned release and swaps the live symlink. Without `sudo` it aborts.
4. (lead, live browser) The two runs of AC-015; close the browser before any SSH tunnel.

**Rollback** is the previous release symlink, as in SPEC-WS-014. That release has its own sealed library with richR 0.1.6, so nothing is reinstalled, and its cache entries have a different key and cannot mix with the new ones. Projects saved after the deploy keep the same format and hold the same numbers; only the recorded engine version and D1 labels differ. Before the deploy, reverting the M1 commits is enough; the M0 goldens can stay.

## Exclusions

### Out of Scope — Product scope

- Adopting richR 0.2.x significance defaults or its `Padj` family, and any user-facing choice between policies; that is a separate later item.
- New richR features: `writeRich`/`readRich`, `bindRich`, `mappingAudit`, `richSensitivity`, `richThemes`, `richReport`.
- Keying Reactome results by R-HSA identifier, and migrating labels or keys in saved projects.

### Out of Scope — Technology and format

- Any edit to richR; supporting richR 0.1.x and 0.2.x side by side.
- A full `renv.lock` refresh or restore, and retiring `scripts/deploy-dependency-update.sh`.
- Project file format, annotation cache design, and R or Bioconductor upgrades on the host.

## HISTORY

- 2026-12-24 (v0.1.0): Planning-only draft from the source-level impact analysis and the host measurement of 2026-12-24. Line references verified at `ad9bce2`. Added while drafting: the strict network boundary (B8), the KEGG rename effect on joins (D1, OI-2), the loader constraint on the synthetic wrong version, and the R 4.5.2 guard conflict (OI-3).

# SPEC-WS-015 M0: characterization of the app's enrichment, network and clustering
# results, captured on richR 0.1.6 (tests/fixtures/richr-adoption/, make-goldens.R).
# Every assertion here is written to hold on both richR lines; later work only adds.

test_that("AC-001 the goldens were captured on richR 0.1.6", {
  expect_identical(richr_adoption_meta()$richR, "0.1.6")
  expect_identical(richr_adoption_meta()$tables[["kegg-main"]][["Annot"]], "character")
})

test_that("AC-001 the enrichment route reproduces the goldens on GO, KEGG and Reactome", {
  for (route in richr_adoption_routes) {
    for (query in c("main", "none")) {
      name <- paste(route, query, sep = "-")
      golden <- richr_adoption_golden(name)
      actual <- richr_adoption_enrich(route, richr_adoption_query(query))
      expect_identical(richr_adoption_route_diff(actual, route, golden), character(0),
                       info = name)
    }
    expect_gt(nrow(richr_adoption_golden(paste0(route, "-main"))), 0L)
    # No reportable term: no rows, with the golden's column names and types.
    expect_identical(nrow(richr_adoption_golden(paste0(route, "-none"))), 0L)
  }
})

test_that("AC-001 a custom background reproduces the golden table and background record", {
  for (route in richr_adoption_routes) {
    name <- paste0(route, "-background")
    golden <- richr_adoption_golden(name)
    run <- richr_adoption_background_run(route)
    expect_gt(nrow(golden), 0L)
    expect_identical(richr_adoption_route_diff(run$result, route, golden), character(0),
                     info = name)
    record <- jsonlite::fromJSON(
      richr_adoption_path(paste0("golden-", name, "-record.json")), simplifyVector = FALSE)
    expect_identical(richr_adoption_record(run$background), record, info = name)
    expect_identical(run$background$mode, "explicit")
    # The background changes the result: it is not the annotation-universe table.
    expect_false(identical(golden$Pvalue,
                           richr_adoption_golden(paste0(route, "-main"))$Pvalue))
  }
})

# ---- AC-002 coverage of the inputs ----------------------------------------------

# Term size, query hits and raw upper-tail p-value of every term, from the fixture alone.
coverage_terms <- function(route, query = "main") {
  frame <- richr_adoption_frame(route)
  if (route == "go") frame <- frame[frame$ONTOLOGYALL == "BP", ]
  key <- switch(route, go = "GOALL", kegg = "PATH", reactome = "Annot")
  members <- lapply(split(frame$GeneID, frame[[key]]), unique)
  universe <- unique(frame$GeneID)
  genes <- intersect(richr_adoption_query(query), universe)
  size <- lengths(members)
  hits <- vapply(members, function(m) length(intersect(m, genes)), integer(1))
  data.frame(term = names(members), K = unname(size), k = unname(hits),
             p = unname(stats::phyper(hits - 1L, size, length(universe) - size, length(genes),
                                      lower.tail = FALSE)))
}

test_that("AC-002 REQ-002 every class of term is present on GO, KEGG and Reactome", {
  for (route in richr_adoption_routes) {
    golden <- richr_adoption_golden(paste0(route, "-main"))
    terms <- coverage_terms(route)
    reported <- terms$term %in% golden$Annot
    significant <- terms$k > 0L & terms$p < 0.05

    # Fewer than 10 annotated genes, fully rich (reported) and not (left out by size).
    expect_true(any(golden$Annotated > 1L & golden$Annotated < 10L & golden$RichFactor == 1),
                info = route)
    partial <- terms$K < 10L & terms$k < terms$K & significant
    expect_true(any(partial), info = route)
    expect_false(any(reported[partial]), info = route)
    # Just below and exactly at 10 annotated genes.
    expect_true(any(terms$K == 9L & significant & !reported), info = route)
    expect_true(any(terms$K == 10L & terms$k >= 2L & reported), info = route)
    # More than 500 annotated genes: significant, left out by size; exactly 500 stays.
    large <- terms$K > 500L & significant
    expect_true(any(large), info = route)
    expect_false(any(reported[large]), info = route)
    expect_true(any(terms$K == 501L & significant), info = route)
    expect_true(any(terms$K == 500L & reported), info = route)
    # A single-gene fully rich term.
    expect_true(any(golden$Annotated == 1L & golden$Significant == 1L), info = route)
    # Reported rows whose Padj exceeds 0.05.
    expect_true(any(golden$Padj > 0.05 & golden$Pvalue < 0.05), info = route)

    # The empty query has a term of 10 or more genes with one significant hit.
    none <- coverage_terms(route, "none")
    expect_true(any(none$K >= 10L & none$k == 1L & none$p < 0.05), info = route)
  }
})

test_that("AC-002 REQ-002 the Reactome frames come from one source and names are the keys", {
  three <- richr_adoption_frame("reactome3")
  two <- richr_adoption_frame("reactome")
  expect_identical(names(three), c("GeneID", "Term", "Annot"))
  expect_identical(names(two), c("GeneID", "Annot"))
  reduced <- unique(three[, c("GeneID", "Annot")])
  rownames(reduced) <- NULL
  expect_identical(two, reduced)
  expect_true(all(grepl("^R-HSA-[0-9]+$", three$Term)))

  ids_per_name <- vapply(split(three$Term, three$Annot),
                         function(x) length(unique(x)), integer(1))
  shared <- names(ids_per_name)[ids_per_name > 1L]
  expect_identical(shared, "Defective ABCA3 causes SMDP3")

  golden <- richr_adoption_golden("reactome-main")
  expect_false(any(grepl("^R-HSA-", golden$Annot)))
  expect_true(all(golden$Annot %in% three$Annot))
  expect_identical(sum(golden$Annot == shared), 1L)
  # The one row is the union of both identifiers.
  expect_identical(golden$Annotated[golden$Annot == shared],
                   length(unique(three$GeneID[three$Annot == shared])))
})

test_that("AC-002 REQ-002 every KEGG fixture pathway is in the label table", {
  listed <- richr_adoption_read_tsv(richr_adoption_path("kegg-label-ids.tsv"))
  used <- unique(c(richr_adoption_frame("kegg")$PATH, richr_adoption_frame("cluster")$PATH))
  expect_true(all(used %in% listed$id))
  expect_true("04145" %in% used)
  expect_true("04145" %in% richr_adoption_golden("kegg-main")$Annot)
  # The committed list names every id in both versions, and only 04145 differs.
  expect_false(anyNA(listed))
  differs <- Reduce(`|`, lapply(richr_adoption_label_columns, function(column) {
    listed[[paste0(column, "_0.1.6")]] != listed[[paste0(column, "_0.2.1")]]
  }))
  expect_identical(listed$id[differs], "04145")

  installed <- new.env(parent = emptyenv())
  utils::data("kegg", "path", package = "richR", envir = installed)
  expect_true(all(listed$id %in% rownames(installed$kegg.db)))
  expect_true(all(listed$id %in% as.character(installed$path$ko)))
})

# ---- the comparison rules ----------------------------------------------------------

test_that("the comparison reports changed values, rows, order, types and labels", {
  golden <- richr_adoption_golden("kegg-main")
  expect_identical(richr_adoption_diff(golden, golden), character(0))

  changed <- golden
  changed$Padj[[2L]] <- changed$Padj[[2L]] * (1 + 1e-9)
  expect_match(richr_adoption_diff(changed, golden), "^Padj row 2", all = TRUE)
  expect_gt(length(richr_adoption_diff(golden[-1L, ], golden)), 0L)
  expect_gt(length(richr_adoption_diff(golden[c(2L, 1L, seq_len(nrow(golden))[-(1:2)]), ],
                                       golden)), 0L)
  expect_gt(length(richr_adoption_diff(golden[, rev(names(golden))], golden)), 0L)
  edited <- golden
  edited$GeneID[[1L]] <- paste0(edited$GeneID[[1L]], ",g9999")
  expect_match(richr_adoption_diff(edited, golden), "^GeneID row 1", all = TRUE)
  typed <- golden
  typed$Annotated <- as.numeric(typed$Annotated)
  expect_match(richr_adoption_diff(typed, golden), "^Annotated: type", all = TRUE)

  row <- which(golden$Annot == "04145")
  relabelled <- golden
  relabelled$Term[[row]] <- "another label"
  listed <- data.frame(pathway = "04145", column = "Term", old = golden$Term[[row]],
                       new = "another label")
  path <- withr::local_tempfile(fileext = ".tsv")
  richr_adoption_write_tsv(listed, path)
  accepted <- richr_adoption_accepted(path)
  expect_identical(richr_adoption_route_diff(relabelled, "kegg", golden, accepted),
                   character(0))
  # Without the row, outside KEGG, or with another new text, the change is reported.
  expect_length(richr_adoption_route_diff(relabelled, "kegg", golden, accepted[0, ]), 1L)
  expect_length(richr_adoption_route_diff(relabelled, "go", golden, accepted), 1L)
  relabelled$Term[[row]] <- "a third label"
  expect_length(richr_adoption_route_diff(relabelled, "kegg", golden, accepted), 1L)
})

# ---- network figure --------------------------------------------------------------

test_that("AC-001 the network figure reproduces the golden node and edge values", {
  input <- richr_adoption_network_input()
  expect_false(anyNA(input))
  expect_true(all(c(0.049, 0.05) %in% input$Pvalue))
  expect_true(any(input$Padj > 0.05 & input$Pvalue < 0.05))

  net <- richr_adoption_network(input)
  # Raw Pvalue below 0.05 decides which terms are drawn; exactly 0.05 is left out.
  expect_setequal(net$data$label, input$Term[input$Pvalue < 0.05])
  golden <- jsonlite::fromJSON(richr_adoption_path("golden-network.json"),
                               simplifyVector = FALSE)
  current <- richr_adoption_json(richr_adoption_network_values(net))
  expect_identical(current, golden)
  expect_gt(golden$n_edges, 0L)
})

# ---- clustering ------------------------------------------------------------------

test_that("AC-002 the clustering lists share 04145 and differ only in its label", {
  old <- richr_adoption_cluster_inputs("old")
  new <- richr_adoption_cluster_inputs("new")
  expect_identical(new$listA, old$listA)
  expect_true("04145" %in% old$listA$Annot)
  expect_true("04145" %in% old$listB$Annot)
  row <- which(old$listB$Annot == "04145")
  expect_identical(new$listB[-row, ], old$listB[-row, ])
  changed <- names(old$listB)[vapply(names(old$listB), function(column) {
    !identical(new$listB[[column]][[row]], old$listB[[column]][[row]])
  }, logical(1))]
  expect_identical(changed, c("Term", "Level3"))
  expect_identical(old$listB$Term[[row]], "Phagosome")
  expect_identical(new$listB$Term[[row]], "Phagocytosis")
})

test_that("AC-002 each engine reproduces the golden cluster tables of A + B with old labels", {
  for (engine in richr_adoption_engines) {
    result <- richr_adoption_cluster(engine, "old")
    expect_true(isTRUE(result$success), info = engine)
    for (table in c("clusters", "summary")) {
      name <- paste("cluster", engine, table, sep = "-")
      actual <- richr_adoption_plain(
        if (table == "clusters") result$cluster_df else result$summary_df)
      expect_identical(richr_adoption_diff(actual, richr_adoption_golden(name)), character(0),
                       info = name)
    }
    expect_true("Phagosome" %in% result$cluster_df$Term, info = engine)
  }
})

# ==== SPEC-WS-015 M1: the same app routes on richR 0.2.1 ==========================

test_that("AC-003 a call with only pvalue = 0.05, padj = NULL differs from every golden", {
  genes <- richr_adoption_query("main")
  bare <- list(
    go = richR::richGO(x = genes, godata = richr_adoption_annot("go"), ontology = "BP",
                       pvalue = 0.05, padj = NULL),
    kegg = richR::richKEGG(x = genes, kodata = richr_adoption_annot("kegg"),
                           pvalue = 0.05, padj = NULL),
    reactome = richR::enrich(x = genes, object = richr_adoption_annot("reactome"),
                             pvalue = 0.05, padj = NULL)
  )
  for (route in richr_adoption_routes) {
    golden <- richr_adoption_golden(paste0(route, "-main"))
    expect_gt(length(richr_adoption_route_diff(bare[[route]]@result, route, golden)), 0L)
  }
})

test_that("AC-011 the changed KEGG labels pass only while both accepted rows are listed", {
  accepted <- richr_adoption_accepted()
  expect_identical(paste(accepted$pathway, accepted$column, accepted$old, accepted$new),
                   c("04145 Term Phagosome Phagocytosis", "04145 Level3 Phagosome Phagocytosis"))
  golden <- richr_adoption_golden("kegg-main")
  actual <- richr_adoption_enrich("kegg", richr_adoption_query("main"))
  expect_identical(richr_adoption_route_diff(actual, "kegg", golden, accepted), character(0))
  for (column in c("Term", "Level3")) {
    problems <- richr_adoption_route_diff(actual, "kegg", golden,
                                          accepted[accepted$column != column, ])
    expect_length(problems, 1L)
    expect_match(problems, paste0("^", column, " row "))
  }
})

# ---- Reactome with the frame richR 0.2.1 builds ----------------------------------

test_that("AC-007 the three-column Reactome annotation gives the name-keyed goldens", {
  for (as in c("data.frame", "Annot")) {
    builder <- richr_adoption_builder("reactome3", as)
    for (query in c("main", "none")) {
      actual <- richr_adoption_quiet(richStudio:::shiny_enrich(
        data.frame(gene = richr_adoption_query(query)), "gene", "custom", "Reactome", "SYMBOL",
        "BP", annotation_builder = builder))@result
      golden <- richr_adoption_golden(paste0("reactome-", query))
      expect_identical(richr_adoption_route_diff(actual, "reactome", golden), character(0),
                       info = paste(as, query))
    }
  }
})

test_that("AC-007 names are the keys, one row for the shared name, one row per pathway when joined", {
  actual <- richr_adoption_enrich("reactome", richr_adoption_query("main"),
                                  builder = function(species, keytype, anntype) {
                                    richr_adoption_annot("reactome3")
                                  })
  golden <- richr_adoption_golden("reactome-main")
  expect_false(any(grepl("^R-HSA-", c(actual$Annot, actual$Term))))
  expect_identical(actual$Term, actual$Annot)
  expect_identical(sum(actual$Annot == "Defective ABCA3 causes SMDP3"), 1L)

  heat <- richStudio:::add_topterm_gs(data.frame(), golden, "saved", "Pvalue", 0.05, 100)
  heat <- richStudio:::add_topterm_gs(heat, actual, "new", "Pvalue", 0.05, 100)
  merged <- richStudio::merge_genesets(list(saved = golden, new = actual))
  for (joined in list(heat, merged)) {
    expect_identical(nrow(joined), nrow(golden))
    expect_false(anyDuplicated(joined$Annot) > 0L)
    expect_false(anyNA(joined$Pvalue_saved) || anyNA(joined$Pvalue_new))
  }
})

test_that("AC-007 the cached Reactome annotation keeps its three columns", {
  withr::local_envvar(RICHSTUDIO_ANNOTATION_LIB = "")
  richStudio:::annotation_cache_reset()
  withr::defer(richStudio:::annotation_cache_reset())
  testthat::local_mocked_bindings(annotation_attach_reactome = function(anntype) invisible(FALSE),
                                  .package = "richStudio")
  stub <- function(species, keytype, anntype) richr_adoption_annot("reactome3")
  cached <- function(species, keytype, anntype) {
    richStudio:::richstudio_build_annotation(species, keytype, anntype, .builder = stub)
  }
  actual <- richr_adoption_enrich("reactome", richr_adoption_query("main"),
                                  builder = function(species, keytype, anntype) {
                                    suppressMessages(cached(species, keytype, anntype))
                                  })
  expect_identical(richr_adoption_route_diff(actual, "reactome",
                                             richr_adoption_golden("reactome-main")), character(0))
  again <- suppressMessages(cached("custom", "SYMBOL", "Reactome"))
  expect_identical(attr(again, "cache_source"), "memory")
  expect_identical(names(again@annot), c("GeneID", "Term", "Annot"))
})

# ---- combined KEGG results with a renamed pathway ---------------------------------

test_that("AC-017 (a) a saved and a new KEGG table give two rows for the renamed pathway", {
  saved <- richr_adoption_golden("kegg-main")
  new <- richr_adoption_enrich("kegg", richr_adoption_query("main"))
  unchanged <- setdiff(saved$Annot, "04145")[[1L]]

  heat <- richStudio:::add_topterm_gs(data.frame(), saved, "saved", "Pvalue", 0.05, 100)
  heat <- richStudio:::add_topterm_gs(heat, new, "new", "Pvalue", 0.05, 100)
  merged <- richStudio::merge_genesets(list(saved = saved, new = new))

  for (joined in list(heat, merged)) {
    expect_identical(sum(joined$Annot == "04145"), 2L)
    expect_identical(sum(joined$Annot == unchanged), 1L)
    old_row <- joined[joined$Annot == "04145" & joined$Term == "Phagosome", ]
    new_row <- joined[joined$Annot == "04145" & joined$Term == "Phagocytosis", ]
    expect_identical(old_row$Pvalue_saved, saved$Pvalue[saved$Annot == "04145"])
    expect_identical(new_row$Pvalue_new, new$Pvalue[new$Annot == "04145"])
    expect_true(is.na(old_row$Pvalue_new) && is.na(new_row$Pvalue_saved))
  }
})

test_that("AC-017 (b) Legacy Kappa stops before richR with the advice and both labels", {
  called <- 0L
  testthat::local_mocked_bindings(richCluster = function(...) called <<- called + 1L,
                                  .package = "richR")
  stopped <- tryCatch(richr_adoption_cluster("richR", "new"), error = function(e) e)
  expect_s3_class(stopped, "error")
  expect_identical(called, 0L)
  shown <- richStudio:::workspace_jobs_error_summary(stopped)
  expect_match(shown, "Run the older gene list again on the current version", fixed = TRUE)
  for (text in c("04145", "Phagosome", "Phagocytosis")) {
    expect_match(shown, text, fixed = TRUE)
  }
})

test_that("AC-017 (b) the message names two repeated pathways, counts the rest and fits", {
  keys <- c("04145", "04145", "04110", "04110", "04210", "04210", "04650", "04650", "04151")
  table <- data.frame(Annot = keys, Term = paste(keys, seq_along(keys)), GeneID = "g1,g2",
                      Pvalue = 0.01, Padj = 0.02)
  stopped <- tryCatch(richStudio::perform_clustering(table, "richR", list()), error = function(e) e)
  shown <- richStudio:::workspace_jobs_error_summary(stopped)
  expect_match(shown, "04145 (04145 1 / 04145 2), 04110 (04110 3 / 04110 4) and 2 others",
               fixed = TRUE)
  expect_lt(nchar(shown), 300L)
  expect_false(grepl("\n", conditionMessage(stopped), fixed = TRUE))
})

test_that("AC-017 (c) Hierarchical and DAVID-style run and count the renamed pathway twice", {
  # The clusters recorded on richR 0.1.6 in the frozen fixture README.
  observed <- list(
    hierarchical = list(
      Annot_1 = c("04210", "04144", NA, "04145", "04151"),
      Annot_2 = c("04210", "04144", "04145", NA, "04151"),
      Term = c("Apoptosis", "Endocytosis", "Phagocytosis", "Phagosome",
               "PI3K-Akt signaling pathway")),
    david = list(
      Annot_1 = c("04210", "04145", NA, "04151", "04144"),
      Annot_2 = c("04210", NA, "04145", "04151", "04144"),
      Term = c("Apoptosis", "Phagosome", "Phagocytosis", "PI3K-Akt signaling pathway",
               "Endocytosis"))
  )
  for (engine in names(observed)) {
    old <- richr_adoption_cluster(engine, "old")
    new <- richr_adoption_cluster(engine, "new")
    expect_true(isTRUE(new$success), info = engine)
    renamed <- function(result) {
      merged <- result$cluster_result$raw_result$merged_df
      sum(merged$Term %in% c("Phagosome", "Phagocytosis"))
    }
    expect_identical(renamed(old), 1L, info = engine)
    expect_identical(renamed(new), 2L, info = engine)
    clusters <- richr_adoption_plain(new$cluster_df)
    expect_identical(as.integer(clusters$Cluster), rep(1L, 5L), info = engine)
    for (column in names(observed[[engine]])) {
      expect_identical(as.character(clusters[[column]]), observed[[engine]][[column]],
                       info = paste(engine, column))
    }
    expect_identical(as.character(clusters$Representative_Term), rep("Apoptosis", 5L),
                     info = engine)
  }
})

# ---- the richR version in the cache key, records and saved projects ------------------

test_that("AC-018 a cache entry written for richR 0.1.6 is not read for 0.2.1", {
  root <- withr::local_tempdir()
  parent <- file.path(root, "annotation")
  lib <- file.path(parent, "r4.6-bioc3.23")
  dir.create(lib, recursive = TRUE, mode = "0755")
  Sys.chmod(parent, "0755")
  Sys.chmod(lib, "0755")
  withr::local_envvar(RICHSTUDIO_ANNOTATION_LIB = lib)
  richStudio:::annotation_cache_reset()
  withr::defer(richStudio:::annotation_cache_reset())

  state <- new.env()
  state$builds <- 0L
  state$richR <- "0.1.6"
  testthat::local_mocked_bindings(
    annotation_org_package = function(species) "org.Fake.eg.db",
    annotation_package_versions = function(pkgs) vapply(pkgs, function(p) {
      if (identical(p, "richR")) state$richR else "1.0"
    }, character(1)),
    annotation_remote_sha = function(pkg) "",
    .package = "richStudio")
  testthat::local_mocked_bindings(
    buildAnnot = function(species, keytype, anntype, ...) {
      state$builds <- state$builds + 1L
      richr_adoption_annot("kegg")
    }, .package = "richR")
  build <- function() {
    suppressMessages(richStudio:::richstudio_build_annotation("human", "SYMBOL", "KEGG"))
  }
  hash <- function() richStudio:::annotation_cache_key("human", "SYMBOL", "KEGG")$hash

  old_hash <- hash()
  expect_identical(attr(build(), "cache_source"), "built")
  state$richR <- "0.2.1"
  expect_false(identical(hash(), old_hash))
  richStudio:::annotation_cache_reset()
  expect_identical(attr(build(), "cache_source"), "built")
  expect_identical(state$builds, 2L)
  expect_identical(attr(build(), "cache_source"), "memory")
})

test_that("AC-018 results record richR 0.2.1 and a project recorded with 0.1.6 opens unchanged", {
  run <- richr_adoption_background_run("kegg")
  expect_identical(run$background$annotation$richR, "0.2.1")

  session_of <- function(background) {
    rr <- run$result
    attr(rr, "richstudio_background") <- background
    list(version = "1.0", degnames = character(), degdfs = list(), rrnames = "kegg",
         rrdfs = list(kegg = rr), clusnames = character(), clusdfs = list(), cluslists = list())
  }
  folder <- withr::local_tempdir()
  save_project <- function(session, name) {
    path <- file.path(folder, name)
    richStudio:::project_write(session, list(), path)
    path
  }
  opened <- richStudio:::project_import_read(save_project(session_of(run$background), "new.zip"))
  expect_identical(opened$manifest$software$engine$version$value, "0.2.1")
  expect_identical(opened$rrdfs, session_of(run$background)$rrdfs)

  old_background <- run$background
  old_background$annotation$richR <- "0.1.6"
  old_path <- local({
    testthat::local_mocked_bindings(project_package_version = function(pkg) "0.1.6",
                                    .package = "richStudio")
    save_project(session_of(old_background), "old.zip")
  })
  reopened <- richStudio:::project_import_read(old_path)
  expect_identical(reopened$manifest$software$engine$version$value, "0.1.6")
  expect_identical(reopened$rrdfs, session_of(old_background)$rrdfs)
})

# ---- network figure ------------------------------------------------------------

test_that("AC-019 a row with a missing Pvalue changes nothing in the network figure", {
  input <- richr_adoption_network_input()
  missing_row <- data.frame(Annot = "NT10", Term = "network term J", Annotated = 11L,
                            Significant = 3L, Pvalue = NA_real_, Padj = 0.09,
                            GeneID = "n01,n04,n08")
  values <- richr_adoption_network_values(richr_adoption_network(rbind(input, missing_row)))
  golden <- jsonlite::fromJSON(richr_adoption_path("golden-network.json"),
                               simplifyVector = FALSE)
  expect_identical(richr_adoption_json(values), golden)
})

# ---- the strict p-value boundary ------------------------------------------------

test_that("AC-003 a term whose raw Pvalue is exactly 0.05 is left out", {
  # Six annotated genes, a 3-gene term, and those 3 genes as the query: p = 1/20.
  ids <- paste0("g", 1:6)
  two <- function(first, second) rep(c(first, second), each = 3L)
  frames <- list(
    go = data.frame(GeneID = ids, GOALL = two("GO:9000001", "GO:9000002"), EVIDENCEALL = "IEA",
                    ONTOLOGYALL = "BP", Annot = two("first process", "second process")),
    kegg = data.frame(GeneID = ids, PATH = two("00010", "00020"),
                      Annot = two("first pathway", "second pathway")),
    reactome = data.frame(GeneID = ids, Annot = two("Apoptosis", "Hemostasis"))
  )
  query <- ids[1:3]
  for (route in richr_adoption_routes) {
    annot <- richr_adoption_annot(route, frames[[route]])
    # Control: the term passes the rest of the rule, and richR itself keeps the row once
    # its own size floor (minGSSize, 10 by default) is lowered.
    bare <- switch(route,
      go = richR::richGO(x = query, godata = annot, ontology = "BP", pvalue = 0.05, padj = NULL,
                         minGSSize = 1),
      kegg = richR::richKEGG(x = query, kodata = annot, pvalue = 0.05, padj = NULL, minGSSize = 1),
      reactome = richR::enrich(x = query, object = annot, pvalue = 0.05, padj = NULL, minGSSize = 1)
    )@result
    expect_identical(bare$Pvalue, 0.05, info = route)
    expect_identical(as.numeric(bare$RichFactor), 1, info = route)
    app <- richr_adoption_enrich(route, query, builder = function(species, keytype, anntype) annot)
    expect_identical(nrow(app), 0L, info = route)
  }
})

# ---- rows with equal p-values ----------------------------------------------------

# The goldens above hold no tie. These were captured on richR 0.1.6 by
# ../fixtures/richr-adoption-ties/make-tie-goldens.R.
test_that("AC-003 rows with equal p-values keep the richR 0.1.6 order", {
  ties <- richr_adoption_path(file.path("..", "richr-adoption-ties"))
  withr::local_options(richstudio.richr_adoption_root = ties)
  expect_identical(richr_adoption_meta()$richR, "0.1.6")
  query <- richr_adoption_query("main")
  for (route in richr_adoption_routes) {
    golden <- richr_adoption_golden(route)
    expect_identical(as.integer(table(golden$Pvalue)), c(4L, 4L), info = route)
    # Within the ties the order is not the key order.
    expect_false(identical(golden$Annot, golden$Annot[order(golden$Pvalue, golden$Annot)]),
                 info = route)
    actual <- richr_adoption_enrich(route, query)
    expect_identical(richr_adoption_route_diff(actual, route, golden), character(0), info = route)
  }
  # The three-column Reactome frame that richR 0.2.1 builds.
  actual <- richr_adoption_enrich("reactome", query,
                                  builder = richr_adoption_builder("reactome3"))
  expect_identical(richr_adoption_route_diff(actual, "reactome",
                                             richr_adoption_golden("reactome")), character(0))
})

# ---- a repeated key that no rename caused ----------------------------------------

test_that("AC-017 (b) the message is also true for one table that repeats a pathway", {
  table <- data.frame(Annot = c("04145", "04145", "04110"),
                      Term = c("Phagosome", "Phagosome", "Cell cycle"),
                      GeneID = "g1,g2", Pvalue = 0.01, Padj = 0.02)
  stopped <- tryCatch(richStudio::perform_clustering(table, "richR", list()), error = function(e) e)
  shown <- richStudio:::workspace_jobs_error_summary(stopped)
  expect_match(shown, "A pathway key appears more than once in the combined input.",
               fixed = TRUE)
  expect_match(shown, "Common cause: a renamed pathway.", fixed = TRUE)
  expect_match(shown, "or remove the repeated rows.", fixed = TRUE)
  expect_match(shown, "Repeated pathway: 04145 (Phagosome)", fixed = TRUE)
})

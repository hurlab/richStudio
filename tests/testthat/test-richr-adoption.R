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

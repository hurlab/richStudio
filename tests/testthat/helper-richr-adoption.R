# SPEC-WS-015 M0: fixture readers, app-route runners and the comparison rules for the
# richR adoption goldens. FROZEN after M0 (the SPEC lists this file): later work only
# supplies tests/fixtures/richr-adoption/accepted-label-changes.tsv, which is treated
# as empty while it does not exist. The capture script (make-goldens.R) sources this
# file, so the goldens are written and read by the same code.
#
# Nothing here needs the network or an organism, GO or Reactome annotation package:
# every annotation is a committed frame. richR's own bundled KEGG table names the
# KEGG terms, which is why those labels may differ between richR versions.

richr_adoption_routes <- c("go", "kegg", "reactome")
richr_adoption_engines <- c("richR", "hierarchical", "david")
richr_adoption_label_columns <- c("Term", "Level1", "Level2", "Level3")

richr_adoption_root <- function() {
  override <- getOption("richstudio.richr_adoption_root")
  if (!is.null(override)) return(override)
  source_root <- Sys.getenv("WORKSPACE_SOURCE_ROOT", unset = "")
  if (nzchar(source_root)) {
    file.path(source_root, "tests", "fixtures", "richr-adoption")
  } else {
    testthat::test_path("..", "fixtures", "richr-adoption")
  }
}

richr_adoption_path <- function(name) {
  normalizePath(file.path(richr_adoption_root(), name), mustWork = FALSE)
}

# ---- table files ------------------------------------------------------------

# Tab separated, no quoting; doubles carry 17 significant digits.
richr_adoption_write_tsv <- function(df, path) {
  out <- lapply(df, function(column) {
    column <- unname(column)
    if (is.double(column)) {
      text <- sprintf("%.17g", column)
      text[is.na(column)] <- NA_character_
      text
    } else {
      as.character(column)
    }
  })
  out <- as.data.frame(out, check.names = FALSE, stringsAsFactors = FALSE, optional = TRUE)
  names(out) <- names(df)
  stopifnot(!any(grepl("[\t\r\n]", unlist(out))))
  utils::write.table(out, path, sep = "\t", quote = FALSE, row.names = FALSE, na = "NA",
                     fileEncoding = "UTF-8")
}

# Every column is read as text ("00010" stays "00010"), then typed by `classes`.
richr_adoption_read_tsv <- function(path, classes = NULL) {
  df <- utils::read.table(path, header = TRUE, sep = "\t", quote = "", comment.char = "",
                          colClasses = "character", na.strings = "NA", check.names = FALSE,
                          fileEncoding = "UTF-8")
  if (!is.null(classes)) {
    stopifnot(identical(names(df), names(classes)))
    for (column in names(df)) {
      df[[column]] <- methods::as(df[[column]], classes[[column]])
    }
  }
  df
}

richr_adoption_meta <- function() {
  jsonlite::fromJSON(richr_adoption_path("meta.json"), simplifyVector = FALSE)
}

# A golden table by name, with the column names, order and types recorded at capture.
richr_adoption_golden <- function(name) {
  spec <- richr_adoption_meta()$tables[[name]]
  stopifnot(!is.null(spec))
  classes <- unlist(spec)
  df <- richr_adoption_read_tsv(richr_adoption_path(paste0("golden-", name, ".tsv")), classes)
  df
}

# ---- annotation and queries --------------------------------------------------

richr_adoption_anntype <- function(route) {
  switch(route, go = "GO", kegg = "KEGG", cluster = "KEGG", reactome = "Reactome",
         reactome3 = "Reactome", stop("unknown route: ", route))
}

# "reactome" is the two-column frame richR 0.1.6 built; "reactome3" is the
# three-column frame richR 0.2.1 builds from the same source.
richr_adoption_frame <- function(route) {
  file <- switch(route, go = "annot-go.tsv", kegg = "annot-kegg.tsv",
                 cluster = "annot-kegg-cluster.tsv", reactome = "annot-reactome-2col.tsv",
                 reactome3 = "annot-reactome-3col.tsv", stop("unknown route: ", route))
  richr_adoption_read_tsv(richr_adoption_path(file))
}

richr_adoption_annot <- function(route, frame = richr_adoption_frame(route)) {
  methods::new(methods::getClassDef("Annot", where = asNamespace("richR")),
               species = "custom", anntype = richr_adoption_anntype(route),
               keytype = "SYMBOL", annot = frame)
}

# An annotation builder for the app's enrichment route.
richr_adoption_builder <- function(route, as = c("Annot", "data.frame")) {
  as <- match.arg(as)
  frame <- richr_adoption_frame(route)
  value <- if (as == "Annot") richr_adoption_annot(route, frame) else frame
  function(species, keytype, anntype) {
    stopifnot(identical(anntype, richr_adoption_anntype(route)))
    value
  }
}

richr_adoption_query <- function(name) {
  queries <- richr_adoption_read_tsv(richr_adoption_path("queries.tsv"))
  genes <- queries$gene[queries$query == name]
  stopifnot(length(genes) > 0L)
  genes
}

richr_adoption_background_ids <- function() {
  richr_adoption_read_tsv(richr_adoption_path("background.tsv"))$gene
}

# ---- the app's own routes ----------------------------------------------------

richr_adoption_quiet <- function(expr) {
  suppressWarnings(suppressMessages(expr))
}

richr_adoption_enrich <- function(route, genes, builder = richr_adoption_builder(route)) {
  enriched <- richr_adoption_quiet(richStudio:::shiny_enrich(
    data.frame(gene = genes), "gene", "custom", richr_adoption_anntype(route), "SYMBOL", "BP",
    annotation_builder = builder
  ))
  enriched@result
}

# The main query through the app's job wrapper with the explicit background.
richr_adoption_background_run <- function(route) {
  genes <- richr_adoption_query("main")
  richr_adoption_quiet(richStudio:::run_enrichment_jobs(
    list(list(name = "main", df = data.frame(gene = genes), gene_header = "gene", ids = genes)),
    cutoff = 0.05, species = "custom", anntype = richr_adoption_anntype(route),
    keytype = "SYMBOL", ontology = "BP", annotation_builder = richr_adoption_builder(route),
    background = list(mode = "explicit", ids = richr_adoption_background_ids())
  ))[[1]]
}

richr_adoption_json <- function(x) {
  jsonlite::fromJSON(
    jsonlite::toJSON(x, auto_unbox = TRUE, digits = I(17), na = "null", null = "null"),
    simplifyVector = FALSE
  )
}

# The background record without the richR version, which changes with the pin.
richr_adoption_record <- function(record) {
  record$annotation$richR <- NULL
  richr_adoption_json(record)
}

# ---- comparison rules (AC-003) ------------------------------------------------

# Within 1e-12; relative for magnitudes below 1, so a tiny p-value cannot drift.
richr_adoption_numbers_equal <- function(actual, golden) {
  same <- actual == golden | abs(actual - golden) <= 1e-12 * pmin(1, abs(golden))
  (is.na(actual) & is.na(golden)) | (!is.na(same) & same)
}

richr_adoption_accepted <- function(path = richr_adoption_path("accepted-label-changes.tsv")) {
  if (!file.exists(path)) {
    return(data.frame(pathway = character(), column = character(), old = character(),
                      new = character()))
  }
  accepted <- richr_adoption_read_tsv(path)
  stopifnot(all(c("pathway", "column", "old", "new") %in% names(accepted)),
            all(accepted$column %in% richr_adoption_label_columns))
  accepted
}

# Differences between a result table and its golden, as messages; none means equal.
# Column names and order, row count and order, column types and every value are
# compared. A label cell (Term, Level1-3) may differ only when `accepted` lists the
# row's pathway (`Annot`), the column, the golden text and the new text.
richr_adoption_diff <- function(actual, golden, accepted = NULL) {
  if (!identical(names(actual), names(golden))) {
    return(paste0("columns: ", paste(names(actual), collapse = ","), " expected ",
                  paste(names(golden), collapse = ",")))
  }
  if (nrow(actual) != nrow(golden)) {
    return(sprintf("row count: %d expected %d", nrow(actual), nrow(golden)))
  }
  problems <- character()
  for (column in names(golden)) {
    got <- unname(actual[[column]])
    want <- unname(golden[[column]])
    if (!identical(class(got), class(want))) {
      problems <- c(problems, sprintf("%s: type %s expected %s", column,
                                      class(got)[[1L]], class(want)[[1L]]))
      next
    }
    equal <- if (is.double(want)) {
      richr_adoption_numbers_equal(got, want)
    } else {
      (is.na(got) & is.na(want)) | (!is.na(got) & !is.na(want) & got == want)
    }
    for (row in which(!equal)) {
      listed <- !is.null(accepted) && column %in% richr_adoption_label_columns &&
        any(accepted$pathway == golden$Annot[[row]] & accepted$column == column &
              accepted$old == want[[row]] & accepted$new == got[[row]])
      if (!listed) {
        problems <- c(problems, sprintf("%s row %d: %s expected %s", column, row,
                                        format(got[[row]], digits = 17),
                                        format(want[[row]], digits = 17)))
      }
    }
  }
  problems
}

# Accepted label changes apply to KEGG only: GO and Reactome text must not change.
richr_adoption_route_diff <- function(actual, route, golden,
                                      accepted = richr_adoption_accepted()) {
  richr_adoption_diff(actual, golden, if (identical(route, "kegg")) accepted else NULL)
}

# ---- network figure -----------------------------------------------------------

richr_adoption_network_input <- function() {
  richr_adoption_read_tsv(
    richr_adoption_path("network-input.tsv"),
    c(Annot = "character", Term = "character", Annotated = "integer",
      Significant = "integer", Pvalue = "numeric", Padj = "numeric", GeneID = "character")
  )
}

richr_adoption_network <- function(df) {
  withr::with_seed(42, richr_adoption_quiet(richStudio:::rr_network(rr = df)))
}

# Node and edge values of the figure, keyed by term. The layout (x, y) is random and
# is used only to tell which two nodes each drawn edge joins.
richr_adoption_network_values <- function(net) {
  nodes <- net$data
  geoms <- vapply(net$layers, function(layer) class(layer$geom)[[1L]], character(1))
  segment <- net$layers[[which(geoms == "GeomSegment")]]
  built <- richr_adoption_quiet(ggplot2::ggplot_build(net))$data[[which(geoms == "GeomPoint")]]
  at <- function(x, y) paste(sprintf("%.17g", x), sprintf("%.17g", y))
  node_at <- at(nodes$x, nodes$y)
  end_a <- nodes$label[match(at(segment$data$X1, segment$data$Y1), node_at)]
  end_b <- nodes$label[match(at(segment$data$X2, segment$data$Y2), node_at)]
  drawn <- built$colour[match(node_at, at(built$x, built$y))]
  stopifnot(!anyNA(end_a), !anyNA(end_b), !anyNA(drawn), !anyDuplicated(nodes$label))
  number <- function(x) sprintf("%.17g", as.numeric(x))
  width <- rep_len(segment$aes_params$linewidth, length(end_a))
  # Radix order is locale independent.
  swap <- vapply(seq_along(end_a), function(i) {
    order(c(end_a[[i]], end_b[[i]]), method = "radix")[[1L]] == 2L
  }, logical(1))
  edge <- paste(ifelse(swap, end_b, end_a), ifelse(swap, end_a, end_b), sep = " | ")
  node_values <- lapply(seq_len(nrow(nodes)), function(i) {
    list(color = as.character(nodes$color[[i]]), drawn_colour = drawn[[i]],
         size = number(nodes$size[[i]]), shape = number(nodes$shape[[i]]),
         alpha = number(nodes$alpha[[i]]))
  })
  names(node_values) <- nodes$label
  edge_values <- as.list(number(width))
  names(edge_values) <- edge
  list(
    n_nodes = nrow(nodes),
    n_edges = length(edge),
    nodes = node_values[order(names(node_values), method = "radix")],
    edges = edge_values[order(names(edge_values), method = "radix")]
  )
}

# ---- clustering ----------------------------------------------------------------

# The Clustering tab's default parameters, fixed here so the goldens keep their input.
richr_adoption_cluster_params <- function(engine) {
  switch(engine,
    richR = list(cutoff = 0.5, overlap = 0.5, minSize = 2),
    hierarchical = list(distance_metric = "kappa", distance_cutoff = 0.5,
                        linkage_method = "average", linkage_cutoff = 0.5, min_terms = 2,
                        min_value = 0.1),
    david = list(similarity_threshold = 0.5, initial_group_membership = 3,
                 final_group_membership = 3, multiple_linkage_threshold = 0.5),
    stop("unknown engine: ", engine)
  )
}

# variant "old": list A and list B with the richR 0.1.6 labels.
# variant "new": list B carries the newer label of pathway 04145, nothing else changed.
richr_adoption_cluster_inputs <- function(variant = c("old", "new")) {
  variant <- match.arg(variant)
  read <- function(name) {
    richr_adoption_read_tsv(richr_adoption_path(paste0(name, ".tsv")),
                            unlist(richr_adoption_meta()$tables[[name]]))
  }
  list(listA = read("cluster-list-a-old"), listB = read(paste0("cluster-list-b-", variant)))
}

# The app's clustering job. Collation is fixed because merge() sorts by term text.
richr_adoption_cluster <- function(engine, variant = "old",
                                   inputs = richr_adoption_cluster_inputs(variant)) {
  withr::local_collate("C")
  richr_adoption_quiet(richStudio:::workspace_cluster_compute(
    inputs, engine, richr_adoption_cluster_params(engine), "ws015"
  ))
}

# A clustering table as plain columns, in the form the golden files store.
richr_adoption_plain <- function(df) {
  df <- as.data.frame(df, stringsAsFactors = FALSE)
  rownames(df) <- NULL
  for (column in names(df)) df[[column]] <- unname(df[[column]])
  df
}

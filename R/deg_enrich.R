# Function to enrich DEG sets

# Historical inactive example: see the deg_enrich.R section in
# The reference is in `docs/development/historical-r-examples.md`.

# Historical inactive example: see the deg_enrich.R section in
# The reference is in `docs/development/historical-r-examples.md`.

# Gene identifier column: the exact header name first, then the first
# case-insensitive pattern match (the legacy rule). NA when nothing matches.
query_gene_column <- function(x, header) {
  if (length(header) != 1L || is.na(header) || !nzchar(header)) {
    return(NA_character_)
  }
  header <- as.character(header)
  columns <- colnames(x)
  if (header %in% columns) {
    return(header)
  }
  matches <- tryCatch(
    grep(header, columns, ignore.case = TRUE, value = TRUE),
    error = function(e) character()
  )
  if (length(matches)) matches[[1]] else NA_character_
}

# Query identifiers exactly as submitted: the gene column's values without NA or
# blank entries, in source order, case unchanged, not deduplicated.
query_gene_ids <- function(x, header) {
  column <- query_gene_column(x, header)
  if (is.na(column)) {
    stop("Gene identifier column was not found.", call. = FALSE)
  }
  ids <- as.character(x[[column]])
  # The review snapshot's blank rule, on bytes, so snapshot and worker IDs
  # agree.
  ids[!review_is_blank(ids)]
}

# The one place for the app's significance and term-size rule (SPEC-WS-015).
# richR 0.2.x defaults to both cutoffs and drops small terms before adjustment, so
# the call asks for every overlapping term with a raw p-value and the rows are
# filtered here. The constants (0.05, 500, 10 and 2) reproduce richR 0.1.6. Only
# `@result` is filtered; the other slots stay as richR returned them.
richstudio_enrich_preserving <- function(x, anntype, annot_data, ontology, universe) {
  no_size_limit <- .Machine$integer.max
  enriched <- if (anntype == "GO") {
    richR::richGO(x = x, godata = annot_data, ontology = ontology, universe = universe,
                  pvalue = 0.05, padj = NULL, minGSSize = 1, maxGSSize = no_size_limit)
  } else if (anntype == "KEGG") {
    richR::richKEGG(x = x, kodata = annot_data, ontology = ontology, universe = universe,
                    pvalue = 0.05, padj = NULL, minGSSize = 1, maxGSSize = no_size_limit)
  } else {
    richR::enrich(x = x, object = annot_data, universe = universe,
                  pvalue = 0.05, padj = NULL, minGSSize = 1, maxGSSize = no_size_limit)
  }
  terms <- enriched@result
  keep <- terms$Pvalue < 0.05 & terms$Annotated <= 500 &
    ((terms$Significant >= 2 & terms$Annotated >= 10) | terms$RichFactor == 1)
  enriched@result <- terms[which(keep), , drop = FALSE]
  enriched
}

# richR 0.1.6 built Reactome annotation as gene and pathway name only, so its results
# were keyed by name. richR 0.2.x adds the R-HSA identifier as a term column and keys
# by it; dropping that column here keeps name keys. The cache is not touched.
richstudio_reactome_name_keys <- function(annot_data) {
  frame <- if (inherits(annot_data, "Annot")) annot_data@annot else annot_data
  if (!is.data.frame(frame) || !all(c("GeneID", "Term", "Annot") %in% names(frame))) {
    return(annot_data)
  }
  keyed <- frame[, c("GeneID", "Annot"), drop = FALSE]
  if (!inherits(annot_data, "Annot")) return(keyed)
  annot_data@annot <- keyed
  annot_data
}

# x: deg to analyze
# header: name of vector in question
# universe: NULL for the annotation universe, or an explicit character vector forwarded
# to the public richR route (richR intersects it with the annotation).
shiny_enrich <- function(x, header, species, anntype, keytype, ontology,
                         annotation_builder = richstudio_build_annotation, universe = NULL) {
  x <- query_gene_ids(x, header)
  if (length(x) == 0) {
    stop("No query genes remain after input filtering.", call. = FALSE)
  }
  annot_data <- annotation_builder(
    species = species,
    keytype = keytype,
    anntype = anntype
  )

  if (anntype == "Reactome") {
    annot_data <- richstudio_reactome_name_keys(annot_data)
  }
  richstudio_enrich_preserving(x, anntype, annot_data, ontology, universe)
}

# Run the app's enrichment worker synchronously so its input and result handling
# can be exercised with deterministic annotation fixtures. The Shiny observer
# calls this function inside its existing future.
# background: NULL (annotation universe) or list(mode = "explicit", ids = <character>).
# An explicit background is reviewed against the annotation first; any incompatible
# query/background pair stops the run before richR is called.
run_enrichment_jobs <- function(deg_inputs, cutoff, species, anntype, keytype,
                                ontology, annotation_builder = richstudio_build_annotation,
                                background = NULL) {
  explicit <- !is.null(background) && identical(background$mode, "explicit")
  annotation_ids <- NULL
  if (explicit) {
    capability <- enrichment_background_capability()
    if (!isTRUE(capability$available)) {
      stop("Custom background is unavailable: ", capability$reason, call. = FALSE)
    }
    # Build the annotation once; every gene list below reuses it.
    annot_data <- annotation_builder(species=species, keytype=keytype, anntype=anntype)
    annotation_ids <- enrichment_background_annotation_ids(annot_data, anntype, ontology)
    annotation_builder <- function(species, keytype, anntype) annot_data
  }
  results <- vector("list", length(deg_inputs))
  for (i in seq_along(deg_inputs)) {
    inp <- deg_inputs[[i]]
    rule <- inp$query_rule
    x_use <- inp$df
    if (!is.null(rule)) {
      # A reviewed rule is authoritative: its own column and cutoff, never
      # `cutoff`.
      if (!identical(rule$role, "none")) {
        p <- x_use[[rule$column]]
        x_use <- x_use[!is.na(p) & p < rule$cutoff, , drop = FALSE]
      }
      header <- rule$gene_col
    } else {
      col_lower <- tolower(colnames(x_use))
      padj_idx <- which(col_lower == "padj")
      pval_idx <- which(col_lower == "pvalue")
      if (length(padj_idx) > 0) {
        padj_col <- colnames(x_use)[padj_idx[1]]
        x_use <- x_use[
          !is.na(x_use[[padj_col]]) & x_use[[padj_col]] < cutoff,
          ,
          drop = FALSE
        ]
      } else if (length(pval_idx) > 0) {
        pval_col <- colnames(x_use)[pval_idx[1]]
        x_use <- x_use[
          !is.na(x_use[[pval_col]]) & x_use[[pval_col]] < cutoff,
          ,
          drop = FALSE
        ]
      }
      header <- inp$gene_header
    }
    if (nrow(x_use) == 0) {
      stop(
        "No query genes remain after input filtering for '",
        inp$name,
        "'.",
        call. = FALSE
      )
    }
    if (
      !is.null(rule) &&
        !identical(query_gene_ids(x_use, header), as.character(inp$ids))
    ) {
      stop(
        "Submitted genes differ from the reviewed snapshot for ",
        inp$name,
        call. = FALSE
      )
    }

    if (explicit) {
      review <- enrichment_background_review(
        background$ids, query_gene_ids(x_use, header), annotation_ids)
      if (!isTRUE(review$ok)) {
        stop("Background rejected for '", inp$name, "': ",
             paste(review$problems, collapse = " "), call. = FALSE)
      }
    }
    enriched <- shiny_enrich(
      x = x_use, header = header, species = species,
      anntype = anntype, keytype = keytype, ontology = ontology,
      annotation_builder = annotation_builder,
      universe = if (explicit) background$ids else NULL
    )
    result <- list(
      name = inp$name,
      result = enriched@result,
      anntype = anntype,
      keytype = keytype,
      ontology = ontology,
      species = species,
      background = enrichment_background_record(
        enriched, background, annotation_ids, species = species, anntype = anntype,
        keytype = keytype, ontology = ontology)
    )
    if (!is.null(rule)) {
      result$query_rule <- rule
      result$n_submitted <- length(inp$ids)
      result$revision_digest <- inp$revision_digest
    }
    results[[i]] <- result
  }
  results
}

# Historical inactive example: see the deg_enrich.R section in
# The reference is in `docs/development/historical-r-examples.md`.

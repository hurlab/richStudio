# Functions to merge and cluster enrichment results
#
# This module provides clustering functionality for functional enrichment
# results.
# It supports multiple clustering methods:
#   1. richR::richCluster - Original Kappa-based clustering (from richR package)
#   2. richCluster::cluster - Hierarchical clustering with flexible linkage
# methods
#   3. richCluster::david_cluster - DAVID's functional clustering algorithm
#
# @author richStudio Development Team

#' @importFrom dplyr %>% group_by summarise arrange first n ungroup select
#' any_of mutate
#' @importFrom rlang .data

# Null-coalescing operator (define at top so it's available throughout)
#' @keywords internal
`%||%` <- function(x, y) if (is.null(x)) y else x


# Ensure pipe is available when dplyr isn't attached (e.g., in non-tidyverse
# contexts)
if (!exists("%>%")) {
  `%>%` <- dplyr::`%>%`
}

#' Check if richCluster package is available
#'
#' @param require_package Function used to check whether richCluster can be
#' loaded.
#'   Defaults to \code{requireNamespace}.
#' @param package_version Function used to obtain the installed richCluster
#' version.
#'   Defaults to \code{utils::packageVersion}.
#' @return TRUE if richCluster is installed and loadable, FALSE otherwise
#' @keywords internal
is_rich_cluster_available <- function(
  require_package = requireNamespace,
  package_version = utils::packageVersion
) {
  require_package("richCluster", quietly = TRUE) &&
    package_version("richCluster") >= "2.0.1"
}

#' Normalize enrichment dataframe
#'
#' Coerces column types and fills required columns to avoid downstream errors.
#' @keywords internal
normalize_geneset <- function(df) {
  if (is.null(df) || nrow(df) == 0) {
    return(df)
  }
  if (!("Term" %in% names(df))) {
    stop("Geneset is missing required column 'Term'")
  }
  # Ensure required columns exist
  if (!("GeneID" %in% names(df))) {
    df$GeneID <- NA_character_
  }
  if (!("Annot" %in% names(df))) {
    df$Annot <- df$Term
  }

  # Coerce types
  df$Term <- as.character(df$Term)
  df$Annot <- as.character(df$Annot)
  df$GeneID <- as.character(df$GeneID)

  # Coerce p-values to numeric if present (do not drop rows)
  if ("Pvalue" %in% names(df)) {
    df$Pvalue <- suppressWarnings(as.numeric(df$Pvalue))
  }
  if ("Padj" %in% names(df)) {
    df$Padj <- suppressWarnings(as.numeric(df$Padj))
  }

  # Drop rows without a Term
  df[!is.na(df$Term) & nzchar(df$Term), , drop = FALSE]
}


#' Merge multiple genesets (enrichment results) for clustering
#'
#' Combines multiple enrichment result dataframes by merging on the Term column.
#' GeneIDs are combined (unique), p-values are averaged, and columns are
#' suffixed
#' with the geneset name for traceability.
#'
#' @param genesets A named list of dataframes, each containing enrichment
#' results.
#'   Each dataframe must have at least columns: Term, GeneID, Pvalue, Padj,
#' Annot.
#'
#' @return A merged dataframe with combined GeneIDs, averaged p-values, and
#'   per-geneset columns suffixed with geneset names.
#'
#' @examples
#' # Load example enrichment results
#' go1 <- read.delim(system.file("extdata", "go1.txt", package = "richStudio"))
#' go2 <- read.delim(system.file("extdata", "go2.txt", package = "richStudio"))
#'
#' # Merge the genesets
#' genesets <- list(GO1 = go1, GO2 = go2)
#' merged <- merge_genesets(genesets)
#' head(merged[, c("Term", "Pvalue", "Padj")])
#'
#' @seealso \code{\link{perform_clustering}}
#'
#' @export
merge_genesets <- function(genesets) {
  if (length(genesets) == 0) {
    stop("No genesets provided for merging")
  }

  for (i in seq_along(genesets)) {
    genesets[[i]] <- normalize_geneset(genesets[[i]])
  }

  if (is.null(names(genesets))) {
    names(genesets) <- paste0("geneset_", seq_along(genesets))
  }

  # Clean geneset names (remove special characters that cause column issues)
  clean_names <- gsub("[^[:alnum:]_]", "_", names(genesets))
  # Remove multiple consecutive underscores
  clean_names <- gsub("_+", "_", clean_names)
  # Remove leading/trailing underscores
  clean_names <- gsub("^_|_$", "", clean_names)

  # Ensure uniqueness by appending index to duplicates
  if (length(unique(clean_names)) != length(clean_names)) {
    # Find duplicates and make unique
    seen <- list()
    for (i in seq_along(clean_names)) {
      name <- clean_names[i]
      if (is.null(seen[[name]])) {
        seen[[name]] <- 1
      } else {
        seen[[name]] <- seen[[name]] + 1
        clean_names[i] <- paste0(name, "_", seen[[name]])
      }
    }
  }

  names(genesets) <- clean_names

  # Suffix all non 'Term' columns with their geneset name
  for (i in seq_along(genesets)) {
    rownames(genesets[[i]]) <- NULL # prevents rownames from messing up
    non_term_cols <- colnames(genesets[[i]])
    term_idx <- which(non_term_cols == "Term")
    if (length(term_idx) == 0) {
      stop(paste(
        "Geneset",
        names(genesets)[i],
        "does not have a 'Term' column"
      ))
    }
    non_term_cols[-term_idx] <- paste(
      non_term_cols[-term_idx],
      names(genesets)[i],
      sep = "_"
    )
    colnames(genesets[[i]]) <- non_term_cols
  }

  # Save geneset names before merge (needed for column lookups after rm)
  gs_names_clean <- clean_names

  # Merge genesets
  if (length(genesets) == 1) {
    merged_gs <- genesets[[1]]
  } else {
    merged_gs <- Reduce(
      function(a, b) base::merge(a, b, by = "Term", all = TRUE),
      genesets
    )
  }
  # Free original geneset copies now that merge is complete
  rm(genesets)

  # Combine unique 'GeneID' elements
  geneid_cols <- paste("GeneID", gs_names_clean, sep = "_")
  geneid_cols_present <- geneid_cols[geneid_cols %in% colnames(merged_gs)]
  if (length(geneid_cols_present) > 0) {
    if (length(geneid_cols_present) == 1) {
      merged_gs$GeneID <- merged_gs[[geneid_cols_present]]
    } else {
      # Paste all GeneID columns, then deduplicate per row
      raw_ids <- do.call(paste, c(merged_gs[geneid_cols_present], sep = ","))
      merged_gs$GeneID <- vapply(
        strsplit(raw_ids, ","),
        function(x) {
          paste(unique(x[!is.na(x) & x != "NA" & nzchar(x)]), collapse = ",")
        },
        character(1)
      )
    }
  }

  # Combine unique 'Annot' elements
  annot_cols <- paste("Annot", gs_names_clean, sep = "_")
  annot_cols_present <- annot_cols[annot_cols %in% colnames(merged_gs)]
  if (length(annot_cols_present) > 0) {
    if (length(annot_cols_present) == 1) {
      merged_gs$Annot <- merged_gs[[annot_cols_present]]
    } else {
      merged_gs$Annot <- apply(
        merged_gs[, annot_cols_present, drop = FALSE],
        1,
        function(x) {
          paste(unique(na.omit(as.character(x))), collapse = ",")
        }
      )
    }
    merged_gs <- dplyr::select(merged_gs, -dplyr::any_of(annot_cols_present))
  }

  # Average Pvalue
  pval_cols <- paste("Pvalue", gs_names_clean, sep = "_")
  pval_cols_present <- pval_cols[pval_cols %in% colnames(merged_gs)]
  if (length(pval_cols_present) > 0) {
    merged_gs$Pvalue <- rowMeans(
      merged_gs[, pval_cols_present, drop = FALSE],
      na.rm = TRUE
    )
  }

  # Average Padj
  padj_cols <- paste("Padj", gs_names_clean, sep = "_")
  padj_cols_present <- padj_cols[padj_cols %in% colnames(merged_gs)]
  if (length(padj_cols_present) > 0) {
    merged_gs$Padj <- rowMeans(
      merged_gs[, padj_cols_present, drop = FALSE],
      na.rm = TRUE
    )
  }

  merged_gs
}


#' Perform clustering using the selected method
#'
#' This is the main clustering dispatcher function that routes to the
#' appropriate
#' clustering implementation based on the selected method.
#'
#' @param merged_gs Merged geneset dataframe (output of merge_genesets)
#' @param method Clustering method: "richR" (original), "hierarchical", or
#' "david"
#' @param params List of clustering parameters (varies by method):
#'   \itemize{
#'     \item richR: cutoff, overlap, minSize
#'     \item hierarchical: distance_metric, distance_cutoff, linkage_method,
#'       linkage_cutoff, min_terms, min_value
#'     \item david: similarity_threshold, initial_group_membership,
#'       final_group_membership, multiple_linkage_threshold
#'   }
#' @param gs_names Character vector of geneset names (for output formatting)
#' @param raw_genesets Optional list of enrichment dataframes passed to the
#'   hierarchical and DAVID methods. Defaults to \code{NULL}, which uses
#'   \code{list(merged_gs)}. Ignored by the richR method.
#'
#' @return A list containing clustering results with components:
#'   \itemize{
#'     \item cluster_df: Dataframe with cluster assignments and term details
#'     \item cluster_summary: Summary dataframe with cluster representative
#' terms
#'     \item method: The clustering method used
#'     \item params: Parameters used for clustering
#'   }
#'
#' @examples
#' # Load and merge example data
#' go1 <- read.delim(system.file("extdata", "go1.txt", package = "richStudio"))
#' go2 <- read.delim(system.file("extdata", "go2.txt", package = "richStudio"))
#' genesets <- list(GO1 = go1, GO2 = go2)
#' merged <- merge_genesets(genesets)
#'
#' # Perform clustering with richR method
#' params <- list(cutoff = 0.5, overlap = 0.5, minSize = 2)
#' result <- perform_clustering(merged, method = "richR", params = params)
#'
#' # View results
#' if (nrow(result$cluster_df) > 0) {
#'   head(result$cluster_summary)
#' }
#'
#' @seealso \code{\link{merge_genesets}}, \code{\link{get_clustering_methods}}
#'
#' @export
perform_clustering <- function(
  merged_gs,
  method = "richR",
  params = list(),
  gs_names = NULL,
  raw_genesets = NULL
) {
  # Validate input
  if (is.null(merged_gs) || nrow(merged_gs) == 0) {
    stop("No data provided for clustering")
  }

  required_cols <- c("Term", "GeneID")
  missing_cols <- setdiff(required_cols, colnames(merged_gs))
  if (length(missing_cols) > 0) {
    stop(paste(
      "Missing required columns:",
      paste(missing_cols, collapse = ", ")
    ))
  }

  # Ensure numeric Pvalue/Padj
  if ("Pvalue" %in% names(merged_gs)) {
    merged_gs$Pvalue <- suppressWarnings(as.numeric(merged_gs$Pvalue))
  }
  if ("Padj" %in% names(merged_gs)) {
    merged_gs$Padj <- suppressWarnings(as.numeric(merged_gs$Padj))
  }

  # Check if richCluster is available for hierarchical/david methods
  if (method %in% c("hierarchical", "david") && !is_rich_cluster_available()) {
    stop(paste0(
      "richCluster 2.0.1 or newer is required for the '",
      method,
      "' method.\n",
      "Install or update it with: install.packages('richCluster')"
    ))
  }

  result <- tryCatch(
    {
      switch(
        method,
        "richR" = cluster_rich_r(merged_gs, params, gs_names),
        "hierarchical" = cluster_hierarchical(
          merged_gs,
          params,
          gs_names,
          raw_genesets
        ),
        "david" = cluster_david(merged_gs, params, gs_names, raw_genesets),
        stop(paste("Unknown clustering method:", method))
      )
    },
    error = function(e) {
      stop(paste("Clustering failed:", conditionMessage(e)), call. = FALSE)
    }
  )

  result$method <- method
  result$params <- params

  result
}


#' Original richR clustering method
#'
#' Uses richR::richCluster for Kappa-based clustering. This is the original
#' method used in richStudio_hurlab-server.
#'
#' @param merged_gs Merged geneset dataframe
#' @param params List with: cutoff (similarity cutoff), overlap, minSize
#' @param gs_names Geneset names for output
#' @return Clustering result list
#' @keywords internal
cluster_rich_r <- function(merged_gs, params, gs_names) {
  # Set defaults
  # kappa similarity threshold (0-1); terms must meet this to join a cluster
  cutoff <- params$cutoff %||% 0.5
  # minimum fraction of shared genes (0-1) required to link two terms
  overlap <- params$overlap %||% 0.5
  min_size <- params$minSize %||% 2

  # richCluster names rows by Annot, so a repeated key stops it with a raw R
  # error. Old and new KEGG results with a renamed pathway repeat one. The job
  # panel shows only the first line (at most 300 characters), so what is wrong
  # and what to do come before the pathway list. A repeat can have other causes.
  keys <- as.character(merged_gs$Annot)
  repeated <- unique(keys[!is.na(keys) & duplicated(keys)])
  if (length(repeated)) {
    named <- vapply(utils::head(repeated, 2L), function(key) {
      labels <- unique(as.character(merged_gs$Term[which(keys == key)]))
      labels <- gsub("[[:cntrl:]]", " ", labels)
      sprintf("%s (%s)", key, paste(labels, collapse = " / "))
    }, character(1))
    others <- length(repeated) - 2L
    stop("A pathway key appears more than once in the combined input. ",
         "Common cause: a renamed pathway. ",
         "Run the older gene list again on the current version, ",
         "or remove the repeated rows. ",
         "Repeated pathway: ", paste(named, collapse = ", "),
         if (others > 0L) sprintf(" and %d others", others),
         call. = FALSE)
  }

  # Perform clustering using richR
  clustered_gs <- richR::richCluster(
    x = merged_gs,
    gene = NULL,
    cutoff = cutoff,
    overlap = overlap,
    minSize = min_size
  )

  # Check if clustering returned results
  if (is.null(clustered_gs) || nrow(clustered_gs) == 0) {
    return(list(
      cluster_df = data.frame(),
      cluster_summary = data.frame(),
      raw_result = clustered_gs
    ))
  }

  # Order clusters by ascending cluster number
  if ("AnnotationCluster" %in% colnames(clustered_gs)) {
    clustered_gs <- clustered_gs[
      order(as.numeric(clustered_gs$AnnotationCluster)),
    ]
  }

  # For single enrichment results, merged_gs has Pvalue/Padj/GeneID directly
  # (not Pvalue_name/Padj_name). Add suffixed copies so get_cluster_list_rich_r
  # and downstream visualization (comprehensive_hmap) work correctly.
  if (!is.null(gs_names) && length(gs_names) == 1) {
    gs <- gs_names[1]
    if (
      "Pvalue" %in%
        colnames(merged_gs) &&
        !paste0("Pvalue_", gs) %in% colnames(merged_gs)
    ) {
      merged_gs[[paste0("Pvalue_", gs)]] <- merged_gs$Pvalue
    }
    if (
      "Padj" %in%
        colnames(merged_gs) &&
        !paste0("Padj_", gs) %in% colnames(merged_gs)
    ) {
      merged_gs[[paste0("Padj_", gs)]] <- merged_gs$Padj
    }
    if (
      "GeneID" %in%
        colnames(merged_gs) &&
        !paste0("GeneID_", gs) %in% colnames(merged_gs)
    ) {
      merged_gs[[paste0("GeneID_", gs)]] <- merged_gs$GeneID
    }
  }

  # Build cluster list with term details
  cluster_list <- get_cluster_list_rich_r(clustered_gs, merged_gs, gs_names)

  # Build cluster summary dataframe
  cluster_summary <- build_cluster_summary(cluster_list)

  list(
    cluster_df = cluster_list,
    cluster_summary = cluster_summary,
    raw_result = clustered_gs
  )
}


#' Hierarchical clustering using richCluster package
#'
#' Uses richCluster::cluster for flexible hierarchical clustering with
#' user-selectable distance metrics and linkage methods.
#'
#' @param merged_gs Merged geneset dataframe
#' @param params List with: distance_metric (kappa/jaccard), distance_cutoff,
#'   linkage_method (single/complete/average/ward), linkage_cutoff, min_terms,
#' min_value
#' @param gs_names Geneset names for output
#' @return Clustering result list
#' @keywords internal
cluster_hierarchical <- function(
  merged_gs,
  params,
  gs_names,
  raw_genesets = NULL
) {
  # Set defaults
  distance_metric <- params$distance_metric %||% "kappa"
  # pairwise similarity cutoff (0-1) for kappa/Jaccard; pairs at or above this
  # are considered connected
  distance_cutoff <- params$distance_cutoff %||% 0.5
  linkage_method <- params$linkage_method %||% "average"
  # dendrogram cut height (0-1) at which clusters are extracted
  linkage_cutoff <- params$linkage_cutoff %||% 0.5
  min_terms <- params$min_terms %||% 2
  min_value <- params$min_value %||% 0.1

  # Prepare input as list of dataframes (richCluster expects this format)
  enrichment_list <- raw_genesets %||% list(merged_gs)
  if (is.null(names(enrichment_list))) {
    names(enrichment_list) <- paste0("geneset_", seq_along(enrichment_list))
  }
  enrichment_list <- lapply(enrichment_list, normalize_geneset)

  # Pre-filter by Pvalue before passing to richCluster
  enrichment_list <- lapply(enrichment_list, function(df) {
    if ("Pvalue" %in% names(df)) {
      df[!is.na(df$Pvalue) & df$Pvalue < min_value, , drop = FALSE]
    } else {
      df
    }
  })
  # Remove any empty dataframes after filtering
  enrichment_list <- enrichment_list[vapply(
    enrichment_list,
    function(df) is.data.frame(df) && nrow(df) > 0,
    logical(1)
  )]
  if (length(enrichment_list) == 0) {
    return(list(
      cluster_df = data.frame(),
      cluster_summary = data.frame(),
      raw_result = NULL,
      distance_matrix = NULL
    ))
  }

  cluster_result <- richCluster::cluster(
    enrichment_results = enrichment_list,
    df_names = names(enrichment_list),
    min_terms = min_terms,
    min_value = 1,
    filter_on = "Pvalue",
    gene_delim = ",",
    distance_metric = distance_metric,
    distance_cutoff = distance_cutoff,
    linkage_method = linkage_method,
    linkage_cutoff = linkage_cutoff
  )

  # Convert to standard format
  cluster_df <- cluster_result$cluster_df

  # Check if clustering returned results
  if (is.null(cluster_df) || nrow(cluster_df) == 0) {
    return(list(
      cluster_df = data.frame(),
      cluster_summary = data.frame(),
      raw_result = cluster_result,
      distance_matrix = cluster_result$distance_matrix
    ))
  }

  # Add geneset-specific columns if gs_names provided
  if (!is.null(gs_names) && length(gs_names) > 0) {
    # For single enrichment results, merged_gs has Pvalue/Padj/GeneID directly
    # (not Pvalue_name/Padj_name). Add suffixed copies so add_geneset_columns
    # and downstream visualization (comprehensive_hmap) work correctly.
    if (length(gs_names) == 1) {
      gs <- gs_names[1]
      if (
        "Pvalue" %in%
          colnames(merged_gs) &&
          !paste0("Pvalue_", gs) %in% colnames(merged_gs)
      ) {
        merged_gs[[paste0("Pvalue_", gs)]] <- merged_gs$Pvalue
      }
      if (
        "Padj" %in%
          colnames(merged_gs) &&
          !paste0("Padj_", gs) %in% colnames(merged_gs)
      ) {
        merged_gs[[paste0("Padj_", gs)]] <- merged_gs$Padj
      }
      if (
        "GeneID" %in%
          colnames(merged_gs) &&
          !paste0("GeneID_", gs) %in% colnames(merged_gs)
      ) {
        merged_gs[[paste0("GeneID_", gs)]] <- merged_gs$GeneID
      }
    }
    retained_names <- names(enrichment_list)
    cluster_df <- add_geneset_columns(cluster_df, merged_gs, retained_names)
    cluster_df <- drop_numeric_dataset_aliases(cluster_df, retained_names)
  }

  # Build cluster summary
  cluster_summary <- build_cluster_summary(cluster_df)

  list(
    cluster_df = cluster_df,
    cluster_summary = cluster_summary,
    raw_result = cluster_result,
    distance_matrix = cluster_result$distance_matrix
  )
}


#' DAVID functional clustering
#'
#' Uses richCluster::david_cluster for DAVID-style functional clustering
#' with multiple linkage thresholds.
#'
#' @param merged_gs Merged geneset dataframe
#' @param params List with: similarity_threshold, initial_group_membership,
#'   final_group_membership, multiple_linkage_threshold
#' @param gs_names Geneset names for output
#' @return Clustering result list
#' @keywords internal
cluster_david <- function(merged_gs, params, gs_names, raw_genesets = NULL) {
  # Set defaults
  # DAVID kappa-similarity threshold (0-1) for seeding initial groups
  similarity_threshold <- params$similarity_threshold %||% 0.5
  initial_group_membership <- params$initial_group_membership %||% 3
  final_group_membership <- params$final_group_membership %||% 3
  # min fraction of shared members (0-1) required to merge two groups
  multiple_linkage_threshold <- params$multiple_linkage_threshold %||% 0.5

  # Prepare input
  enrichment_list <- raw_genesets %||% list(merged_gs)
  if (is.null(names(enrichment_list))) {
    names(enrichment_list) <- paste0("geneset_", seq_along(enrichment_list))
  }
  enrichment_list <- lapply(enrichment_list, normalize_geneset)

  cluster_result <- richCluster::david_cluster(
    enrichment_results = enrichment_list,
    df_names = names(enrichment_list),
    similarity_threshold = similarity_threshold,
    initial_group_membership = initial_group_membership,
    final_group_membership = final_group_membership,
    multiple_linkage_threshold = multiple_linkage_threshold
  )

  # Convert to standard format
  cluster_df <- cluster_result$cluster_df

  # Check if clustering returned results
  if (is.null(cluster_df) || nrow(cluster_df) == 0) {
    return(list(
      cluster_df = data.frame(),
      cluster_summary = data.frame(),
      raw_result = cluster_result
    ))
  }

  # Add geneset-specific columns if gs_names provided
  if (!is.null(gs_names) && length(gs_names) > 0) {
    # For single enrichment results, merged_gs has Pvalue/Padj/GeneID directly
    # (not Pvalue_name/Padj_name). Add suffixed copies so add_geneset_columns
    # and downstream visualization (comprehensive_hmap) work correctly.
    if (length(gs_names) == 1) {
      gs <- gs_names[1]
      if (
        "Pvalue" %in%
          colnames(merged_gs) &&
          !paste0("Pvalue_", gs) %in% colnames(merged_gs)
      ) {
        merged_gs[[paste0("Pvalue_", gs)]] <- merged_gs$Pvalue
      }
      if (
        "Padj" %in%
          colnames(merged_gs) &&
          !paste0("Padj_", gs) %in% colnames(merged_gs)
      ) {
        merged_gs[[paste0("Padj_", gs)]] <- merged_gs$Padj
      }
      if (
        "GeneID" %in%
          colnames(merged_gs) &&
          !paste0("GeneID_", gs) %in% colnames(merged_gs)
      ) {
        merged_gs[[paste0("GeneID_", gs)]] <- merged_gs$GeneID
      }
    }
    cluster_df <- add_geneset_columns(cluster_df, merged_gs, gs_names)
    cluster_df <- drop_numeric_dataset_aliases(cluster_df, gs_names)
  }

  # Build cluster summary
  cluster_summary <- build_cluster_summary(cluster_df)

  list(
    cluster_df = cluster_df,
    cluster_summary = cluster_summary,
    raw_result = cluster_result
  )
}


#' Build cluster list from richR clustering result
#'
#' @param clustered_gs Output from richR::richCluster
#' @param merged_gs Original merged geneset
#' @param gs_names Geneset names
#' @return Dataframe with cluster assignments and term details
#' @keywords internal
get_cluster_list_rich_r <- function(clustered_gs, merged_gs, gs_names) {
  if (is.null(gs_names) || length(gs_names) == 0) {
    gs_names <- "merged"
  }

  # Check required columns
  if (!("Cluster" %in% colnames(clustered_gs))) {
    return(data.frame())
  }

  # Get list of Annots in cluster, index=cluster#
  term_indices <- lapply(clustered_gs$Cluster, function(x) {
    unlist(strsplit(x, ","))
  })

  # For each cluster #, find matching row in merged_gs corresponding to Annot
  cluster_list <- data.frame()

  # Handle case where merged_gs doesn't have Annot column
  if (!("Annot" %in% colnames(merged_gs))) {
    # Try to use Term as fallback
    if ("Term" %in% colnames(merged_gs)) {
      merged_gs$Annot <- merged_gs$Term
    } else {
      return(data.frame())
    }
  }

  for (i in seq_along(term_indices)) {
    annots <- term_indices[[i]]
    matching_rows <- merged_gs[merged_gs$Annot %in% annots, , drop = FALSE]
    if (nrow(matching_rows) > 0) {
      matching_rows$Cluster <- i
      cluster_list <- rbind(cluster_list, matching_rows)
    }
  }

  if (nrow(cluster_list) == 0) {
    return(data.frame())
  }

  # Select relevant columns
  base_cols <- c("Cluster", "Term", "Annot", "GeneID", "Pvalue", "Padj")
  geneset_cols <- c(
    paste0("Pvalue_", gs_names),
    paste0("Padj_", gs_names),
    paste0("GeneID_", gs_names)
  )

  available_cols <- intersect(
    c(base_cols, geneset_cols),
    colnames(cluster_list)
  )
  cluster_list <- cluster_list[, available_cols, drop = FALSE]

  cluster_list
}


#' Add geneset-specific columns to cluster dataframe
#'
#' @param cluster_df Cluster dataframe
#' @param merged_gs Original merged geneset
#' @param gs_names Geneset names
#' @return Updated cluster dataframe
#' @keywords internal
add_geneset_columns <- function(cluster_df, merged_gs, gs_names) {
  if (
    !("Term" %in% colnames(cluster_df)) || !("Term" %in% colnames(merged_gs))
  ) {
    return(cluster_df)
  }

  # Read from an immutable snapshot because numeric dataset names can overlap
  # upstream positional suffixes. Do not backfill from merged_gs: it predates
  # per-dataset filtering and could restore excluded membership.
  positional_source <- cluster_df
  for (i in seq_along(gs_names)) {
    gs_name <- gs_names[[i]]
    for (field in c("Pvalue", "Padj", "GeneID")) {
      named_col <- paste0(field, "_", gs_name)
      positional_col <- paste0(field, "_", i)
      if (positional_col %in% names(positional_source)) {
        cluster_df[[named_col]] <- positional_source[[positional_col]]
      }
    }
  }

  cluster_df
}

# Remove positional metric aliases unless a requested numeric dataset name uses
# that exact column name. raw_result remains untouched for upstream inspection.
drop_numeric_dataset_aliases <- function(cluster_df, gs_names) {
  if (is.null(gs_names) || length(gs_names) == 0) {
    return(cluster_df)
  }

  fields <- c("Pvalue", "Padj", "GeneID")
  positional <- grep(
    "^(Pvalue|Padj|GeneID)_[0-9]+$",
    names(cluster_df),
    value = TRUE
  )
  named <- unlist(
    lapply(fields, function(field) paste0(field, "_", gs_names)),
    use.names = FALSE
  )
  aliases <- setdiff(positional, named)
  if (length(aliases) > 0) {
    cluster_df <- cluster_df[, !names(cluster_df) %in% aliases, drop = FALSE]
  }
  cluster_df
}

#' Build cluster summary with representative terms
#'
#' Creates a summary dataframe with one row per cluster, showing the
#' representative term (most significant) for each cluster.
#'
#' @param cluster_df Full cluster dataframe
#' @return Summary dataframe with cluster representatives
#' @keywords internal
build_cluster_summary <- function(cluster_df) {
  if (is.null(cluster_df) || nrow(cluster_df) == 0) {
    return(data.frame())
  }

  # Check for required columns
  if (
    !("Cluster" %in% colnames(cluster_df)) ||
      !("Term" %in% colnames(cluster_df))
  ) {
    return(data.frame())
  }

  # Get representative term per cluster (most significant by Pvalue or Padj)
  value_col <- if ("Padj" %in% colnames(cluster_df)) {
    "Padj"
  } else if ("Pvalue" %in% colnames(cluster_df)) {
    "Pvalue"
  } else {
    NULL
  }

  if (is.null(value_col)) {
    # No p-value column, just count terms
    summary_df <- cluster_df %>%
      dplyr::group_by(.data[["Cluster"]]) %>%
      dplyr::summarise(
        Representative_Term = dplyr::first(.data[["Term"]]),
        n_terms = dplyr::n(),
        .groups = "drop"
      )
  } else {
    summary_df <- cluster_df %>%
      dplyr::group_by(.data[["Cluster"]]) %>%
      dplyr::arrange(.data[[value_col]]) %>%
      dplyr::summarise(
        Representative_Term = dplyr::first(.data[["Term"]]),
        n_terms = dplyr::n(),
        min_pvalue = min(.data[[value_col]], na.rm = TRUE),
        .groups = "drop"
      )
  }

  summary_df
}


#' Get clustering method descriptions for UI
#'
#' Returns a list of available clustering methods with descriptions
#' for display in the UI.
#'
#' @return A named list where each element contains:
#'   \itemize{
#'     \item name: Display name for the method
#'     \item description: Detailed description of the method
#'     \item available: Logical indicating if the method can be used
#'   }
#'
#' @examples
#' methods <- get_clustering_methods()
#' names(methods)
#'
#' # Check which methods are available
#' vapply(methods, function(m) m$available, logical(1))
#'
#' @export
get_clustering_methods <- function() {
  methods <- list(
    "richR" = list(
      name = "Legacy Kappa - richR",
      description = paste0(
        "Legacy richR::richCluster algorithm with its own ",
        "enrichment-score threshold; distinct from ",
        "richCluster methods"
      ),
      available = TRUE
    )
  )

  # Check if richCluster is available for additional methods
  if (is_rich_cluster_available()) {
    methods$hierarchical <- list(
      name = "Hierarchical Kappa/Jaccard - richCluster",
      description = paste0(
        "Corrected Kappa/Jaccard similarity with ",
        "selectable hierarchical linkage using ",
        "richCluster"
      ),
      available = TRUE
    )
    methods$david <- list(
      name = "DAVID-style - richCluster",
      description = paste0(
        "DAVID-style seed-and-merge clustering with Kappa ",
        "similarity using richCluster"
      ),
      available = TRUE
    )
  } else {
    methods$hierarchical <- list(
      name = "Hierarchical Kappa/Jaccard - richCluster - Not Available",
      description = "Install richCluster package to enable this method",
      available = FALSE
    )
    methods$david <- list(
      name = "DAVID-style - richCluster - Not Available",
      description = "Install richCluster package to enable this method",
      available = FALSE
    )
  }

  methods
}

# SPEC-WS-015 M0: writes every file of this folder (annotation frames, queries,
# goldens, meta.json and README.md) from the app's own functions on richR 0.1.6.
#
# Usage (see README.md for the full command):
#   Rscript --vanilla make-goldens.R <out-dir> <richR 0.2.1 library>
# richStudio and richR 0.1.6 must be first on the library path. The 0.2.1 library is
# only read for its bundled KEGG label table; its code is never loaded.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 2L)
out <- args[[1L]]
lib_new <- args[[2L]]
dir.create(out, recursive = TRUE, showWarnings = FALSE)
script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
repo <- normalizePath(file.path(dirname(script), "..", "..", ".."))

stopifnot(
  "goldens must be captured on richR 0.1.6" =
    as.character(utils::packageVersion("richR")) == "0.1.6",
  "the second argument must be a library holding richR 0.2.1" =
    utils::packageDescription("richR", lib.loc = lib_new)$Version == "0.2.1"
)
suppressPackageStartupMessages({
  library(richStudio)
  library(richR)
})
invisible(Sys.setlocale("LC_COLLATE", "C"))
source(file.path(repo, "tests", "testthat", "helper-richr-adoption.R"))
options(richstudio.richr_adoption_root = out, width = 100)

write_fixture <- function(df, name) richr_adoption_write_tsv(df, file.path(out, name))
table_classes <- list()
write_table <- function(df, name, file = paste0("golden-", name, ".tsv")) {
  df <- richr_adoption_plain(df)
  write_fixture(df, file)
  table_classes[[name]] <<- lapply(df, function(column) class(column)[[1L]])
  write_meta()
  invisible(df)
}
write_json <- function(x, name) {
  writeLines(jsonlite::toJSON(x, auto_unbox = TRUE, pretty = TRUE, digits = I(17),
                              na = "null", null = "null"),
             file.path(out, name))
}
write_meta <- function() {
  write_json(list(
    richR = as.character(utils::packageVersion("richR")),
    richCluster = as.character(utils::packageVersion("richCluster")),
    R = paste(R.version$major, R.version$minor, sep = "."),
    tables = table_classes
  ), "meta.json")
}

genes <- function(from, to = from) sprintf("g%04d", from:to)

# ---- one membership structure for the three routes -----------------------------

members <- list(
  big520 = genes(1, 520),      # more than 500 annotated genes
  big501 = genes(1, 501),      # just above the 500 limit
  big500 = genes(1, 500),      # exactly at the limit
  fill = genes(521, 1000),
  rich3 = genes(11, 13),       # fewer than 10, fully rich
  single = genes(21),          # one gene, fully rich
  partial5 = genes(31, 35),    # fewer than 10, not fully rich
  nine = genes(41, 49),        # just below the 10 limit
  ten = genes(51, 60),         # exactly 10, two hits
  shared = genes(61, 72),      # the Reactome shared-name pathway (union of two ids)
  mid = genes(101, 140),
  border = genes(201, 250),    # Pvalue below 0.05, Padj above it
  weak = genes(301, 360),      # Pvalue above 0.05
  f1 = genes(371, 400), f2 = genes(401, 430), f3 = genes(431, 460), f4 = genes(461, 490),
  f5 = genes(141, 170)
)

queries <- rbind(
  data.frame(query = "main", gene = c(
    genes(11, 13), genes(21), genes(31, 33), genes(41, 43), genes(51, 52), genes(61, 62),
    genes(68, 69), genes(101, 106), genes(201, 205), genes(301, 303), genes(371), genes(401),
    genes(431), genes(461), "unmapped1")),
  # No reportable term: one hit in a 10-gene term (Pvalue below 0.05) and three genes
  # that are not significant in any large term.
  data.frame(query = "none", gene = c(genes(53), genes(180), genes(251), genes(491)))
)
write_fixture(queries, "queries.tsv")

main_genes <- queries$gene[queries$query == "main" & queries$gene != "unmapped1"]
write_fixture(data.frame(gene = c(unique(c(main_genes, genes(1, 999)[c(TRUE, FALSE)])),
                                  "g0001", "ghost1", "ghost2")),
              "background.tsv")

long <- function(ids, ...) {
  data.frame(GeneID = unlist(members[names(ids)], use.names = FALSE),
             key = rep(unname(ids), lengths(members[names(ids)])), ...)
}

# GO: the columns richR's buildAnnot gives; the CC term must be ignored for BP.
go_ids <- stats::setNames(sprintf("GO:9%06d", seq_along(members)), names(members))
go <- long(go_ids)
go <- data.frame(GeneID = go$GeneID, GOALL = go$key, EVIDENCEALL = "IEA", ONTOLOGYALL = "BP",
                 Annot = paste("synthetic process", names(members)[match(go$key, go_ids)]))
go <- rbind(go, data.frame(GeneID = c(genes(1, 10), genes(1001, 1010)), GOALL = "GO:9999999",
                           EVIDENCEALL = "IEA", ONTOLOGYALL = "CC",
                           Annot = "synthetic component outside BP"))
write_fixture(go, "annot-go.tsv")

# KEGG: real pathway ids whose label is the same in both richR versions, except 04145.
kegg_ids <- c(big520 = "00010", big501 = "00020", big500 = "00030", fill = "00040",
              rich3 = "00051", single = "00052", partial5 = "00061", nine = "00190",
              ten = "00620", shared = "03010", mid = "04145", border = "04010",
              weak = "04060", f1 = "04110", f2 = "04144", f3 = "04151", f4 = "04210",
              f5 = "04310")
stopifnot(identical(names(kegg_ids), names(members)))

# Pathways of the clustering fixtures (their own universe of 200 genes).
cgenes <- function(...) sprintf("c%03d", c(...))
cluster_members <- list(
  "04145" = cgenes(1:20),
  "04144" = cgenes(1:18, 21, 22),
  "04210" = cgenes(1:17, 23:25),
  "04151" = cgenes(1:16, 24, 26),
  "00190" = cgenes(27:100),
  "04110" = cgenes(101:120),
  "04010" = cgenes(121:150),
  "00010" = cgenes(151:200)
)

kegg_labels <- function(lib_loc) {
  env <- new.env(parent = emptyenv())
  utils::data("kegg", "path", package = "richR", lib.loc = lib_loc, envir = env)
  env
}
used <- sort(unique(c(kegg_ids, names(cluster_members))))
old_env <- kegg_labels(dirname(find.package("richR")))
new_env <- kegg_labels(lib_new)
label_of <- function(env, id, column) {
  if (column == "Term") env$kegg.db[id, 1L] else as.character(env$path[id, column])
}
label_table <- data.frame(id = used)
for (column in richr_adoption_label_columns) {
  label_table[[paste0(column, "_0.1.6")]] <- label_of(old_env, used, column)
  label_table[[paste0(column, "_0.2.1")]] <- label_of(new_env, used, column)
}
stopifnot("every KEGG fixture id must be named in both versions" = !anyNA(label_table))
changed <- used[vapply(used, function(id) {
  any(vapply(richr_adoption_label_columns, function(column) {
    !identical(label_of(old_env, id, column), label_of(new_env, id, column))
  }, logical(1)))
}, logical(1))]
stopifnot("04145 must be the only fixture pathway with a changed label" =
            identical(changed, "04145"))
write_fixture(label_table, "kegg-label-ids.tsv")

kegg_annot <- function(gene_lists) {
  path <- rep(names(gene_lists), lengths(gene_lists))
  data.frame(GeneID = unlist(gene_lists, use.names = FALSE), PATH = path,
             Annot = label_of(old_env, path, "Term"))
}
write_fixture(kegg_annot(stats::setNames(members, kegg_ids)), "annot-kegg.tsv")
write_fixture(kegg_annot(cluster_members), "annot-kegg-cluster.tsv")

# Reactome: real human R-HSA ids and names (ReactomePathways.txt, release 99). The
# synthetic gene memberships say nothing about the real pathways. Two ids carry the
# name "Defective ABCA3 causes SMDP3"; they share one gene, and only their union has
# the 10 genes and the two hits that the size rule asks for.
reactome <- list(
  big520 = c("R-HSA-1430728", "Metabolism"),
  big501 = c("R-HSA-168256", "Immune System"),
  big500 = c("R-HSA-162582", "Signal Transduction"),
  fill = c("R-HSA-1266738", "Developmental Biology"),
  rich3 = c("R-HSA-109581", "Apoptosis"),
  single = c("R-HSA-9612973", "Autophagy"),
  partial5 = c("R-HSA-73894", "DNA Repair"),
  nine = c("R-HSA-69306", "DNA Replication"),
  ten = c("R-HSA-109582", "Hemostasis"),
  mid = c("R-HSA-1640170", "Cell Cycle"),
  border = c("R-HSA-397014", "Muscle contraction"),
  weak = c("R-HSA-112316", "Neuronal System"),
  f1 = c("R-HSA-9609507", "Protein localization"),
  f2 = c("R-HSA-5653656", "Vesicle-mediated transport"),
  f3 = c("R-HSA-4839726", "Chromatin organization"),
  f4 = c("R-HSA-1474165", "Reproduction"),
  f5 = c("R-HSA-9748784", "Drug ADME")
)
shared_name <- "Defective ABCA3 causes SMDP3"
reactome_sets <- c(
  lapply(names(reactome), function(role) {
    list(genes = members[[role]], id = reactome[[role]][[1L]], name = reactome[[role]][[2L]])
  }),
  list(list(genes = genes(61, 67), id = "R-HSA-5688399", name = shared_name),
       list(genes = genes(67, 72), id = "R-HSA-5683678", name = shared_name))
)
three <- do.call(rbind, lapply(reactome_sets, function(set) {
  data.frame(GeneID = set$genes, Term = set$id, Annot = set$name)
}))
two <- unique(three[, c("GeneID", "Annot")])
rownames(two) <- NULL
write_fixture(three, "annot-reactome-3col.tsv")
write_fixture(two, "annot-reactome-2col.tsv")

# ---- enrichment goldens ---------------------------------------------------------

for (route in richr_adoption_routes) {
  for (query in c("main", "none")) {
    result <- richr_adoption_enrich(route, richr_adoption_query(query))
    write_table(result, paste0(route, "-", query))
  }
  run <- richr_adoption_background_run(route)
  write_table(run$result, paste0(route, "-background"))
  write_json(richr_adoption_record(run$background),
             paste0("golden-", route, "-background-record.json"))
}

# ---- network golden --------------------------------------------------------------

n <- function(...) paste(sprintf("n%02d", c(...)), collapse = ",")
network <- data.frame(
  Annot = sprintf("NT%02d", 1:9),
  Term = paste("network term", LETTERS[1:9]),
  Annotated = c(20L, 18L, 15L, 25L, 12L, 14L, 16L, 17L, 30L),
  Significant = c(5L, 4L, 3L, 4L, 3L, 3L, 3L, 3L, 2L),
  Pvalue = c(1e-6, 1e-4, 0.001, 0.01, 0.02, 0.04, 0.049, 0.05, 0.2),
  Padj = c(1e-5, 5e-4, 0.003, 0.02, 0.06, 0.08, 0.09, 0.09, 0.3),
  GeneID = c(n(1:5), n(1:3, 6), n(4, 5, 7), n(6:9), n(8:10), n(2, 10, 11), n(11, 12, 1),
             n(1, 2, 12), n(3, 13))
)
write_fixture(network, "network-input.tsv")
network_values <- richr_adoption_network_values(
  richr_adoption_network(richr_adoption_network_input()))
write_json(network_values, "golden-network.json")

# ---- observed: one added row with a missing Pvalue ------------------------------

observe <- function(expr) {
  warnings <- character()
  lines <- withCallingHandlers(
    tryCatch(expr, error = function(e) {
      c("error (verbatim):", conditionMessage(e),
        paste("in call:", paste(deparse(conditionCall(e)), collapse = " ")))
    }),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  c(lines, if (length(warnings)) c("warnings (verbatim):", unique(warnings)))
}

with_missing <- rbind(
  richr_adoption_network_input(),
  data.frame(Annot = "NT10", Term = "network term J", Annotated = 11L, Significant = 3L,
             Pvalue = NA_real_, Padj = 0.09, GeneID = n(1, 4, 8))
)
missing_observed <- observe({
  values <- richr_adoption_network_values(
    withr::with_seed(42, richStudio:::rr_network(rr = with_missing)))
  c("figure drawn:", as.character(jsonlite::toJSON(values, auto_unbox = TRUE, pretty = TRUE)))
})

# ---- clustering inputs, goldens and observed outcomes ----------------------------

query_a <- cgenes(1:14, 21, 23, 24, 101:110)
query_b <- cgenes(2:16, 22, 23, 25, 101:108)
list_a <- richr_adoption_enrich("cluster", query_a)
list_b <- richr_adoption_enrich("cluster", query_b)
stopifnot("04145" %in% list_a$Annot, "04145" %in% list_b$Annot)
list_b_new <- list_b
for (column in richr_adoption_label_columns) {
  list_b_new[list_b_new$Annot == "04145", column] <- label_of(new_env, "04145", column)
}
write_table(list_a, "cluster-list-a-old", "cluster-list-a-old.tsv")
write_table(list_b, "cluster-list-b-old", "cluster-list-b-old.tsv")
write_table(list_b_new, "cluster-list-b-new", "cluster-list-b-new.tsv")

for (engine in richr_adoption_engines) {
  result <- richr_adoption_cluster(engine, "old")
  stopifnot(
    "every engine must cluster A + B old" = isTRUE(result$success),
    "a cluster of A + B old must hold 04145" = "Phagosome" %in% result$cluster_df$Term
  )
  write_table(result$cluster_df, paste0("cluster-", engine, "-clusters"))
  write_table(result$summary_df, paste0("cluster-", engine, "-summary"))
}

new_observed <- lapply(stats::setNames(nm = richr_adoption_engines), function(engine) {
  observe({
    withr::local_collate("C")
    result <- richStudio:::workspace_cluster_compute(
      richr_adoption_cluster_inputs("new"), engine,
      richr_adoption_cluster_params(engine), "ws015")
    if (!isTRUE(result$success)) {
      "no cluster returned (success = FALSE)"
    } else {
      print_columns <- function(table) {
        table <- richr_adoption_plain(table)
        shown <- intersect(c("Cluster", "Annot", "Annot_1", "Annot_2", "Term",
                             "Representative_Term", "Pvalue_listA", "Pvalue_listB"), names(table))
        utils::capture.output(print(table[, shown], row.names = FALSE, width = 200))
      }
      merged <- result$cluster_result$raw_result$merged_df
      c("cluster table:", print_columns(result$cluster_df),
        if (!is.null(merged)) {
          c("", "rows of pathway 04145 in the engine's merged table:",
            print_columns(merged[merged$Term %in% c("Phagosome", "Phagocytosis"), ]))
        })
    }
  })
})
stopifnot(
  "B13 is wrong: Legacy Kappa did not fail on A + B new (stop; OD-8 is reopened)" =
    identical(new_observed$richR[[1L]], "error (verbatim):")
)

write_meta()

# ---- README ----------------------------------------------------------------------

block <- function(lines) c("```text", lines, "```", "")
readme <- c(
  "# richR adoption goldens (SPEC-WS-015 M0)",
  "",
  "Every file in this folder is written by `make-goldens.R` from the app's own functions on",
  "richR 0.1.6. The folder is frozen after M0; only `accepted-label-changes.tsv` may be added",
  "later. `meta.json` records the versions and the column types of each table.",
  "",
  "## Capture command",
  "",
  "From a clean export of the repository (`<export>`), with an empty scratch library `<lib>`:",
  "",
  "```bash",
  "export RICHSTUDIO_DEV_RLIB=$HOME/.local/share/richStudio/rlib-r46-ci-richr016",
  "scripts/dev-r.sh R CMD INSTALL --no-docs --library=<lib> .",
  "scripts/dev-r.sh env R_LIBS=<lib>:$RICHSTUDIO_DEV_RLIB R_LIBS_USER=<lib>:$RICHSTUDIO_DEV_RLIB \\",
  "  Rscript --vanilla tests/fixtures/richr-adoption/make-goldens.R \\",
  "  tests/fixtures/richr-adoption $HOME/.local/share/richStudio/rlib-r46-ci-richr021",
  "```",
  "",
  "The last argument is a richR 0.2.1 library. Only its bundled KEGG label table is read, for",
  "`kegg-label-ids.tsv` and for the new label of `04145` in `cluster-list-b-new.tsv`.",
  "",
  "## Files",
  "",
  "- `annot-*.tsv`: synthetic gene memberships. KEGG ids are real and keep their label in both",
  "  versions except `04145`. Reactome ids and names are real human ones (Reactome release 99,",
  "  `ReactomePathways.txt`, downloaded 2026-12-24 from reactome.org/download/current/,",
  "  sha256 `51103f44d7fe1d93d2edcbfbaae12e3ce2511bf6f78ea6d660e9361adff51d79`);",
  "  `annot-reactome-2col.tsv` is what richR 0.1.6 built and the Reactome golden is captured",
  "  from it.",
  "- `queries.tsv`, `background.tsv`: the gene lists (`main`, `none`) and the custom background.",
  "- `golden-<route>-<main|none|background>.tsv`, `golden-<route>-background-record.json`.",
  "- `network-input.tsv`, `golden-network.json`.",
  "- `cluster-list-*.tsv` (engine inputs), `golden-cluster-<engine>-<clusters|summary>.tsv`",
  "  (the `A + B old` goldens).",
  "",
  "## Observed on richR 0.1.6 (recorded, not asserted by a test)",
  "",
  "### Network figure with one added row whose Pvalue is missing",
  "",
  "`richStudio:::rr_network(rr = rbind(network-input.tsv, NT10))`, seed 42, where `NT10` is",
  "`network term J`, Annotated 11, Significant 3, Pvalue `NA`, Padj 0.09, GeneID `n01,n04,n08`.",
  "Run by the capture command above.",
  "",
  block(missing_observed),
  unlist(lapply(richr_adoption_engines, function(engine) {
    c(sprintf("### Clustering `A + B new`, engine `%s`", engine),
      "",
      paste0("`richStudio:::workspace_cluster_compute(richr_adoption_cluster_inputs(\"new\"), \"",
             engine, "\", richr_adoption_cluster_params(\"", engine, "\"), \"ws015\")`."),
      "Run by the capture command above.",
      "",
      block(new_observed[[engine]]))
  }))
)
writeLines(readme, file.path(out, "README.md"))
cat("goldens written to", out, "\n")

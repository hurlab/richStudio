# SPEC-WS-015 M1: goldens for the order of rows with equal p-values. The frozen M0
# goldens (../richr-adoption/) hold no tie, so this folder adds some. Every file here is
# written by this script from the app's own functions on richR 0.1.6.
#
# Usage (see README.md for the full command):
#   Rscript --vanilla make-tie-goldens.R <out-dir>
# richStudio of the M0 commit and richR 0.1.6 must be first on the library path.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
out <- args[[1L]]
dir.create(out, recursive = TRUE, showWarnings = FALSE)
script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
repo <- normalizePath(file.path(dirname(script), "..", "..", ".."))

stopifnot(
  "goldens must be captured on richR 0.1.6" =
    as.character(utils::packageVersion("richR")) == "0.1.6"
)
suppressPackageStartupMessages({
  library(richStudio)
  library(richR)
})
invisible(Sys.setlocale("LC_COLLATE", "C"))
source(file.path(repo, "tests", "testthat", "helper-richr-adoption.R"))
options(richstudio.richr_adoption_root = out, width = 100)

write_fixture <- function(df, name) richr_adoption_write_tsv(df, file.path(out, name))

# Eight terms of 10 genes. Four have 6 query genes and four have 5, so there are two
# groups of four equal raw p-values. The terms are listed here in an order that is
# neither their identifier order nor their name order.
terms <- data.frame(
  hits = c(5L, 6L, 5L, 6L, 5L, 6L, 6L, 5L),
  go = sprintf("GO:9%06d", c(7L, 2L, 8L, 1L, 5L, 4L, 6L, 3L)),
  kegg = c("04151", "00620", "04310", "00190", "04010", "03010", "04110", "00051"),
  reactome_id = sprintf("R-HSA-9%06d", c(3L, 8L, 1L, 6L, 2L, 7L, 4L, 5L)),
  reactome = c("Hemostasis", "Muscle contraction", "Apoptosis", "Reproduction",
               "Drug ADME", "Cell Cycle", "Signal Transduction", "Autophagy")
)
genes <- function(i) sprintf("t%03d", i)
members <- c(lapply(seq_len(nrow(terms)), function(i) genes(10L * (i - 1L) + 1:10)),
             list(genes(81:280)))
id_of <- function(column, filler) rep(c(terms[[column]], filler), lengths(members))
gene_id <- unlist(members)

write_fixture(data.frame(GeneID = gene_id, GOALL = id_of("go", "GO:9999999"),
                         EVIDENCEALL = "IEA", ONTOLOGYALL = "BP",
                         Annot = paste("tie process", id_of("reactome", "filler"))),
              "annot-go.tsv")
write_fixture(data.frame(GeneID = gene_id, PATH = id_of("kegg", "00010"),
                         Annot = paste("tie pathway", id_of("kegg", "00010"))),
              "annot-kegg.tsv")
three <- data.frame(GeneID = gene_id, Term = id_of("reactome_id", "R-HSA-9999999"),
                    Annot = id_of("reactome", "Metabolism"))
write_fixture(three, "annot-reactome-3col.tsv")
write_fixture(three[, c("GeneID", "Annot")], "annot-reactome-2col.tsv")

# The query: the first 5 or 6 genes of every term, last term first.
query <- unlist(lapply(rev(seq_len(nrow(terms))), function(i) {
  members[[i]][seq_len(terms$hits[[i]])]
}))
write_fixture(data.frame(query = "main", gene = query), "queries.tsv")

table_classes <- list()
for (route in richr_adoption_routes) {
  result <- richr_adoption_plain(richr_adoption_enrich(route, richr_adoption_query("main")))
  stopifnot(
    "every term must be reported" = nrow(result) == nrow(terms),
    "two groups of four equal p-values" =
      identical(as.integer(table(result$Pvalue)), c(4L, 4L))
  )
  write_fixture(result, paste0("golden-", route, ".tsv"))
  table_classes[[route]] <- lapply(result, function(column) class(column)[[1L]])
}
writeLines(jsonlite::toJSON(list(
  richR = as.character(utils::packageVersion("richR")),
  R = paste(R.version$major, R.version$minor, sep = "."),
  tables = table_classes
), auto_unbox = TRUE, pretty = TRUE), file.path(out, "meta.json"))

writeLines(c(
  "# richR adoption goldens for equal p-values (SPEC-WS-015 M1)",
  "",
  "An addition to `../richr-adoption/`, which holds no tied p-values and stays unchanged.",
  "Every file here is written by `make-tie-goldens.R` from the app's functions at the M0",
  "commit `207078a` on richR 0.1.6. The gene memberships are synthetic.",
  "",
  "## Capture command",
  "",
  "From a clean export of `207078a` (`<export>`) with an empty scratch library `<lib>`,",
  "with this folder's script copied into `<export>/tests/fixtures/richr-adoption-ties/`:",
  "",
  "```bash",
  "export RICHSTUDIO_DEV_RLIB=$HOME/.local/share/richStudio/rlib-r46-ci-richr016",
  "scripts/dev-r.sh R CMD INSTALL --no-docs --library=<lib> .",
  "scripts/dev-r.sh env R_LIBS=<lib>:$RICHSTUDIO_DEV_RLIB R_LIBS_USER=<lib>:$RICHSTUDIO_DEV_RLIB \\",
  "  Rscript --vanilla tests/fixtures/richr-adoption-ties/make-tie-goldens.R <out-dir>",
  "```"
), file.path(out, "README.md"))
cat("tie goldens written to", out, "\n")

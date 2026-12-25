#!/usr/bin/env Rscript
# SPEC-WS-015 AC-013/AC-014: compare the live richStudio release (richR 0.1.6) with the
# candidate build (richR 0.2.1) on the host, against one annotation library, through the
# enrichment route each side has installed. Run as juhur, no sudo. It only reads the two
# libraries and the annotation library and writes only under --out.
#
#   Rscript --vanilla scripts/measure-richr-adoption.R run \
#     --old-lib <live release library> --new-lib <preflight build library> \
#     --annotation-lib <annotation library> --checkout <checkout of the candidate> \
#     --out <new empty directory> [--timeout <seconds per child process, default 1800>]
#
# Exit status 0: nothing differs except KEGG labels (Term, Level2, Level3). Any other
# difference, including a different order among rows with equal p-values, a KEGG label
# that became missing or blank (unless the checkout's accepted-label list holds it), a
# combination that was not exercised or a child process that passed the time limit,
# exits 1. `compare <old.rds> <new.rds> [--accepted <tsv>]` repeats the comparison of
# two saved sides.

species_list <- c("human", "rat", "mouse")
route_list <- c("GO", "KEGG", "Reactome")
version_packages <- c("org.Hs.eg.db", "org.Rn.eg.db", "org.Mm.eg.db", "reactome.db", "GO.db")
label_columns <- c("Term", "Level2", "Level3")

say <- function(...) cat(..., "\n", sep = "")

# ---- one side -------------------------------------------------------------------

use_libraries <- function(lib, annotation_lib) {
  Sys.unsetenv("RICHSTUDIO_ANNOTATION_LIB")  # the annotation cache is off
  lib <- normalizePath(lib, mustWork = TRUE)
  .libPaths(c(lib, normalizePath(annotation_lib, mustWork = TRUE), .libPaths()))
  for (pkg in c("richStudio", "richR")) {
    loadNamespace(pkg, lib.loc = lib)
    path <- normalizePath(getNamespaceInfo(pkg, "path"))
    if (!startsWith(path, paste0(lib, .Platform$file.sep))) {
      stop(pkg, " was loaded from ", path, ", not from ", lib)
    }
    say(pkg, " ", as.character(utils::packageVersion(pkg, lib.loc = lib)), " at ", path)
  }
  lib
}

build_annotation <- function(species, anntype) {
  richStudio:::richstudio_build_annotation(species = species, keytype = "SYMBOL", anntype = anntype)
}

annotation_frame <- function(annot) if (inherits(annot, "Annot")) annot@annot else annot

# The (gene, term key) pairs the route tests. Reactome is keyed by name, which is what
# the candidate's adapter does and what richR 0.1.6 built.
membership_pairs <- function(annot, route) {
  frame <- annotation_frame(annot)
  if (route == "GO" && "ONTOLOGYALL" %in% names(frame)) {
    frame <- frame[!is.na(frame$ONTOLOGYALL) & frame$ONTOLOGYALL == "BP", , drop = FALSE]
  }
  key <- if (route == "Reactome") "Annot" else intersect(c("GOALL", "PATH"), names(frame))
  key <- if (length(key)) key[[1L]] else names(frame)[[2L]]
  unique(paste(frame$GeneID, frame[[key]], sep = "\t"))
}

enrich_once <- function(species, route, genes, annot, universe = NULL) {
  tryCatch({
    result <- suppressWarnings(suppressMessages(richStudio:::shiny_enrich(
      data.frame(gene = genes), "gene", species, route, "SYMBOL", "BP",
      annotation_builder = function(species, keytype, anntype) annot, universe = universe
    )))@result
    rownames(result) <- NULL
    result
  }, error = function(e) paste("error:", conditionMessage(e)))
}

read_demo <- function(checkout) {
  lapply(stats::setNames(nm = paste0("deg_mouse", 1:3)), function(name) {
    as.character(utils::read.delim(file.path(checkout, "inst", "extdata", paste0(name, ".txt")))$geneID)
  })
}

# Gene lists of one species; `inputs` holds the two human-only extras.
species_lists <- function(species, demo, fixture) {
  if (species != "human") return(demo)
  c(lapply(demo, toupper), list(human20 = fixture))
}

# The custom background: the query plus every second sorted SYMBOL key of org.Hs.eg.db.
background_ids <- function(query, keys) {
  keys <- sort(unique(keys[!is.na(keys) & nzchar(keys)]), method = "radix")
  unique(c(query, keys[seq(2L, length(keys), by = 2L)]))
}

# The first pathway name (C locale order) that two or more identifiers share: one with
# 10 to 500 genes, else one with fewer than 10. NULL when there is none.
shared_name <- function(frame) {
  if (!all(c("GeneID", "Term", "Annot") %in% names(frame))) return(NULL)
  ids <- vapply(split(as.character(frame$Term), frame$Annot), function(x) length(unique(x)), 1L)
  names_shared <- sort(names(ids)[ids > 1L], method = "radix")
  genes <- lapply(names_shared, function(n) unique(as.character(frame$GeneID[frame$Annot == n])))
  size <- lengths(genes)
  pick <- which(size >= 10L & size <= 500L)
  if (!length(pick)) pick <- which(size < 10L)
  if (!length(pick)) return(NULL)
  list(name = names_shared[[pick[[1L]]]], genes = genes[[pick[[1L]]]])
}

# Run every species and route. `inputs` = list(demo, fixture, background, shared);
# `builder` is replaceable so the run can be rehearsed without organism packages.
collect_side <- function(inputs, builder = build_annotation) {
  membership <- list()
  tables <- list()
  for (species in species_list) {
    for (route in route_list) {
      annot <- builder(species, route)
      key <- paste(species, route, sep = "/")
      membership[[key]] <- membership_pairs(annot, route)
      lists <- species_lists(species, inputs$demo, inputs$fixture)
      if (species == "human" && route == "Reactome" && !is.null(inputs$shared)) {
        lists$shared <- inputs$shared$genes
      }
      for (name in names(lists)) {
        tables[[paste(key, name, sep = "/")]] <- enrich_once(species, route, lists[[name]], annot)
      }
      if (species == "human") {
        tables[[paste(key, "background", sep = "/")]] <-
          enrich_once(species, route, toupper(inputs$demo$deg_mouse3), annot,
                      universe = inputs$background)
      }
      say("collected ", key, " (", length(membership[[key]]), " gene-term pairs)")
    }
  }
  list(membership = membership, tables = tables, shared = inputs$shared$name)
}

# Written once on the candidate side and read by both sides.
prepare_inputs <- function(checkout, out) {
  demo <- read_demo(checkout)
  fixture <- as.character(utils::read.delim(
    file.path(checkout, "tests", "fixtures", "annotation", "human-query-20.tsv"))$symbol)
  keys <- AnnotationDbi::keys(getExportedValue("org.Hs.eg.db", "org.Hs.eg.db"), keytype = "SYMBOL")
  background <- background_ids(toupper(demo$deg_mouse3), keys)
  writeLines(background, file.path(out, "background.txt"))
  shared <- shared_name(annotation_frame(build_annotation("human", "Reactome")))
  if (!is.null(shared)) writeLines(c(shared$name, shared$genes), file.path(out, "shared.txt"))
  list(demo = demo, fixture = fixture)
}

read_inputs <- function(checkout, out) {
  shared_file <- file.path(out, "shared.txt")
  shared <- if (file.exists(shared_file)) {
    lines <- readLines(shared_file)
    list(name = lines[[1L]], genes = lines[-1L])
  }
  list(demo = read_demo(checkout),
       fixture = as.character(utils::read.delim(
         file.path(checkout, "tests", "fixtures", "annotation", "human-query-20.tsv"))$symbol),
       background = readLines(file.path(out, "background.txt")), shared = shared)
}

# ---- comparison -----------------------------------------------------------------

same_values <- function(old, new) {
  if (is.double(old)) {
    equal <- old == new | abs(new - old) <= 1e-12 * pmin(1, abs(old))
    (is.na(old) & is.na(new)) | (!is.na(equal) & equal)
  } else {
    (is.na(old) & is.na(new)) | (!is.na(old) & !is.na(new) & old == new)
  }
}

# The accepted KEGG label changes (pathway, column, old, new); none without a file.
read_accepted <- function(path) {
  if (is.null(path)) return(NULL)
  utils::read.delim(path, colClasses = "character", quote = "", na.strings = "NA")
}

is_blank <- function(x) is.na(x) | !nzchar(trimws(x))

# Which of these label changes the accepted list holds.
listed_label <- function(accepted, pathway, column, old, new) {
  vapply(seq_along(pathway), function(i) {
    same_new <- if (is.na(new[[i]])) is.na(accepted$new) else accepted$new %in% new[[i]]
    any(accepted$pathway == pathway[[i]] & accepted$column == column &
          accepted$old == old[[i]] & same_new, na.rm = TRUE)
  }, logical(1))
}

# Differences between the 0.1.6 and the candidate table of one combination.
# `fail` blocks the merge; `note` holds accepted KEGG label changes.
compare_table <- function(old, new, route, accepted = NULL) {
  fail <- character()
  note <- character()
  columns <- character()
  done <- function() list(fail = fail, note = note, columns = columns)
  # A side without a table compares nothing, even when both failed the same way.
  if (!is.data.frame(old) || !is.data.frame(new)) {
    text <- function(x) if (is.data.frame(x)) "a table" else paste(x, collapse = " ")
    fail <- sprintf("error: 0.1.6 side gave %s; candidate side gave %s", text(old), text(new))
    return(done())
  }
  if (!identical(names(old), names(new))) {
    fail <- paste0("columns: ", paste(names(old), collapse = ","), " -> ",
                   paste(names(new), collapse = ","))
    return(done())
  }
  old_key <- as.character(old$Annot)
  new_key <- as.character(new$Annot)
  if (nrow(old) != nrow(new) || !setequal(old_key, new_key) || anyDuplicated(new_key) ||
        anyDuplicated(old_key)) {
    fail <- sprintf("rows: %d -> %d, missing [%s], extra [%s]", nrow(old), nrow(new),
                    paste(utils::head(setdiff(old_key, new_key), 10L), collapse = ", "),
                    paste(utils::head(setdiff(new_key, old_key), 10L), collapse = ", "))
    return(done())
  }
  position <- match(old_key, new_key)
  if (!identical(old_key, new_key)) {
    # Tie order: every position still holds a row with the same raw p-value.
    tie <- all(same_values(old$Pvalue, old$Pvalue[match(new_key, old_key)]))
    moved <- which(old_key != new_key)
    fail <- sprintf("%s: %d rows moved, first %s", if (tie) "tie order" else "row order",
                    length(moved), paste(utils::head(old_key[moved], 5L), collapse = ", "))
    new <- new[position, , drop = FALSE]
  }
  for (column in names(old)) {
    if (!identical(class(old[[column]]), class(new[[column]]))) {
      fail <- c(fail, sprintf("type: %s %s -> %s", column, class(old[[column]])[[1L]],
                              class(new[[column]])[[1L]]))
      columns <- c(columns, paste0(column, "=DIFFERENT"))
      next
    }
    differ <- which(!same_values(old[[column]], new[[column]]))
    if (!length(differ)) {
      columns <- c(columns, paste0(column, "=same"))
    } else if (route == "KEGG" && column %in% label_columns) {
      lost <- differ[is_blank(new[[column]][differ]) & !is_blank(old[[column]][differ])]
      lost <- lost[!listed_label(accepted, old_key[lost], column, old[[column]][lost],
                                 new[[column]][lost])]
      columns <- c(columns, paste0(column, if (length(lost)) "=LOST" else "=label"))
      note <- c(note, sprintf("KEGG label %s %s: '%s' -> '%s'", column, old_key[differ],
                              old[[column]][differ], new[[column]][differ]))
      if (length(lost)) {
        fail <- c(fail, sprintf("label: %s became missing in %d rows, first %s", column,
                                length(lost), old_key[lost[[1L]]]))
      }
    } else {
      columns <- c(columns, paste0(column, "=DIFFERENT"))
      fail <- c(fail, sprintf("values: %s differs in %d rows, first %s", column, length(differ),
                              old_key[differ[[1L]]]))
    }
  }
  done()
}

n_rows <- function(x) if (is.data.frame(x)) nrow(x) else NA_integer_

# Returns TRUE when the candidate side may be merged.
compare_sides <- function(old, new, accepted = NULL) {
  problems <- character()
  problem <- function(...) {
    text <- paste0(...)
    problems <<- c(problems, text)
    say("FAIL ", text)
  }
  say("== annotation package versions (0.1.6 side / candidate side)")
  for (pkg in version_packages) {
    say(pkg, " ", old$versions[[pkg]], " / ", new$versions[[pkg]])
    if (is.na(old$versions[[pkg]]) || !identical(old$versions[[pkg]], new$versions[[pkg]])) {
      problem(pkg, ": version missing or not equal on both sides")
    }
  }

  say("== annotation membership (gene, term key) pairs")
  for (key in union(names(old$membership), names(new$membership))) {
    a <- old$membership[[key]]
    b <- new$membership[[key]]
    only_old <- setdiff(a, b)
    only_new <- setdiff(b, a)
    say(key, ": ", length(a), " / ", length(b), " pairs, only 0.1.6 ", length(only_old),
        ", only candidate ", length(only_new))
    if (length(only_old) || length(only_new)) {
      problem(key, ": membership differs, e.g. ",
              paste(utils::head(gsub("\t", " ", c(only_old, only_new)), 5L), collapse = "; "))
    }
  }

  say("== result tables")
  for (key in union(names(old$tables), names(new$tables))) {
    part <- strsplit(key, "/", fixed = TRUE)[[1L]]
    result <- compare_table(old$tables[[key]], new$tables[[key]], part[[2L]], accepted)
    say(key, ": rows ", n_rows(old$tables[[key]]), " / ", n_rows(new$tables[[key]]), " | ",
        paste(result$columns, collapse = " "))
    for (note in result$note) say("  ", note)
    for (failure in result$fail) problem("route ", part[[2L]], ", list ", part[[3L]], " (", part[[1L]],
                                         "): ", failure)
  }

  say("== exercised on the 0.1.6 side")
  for (species in species_list) {
    for (route in route_list) {
      prefix <- paste0(species, "/", route, "/")
      keys <- names(old$tables)[startsWith(names(old$tables), prefix)]
      keys <- keys[!endsWith(keys, "/background")]
      if (!any(vapply(old$tables[keys], function(x) isTRUE(n_rows(x) > 0L), logical(1)))) {
        problem(species, "/", route, ": not exercised (no list has a row)")
      }
    }
  }
  for (route in route_list) {
    key <- paste("human", route, "background", sep = "/")
    if (is.null(old$tables[[key]])) problem(key, ": not exercised (no custom-background line)")
  }
  if (!isTRUE(n_rows(old$tables[["human/GO/background"]]) > 0L)) {
    problem("human/GO/background: not exercised (no row on the 0.1.6 side)")
  }
  shared <- old$tables[["human/Reactome/shared"]]
  if (is.data.frame(shared) && isTRUE(new$shared %in% shared$Annot)) {
    say("shared name exercised: ", new$shared)
  } else {
    say("shared name not exercised in a table")
  }

  say(if (length(problems)) paste("RESULT: FAIL,", length(problems), "problem(s)") else "RESULT: PASS")
  !length(problems)
}

# ---- command line ---------------------------------------------------------------

option_value <- function(args, name, default = NULL) {
  at <- match(paste0("--", name), args)
  if (is.na(at) && !is.null(default)) return(default)
  if (is.na(at) || at == length(args)) stop("missing --", name)
  args[[at + 1L]]
}

main <- function(args) {
  command <- args[[1L]]
  if (command == "compare") {
    accepted <- if ("--accepted" %in% args) read_accepted(option_value(args, "accepted"))
    ok <- compare_sides(readRDS(args[[2L]]), readRDS(args[[3L]]), accepted)
    quit(status = if (ok) 0L else 1L)
  }
  checkout <- normalizePath(option_value(args, "checkout"), mustWork = TRUE)
  annotation_lib <- option_value(args, "annotation-lib")
  out <- option_value(args, "out")
  if (command == "prepare") {
    use_libraries(option_value(args, "lib"), annotation_lib)
    prepare_inputs(checkout, out)
  } else if (command == "collect") {
    use_libraries(option_value(args, "lib"), annotation_lib)
    side <- collect_side(read_inputs(checkout, out))
    side$richR <- as.character(utils::packageVersion("richR"))
    side$versions <- lapply(stats::setNames(nm = version_packages), function(pkg) {
      tryCatch(as.character(utils::packageVersion(pkg)), error = function(e) NA_character_)
    })
    saveRDS(side, file.path(out, option_value(args, "side")))
  } else if (command == "run") {
    if (dir.exists(out) && length(list.files(out, all.files = TRUE, no.. = TRUE))) {
      stop("--out must be a new or empty directory: ", out)
    }
    limit <- option_value(args, "timeout", default = "1800")
    if (!grepl("^[1-9][0-9]{0,5}$", limit)) {
      stop("--timeout must be a whole number of seconds from 1 to 999999")
    }
    limit <- as.integer(limit)
    accepted <- read_accepted(file.path(checkout, "tests", "fixtures", "richr-adoption",
                                        "accepted-label-changes.tsv"))
    dir.create(out, recursive = TRUE, showWarnings = FALSE)
    self <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[[1L]])
    child <- function(label, ...) {
      # system2 reports 124 when it stops a child at the limit.
      status <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"),
                                         shQuote(c("--vanilla", self, ...)), timeout = limit))
      if (status == 124L) stop("child process '", label, "' passed the time limit of ", limit, " s")
      if (status != 0L) stop("child process '", label, "' failed with status ", status)
    }
    common <- c("--checkout", checkout, "--annotation-lib", annotation_lib, "--out", out)
    child("prepare", "prepare", "--lib", option_value(args, "new-lib"), common)
    for (side in c("old", "new")) {
      say("== ", side, " side")
      child(paste("collect", side), "collect", "--lib", option_value(args, paste0(side, "-lib")),
            "--side", paste0(side, ".rds"), common)
    }
    old <- readRDS(file.path(out, "old.rds"))
    new <- readRDS(file.path(out, "new.rds"))
    say("richR ", old$richR, " (0.1.6 side) / ", new$richR, " (candidate side)")
    if (old$richR != "0.1.6" || new$richR != "0.2.1") stop("the two libraries are not 0.1.6 and 0.2.1")
    quit(status = if (compare_sides(old, new, accepted)) 0L else 1L)
  } else {
    stop("usage: run | prepare | collect | compare")
  }
}

if (sys.nframe() == 0L) main(commandArgs(TRUE))

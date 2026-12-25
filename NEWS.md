# richStudio News

## Changes in the next release (richR 0.2.1)

### Enrichment engine
* richStudio now runs on richR 0.2.1 and needs R 4.6 or newer. richR's new significance defaults are not adopted: in the comparisons made, the same input gave the same enrichment table as before (terms, order, p-values and gene lists).
* Compared: GO biological process, KEGG and Reactome for human, rat and mouse with gene symbols, using demonstration and test gene lists and a custom human background, plus synthetic test cases. Not compared: GO cellular component and molecular function, other gene identifier types and other species.
* Annotation cache entries are rebuilt once, and saved results record richR 0.2.1 as the engine version.
* The network figure now draws an uploaded table with missing `Pvalue` values from the remaining rows instead of stopping.

### Renamed KEGG pathways
* richR 0.2.1 ships newer KEGG names: some pathways have a new `Term`, `Level2` or `Level3` label. Numbers and pathway ids are unchanged.
* A pathway that is new to richR's bundled KEGG table now shows its name as `Term` where its bare id was shown before.
* This matters when an old (saved before this release) and a new KEGG result are combined and a renamed pathway is in both:
    * in a heatmap the pathway appears twice;
    * in Hierarchical and DAVID-style clustering it counts as two terms, which can change the clusters;
    * a Legacy Kappa run stops with a message that names the pathway.
* Running the older gene list again on the current version avoids all three.

## Changes in version 0.1.5 (2025-12-05)

### New Features
* Initial Bioconductor submission
* Multiple clustering methods: richR (Kappa-based), Hierarchical, and DAVID-style
* Dynamic parameter UI that adapts to selected clustering method
* Session save/load functionality (RDS and JSON formats)
* File management: rename and remove uploaded datasets
* Interactive visualizations: bar plots, dot plots, heatmaps, and network graphs
* Support for GO, KEGG, and Reactome enrichment analysis via richR and bioAnno

### Infrastructure
* Shiny module architecture for maintainable code
* C++ backend for efficient Kappa similarity calculations
* Comprehensive dependency management with fallback installation options

### Documentation
* Full roxygen2 documentation for exported functions
* Vignette with usage examples
* README with installation and quick start guide

# richR adoption goldens (SPEC-WS-015 M0)

Every file in this folder is written by `make-goldens.R` from the app's own functions on
richR 0.1.6. The folder is frozen after M0; only `accepted-label-changes.tsv` may be added
later. `meta.json` records the versions and the column types of each table.

## Capture command

From a clean export of the repository (`<export>`), with an empty scratch library `<lib>`:

```bash
export RICHSTUDIO_DEV_RLIB=$HOME/.local/share/richStudio/rlib-r46-ci-richr016
scripts/dev-r.sh R CMD INSTALL --no-docs --library=<lib> .
scripts/dev-r.sh env R_LIBS=<lib>:$RICHSTUDIO_DEV_RLIB R_LIBS_USER=<lib>:$RICHSTUDIO_DEV_RLIB \
  Rscript --vanilla tests/fixtures/richr-adoption/make-goldens.R \
  tests/fixtures/richr-adoption $HOME/.local/share/richStudio/rlib-r46-ci-richr021
```

The last argument is a richR 0.2.1 library. Only its bundled KEGG label table is read, for
`kegg-label-ids.tsv` and for the new label of `04145` in `cluster-list-b-new.tsv`.

## Files

- `annot-*.tsv`: synthetic gene memberships. KEGG ids are real and keep their label in both
  versions except `04145`. Reactome ids and names are real human ones (Reactome release 99,
  `ReactomePathways.txt`, downloaded 2026-12-24 from reactome.org/download/current/,
  sha256 `51103f44d7fe1d93d2edcbfbaae12e3ce2511bf6f78ea6d660e9361adff51d79`);
  `annot-reactome-2col.tsv` is what richR 0.1.6 built and the Reactome golden is captured
  from it.
- `queries.tsv`, `background.tsv`: the gene lists (`main`, `none`) and the custom background.
- `golden-<route>-<main|none|background>.tsv`, `golden-<route>-background-record.json`.
- `network-input.tsv`, `golden-network.json`.
- `cluster-list-*.tsv` (engine inputs), `golden-cluster-<engine>-<clusters|summary>.tsv`
  (the `A + B old` goldens).

## Observed on richR 0.1.6 (recorded, not asserted by a test)

### Network figure with one added row whose Pvalue is missing

`richStudio:::rr_network(rr = rbind(network-input.tsv, NT10))`, seed 42, where `NT10` is
`network term J`, Annotated 11, Significant 3, Pvalue `NA`, Padj 0.09, GeneID `n01,n04,n08`.
Run by the capture command above.

```text
error (verbatim):
missing values in 'row.names' are not allowed
in call: `.rowNamesDF<-`(x, value = value)
```

### Clustering `A + B new`, engine `richR`

`richStudio:::workspace_cluster_compute(richr_adoption_cluster_inputs("new"), "richR", richr_adoption_cluster_params("richR"), "ws015")`.
Run by the capture command above.

```text
error (verbatim):
Clustering failed: duplicate 'row.names' are not allowed
in call: NULL
warnings (verbatim):
non-unique value when setting 'row.names': ‘04145’
```

### Clustering `A + B new`, engine `hierarchical`

`richStudio:::workspace_cluster_compute(richr_adoption_cluster_inputs("new"), "hierarchical", richr_adoption_cluster_params("hierarchical"), "ws015")`.
Run by the capture command above.

```text
cluster table:
 Cluster Annot_1 Annot_2                       Term Representative_Term Pvalue_listA Pvalue_listB
       1   04210   04210                  Apoptosis           Apoptosis 2.956986e-13 1.685609e-15
       1   04144   04144                Endocytosis           Apoptosis 1.342007e-11 1.231230e-13
       1    <NA>   04145               Phagocytosis           Apoptosis           NA 6.128755e-12
       1   04145    <NA>                  Phagosome           Apoptosis 4.374384e-10           NA
       1   04151   04151 PI3K-Akt signaling pathway           Apoptosis 8.025260e-13 3.625116e-13

rows of pathway 04145 in the engine's merged table:
 Annot_1 Annot_2         Term
    <NA>   04145 Phagocytosis
   04145    <NA>    Phagosome
```

### Clustering `A + B new`, engine `david`

`richStudio:::workspace_cluster_compute(richr_adoption_cluster_inputs("new"), "david", richr_adoption_cluster_params("david"), "ws015")`.
Run by the capture command above.

```text
cluster table:
 Cluster Annot_1 Annot_2                       Term Representative_Term Pvalue_listA Pvalue_listB
       1   04210   04210                  Apoptosis           Apoptosis 2.956986e-13 1.685609e-15
       1   04145    <NA>                  Phagosome           Apoptosis 4.374384e-10           NA
       1    <NA>   04145               Phagocytosis           Apoptosis           NA 6.128755e-12
       1   04151   04151 PI3K-Akt signaling pathway           Apoptosis 8.025260e-13 3.625116e-13
       1   04144   04144                Endocytosis           Apoptosis 1.342007e-11 1.231230e-13

rows of pathway 04145 in the engine's merged table:
 Annot_1 Annot_2         Term
    <NA>   04145 Phagocytosis
   04145    <NA>    Phagosome
```


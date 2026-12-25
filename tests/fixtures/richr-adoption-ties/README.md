# richR adoption goldens for equal p-values (SPEC-WS-015 M1)

An addition to `../richr-adoption/`, which holds no tied p-values and stays unchanged.
Every file here is written by `make-tie-goldens.R` from the app's functions at the M0
commit `207078a` on richR 0.1.6. The gene memberships are synthetic.

## Capture command

From a clean export of `207078a` (`<export>`) with an empty scratch library `<lib>`,
with this folder's script copied into `<export>/tests/fixtures/richr-adoption-ties/`:

```bash
export RICHSTUDIO_DEV_RLIB=$HOME/.local/share/richStudio/rlib-r46-ci-richr016
scripts/dev-r.sh R CMD INSTALL --no-docs --library=<lib> .
scripts/dev-r.sh env R_LIBS=<lib>:$RICHSTUDIO_DEV_RLIB R_LIBS_USER=<lib>:$RICHSTUDIO_DEV_RLIB \
  Rscript --vanilla tests/fixtures/richr-adoption-ties/make-tie-goldens.R <out-dir>
```

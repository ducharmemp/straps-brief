# Contributing to straps-brief

## Layout

- `lua/straps_brief/init.lua` holds `setup()`, registers the `brief` tool and makes the model request of model mode.
- `lua/straps_brief/evidence.lua` collects the excerpts and renders the preview.
- `doc/straps-brief.txt` is the help file.
- `tests/run.lua` holds the assertions, and `tests/check.sh` runs them.

The repository has no flake and no continuous integration workflow.

## Run the tests

The tests need Neovim, bash and a Straps checkout. They use the sibling folder `../straps`, or the folder that `STRAPS_ROOT` names by absolute path. They set private `HOME` and `XDG_*_HOME` folders and send no request.

1. Run the assertions once from the repository root:

   ```sh
   nvim --headless -u NONE -i NONE -l tests/run.lua
   ```

   The last line reads `passed:N`, and the command exits 0.

2. Run the assertions and their inversions:

   ```sh
   bash tests/check.sh
   ```

   The script runs the assertions, then runs them once more for each assertion with that assertion inverted, and fails if an inverted run passes. Verify that the output ends with `Inversions: N` and `passed:N` with the same `N`, and that the command exits 0.

3. Invert one assertion by its number to read its failure:

   ```sh
   BRIEF_CF=3 nvim --headless -u NONE -i NONE -l tests/run.lua
   ```

   The output names `brief assertion 3 failed`, and the command exits 1.

## Documentation

Behavior changes go in `doc/straps-brief.txt` in the same change. Change `README.md` only when the change alters the description, the setup steps, the example or a data disclosure.

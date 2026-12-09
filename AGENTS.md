# Implementation rules

Do not commit without approval. Leave changes unstaged for the owner to review and stage.

- Use [the specification](docs/design.md) and keep BUI pinned to v0.6.0.
- Use [the build guide](docs/build.md) to build the C kit before building OCaml code.
- Use the Dune executable on `PATH`. Manage the project toolchain and dependencies with `dune.lock`,
  not Opam.
- Keep C handles and string property keys out of the public OCaml API.
- Keep rendering in BUI and deliver typed messages after native input returns.
- Leave window backend selection to BUI. Do not force a backend in the binding or the standard kit
  build. Use `BUI_WINDOW_BACKEND` when an explicit runtime override is needed.
- For each new widget, add a test and update [the examples](docs/examples.md).
- After implementing changes, format all new or modified project source files, including tests,
  examples, and benchmarks, before running final checks or committing. Use `ocamlformat --inplace`
  for `.ml` and `.mli` files and `clang-format -i` for C source and header files, with the
  repository's `.ocamlformat` and `.clang-format` configurations. Use the appropriate formatter for
  other source languages. Do not format generated files or vendored BUI sources.

## Pre-stable API

- Remove redundant APIs before the first stable release instead of keeping deprecation wrappers.
  Update in-tree callers, examples, tests, and documentation in the same change.
- Make copies and other expensive operations explicit in their names and contracts. Do not hide a
  snapshot in a routine getter.
- Keep distinct ownership and lifetime choices when both are useful.

## Issue Tracking

Use Beads (`bd`) for durable task tracking. Use the `beads` skill for Beads workflow guidance, then
use the `bd` CLI for issue operations.

Run `bd prime` for workflow context, or install hooks (`bd hooks install`) for auto-injection.

### Quick Reference

```bash
bd ready                # Find available work
bd show <id>            # View issue details
bd update <id> --claim  # Claim work
bd close <id>           # Complete work
bd prime                # Refresh Beads context
```

### Rules

- Use `bd` for all task tracking; do not create markdown TODO lists.
- Run `bd prime` when Beads context is missing or stale.
- Keep persistent project memory in Beads via `bd remember`; do not create ad hoc memory files.

**Architecture in one line:** issues live in a local Dolt DB; sync uses `refs/dolt/data` on your git
remote; `.beads/issues.jsonl` is a passive export. See
https://github.com/gastownhall/beads/blob/main/docs/core-concepts/sync-concepts.md for details and
anti-patterns.

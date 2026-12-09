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

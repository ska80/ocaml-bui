# Implementation rules

- Use [the specification](docs/design.md) and keep BUI pinned to v0.6.0.
- Use [the build guide](docs/build.md) to build the C kit before building OCaml code.
- Use the Dune executable on `PATH`. Manage the project toolchain and dependencies with `dune.lock`,
  not Opam.
- Keep C handles and string property keys out of the public OCaml API.
- Keep rendering in BUI and deliver typed messages after native input returns.
- For each new widget, add a test and update [the examples](docs/examples.md).

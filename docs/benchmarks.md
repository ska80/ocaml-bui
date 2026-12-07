# Offscreen benchmark

Follow the [build guide](build.md) to build the pinned C kit. Run the benchmark from the repository
root:

```sh
opam exec -- dune exec --profile release ./benchmarks/offscreen_bench.exe -- --iterations 2000
```

To use bytecode, build `@install` first so Dune can find the C stubs:

```sh
opam exec -- dune build --profile release @install
opam exec -- dune exec --profile release ./benchmarks/offscreen_bench.bc -- --iterations 2000
```

The default is 2,000 iterations per workload. The benchmark uses BUI's CPU renderer without a
display. It does not run as part of `dune runtest`.

## Workload

The benchmark mounts one 640 by 480 pixel view in the dark theme. The view has a status label, a
progress bar, and a grid of 48 labels. Each message switches the status and progress values. The
binding reads the grid labels after each update, but their text does not change. The benchmark draws
32 updates to warm up the view before it measures these operations:

| Operation | What one iteration does |
| --- | --- |
| Clean render | Calls `Offscreen.render` when no redraw is pending. |
| Post + flush | Posts a message and applies the model update. It does not draw. |
| Post + flush + render | Applies the same update, then draws the changed regions. |
| Clean RGB copy | Calls `Offscreen.rgb` on the unchanged view and copies all 921,600 pixel bytes to OCaml. |

## Read the output

`CPU us/op` is the mean processor time in microseconds per operation. The benchmark uses
`Sys.time`, so time spent waiting for the CPU is not part of the result. `OCaml bytes/op` is the
mean number of bytes allocated on the OCaml heap, including objects that the garbage collector
later frees. It does not count allocations in C or measure peak memory.

Compare runs with the same host, build profile, toolchain, and iteration count. Repeat short or
uneven runs with more iterations. These results do not measure GPU rendering, native window
latency, or how fast a window can display frames.

## Example baseline

These results use BUI v0.6.0, OCaml 5.5.2, and Dune 3.25.0 in the release profile. The host ran
Debian 13 on an Intel Core i7-1165G7 (x86-64). Each value is the median of three run averages, with
2,000 iterations per workload in each run.

| Operation | Native CPU us/op | Native OCaml bytes/op | Bytecode CPU us/op | Bytecode OCaml bytes/op |
| --- | ---: | ---: | ---: | ---: |
| Clean render | 0.16 | 96.0 | 0.23 | 104.1 |
| Post + flush | 0.90 | 480.0 | 6.65 | 592.1 |
| Post + flush + render | 26.34 | 576.0 | 25.29 | 696.1 |
| Clean RGB copy | 158.64 | 921,712.0 | 173.78 | 921,720.1 |

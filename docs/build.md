# Build on Linux

Run these commands from the root of this repository. The build uses the [BUI v0.6.0
release](https://github.com/ppmpreetham/BUI/releases/tag/v0.6.0). Use Dune 3.25.0 or later. The
binding requires OCaml 5.5.2 or a newer OCaml 5 release. Dune builds the locked compiler and OCaml
dependencies for this project.

## Build the C kit first

Install Git, CMake 3.24 or later, Ninja, a C11 compiler, a C++20 compiler, and `pkg-config`. If you
want native windows, install the X11 headers, for example `libx11-dev` on Debian. For an X11 window,
you also need an X11 display or XWayland. XWayland lets X11 programs run in a Wayland session.

BUI calls its public widget library the C kit. The upstream [C API guide](https://github.com/ppmpreetham/BUI/blob/v0.6.0/docs/c-api.md)
uses `BUI_kit.h` and links the CMake target `bui::kit`.
The upstream [build guide](https://github.com/ppmpreetham/BUI/blob/v0.6.0/docs/getting-started.md)
lists the source build options.
The [shared kit target](https://github.com/ppmpreetham/BUI/blob/v0.6.0/bindings/csharp/CMakeLists.txt)
uses CMake 3.24 or later and exports the C API that Dune links.

```sh
./scripts/build-bui.sh
```

The script fetches the tag into `.bui/source` and makes sure that the checkout matches
`88c27fd6e0eb347d5a59495d3326cbc7e88b92f2`. It sets `BUI_BUILD_CSHARP_BINDINGS=ON` to build
`bui_kit_shared`. This target builds only the native library. It does not need .NET. The script sets
`BUI_FILEBROWSER=ON` for the file browser widget. It disables the Python and ImGui bindings.  Set
`BUI_JOBS` to change the number of build jobs.

CMake writes `libbui_kit.so` in `.bui/build/bindings/csharp/`. The script copies it and its headers
into `.bui/prefix/`. It also writes `bui-kit.pc`, which gives `pkg-config` the header path, library
path, and version. The script does not install files outside this checkout.

## Build with Dune

Use the Dune executable already on `PATH`, such as the one from your global Opam switch. Make sure
that `dune --version` reports 3.25.0 or later.

Dune reads `dune.lock` for the exact compiler and project dependency versions. The global switch
does not manage these dependencies. Install `make`, Git, `curl`, `patch`, `bzip2`, and `xz-utils` so
Dune can fetch, unpack, and build the sources. The first build can take several minutes because Dune
also builds OCaml 5.5.2.

After you build the C kit, Dune finds `.bui/prefix/` and records the kit's library path. You do not
need to set any library paths to run the examples from this checkout.

```sh
dune build @all @install
dune runtest
dune exec ./examples/hello.exe
```

Dune builds both the OCaml library `bui` and the C stubs, which connect OCaml to BUI. Version checks
reject other kit versions. If you move the checkout or replace the C kit, run `dune clean` before
rebuilding. If you run a bytecode (`.bc`) example, build `@install` first so Dune can find its C
stubs. For a release build, use `--release`. The `-p` flag disables Dune package management.

Edit `dune-project` to change dependencies. Run `dune pkg lock` to update `dune.lock`. Dune also
generates `bui.opam` as release metadata. Use `dune build --auto-promote @opam` to update that
file. This command does not run Opam.

## Install `bui` into a prefix

A prefix is the base directory for installed files. To install the binding in your home directory,
run:

```sh
dune build @install
dune exec -- dune install --pkg=disabled --prefix "$HOME/.local" bui
```

Dune 3.25 requires `--pkg=disabled` for the install step. The step copies files that you built from
the lock. `dune exec` supplies the locked compiler for the install command.

Use the same OCaml version to build a program against the installed binding. Add the prefix's `lib`
directory to `OCAMLPATH`. To run bytecode, add `lib/stublibs` to `CAML_LD_LIBRARY_PATH`.  [The
package check](../scripts/check-package.sh) shows how to build a separate program with the locked
compiler.

Set `BUI_KIT_PREFIX` to an absolute path to use the kit that you built in another checkout. This
setting takes precedence over `.bui/prefix/` in the source tree. Dune records the kit's library path
in the build. If the path contains spaces or shell punctuation, use a symlink with a simple absolute
path instead.

For a separate system installation, set `PKG_CONFIG_PATH` to the directory with `bui-kit.pc`. If
Linux cannot find `libbui_kit.so` at run time, add its directory to `LD_LIBRARY_PATH`.

## Install with Opam

Opam builds the binding from a separate copy of the committed sources. That copy does not contain
the ignored `.bui/prefix/` directory. Build the kit in your original checkout and pass its absolute
path to the package build:

```sh
./scripts/build-bui.sh
BUI_KIT_PREFIX="$PWD/.bui/prefix" opam install .
```

Keep the kit at that path while you use the installed binding. Dune records the path so programs
can load the kit without an extra runtime search path. This is an alternative way to install the
binding. The checkout still uses `dune.lock` for project dependencies.

## Test the installed package

If the C kit and Dune are ready, run:

```sh
./scripts/check-package.sh
```

The script exports the current Git commit into a temporary directory without `.bui/prefix/`. Dune
uses the lock directory from that commit. The script tests the package with the external kit, then
installs it to a temporary prefix. It runs a separate program against that installation in native
code and bytecode. The exported package does not include uncommitted source changes.

The consumer source comes from [`test/installed_consumer.ml`](../test/installed_consumer.ml) in the
selected commit. It exercises derived values, styled labels, text scale and size, histogram updates,
disabled input, persistent popover edits, typed color-curve snapshots, tree toggles, keyed tree item
lifetimes, typed key capture, multiline text selection, spans and reveal requests, clipboard
availability, keyed list and grid items, and model-controlled tree expansion and icons. The consumer
finds `bui` only in the installation prefix. Older revisions without this fixture use
[`test/installed_consumer_legacy.ml`](../test/installed_consumer_legacy.ml) from the current
checkout.  That fallback keeps the original button-only check. Both fixtures are ordinary OCaml
files, so source formatting applies to them too.

Pass a commit or tag with `dune.lock` to test a different revision. Set `BUI_KIT_PREFIX` if the kit
is not in `.bui/prefix/`.

The Linux CI job runs this test and the X11 tests in a Debian 13 (trixie) container. It downloads
prebuilt Dune 3.25.0 and uses `dune.lock` to build OCaml 5.5.2 and the package dependencies.

## Missing title bars on GNOME

The binding leaves backend selection to BUI. When the kit includes native Wayland support, BUI
v0.6.0 prefers Wayland on a Wayland desktop unless its GPU default or `BUI_WINDOW_BACKEND` selects
X11.

BUI's native Wayland backend does not draw title bars or borders. It requests them from the
compositor instead.  GNOME does not offer the decoration protocol that this backend uses, so these
windows appear without a frame.  The C GPU-start test forces X11 internally, and the commands below
also select X11.  That can make the C tests look different from OCaml examples that use the default
backend.

If you need window-manager title bars on GNOME, select X11 through XWayland when launching a
program:

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/hello.exe
```

## Run the native checks

The BUI build script also builds the upstream C example and four C tests. If you have an X11
display, run the following tests. Window tests can skip when no display or GPU backend is available.

```sh
BUI_WINDOW_BACKEND=x11 ctest --test-dir .bui/build --output-on-failure \
  -R '^(bui_window_smoke|bui_gpu_start_test|bui_damage_test|bui_ime_test)$'
```

If you only want to draw to an image, run the upstream C example with both display variables
unset. It exits after one frame.

```sh
env -u DISPLAY -u WAYLAND_DISPLAY .bui/build/examples/bui_kit_hello
```

`dune runtest` does not need a display. It runs the headless OCaml tests in both native code and
bytecode. The image file and X11 window tests use `timeout` from GNU Coreutils to stop a hung
test. See [the examples](examples.md) to open a window or save an image after the build.

The OCaml window tests need the X11 development headers and a display without a window manager.  A
window manager can change a test's requested size. If you have Xvfb and `xauth`, run:

```sh
xvfb-run -a dune build --force @runtest-x11
```

Xvfb provides an X11 display without a physical screen. If you already have a display without a
window manager, omit `xvfb-run -a`.

To run the focused native timer and widget input checks on an existing display, use:

```sh
BUI_X11_INPUT_ONLY=1 dune build --force @runtest-x11
```

This mode avoids resize requests and can run with a window manager that preserves requested client
sizes.  It skips window sizes, tooltips, the radio-batch regression, focus reports, and inbox
shutdown. It also skips clipboard tests so it does not change the desktop clipboard. Leave
`BUI_X11_INPUT_ONLY` unset, or set it to `0`, to run the full X11 suite on a test display. Both
modes run native code and bytecode. Set `BUI_X11_INPUT_ONLY=timers` to run only the native timer
checks.

The tests compile a C helper to resize a window and send keyboard, pointer, close, and focus
events. They make sure that clicks on different radio buttons keep their order in one native
turn. They also check that a tooltip appears on hover and clears when the pointer moves away. The
ramp test checks that Ctrl+click adds and selects a new stop. The curve test checks that Ctrl+click
away from the curve adds a point at the pointer height. The interpolation test selects Linear, Ease,
and Constant through native input, then checks the sampled color of a new ramp stop.  The
color-curve test selects Blue through native radio input, then adds a point and checks the typed
originating channel and its snapshot.

The keyboard checks send synthetic X11 key events using the server keymap. They cover navigation and
editing shortcuts, including Shift+Tab and Ctrl+Shift+Tab. The capture check cancels on window focus
loss, captures Shift+1 as the reported `exclam` symbol, then checks the resulting shortcut's
dispatch. The multiline check selects a UTF-8 character with Shift+Right and reveals the last line.
The next keystroke still replaces the selected character. The text edit arrives before the updated
caret, and the model refreshes the text spans. The popover check edits a field, closes the popup,
and reopens it to make sure that the text remains. The helper selects the client window rather than
its window-manager frame and waits until the client is viewable.  The tree-column check updates a
cell and icon while a rename is active, then replaces a label from the model. The cell and icon
updates preserve the draft. The label replacement cancels it without a rename message.  The
tree-toggle check clicks different rows in one native turn and checks the ordered boolean snapshots
without changing selection.  The keyed-tree check renames an item, reorders and inserts rows, then
removes and recreates its key. It checks native-state retention, current callback identities, and
fresh state after removal. The keyed-list check reorders a list during a rename. It checks that the
draft cannot submit and the next rename targets the retained key in its new row. The keyed-grid
check activates a tile, moves it, then activates the current value for the same key. It also makes
sure that Enter sends no activation after the grid is cleared. The expansion check uses Shift+Right
on an open branch. It reports the changed descendant even though the parent stays open. The native
timer checks cover one-shot and repeating delivery, pause/resume, cancellation, rearming, and the
16-timer limit. They check teardown after Quit or an update exception and timer delivery during
resize and focus messages.

The full suite starts a separate X11 client to read text from the BUI window and supply text back to
it. This tests desktop clipboard transfer, not only BUI's in-process fallback. The tests cover UTF-8
and empty text, invalid input, the write size limit, and availability after window teardown.

The initial size and later changes arrive before posted messages. Several changes in one turn report
only the final size. A layout change or a repeated size does not send another message. The tests
also make sure that a resize arrives when no message is waiting in the inbox.

The tests also cover default closing, a close handler that keeps the window open, and repeated focus
events that do not send duplicate messages. They make sure that background messages wake an idle
window.

A worker keeps posting while a window closes after `Quit`, an update exception, or a native close
request. The tests make sure that pending messages do not reach `update`. They open another window
and make sure that the old inbox stays closed.

## Investigate a Memcheck font-thread report

Memcheck is Valgrind's memory checker. On Linux, it can report a small "possibly lost" allocation
from `allocate_dtv`, `pthread_create`, and BUI's `warm_start` during text tests.  This report also
occurs in C without the OCaml binding.

BUI v0.6.0 starts a font-index worker when it opens the default font. A later named-font lookup
joins that worker. A program that only uses the default font can exit without that join.  See
[`gpu_fonts.c` at v0.6.0](https://github.com/ppmpreetham/BUI/blob/v0.6.0/gpu/intern/gpu_fonts.c).

The [C-only baseline](../test/native_font_baseline.c) renders one label and frees its context,
raster, and tree. Its `--resolve-font` mode then requests a named font before teardown.  The
requested family does not need to exist. BUI resolves the index and falls back to the default face.
Neither mode opens a window or changes backend selection. The Linux CI job builds and runs both
modes.  This diagnostic is separate from `dune runtest`.

After building the C kit, compile the baseline with:

```sh
prefix=${BUI_KIT_PREFIX:-"$PWD/.bui/prefix"}
cc -std=c11 -Wall -Wextra -Werror -I"$prefix/include" \
  test/native_font_baseline.c -L"$prefix/lib" \
  -Wl,-rpath,"$prefix/lib" -lbui_kit -o /tmp/bui-native-font-baseline
```

Run both paths under Memcheck:

```sh
valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 \
  /tmp/bui-native-font-baseline
valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 \
  /tmp/bui-native-font-baseline --resolve-font
```

On the development host, the first path reports 304 bytes as possibly lost. The second reports none.
Both report zero definite or indirect leaks and zero memory errors. OCaml tests can report 320 bytes
with the same font-worker stack.

Compare the stack before classifying a report. This baseline does not explain other allocations or
errors.  The commands still fail on definite leaks and memory errors. They leave possible leaks
visible for review.  Do not add a font lookup to application startup solely to hide this report. It
waits for font indexing.

For OCaml bytecode, run the locked interpreter under Memcheck explicitly. A `.bc` launcher can
execute another process without retaining instrumentation. For example:

```sh
dune build test/test_value.bc
CAML_LD_LIBRARY_PATH="$PWD/_build/default/lib" dune exec -- \
  valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 \
  ocamlrun _build/default/test/test_value.bc
```

## Replay a property test

QCheck2 generates input sequences and makes sure that their results match a small model.  [The
property tests](../test/test_properties.ml) cover text and search edits, dropdowns, segmented
choices, tabs, panel layout, scrolling, keyed layouts, themes, swatches, list, grid, and tree
navigation, images, shortcuts, menus, numeric inputs, and posted messages. They also cover checkbox,
toggle, and decorator state, direction drags, histogram updates, and popover lifetimes.

The boolean model checks enabled state, accepted or rejected edits, and silent model updates.  The
direction model checks pointer projection, BUI's drag threshold, and ordered snapshots.  The
histogram test compares each updated widget with a fresh render of the same data.  The popover model
checks opening, closing, hiding, disabling, removal, model updates, and rejected child edits.  It
uses mapped values for child state and checks the ordered change messages after each action.  Fixed
probes also make sure that remounted bodies read the final model.

`qcheck-core` is only a test dependency. If you only want to build the library, build `@install`
instead of `@all`.

On failure, QCheck prints the seed and reduces the input to a smaller case. A seed is the number
that starts the random generator. To replay a run, use the number from its output in place of `42`.

```sh
dune exec ./test/test_properties.exe -- --seed 42
```

#!/bin/sh

set -eu

if [ "$#" -gt 1 ]; then
    printf '%s\n' 'Usage: check-package.sh [COMMIT-OR-TAG]' >&2
    exit 2
fi

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
kit=${BUI_KIT_PREFIX:-"$root/.bui/prefix"}
if [ ! -r "$kit/lib/pkgconfig/bui-kit.pc" ]; then
    printf '%s\n' 'Build BUI v0.6.0 with scripts/build-bui.sh, or set BUI_KIT_PREFIX.' >&2
    exit 1
fi
kit=$(CDPATH='' cd -- "$kit" && pwd)
ref=$(git -C "$root" rev-parse --verify --end-of-options "${1:-HEAD}^{commit}")

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/source" "$scratch/install" "$scratch/consumer"
git -C "$root" archive --format=tar --output="$scratch/source.tar" "$ref"
tar -xf "$scratch/source.tar" -C "$scratch/source"
if [ ! -f "$scratch/source/dune.lock/lock.dune" ]; then
    printf '%s\n' 'Select a commit or tag that contains dune.lock.' >&2
    exit 1
fi

export PKG_CONFIG_PATH="$kit/lib/pkgconfig"
export LD_LIBRARY_PATH="$kit/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
unset DUNE_BUILD_DIR DUNE_ROOT DUNE_SOURCEROOT DUNE_WORKSPACE DISPLAY WAYLAND_DISPLAY

printf 'Build and test bui from Git commit %s\n' "$ref"
(
    cd "$scratch/source"
    dune pkg validate-lockdir
    dune build --release --only-packages=bui @install
    dune runtest --release --only-packages=bui --force
    # Dune 3.25 needs package management disabled only for the install copy.
    dune exec --release -- dune install --release --pkg=disabled --prefix "$scratch/install" bui
)

printf '%s\n' '(lang dune 3.25)' '(name bui_consumer_smoke)' > "$scratch/consumer/dune-project"
printf '%s\n' '(executable (name smoke) (libraries bui) (modes exe byte))' > "$scratch/consumer/dune"
cat > "$scratch/consumer/smoke.ml" <<'EOF'
open Bui

let () =
  assert (version () = "0.6.0");
  let root = Widget.button ~text:"Installed BUI" ~on_click:() () in
  Offscreen.with_view ~width:160 ~height:80 ~init:0
    ~update:(fun count () -> App.Continue (count + 1)) root (fun view ->
      assert (Bytes.length (Offscreen.rgb view) = 160 * 80 * 3);
      Offscreen.click view ~x:10 ~y:10;
      assert (Offscreen.model view = 1));
  print_endline "Installed BUI consumer passed"
EOF

printf '%s\n' 'Build and run a separate program against the installed binding.'
(
    cd "$scratch/source"
    # Reuse the locked compiler. The consumer must find bui only in the install prefix.
    dune exec --release -- sh -eu -c '
        cd "$1"
        export OCAMLPATH="$2/lib"
        export CAML_LD_LIBRARY_PATH="$2/lib/stublibs"
        unset PKG_CONFIG_PATH DUNE_SOURCEROOT
        dune build --pkg=disabled @all
        dune exec --pkg=disabled ./smoke.exe
        dune exec --pkg=disabled ./smoke.bc
    ' sh "$scratch/consumer" "$scratch/install"
)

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

export PKG_CONFIG_PATH="$kit/lib/pkgconfig"
export LD_LIBRARY_PATH="$kit/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export DUNE_CACHE=disabled
unset DUNE_BUILD_DIR DUNE_SOURCEROOT DISPLAY WAYLAND_DISPLAY

printf 'Build and test bui from Git commit %s\n' "$ref"
(
    cd "$scratch/source"
    dune build -p bui
    dune runtest -p bui
    dune install --prefix "$scratch/install"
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

export OCAMLPATH="$scratch/install/lib"
export CAML_LD_LIBRARY_PATH="$scratch/install/lib/stublibs${CAML_LD_LIBRARY_PATH:+:$CAML_LD_LIBRARY_PATH}"
unset PKG_CONFIG_PATH

printf '%s\n' 'Build and run a separate program against the installed binding.'
(
    cd "$scratch/consumer"
    dune build @all
    dune exec ./smoke.exe
    dune exec ./smoke.bc
)

#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
source_dir=$root/.bui/source
build_dir=$root/.bui/build
prefix=$root/.bui/prefix
tag=v0.6.0
revision=88c27fd6e0eb347d5a59495d3326cbc7e88b92f2

if [ "$(uname -s)" != Linux ]; then
    printf '%s\n' 'This build script supports Linux only.' >&2
    exit 1
fi

mkdir -p "$root/.bui"
if [ ! -d "$source_dir/.git" ]; then
    git clone --depth 1 --branch "$tag" https://github.com/ppmpreetham/BUI.git "$source_dir"
fi
if [ "$(git -C "$source_dir" rev-parse HEAD)" != "$revision" ] ||
    ! git -C "$source_dir" diff --quiet HEAD --; then
    printf 'Use an unmodified BUI %s checkout at %s.\n' "$tag" "$source_dir" >&2
    exit 1
fi

cmake -S "$source_dir" -B "$build_dir" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DBUI_BUILD_CSHARP_BINDINGS=ON \
    -DBUI_BUILD_EXAMPLES=ON -DBUI_BUILD_TESTS=ON -DBUI_GPU=ON -DBUI_FILEBROWSER=ON \
    -DBUI_BUILD_PYTHON_BINDINGS=OFF -DBUI_BUILD_IMGUI=OFF
cmake --build "$build_dir" --parallel "${BUI_JOBS:-4}" --target \
    bui_kit_shared bui_kit_hello bui_window_smoke bui_gpu_start_test \
    bui_damage_test bui_ime_test

# v0.6.0 builds the shared kit but does not install it for C consumers.
mkdir -p "$prefix/include" "$prefix/lib/pkgconfig"
cp "$source_dir/kit/include/BUI_kit.h" \
   "$source_dir/gpu/include/GPU_raster.h" \
   "$source_dir/gpu/include/GPU_backend_sink.h" "$prefix/include/"
cp "$build_dir/bindings/csharp/libbui_kit.so" "$prefix/lib/"
printf '%s\n' 'prefix=${pcfiledir}/../..' 'libdir=${prefix}/lib' 'includedir=${prefix}/include' \
    '' 'Name: bui-kit' 'Description: BUI native C kit' 'Version: 0.6.0' \
    'Cflags: -I${includedir}' 'Libs: -L${libdir} -lbui_kit' > "$prefix/lib/pkgconfig/bui-kit.pc"
printf 'BUI %s is ready at %s\n' "$tag" "$prefix"

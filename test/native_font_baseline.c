/* Diagnostic baseline for BUI v0.6.0's font-index worker, without OCaml.
   Build and run as described in docs/build.md's Memcheck section. */
#include <stdio.h>
#include <string.h>

#include "BUI_kit.h"

int main(int argc, char** argv) {
    const int resolve = argc == 2 && strcmp(argv[1], "--resolve-font") == 0;
    if (argc > 2 || (argc == 2 && !resolve)) {
        fprintf(stderr, "Usage: %s [--resolve-font]\n", argv[0]);
        return 2;
    }
    if (!BUI_text_native()) {
        fprintf(stderr, "No native text engine: skipped.\n");
        return 77;
    }
    BKNode* root = BK_node_new("label");
    if (!root) {
        return 1;
    }
    BK_set_str(root, "text", "Native font baseline");
    BKContext* ctx    = BK_context_new(root);
    BuiRaster* raster = BUI_raster_create(200, 40);
    if (!ctx || !raster) {
        if (ctx) {
            BK_context_free(ctx);
        }
        if (raster) {
            BUI_raster_free(raster);
        }
        BK_node_free(root);
        return 1;
    }
    BK_render(ctx, raster, 200, 40, 1);
    int result = 0;
    if (resolve) {
        /* A non-generic family forces index_ready after rendering started the
           font-index worker. A missing family falls back to the default face. */
        float width;
        if (!BUI_text_measure("BUI baseline absent family", 0, 12, "probe", 5, &width)) {
            fprintf(stderr, "Native font lookup failed.\n");
            result = 1;
        }
    }
    BK_context_free(ctx);
    BUI_raster_free(raster);
    BK_node_free(root);
    if (!result) {
        printf("Native font baseline passed (%s named lookup).\n", resolve ? "with" : "without");
    }
    return result;
}

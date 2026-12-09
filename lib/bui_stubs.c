/* Private OCaml stubs for the BUI 0.6.0 C kit. */
#include <ctype.h>
#include <limits.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <caml/alloc.h>
#include <caml/custom.h>
#include <caml/fail.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>

#include "BUI_kit.h"

#if BUI_KIT_VERSION != 600
    #error "Build these bindings with the BUI v0.6.0 headers."
#endif

/* Match the constructor order in Native.event_kind and the block tags in
   Native.event. Empty is an immediate value, not a block. */
enum subscription {
    ON_CLICK,
    ON_NUMBER,
    ON_TEXT_CHANGE,
    ON_TEXT_SUBMIT,
    ON_TAB_CHANGE,
    ON_COLOR_CHANGE,
    ON_ROW_RENAME,
    ON_TREE_SELECT,
    ON_GRID_ACTIVATE,
    ON_TREE_EXPANSION,
    ON_FILE_RESULT,
    ON_FILE_RESULTS,
    ON_SCROLL_REQUEST,
    ON_RADIO_PICK,
    ON_RAMP_CHANGE,
    ON_CURVE_CHANGE,
    ON_TREE_TOGGLE,
    ON_KEY_CAPTURE,
    SUBSCRIPTION_COUNT
};

enum event_tag {
    EVENT_CLICKED,
    EVENT_NUMBER,
    EVENT_TEXT,
    EVENT_COLOR,
    EVENT_RENAME,
    EVENT_INDEX,
    EVENT_EXPANDED,
    EVENT_RESIZED,
    EVENT_FOCUSED,
    EVENT_SCROLL_REQUESTED,
    EVENT_RAMP_CHANGED,
    EVENT_CURVE_CHANGED,
    EVENT_TREE_TOGGLED,
    EVENT_KEY_CAPTURED,
    EVENT_SELECTION_CHANGED
};

enum { MAX_RAMP_STOPS = 32, RAMP_FIELDS = 5, MAX_CURVE_POINTS = 64 };

struct tree_entry {
    BKTreeItem* item;
    int         index;
    /* Only the current lookup table uses this snapshot. */
    bool        observed_expanded;
};

struct tree_items {
    int               count;
    bool              managed;
    struct tree_entry entries[];
};

/* Dynamic item refs have stable addresses and C-only reference counts. Native
   selection and rename targets can retain an item after its model key leaves.
   All widget/ref operations run on the UI thread. Other binding refs are ignored. */
struct managed_tree_entry {
    struct tree_entry entry;
    size_t            references;
};
struct tree_ref_slot {
    uintptr_t                  address;
    struct managed_tree_entry* entry;
};
static struct tree_ref_slot* tree_refs;
static size_t                tree_ref_count, tree_ref_capacity, tree_ref_live;

static struct tree_ref_slot* tree_ref_slot(void* ref) {
    const uintptr_t address = (uintptr_t)ref;
    size_t          lo = 0, hi = tree_ref_count;
    while (lo < hi) {
        const size_t mid = lo + (hi - lo) / 2;
        if (tree_refs[mid].address < address)
            lo = mid + 1;
        else
            hi = mid;
    }
    return lo < tree_ref_count && tree_refs[lo].address == address ? &tree_refs[lo] : NULL;
}

static void retain_tree_ref(void* ref) {
    struct tree_ref_slot* slot = tree_ref_slot(ref);
    if (slot && slot->entry) ++slot->entry->references;
}

static void release_tree_ref(void* ref) {
    struct tree_ref_slot* slot = tree_ref_slot(ref);
    if (!slot || !slot->entry) return;
    struct managed_tree_entry* entry = slot->entry;
    if (--entry->references != 0) return;
    slot->entry = NULL;
    --tree_ref_live;
    BK_tree_item_set_ref(entry->entry.item, NULL);
    BK_tree_item_free(entry->entry.item);
    free(entry);
    if (tree_ref_live == 0) {
        free(tree_refs);
        tree_refs      = NULL;
        tree_ref_count = tree_ref_capacity = 0;
    }
}

static int compare_tree_refs(const void* a, const void* b) {
    const uintptr_t left  = ((const struct tree_ref_slot*)a)->address;
    const uintptr_t right = ((const struct tree_ref_slot*)b)->address;
    return (left > right) - (left < right);
}

static bool reserve_tree_refs(size_t additional) {
    size_t kept = 0;
    for (size_t i = 0; i < tree_ref_count; ++i)
        if (tree_refs[i].entry) tree_refs[kept++] = tree_refs[i];
    tree_ref_count = kept;
    if (additional > SIZE_MAX / sizeof(*tree_refs) - kept) return false;
    const size_t needed = kept + additional;
    if (needed > tree_ref_capacity) {
        struct tree_ref_slot* next = realloc(tree_refs, needed * sizeof(*tree_refs));
        if (!next) return false;
        tree_refs         = next;
        tree_ref_capacity = needed;
    }
    return true;
}

struct menu_actions {
    struct menu_actions* next;
    size_t               count;
    intnat               ids[];
};

enum input_watch_kind { WATCH_TEXT_SELECTION, WATCH_TREE_EXPANSION };

/* A listener owns its input watch and unlinks it before freeing the node. */
struct input_watch {
    struct input_watch*   next;
    struct input_watch**  link;
    BKNode*               node;
    struct listener*      listener;
    intnat                id;
    enum input_watch_kind kind;
    int                   anchor, caret;
};

struct listener {
    intnat               ids[SUBSCRIPTION_COUNT];
    int                  tab_page;
    struct tree_items*   tree;
    struct menu_actions* menu;
    struct input_watch*  watch;
};

struct event {
    intnat         id;
    enum event_tag tag;
    int            row;
    union {
        double number;
        bool   expanded;
        bool   focused;
        struct {
            int  column;
            bool state;
        } toggle;
        struct {
            int width, height;
        } size;
        struct {
            int anchor, caret;
        } selection;
        struct {
            size_t offset, length;
        } text;
        float rgba[4];
    } payload;
};

struct app_timer {
    int    delay, native_id;
    intnat id;
    bool   repeat, enabled;
};

struct session {
    BKNode*    root;
    BKContext* context;
    BKWindow*  window;
    intnat     resize_id, close_id, focus_id;
    int        last_width, last_height, last_focus;

    BuiRaster* raster;
    float      previous_scale;
    char*      previous_theme;
    float      previous_font_size;
    bool       font_size_saved;

    intnat*           shortcut_ids;
    size_t            shortcut_count;
    struct app_timer* timers;
    size_t            timer_count;
    bool              timer_error;

    struct input_watch* watches;

    struct event* events;
    size_t        capacity, count, read;
    char*         event_text;
    size_t        text_capacity, text_used;
    bool          event_oom;

    atomic_bool posted;
};

/* No finalizers: only the UI thread frees BUI objects at the end of a session. */
static struct custom_operations session_ops = {.identifier = "ocaml_bui.session"};
static struct custom_operations node_ops    = {.identifier = "ocaml_bui.node"};

#define Session_val(v) (*(struct session**)Data_custom_val(v))
#define Node_val(v)    (*(BKNode**)Data_custom_val(v))

static void require_version(void) {
    if (BK_version() != BUI_KIT_VERSION) {
        caml_failwith("Bui: Load libbui_kit from BUI v0.6.0.");
    }
}

CAMLprim value ocaml_bui_version(value unit) {
    (void)unit;
    require_version();
    return caml_copy_string(BK_version_string());
}

CAMLprim value ocaml_bui_icon_id(value name) {
    require_version();
    return Val_int(BK_icon_id(String_val(name)));
}

CAMLprim value ocaml_bui_create(value unit) {
    (void)unit;
    require_version();

    value handle        = caml_alloc_custom(&session_ops, sizeof(struct session*), 0, 1);
    Session_val(handle) = calloc(1, sizeof(struct session));
    if (!Session_val(handle)) {
        caml_raise_out_of_memory();
    }

    Session_val(handle)->resize_id  = -1;
    Session_val(handle)->close_id   = -1;
    Session_val(handle)->focus_id   = -1;
    Session_val(handle)->last_focus = -1;
    atomic_init(&Session_val(handle)->posted, false);
    return handle;
}

static void save_font_size(struct session* s) {
    if (!s->font_size_saved) {
        s->previous_font_size = BK_font_size_points();
        s->font_size_saved    = true;
    }
}

CAMLprim value ocaml_bui_set_theme(value handle, value light) {
    struct session* s       = Session_val(handle);
    const char*     name    = Bool_val(light) ? "light" : "dark";
    const char*     current = BK_theme_name();
    if (strcmp(name, current) == 0) {
        return Val_unit;
    }

    if (!s->previous_theme) {
        /* Copy the name before BK_set_theme changes BUI's own storage. */
        const size_t length = strlen(current) + 1;
        s->previous_theme   = malloc(length);
        if (!s->previous_theme) {
            caml_raise_out_of_memory();
        }
        memcpy(s->previous_theme, current, length);
    }

    save_font_size(s);
    if (!BK_set_theme(name)) {
        caml_failwith("Bui: The C kit refused the built-in theme.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_font_size(value handle, value points) {
    struct session* s    = Session_val(handle);
    const float     size = (float)Double_val(points);
    /* Resolve the default theme before saving or overriding its text size. */
    (void)BK_theme_name();
    if (BK_font_size_points() == size) return Val_unit;

    save_font_size(s);
    BK_set_font_size(size);
    if (s->root) {
        /* The font setter resets measurements but does not schedule layout or paint. */
        BK_node_relayout(s->root);
        BK_node_invalidate(s->root);
    }
    return Val_unit;
}

static bool owns_popup(BKContext* ctx, const BKNode* subtree) {
    const int count = BK_popup_count(ctx);
    for (int i = 0; i < count; ++i) {
        for (BKNode* owner = BK_popup_owner(ctx, i); owner; owner = BK_node_parent(owner)) {
            if (owner == subtree) {
                return true;
            }
        }
    }
    return false;
}

static void cancel_modal(BKContext* ctx) {
    if (ctx && BK_modal_active(ctx)) {
        BK_cancel(ctx, 0);
    }
}

/* The native eyedropper borrows its picker. End sampling before the kit
   closes that popup as part of hiding or removing its owner. */
static void cancel_popup_modal(BKNode* node) {
    BKContext* ctx = BK_node_context(node);
    if (ctx && BK_modal_active(ctx) && owns_popup(ctx, node)) {
        BK_cancel(ctx, 0);
    }
}

static void clear_tree_refs(struct tree_items* tree) {
    for (int i = 0; i < tree->count; ++i) {
        BK_tree_item_set_ref(tree->entries[i].item, NULL);
    }
}

/* Non-null refs mark nodes and tree items as host-owned. Clear them before
   the kit frees the widget and its items recursively. */
static void clear_listeners(BKNode* node, struct menu_actions** menus) {
    struct listener* listener = BK_node_ref(node);
    if (listener) {
        if (listener->tree) {
            if (listener->tree->managed) {
                for (int i = 0; i < listener->tree->count; ++i)
                    release_tree_ref(BK_tree_item_ref(listener->tree->entries[i].item));
            } else {
                clear_tree_refs(listener->tree);
            }
            free(listener->tree);
        }
        if (listener->menu) {
            listener->menu->next = *menus;
            *menus               = listener->menu;
        }
        struct input_watch* watch = listener->watch;
        if (watch) {
            *watch->link = watch->next;
            if (watch->next) watch->next->link = watch->link;
            free(watch);
        }
        BK_node_set_ref(node, NULL);
        free(listener);
    }

    const int count = BK_node_child_count(node);
    for (int i = 0; i < count; ++i) {
        clear_listeners(BK_node_child(node, i), menus);
    }
}

static void free_subtree(BKNode* node) {
    if (node) {
        struct menu_actions* menus = NULL;
        clear_listeners(node, &menus);
        BK_node_free(node);

        /* Copies of the menu can borrow action refs until node teardown closes
           its popups and releases the stored menu specification. */
        while (menus) {
            struct menu_actions* next = menus->next;
            free(menus);
            menus = next;
        }
    }
}

CAMLprim value ocaml_bui_destroy(value handle) {
    struct session* s = Session_val(handle);
    cancel_modal(s->context);
    if (s->window) {
        BK_window_free(s->window);
    }
    if (s->context) {
        BK_context_free(s->context);
    }

    if (s->raster) {
        BUI_raster_free(s->raster);
        BK_set_scale(s->previous_scale);
    }
    free_subtree(s->root);
    if (s->previous_theme) {
        BK_set_theme(s->previous_theme);
        free(s->previous_theme);
    }
    if (s->font_size_saved && BK_font_size_points() != s->previous_font_size) {
        BK_set_font_size(s->previous_font_size);
    }

    free(s->shortcut_ids);
    free(s->timers);
    free(s->events);
    free(s->event_text);
    free(s);
    Session_val(handle) = NULL;
    return Val_unit;
}

CAMLprim value ocaml_bui_node(value handle, value parent, value kind) {
    CAMLparam3(handle, parent, kind);
    CAMLlocal1(node_handle);

    struct session* s = Session_val(handle);
    if (!Is_block(parent) && s->root) {
        caml_failwith("Bui: The view already has a root.");
    }

    node_handle           = caml_alloc_custom(&node_ops, sizeof(BKNode*), 0, 1);
    const char* kind_name = String_val(kind);
    BKNode*     node      = BK_node_new(kind_name);
    if (!node) {
        if (strcmp(kind_name, "filebrowser") == 0) {
            caml_failwith("Bui: Build the C kit with BUI_FILEBROWSER enabled.");
        }
        caml_failwith("Bui: The C kit could not create a widget.");
    }

    /* The binding mounts its own single body below a popover button. Remove
       the kit's empty default column before attaching declarative children. */
    if (strcmp(kind_name, "popover") == 0) {
        BKNode* body = BK_node_child(node, 0);
        if (body) {
            BK_node_free(body);
        }
    }

    if (Is_block(parent)) {
        if (!BK_node_add(Node_val(Field(parent, 0)), node, -1)) {
            BK_node_free(node);
            caml_failwith("Bui: The C kit refused a child widget.");
        }
    } else {
        s->root = node;
    }

    Node_val(node_handle) = node;
    CAMLreturn(node_handle);
}

CAMLprim value ocaml_bui_remove(value node) {
    BKNode* n = Node_val(node);
    if (!n || !BK_node_parent(n)) {
        caml_failwith("Bui: Only attached child widgets can be removed.");
    }

    /* BK_node_free detaches the child and clears the context's input state. */
    cancel_popup_modal(n);
    free_subtree(n);
    Node_val(node) = NULL;
    return Val_unit;
}

CAMLprim value ocaml_bui_move(value parent, value child, value index) {
    BKNode*      p      = Node_val(parent);
    BKNode*      n      = Node_val(child);
    const intnat target = Long_val(index);
    if (target < 0 || target >= BK_node_child_count(p)) {
        caml_failwith("Bui: Invalid position for a child widget.");
    }

    /* Unlike remove/add, this keeps the focused widget attached. The
       indexed check avoids the kit's linear search when it is in place. */
    if (BK_node_child(p, (int)target) != n && !BK_node_move(p, n, (int)target)) {
        caml_failwith("Bui: The C kit could not move a child widget.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_number(value node, value key, value number) {
    BKNode*      n            = Node_val(node);
    const char*  property     = String_val(key);
    const double number_value = Double_val(number);
    if (number_value == 0 &&
        (strcmp(property, "visible") == 0 || strcmp(property, "enabled") == 0)) {
        cancel_popup_modal(n);
    }

    if (!BK_set_num(n, property, number_value)) {
        caml_failwith("Bui: The C kit refused a numeric property.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_text(value node, value key, value text) {
    if (!BK_set_str(Node_val(node), String_val(key), String_val(text))) {
        caml_failwith("Bui: The C kit refused a text property.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_text_value(value handle, value node, value text) {
    /* The native editors store byte offsets and reserve 64 extra bytes. */
    if (caml_string_length(text) > INT_MAX - 64) {
        caml_invalid_argument("Bui: The editor text is too long.");
    }

    BKNode*    n   = Node_val(node);
    BKContext* ctx = Session_val(handle)->context;
    if (!BK_set_str(n, "value", String_val(text))) {
        caml_failwith("Bui: The C kit refused a text value.");
    }

    const bool multiline = strcmp(BK_node_type(n), "textarea") == 0;
    if (ctx && BK_focus(ctx) == n) {
        /* BUI keeps the old byte offset after replacing text. It can now lie
           inside a UTF-8 character. Move to the document end, not the line end. */
        const int mods = multiline ? BK_CTRL : 0;
        BK_key(ctx, "", "End", mods);
        BK_key_release(ctx, "End", mods);
    } else if (multiline) {
        BK_textarea_set_caret(n, 0);
    }
    return Val_unit;
}

static value set_strings(value node, const char* key, value strings) {
    const mlsize_t count = Wosize_val(strings);
    if (count > INT_MAX || count > SIZE_MAX / sizeof(const char*)) {
        caml_invalid_argument("Bui: Invalid number of entries in a native string list.");
    }

    const char** items = count ? malloc(count * sizeof(*items)) : NULL;
    if (count && !items) {
        caml_raise_out_of_memory();
    }
    for (mlsize_t i = 0; i < count; ++i) {
        items[i] = String_val(Field(strings, i));
    }

    /* BUI copies the strings. No OCaml allocation can move them here. */
    const int ok = BK_set_strs(Node_val(node), key, items, (int)count);
    free(items);
    if (!ok) {
        caml_failwith("Bui: The C kit refused a string list.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_items(value node, value strings) {
    return set_strings(node, "items", strings);
}

CAMLprim value ocaml_bui_tree_headers(value node, value strings) {
    if (Wosize_val(strings) > 16) {
        caml_invalid_argument("Bui: Too many tree column headers.");
    }
    return set_strings(node, "headers", strings);
}

CAMLprim value ocaml_bui_set_icons(value node, value icons) {
    return set_strings(node, "icons", icons);
}

CAMLprim value ocaml_bui_file_filters(value node, value filters) {
    return set_strings(node, "filters", filters);
}

static void read_rgba(value color, float rgba[4]) {
    for (int i = 0; i < 4; ++i) {
        rgba[i] = (float)Double_flat_field(color, i);
    }
}

static bool text_boundary(const char* text, size_t length, intnat offset) {
    return offset >= 0 && offset <= INT_MAX && (uintnat)offset <= length &&
           ((uintnat)offset == length || ((unsigned char)text[offset] & 0xc0) != 0x80);
}

CAMLprim value ocaml_bui_set_text_spans(value node, value spans) {
    BKNode*        n     = Node_val(node);
    const mlsize_t count = Wosize_val(spans);
    if (count > INT_MAX || count > SIZE_MAX / sizeof(BKTextSpan)) {
        caml_invalid_argument("Bui: Invalid number of text spans.");
    }
    if (count == 0) {
        /* The kit calls memcpy even for an empty array. */
        const BKTextSpan empty = {0};
        BK_textarea_set_spans(n, &empty, 0);
        return Val_unit;
    }
    const char*  text   = BK_get_str(n, "value");
    const size_t length = strlen(text ? text : "");
    for (mlsize_t i = 0; i < count; ++i) {
        const value  span  = Field(spans, i);
        const intnat first = Long_val(Field(span, 0)), last = Long_val(Field(span, 1));
        if (first >= last || !text_boundary(text, length, first) ||
            !text_boundary(text, length, last)) {
            caml_invalid_argument(
                "Bui: Text spans must be within the document at UTF-8 boundaries.");
        }
    }

    BKTextSpan* native = calloc(count, sizeof(*native));
    if (!native) caml_raise_out_of_memory();
    for (mlsize_t i = 0; i < count; ++i) {
        const value span       = Field(spans, i);
        const value foreground = Field(span, 2), background = Field(span, 3);
        native[i].start  = Int_val(Field(span, 0));
        native[i].end    = Int_val(Field(span, 1));
        native[i].has_fg = Is_block(foreground);
        native[i].has_bg = Is_block(background);
        if (native[i].has_fg) read_rgba(Field(foreground, 0), native[i].fg);
        if (native[i].has_bg) read_rgba(Field(background, 0), native[i].bg);
    }
    BK_textarea_set_spans(n, native, (int)count);
    free(native);
    return Val_unit;
}

CAMLprim value ocaml_bui_grid_colors(value node, value previews) {
    const mlsize_t count = Wosize_val(previews);
    if (count > INT_MAX || count > SIZE_MAX / sizeof(float[4])) {
        caml_invalid_argument("Bui: Invalid number of grid preview colors.");
    }
    if (count == 0) {
        /* The kit uses memcpy even for zero colors. Pass a valid address. */
        const float empty[1][4] = {{0}};
        BK_gridview_set_colors(Node_val(node), empty, 0);
        return Val_unit;
    }

    float(*colors)[4] = calloc(count, sizeof(*colors));
    if (!colors) {
        caml_raise_out_of_memory();
    }
    for (mlsize_t i = 0; i < count; ++i) {
        const value color = Field(previews, i);
        if (Is_block(color)) {
            read_rgba(Field(color, 0), colors[i]);
        }
    }

    /* BUI copies the colors. Zero alpha lets the tile show its icon instead. */
    BK_gridview_set_colors(Node_val(node), (const float(*)[4])colors, (int)count);
    free(colors);
    return Val_unit;
}

CAMLprim value ocaml_bui_set_swatch(value node, value color) {
    BKNode* n = Node_val(node);
    float   rgba[4];
    read_rgba(color, rgba);

    BKContext* ctx = BK_node_context(n);
    if (ctx && owns_popup(ctx, n)) {
        /* The picker keeps its own HSV and alpha. Close it before a silent
           replacement instead of leaving its controls on the old color. */
        cancel_modal(ctx);
        BK_close_popups(ctx);
    }

    if (!BK_set_color(n, "value", rgba)) {
        caml_failwith("Bui: The C kit refused the swatch color.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_label_color(value node, value data) {
    if (Wosize_val(data) / Double_wosize != 4) {
        caml_invalid_argument("Bui: Invalid label color channels.");
    }
    float rgba[4];
    for (int i = 0; i < 4; ++i) {
        rgba[i] = (float)Double_flat_field(data, i);
    }
    /* The color setter marks the label's text color as explicit. The numeric
       text_color property targets a different native field. */
    if (!BK_set_color(Node_val(node), "text_color", rgba)) {
        caml_failwith("Bui: The C kit refused the label color.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_direction(value node, value data) {
    if (Wosize_val(data) / Double_wosize != 4) {
        caml_invalid_argument("Bui: Invalid direction coordinates.");
    }
    float direction[4];
    for (int i = 0; i < 4; ++i) {
        direction[i] = (float)Double_flat_field(data, i);
    }
    /* Unlike swatches, normal nodes keep the signs of their coordinates. */
    if (!BK_set_color(Node_val(node), "value", direction)) {
        caml_failwith("Bui: The C kit refused the direction.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_ramp(value node, value data, value active) {
    const mlsize_t fields = Wosize_val(data) / Double_wosize;
    const mlsize_t count  = fields / RAMP_FIELDS;
    const intnat   index  = Long_val(active);
    if (fields % RAMP_FIELDS != 0 || count < 1 || count > MAX_RAMP_STOPS || index < 0 ||
        index >= (intnat)count) {
        caml_invalid_argument("Bui: Invalid color ramp.");
    }

    float positions[MAX_RAMP_STOPS];
    float colors[MAX_RAMP_STOPS][4];
    for (mlsize_t i = 0; i < count; ++i) {
        const mlsize_t offset = i * RAMP_FIELDS;
        positions[i]          = (float)Double_flat_field(data, offset);
        for (int channel = 0; channel < 4; ++channel) {
            colors[i][channel] = (float)Double_flat_field(data, offset + 1 + channel);
        }
    }

    BKNode* n = Node_val(node);
    BK_ramp_set(n, positions, (const float(*)[4])colors, (int)count);
    if (!BK_set_num(n, "active", (double)index)) {
        caml_failwith("Bui: The C kit refused the active ramp stop.");
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_curve_channel(value node, value channel, value data) {
    const intnat   index  = Long_val(channel);
    const mlsize_t fields = Wosize_val(data) / Double_wosize;
    const mlsize_t count  = fields / 2;
    if (index < 0 || index > 3 || fields % 2 != 0 || count < 2 || count > MAX_CURVE_POINTS) {
        caml_invalid_argument("Bui: Invalid curve points.");
    }
    float points[MAX_CURVE_POINTS][2];
    for (mlsize_t i = 0; i < count; ++i) {
        points[i][0] = (float)Double_flat_field(data, 2 * i);
        points[i][1] = (float)Double_flat_field(data, 2 * i + 1);
    }
    BK_curve_set(Node_val(node), (int)index, (const float(*)[2])points, (int)count);
    return Val_unit;
}

CAMLprim value ocaml_bui_set_histogram(value node, value data, value channels) {
    const intnat   channel_count = Long_val(channels);
    const mlsize_t fields        = Wosize_val(data) / Double_wosize;
    if ((channel_count != 1 && channel_count != 3) || fields % channel_count != 0 ||
        fields / channel_count < 2 || fields / channel_count > 4096) {
        caml_invalid_argument("Bui: Invalid histogram bins.");
    }
    float* bins = malloc(fields * sizeof(float));
    if (!bins) {
        caml_raise_out_of_memory();
    }
    for (mlsize_t i = 0; i < fields; ++i) {
        bins[i] = (float)Double_flat_field(data, i);
    }
    /* The kit copies these interleaved samples and owns its copy. */
    BK_histogram_set(Node_val(node), bins, (int)(fields / channel_count), (int)channel_count);
    free(bins);
    return Val_unit;
}

/* Only malloc buffers, not kit images, survive a return to the runtime.
   The guard also frees them if a signal or an OCaml allocation raises. */
struct decode_buffers {
    unsigned char* input;
    unsigned char* pixels;
};
#define Decode_buffers_val(v) (*(struct decode_buffers**)Data_custom_val(v))

static void free_decode_buffers(value guard) {
    struct decode_buffers* buffers = Decode_buffers_val(guard);
    if (buffers) {
        free(buffers->input);
        free(buffers->pixels);
        free(buffers);
        Decode_buffers_val(guard) = NULL;
    }
}

static struct custom_operations decode_ops = {.identifier = "ocaml_bui.decode_buffers",
                                              .finalize   = free_decode_buffers};

enum decode_status { DECODE_INVALID, DECODE_LIMIT, DECODE_GIF, DECODE_OK, DECODE_OOM };

enum {
    MAX_ENCODED_IMAGE_BYTES = 32u * 1024u * 1024u,
    MAX_IMAGE_SOURCE_PIXELS = 32u * 1024u * 1024u
};

static enum decode_status decode_pixels(struct decode_buffers* buffers, size_t length,
                                        int max_width, int max_height, int* width, int* height) {
    BKImageInfo info;
    if (!BK_image_probe(buffers->input, length, &info)) {
        return DECODE_INVALID;
    }
    /* Valid GIFs hit uninitialized reads in the pinned kit's GIF decoder. */
    if (info.format == BK_IMAGE_GIF) {
        return DECODE_GIF;
    }
    if ((size_t)info.width * (size_t)info.height > MAX_IMAGE_SOURCE_PIXELS) {
        return DECODE_LIMIT;
    }

    /* Do not decode every frame of an animated image. */
    BKImBuf* image = BK_imbuf_decode_frame(buffers->input, length, 0, max_width, max_height);
    if (!image) {
        return DECODE_INVALID;
    }

    enum decode_status status = DECODE_INVALID;
    if (BK_imbuf_size(image, width, height) > 0 && *width > 0 && *width <= max_width &&
        *height > 0 && *height <= max_height) {
        buffers->pixels = malloc(4u * (size_t)*width * (size_t)*height);
        if (!buffers->pixels) {
            status = DECODE_OOM;
        } else if (BK_imbuf_rgba(image, 0, buffers->pixels)) {
            status = DECODE_OK;
        }
    }

    BK_imbuf_free(image);
    return status;
}

CAMLprim value ocaml_bui_decode_image(value data, value max_width, value max_height) {
    CAMLparam3(data, max_width, max_height);
    CAMLlocal3(guard, pixels, decoded);

    const intnat mw = Long_val(max_width), mh = Long_val(max_height);
    if (mw < 1 || mw > 4096 || mh < 1 || mh > 4096) {
        caml_invalid_argument("Bui: Invalid image decode dimensions.");
    }
    require_version();

    const size_t length = caml_string_length(data);
    if (length == 0) {
        CAMLreturn(Val_int(DECODE_INVALID));
    }
    if (length > MAX_ENCODED_IMAGE_BYTES) {
        CAMLreturn(Val_int(DECODE_LIMIT));
    }

    guard = caml_alloc_custom(&decode_ops, sizeof(struct decode_buffers*), 0, 1);
    struct decode_buffers* buffers = calloc(1, sizeof(*buffers));
    Decode_buffers_val(guard)      = buffers;
    if (!buffers) {
        caml_raise_out_of_memory();
    }
    buffers->input = malloc(length);
    if (!buffers->input) {
        free_decode_buffers(guard);
        caml_raise_out_of_memory();
    }

    /* OCaml can move the input string while the domain lock is released. */
    memcpy(buffers->input, String_val(data), length);
    int width, height;
    caml_enter_blocking_section();
    const enum decode_status status =
        decode_pixels(buffers, length, (int)mw, (int)mh, &width, &height);
    free(buffers->input);
    buffers->input = NULL;
    caml_leave_blocking_section();

    if (status != DECODE_OK) {
        free_decode_buffers(guard);
        if (status == DECODE_OOM) {
            caml_raise_out_of_memory();
        }
        CAMLreturn(Val_int(status));
    }

    pixels = caml_alloc_initialized_string(4u * (size_t)width * (size_t)height,
                                           (const char*)buffers->pixels);
    free_decode_buffers(guard);

    /* Match Native.image_decode: constant errors and a Decoded block. */
    decoded           = caml_alloc_small(3, 0);
    Field(decoded, 0) = Val_int(width);
    Field(decoded, 1) = Val_int(height);
    Field(decoded, 2) = pixels;
    CAMLreturn(decoded);
}

static void request_size(BKNode* node, intnat width, intnat height) {
    if (width) {
        BK_geom_set(node, "reqwidth", (double)width);
    }
    if (height) {
        BK_geom_set(node, "reqheight", (double)height);
    }
}

CAMLprim value ocaml_bui_request_size(value node, value width, value height) {
    const intnat w = Long_val(width), h = Long_val(height);
    if (w < 0 || w > 4096 || h < 0 || h > 4096) {
        caml_invalid_argument("Bui: Invalid widget size request.");
    }

    request_size(Node_val(node), w, h);
    return Val_unit;
}

CAMLprim value ocaml_bui_image_layout(value node, value fit, value width, value height) {
    /* Match Native.image_fit. The empty source sets the fit without reading a
       file. Subsequent BK_node_set_image calls keep that fit. */
    static const int modes[] = {BK_FIT_CONTAIN, BK_FIT_COVER, BK_FIT_FILL, BK_FIT_NONE,
                                BK_FIT_SCALE_DOWN};
    const int        mode    = Int_val(fit);
    if (mode < 0 || mode >= (int)(sizeof(modes) / sizeof(modes[0]))) {
        caml_invalid_argument("Bui: Invalid image fit.");
    }
    const intnat w = Long_val(width), h = Long_val(height);
    if (w < 0 || w > 4096 || h < 0 || h > 4096) {
        caml_invalid_argument("Bui: Invalid image size request.");
    }

    BKNode* n = Node_val(node);
    BK_node_set_image_source(n, "", modes[mode]);
    request_size(n, w, h);
    return Val_unit;
}

CAMLprim value ocaml_bui_set_image(value node, value width, value height, value pixels) {
    const intnat w = Long_val(width), h = Long_val(height);
    if (w < 1 || w > 4096 || h < 1 || h > 4096 ||
        caml_string_length(pixels) != 4 * (size_t)w * (size_t)h) {
        caml_invalid_argument("Bui: Invalid RGBA image dimensions or length.");
    }

    BK_node_set_image(Node_val(node), (const unsigned char*)String_val(pixels), (int)w, (int)h);
    return Val_unit;
}

static void hide_tab_page(BKNode* tabs, int previous) {
    BKNode* page = BK_node_child(tabs, previous);
    if (page) {
        /* Native tab layout hides inactive pages but does not clear their input
           state. Set the public visibility property to make it forget the edit,
           grab, and popups before further input can reach the old page. */
        cancel_popup_modal(page);
        BK_set_num(page, "visible", 0);
    }
}

CAMLprim value ocaml_bui_select_tab(value node, value selection) {
    BKNode*      tabs  = Node_val(node);
    const intnat index = Long_val(selection);
    if (index < 0 || index >= BK_strs_count(tabs, "items")) {
        caml_failwith("Bui: Invalid selected tab index.");
    }

    const int previous = (int)BK_get_num(tabs, "value");
    if (!BK_set_num(tabs, "value", (double)index)) {
        caml_failwith("Bui: The C kit refused the selected tab.");
    }

    struct listener* l = BK_node_ref(tabs);
    if (l && l->ids[ON_TAB_CHANGE] >= 0) {
        l->tab_page = (int)index;
    }
    if (previous != index) {
        hide_tab_page(tabs, previous);
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_select_list_row(value node, value selection) {
    BKNode*      list = Node_val(node);
    const intnat row  = Long_val(selection);
    if (row < 0 || row >= BK_strs_count(list, "items")) {
        caml_failwith("Bui: Invalid selected list row.");
    }
    if (!BK_set_num(list, "value", (double)row)) {
        caml_failwith("Bui: The C kit refused the selected list row.");
    }

    const int first   = (int)BK_get_num(list, "scroll");
    const int visible = (int)BK_get_num(list, "yvisible");
    if (row < first) {
        BK_set_num(list, "scroll", (double)row);
    } else if (row - first >= visible) {
        BK_set_num(list, "scroll", (double)(row - visible + 1));
    }
    return Val_unit;
}

static struct listener* get_listener(BKNode* n) {
    struct listener* l = BK_node_ref(n);
    if (!l) {
        l = malloc(sizeof(*l));
        if (!l) {
            caml_raise_out_of_memory();
        }

        for (int i = 0; i < SUBSCRIPTION_COUNT; ++i) {
            l->ids[i] = -1;
        }
        l->tab_page = -1;
        l->tree     = NULL;
        l->menu     = NULL;
        l->watch    = NULL;
        BK_node_set_ref(n, l);
    }
    return l;
}

static void free_menu_specs(BKMenuSpec* items, size_t count) {
    for (size_t i = 0; i < count; ++i) {
        if (items[i].sub) {
            free_menu_specs((BKMenuSpec*)items[i].sub, (size_t)items[i].nsub);
        }
    }
    free(items);
}

static BKMenuSpec* build_menu_specs(value entries, struct menu_actions* actions, size_t* next) {
    const mlsize_t count = Wosize_val(entries);
    if (!count || count > INT_MAX || count > SIZE_MAX / sizeof(BKMenuSpec)) {
        return NULL;
    }
    BKMenuSpec* items = calloc(count, sizeof(*items));
    if (!items) {
        return NULL;
    }

    for (mlsize_t i = 0; i < count; ++i) {
        const value entry = Field(entries, i);
        BKMenuSpec* item  = &items[i];
        item->checked     = -1;
        if (Is_long(entry)) { /* Native.Menu_separator */
            continue;
        }

        /* Both native constructors start with the label, enabled flag, and icon. */
        item->text    = String_val(Field(entry, 0));
        item->enabled = Bool_val(Field(entry, 1));
        item->icon    = Int_val(Field(entry, 2));

        if (Tag_val(entry) == 0) { /* Native.Menu_action */
            if (*next >= actions->count) {
                free_menu_specs(items, count);
                return NULL;
            }
            const char* hint = String_val(Field(entry, 3));
            item->shortcut   = hint[0] ? hint : NULL;
            intnat* id       = &actions->ids[(*next)++];
            *id              = Long_val(Field(entry, 4));
            item->ref        = id;
        } else { /* Native.Menu_submenu */
            const value children = Field(entry, 3);
            item->sub            = build_menu_specs(children, actions, next);
            if (!item->sub) {
                free_menu_specs(items, count);
                return NULL;
            }
            item->nsub = (int)Wosize_val(children);
        }
    }
    return items;
}

CAMLprim value ocaml_bui_menu_items(value node, value entries, value action_count) {
    BKNode*          n     = Node_val(node);
    struct listener* l     = get_listener(n);
    const intnat     count = Long_val(action_count);
    if (count < 0 || (uintnat)count > (SIZE_MAX - sizeof(struct menu_actions)) / sizeof(intnat)) {
        caml_invalid_argument("Bui: Too many menu actions.");
    }
    if (l->menu) {
        caml_failwith("Bui: A menu was mounted twice.");
    }

    struct menu_actions* actions = malloc(sizeof(*actions) + (size_t)count * sizeof(*actions->ids));
    if (!actions) {
        caml_raise_out_of_memory();
    }
    actions->count    = (size_t)count;
    actions->next     = NULL;
    size_t      next  = 0;
    BKMenuSpec* items = build_menu_specs(entries, actions, &next);
    if (!items) {
        free(actions);
        caml_raise_out_of_memory();
    }

    /* The kit copies the labels and submenu arrays, but retains action refs. */
    actions->count = next;
    BK_menubutton_set_items(n, items, (int)Wosize_val(entries));
    l->menu = actions;
    free_menu_specs(items, Wosize_val(entries));
    return Val_unit;
}

CAMLprim value ocaml_bui_tree_items(value node, value descriptions) {
    BKNode*        n     = Node_val(node);
    const mlsize_t count = Wosize_val(descriptions);
    if (count > INT_MAX || count > SIZE_MAX / sizeof(BKTreeItem*) ||
        count > (SIZE_MAX - sizeof(struct tree_items)) / sizeof(struct tree_entry)) {
        caml_invalid_argument("Bui: Too many tree items.");
    }
    /* Match the description fields in Native.tree_items. */
    for (mlsize_t i = 0; i < count; ++i) {
        const intnat parent = Long_val(Field(Field(descriptions, i), 2));
        if (parent < -1 || parent >= (intnat)i) {
            caml_failwith("Bui: Invalid parent for a tree item.");
        }
    }
    struct listener* l = get_listener(n);
    if (l->tree) {
        caml_failwith("Bui: Tree items were mounted twice.");
    }

    struct tree_items* tree  = malloc(sizeof(*tree) + count * sizeof(*tree->entries));
    BKTreeItem**       roots = count ? malloc(count * sizeof(*roots)) : NULL;
    if (!tree || (count && !roots)) {
        free(tree);
        free(roots);
        caml_raise_out_of_memory();
    }

    int nroots    = 0;
    tree->count   = 0;
    tree->managed = false;
    for (mlsize_t i = 0; i < count; ++i) {
        const value d    = Field(descriptions, i);
        BKTreeItem* item = BK_tree_item_new(String_val(Field(d, 0)), Int_val(Field(d, 3)));
        if (!item) {
            clear_tree_refs(tree);
            for (int root = 0; root < nroots; ++root) {
                BK_tree_item_free(roots[root]);
            }
            free(roots);
            free(tree);
            caml_raise_out_of_memory();
        }

        tree->entries[i] = (struct tree_entry){.item = item, .index = (int)i};
        ++tree->count;
        BK_tree_item_set_ref(item, &tree->entries[i]);
        BK_tree_item_set(item, "expanded", Bool_val(Field(d, 1)));

        const int parent = Int_val(Field(d, 2));
        if (parent < 0) {
            roots[nroots++] = item;
        } else {
            BK_tree_item_add(tree->entries[parent].item, item);
        }
    }

    l->tree = tree;
    if (nroots) {
        BK_tree_set_roots(n, roots, nroots);
    }
    free(roots);
    return Val_unit;
}

CAMLprim value ocaml_bui_select_tree_item(value node, value selection) {
    BKNode*                n     = Node_val(node);
    const struct listener* l     = BK_node_ref(n);
    const intnat           index = Long_val(selection);
    if (!l || !l->tree || index < -1 || index >= l->tree->count) {
        caml_failwith("Bui: Invalid selected tree item.");
    }

    BK_tree_select(n, index < 0 ? NULL : l->tree->entries[index].item);
    return Val_unit;
}

static BKTreeItem* registered_tree_item(BKNode* node, value selection) {
    const struct listener* listener = BK_node_ref(node);
    const intnat           index    = Long_val(selection);
    if (!listener || !listener->tree || index < 0 || index >= listener->tree->count) {
        caml_failwith("Bui: Invalid tree item.");
    }
    return listener->tree->entries[index].item;
}

static void cancel_row_rename(BKNode* n) {
    BKContext* ctx = BK_node_context(n);
    if (ctx && BK_focus(ctx) == n && BK_get_num(n, "editing") != 0) {
        /* End composition first so Escape reaches the row editor. */
        if (BK_ime_composing(ctx)) {
            const BKImeEvent empty = {"", "", -1, -1, -1};
            BK_ime_event(ctx, BK_IME_COMPOSITION_END, &empty);
        }
        BK_key(ctx, "", "Escape", 0);
        BK_key_release(ctx, "Escape", 0);
    }
}

CAMLprim value ocaml_bui_set_view_items(value node, value labels, value reordered) {
    BKNode*    n         = Node_val(node);
    const bool list      = strcmp(BK_node_type(n), "list") == 0;
    const int  old_count = BK_strs_count(n, "items");
    if (Bool_val(reordered)) {
        /* Disabling a node forgets its input state and undo entries in BUI.
           An old index must not select or rename a different item. */
        if (BK_node_context(n) && BK_get_num(n, "enabled") != 0) {
            BK_set_num(n, "enabled", 0);
            BK_set_num(n, "enabled", 1);
        }
    } else if (list && BK_get_num(n, "editing") != 0) {
        const int row = (int)BK_get_num(n, "rename_row");
        if (row >= 0 && (mlsize_t)row < Wosize_val(labels) &&
            strcmp(BK_strs_get(n, "items", row), String_val(Field(labels, row))) != 0) {
            cancel_row_rename(n);
        }
    }

    set_strings(node, "items", labels);
    if (Bool_val(reordered)) {
        const int count = BK_strs_count(n, "items");
        BK_set_num(n, "max", (double)(count - 1));
        if (list) {
            const int visible    = (int)BK_get_num(n, "yvisible");
            const int max_scroll = count > visible ? count - visible : 0;
            if (BK_get_num(n, "scroll") > max_scroll) BK_set_num(n, "scroll", max_scroll);
        } else if (count < old_count && BK_get_num(n, "scroll") != 0) {
            /* BUI v0.6.0 does not clamp a grid's offset after a shrink or
               expose its calculated tile-row count. Start at the top. */
            BK_set_num(n, "scroll", 0);
        }
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_set_tree_expansion(value node, value expanded) {
    BKNode*                n        = Node_val(node);
    const struct listener* listener = BK_node_ref(n);
    const mlsize_t         count    = Wosize_val(expanded);
    if (!listener || !listener->tree || count != (mlsize_t)listener->tree->count) {
        caml_failwith("Bui: Invalid number of tree expansion values.");
    }

    bool redraw = false;
    for (mlsize_t i = 0; i < count; ++i) {
        struct tree_entry* entry   = &listener->tree->entries[i];
        const bool         desired = Bool_val(Field(expanded, i));
        if ((BK_tree_item_get(entry->item, "expanded") != 0) != desired) {
            if (BK_tree_item_child_count(entry->item) > 0 && !redraw) {
                /* BUI's editor still draws at its original visible row. */
                cancel_row_rename(n);
                redraw = true;
            }
            BK_tree_item_set(entry->item, "expanded", desired);
        }
        entry->observed_expanded = desired;
    }
    if (redraw) BK_node_invalidate(n);
    return Val_unit;
}

CAMLprim value ocaml_bui_set_tree_label(value node, value selection, value text) {
    BKNode*     n    = Node_val(node);
    BKTreeItem* item = registered_tree_item(n, selection);
    BKContext*  ctx  = BK_node_context(n);
    if (ctx && BK_focus(ctx) == n && BK_get_num(n, "editing") != 0 &&
        BK_tree_row(n, (int)BK_get_num(n, "rename_row")) == item) {
        cancel_row_rename(n);
    }
    BK_tree_item_set_label(item, String_val(text));
    BK_node_invalidate(n);
    return Val_unit;
}

CAMLprim value ocaml_bui_set_tree_icons(value node, value icons) {
    BKNode*                n        = Node_val(node);
    const struct listener* listener = BK_node_ref(n);
    const mlsize_t         count    = Wosize_val(icons);
    if (!listener || !listener->tree || count != (mlsize_t)listener->tree->count) {
        caml_failwith("Bui: Invalid number of tree row icons.");
    }

    bool changed = false;
    for (mlsize_t i = 0; i < count; ++i) {
        BKTreeItem* item = listener->tree->entries[i].item;
        const int   icon = Int_val(Field(icons, i));
        if (BK_tree_item_get(item, "icon") != icon) {
            BK_tree_item_set(item, "icon", icon);
            changed = true;
        }
    }
    if (changed) BK_node_invalidate(n);
    return Val_unit;
}

CAMLprim value ocaml_bui_reconcile_tree(value node, value descriptions) {
    BKNode*            n         = Node_val(node);
    struct listener*   listener  = get_listener(n);
    struct tree_items* old       = listener->tree;
    const int          old_count = old ? old->count : 0;
    const mlsize_t     count     = Wosize_val(descriptions);
    if (old && !old->managed) caml_failwith("Bui: Cannot reconcile a fixed tree.");
    if (count > INT_MAX || count > SIZE_MAX / sizeof(BKTreeItem*) ||
        count > (SIZE_MAX - sizeof(struct tree_items)) / sizeof(struct tree_entry))
        caml_invalid_argument("Bui: Too many tree items.");
    struct tree_items*          next  = malloc(sizeof(*next) + count * sizeof(*next->entries));
    BKTreeItem**                roots = malloc((count ? count : 1) * sizeof(*roots));
    struct managed_tree_entry** fresh = calloc(count ? count : 1, sizeof(*fresh));
    bool*                       kept  = old_count ? calloc((size_t)old_count, sizeof(*kept)) : NULL;
    if (!next || !roots || !fresh || (old_count && !kept)) {
        free(next);
        free(roots);
        free(fresh);
        free(kept);
        caml_raise_out_of_memory();
    }
    size_t added = 0;
    for (mlsize_t i = 0; i < count; ++i) {
        const value  d        = Field(descriptions, i);
        const intnat previous = Long_val(Field(d, 0)), parent = Long_val(Field(d, 3));
        if (previous < -1 || previous >= old_count || parent < -1 || parent >= (intnat)i ||
            (previous >= 0 && kept[previous])) {
            free(next);
            free(roots);
            free(fresh);
            free(kept);
            caml_failwith("Bui: Invalid tree reconciliation description.");
        }
        if (previous >= 0)
            kept[previous] = true;
        else
            ++added;
    }
    if (!reserve_tree_refs(added)) {
        free(next);
        free(roots);
        free(fresh);
        free(kept);
        caml_raise_out_of_memory();
    }
    BK_set_ref_hooks(retain_tree_ref, release_tree_ref);
    next->count   = (int)count;
    next->managed = true;
    for (mlsize_t i = 0; i < count; ++i) {
        const value d        = Field(descriptions, i);
        const int   previous = Int_val(Field(d, 0));
        if (previous >= 0) {
            next->entries[i] =
                (struct tree_entry){.item = old->entries[previous].item, .index = (int)i};
            continue;
        }
        struct managed_tree_entry* entry = malloc(sizeof(*entry));
        BKTreeItem*                item =
            entry ? BK_tree_item_new(String_val(Field(d, 1)), Int_val(Field(d, 4))) : NULL;
        if (!entry || !item) {
            free(entry);
            for (mlsize_t j = 0; j < i; ++j)
                if (fresh[j]) {
                    BK_tree_item_set_ref(fresh[j]->entry.item, NULL);
                    BK_tree_item_free(fresh[j]->entry.item);
                    free(fresh[j]);
                }
            free(next);
            free(roots);
            free(fresh);
            free(kept);
            caml_raise_out_of_memory();
        }
        entry->entry      = (struct tree_entry){.item = item, .index = (int)i};
        entry->references = 1; /* the binding's table owns one reference */
        fresh[i]          = entry;
        next->entries[i]  = entry->entry;
        BK_tree_item_set_ref(item, &entry->entry);
        BK_tree_item_set(item, "expanded", Bool_val(Field(d, 2)));
    }
    for (mlsize_t i = 0; i < count; ++i)
        if (fresh[i]) {
            tree_refs[tree_ref_count++] =
                (struct tree_ref_slot){(uintptr_t)&fresh[i]->entry, fresh[i]};
            ++tree_ref_live;
        }
    if (added) qsort(tree_refs, tree_ref_count, sizeof(*tree_refs), compare_tree_refs);
    BKTreeItem* selected      = BK_tree_selected(n);
    bool        selected_kept = false;
    cancel_row_rename(n);
    /* Detach all links before building the new hierarchy. Retained item
       objects keep expansion, labels, values and flags. */
    BK_tree_set_roots(n, roots, 0);
    for (int i = 0; i < old_count; ++i)
        BK_tree_item_clear(old->entries[i].item);
    int root_count = 0;
    for (mlsize_t i = 0; i < count; ++i) {
        BKTreeItem* item                                    = next->entries[i].item;
        ((struct tree_entry*)BK_tree_item_ref(item))->index = (int)i;
        if (item == selected) selected_kept = true;
        const int parent = Int_val(Field(Field(descriptions, i), 3));
        if (parent < 0)
            roots[root_count++] = item;
        else
            BK_tree_item_add(next->entries[parent].item, item);
    }
    listener->tree = next;
    BK_tree_set_roots(n, roots, root_count);
    if (selected_kept) BK_tree_select(n, selected);
    for (int i = 0; i < old_count; ++i)
        if (!kept[i]) {
            struct tree_entry* ref = BK_tree_item_ref(old->entries[i].item);
            ref->index = -1; /* retired native targets must not generate model messages */
            release_tree_ref(ref);
        }
    free(old);
    free(roots);
    free(fresh);
    free(kept);
    BK_node_invalidate(n);
    return Val_unit;
}

CAMLprim value ocaml_bui_set_tree_values(value node, value selection, value values) {
    BKNode*        n     = Node_val(node);
    BKTreeItem*    item  = registered_tree_item(n, selection);
    const mlsize_t count = Wosize_val(values);
    if (count < 1 || count > 15) {
        caml_invalid_argument("Bui: Invalid number of tree cells.");
    }
    const char* cells[15];
    for (mlsize_t i = 0; i < count; ++i) {
        cells[i] = String_val(Field(values, i));
    }
    /* The kit owns a copy; no OCaml allocation occurs while it reads these. */
    BK_tree_item_set_values(item, cells, (int)count);
    BK_node_invalidate(n);
    return Val_unit;
}

CAMLprim value ocaml_bui_set_tree_toggle(value node, value selection, value column, value state) {
    BKNode*            n      = Node_val(node);
    BKTreeItem*        item   = registered_tree_item(n, selection);
    const intnat       index  = Long_val(column);
    static const char* keys[] = {"toggle0", "toggle1", "toggle2", "toggle3"};
    if (index < 0 || index > 3) {
        caml_invalid_argument("Bui: Invalid tree toggle column.");
    }
    BK_tree_item_set(item, keys[index], Bool_val(state));
    BK_node_invalidate(n);
    return Val_unit;
}

static void text_selection(BKNode* node, int* anchor, int* caret) {
    int first, last;
    *caret  = BK_textarea_caret(node);
    *anchor = *caret;
    /* BUI returns the range in order, not in anchor-to-caret order. */
    if (BK_textarea_selection(node, &first, &last)) *anchor = *caret == first ? last : first;
}

CAMLprim value ocaml_bui_set_text_selection(value node, value anchor, value caret) {
    BKNode*      n = Node_val(node);
    const intnat a = Long_val(anchor), c = Long_val(caret);
    int          current_anchor, current_caret;
    text_selection(n, &current_anchor, &current_caret);
    if (a == current_anchor && c == current_caret) return Val_unit;

    const char*  text   = BK_get_str(n, "value");
    const size_t length = strlen(text ? text : "");
    if (!text_boundary(text, length, a) || !text_boundary(text, length, c))
        caml_invalid_argument("Bui: Text offsets must be within the document at UTF-8 boundaries.");
    if (a == c)
        BK_textarea_set_caret(n, (int)c);
    else
        BK_textarea_set_selection(n, (int)a, (int)c);
    BK_textarea_see(n, (int)c);
    return Val_unit;
}

CAMLprim value ocaml_bui_reveal_text(value node, value offset) {
    BKNode*      n        = Node_val(node);
    const intnat position = Long_val(offset);
    const char*  text     = BK_get_str(n, "value");
    const size_t length   = strlen(text ? text : "");
    if (!text_boundary(text, length, position)) {
        caml_invalid_argument(
            "Bui: A reveal offset must be within the document at a UTF-8 boundary.");
    }
    BK_textarea_see(n, (int)position);
    return Val_unit;
}

static struct input_watch* watch_input(struct session* s, BKNode* node, intnat id,
                                       enum input_watch_kind kind) {
    struct listener* listener = get_listener(node);
    if (listener->watch) {
        caml_failwith("Bui: A widget already listens for this event.");
    }

    struct input_watch* watch = malloc(sizeof(*watch));
    if (!watch) caml_raise_out_of_memory();
    *watch = (struct input_watch){.node     = node,
                                  .listener = listener,
                                  .id       = id,
                                  .kind     = kind,
                                  .next     = s->watches,
                                  .link     = &s->watches};
    if (watch->next) watch->next->link = &watch->next;
    s->watches      = watch;
    listener->watch = watch;
    return watch;
}

CAMLprim value ocaml_bui_watch_text_selection(value handle, value node, value id) {
    struct input_watch* watch =
        watch_input(Session_val(handle), Node_val(node), Long_val(id), WATCH_TEXT_SELECTION);
    text_selection(watch->node, &watch->anchor, &watch->caret);
    return Val_unit;
}

CAMLprim value ocaml_bui_watch_tree_expansion(value handle, value node, value id) {
    struct input_watch* watch =
        watch_input(Session_val(handle), Node_val(node), Long_val(id), WATCH_TREE_EXPANSION);
    struct tree_items* tree = watch->listener->tree;
    if (!tree) caml_failwith("Bui: An expansion listener needs mounted tree items.");
    for (int i = 0; i < tree->count; ++i) {
        struct tree_entry* entry = &tree->entries[i];
        entry->observed_expanded = BK_tree_item_get(entry->item, "expanded") != 0;
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_listen(value node, value event_kind, value id) {
    BKNode*   n    = Node_val(node);
    const int slot = Int_val(event_kind);
    if (slot < 0 || slot >= SUBSCRIPTION_COUNT) {
        caml_failwith("Bui: Invalid native event subscription.");
    }
    struct listener* l = get_listener(n);
    if (l->ids[slot] >= 0) {
        caml_failwith("Bui: A widget already listens for this event.");
    }

    l->ids[slot] = Long_val(id);
    if (slot == ON_TAB_CHANGE) {
        l->tab_page = (int)BK_get_num(n, "value");
    }
    return Val_unit;
}

static bool reserve_event(struct session* s) {
    if (s->count < s->capacity) {
        return true;
    }
    if (s->capacity > SIZE_MAX / sizeof(*s->events) / 2) {
        return false;
    }

    const size_t  capacity = s->capacity ? 2 * s->capacity : 16;
    struct event* events   = realloc(s->events, capacity * sizeof(*events));
    if (!events) {
        return false;
    }
    s->events   = events;
    s->capacity = capacity;
    return true;
}

static bool reserve_event_text(struct session* s, size_t length) {
    if (length > SIZE_MAX - s->text_used) {
        return false;
    }
    const size_t end = s->text_used + length;
    if (end > s->text_capacity) {
        size_t capacity = s->text_capacity ? s->text_capacity : 256;
        while (capacity < end && capacity <= SIZE_MAX / 2) {
            capacity *= 2;
        }
        if (capacity < end) {
            capacity = end;
        }

        char* bytes = realloc(s->event_text, capacity);
        if (!bytes) {
            return false;
        }
        s->event_text    = bytes;
        s->text_capacity = capacity;
    }
    return true;
}

static bool snapshot_text(struct session* s, struct event* event, const char* text) {
    const size_t length = strlen(text);
    if (!reserve_event_text(s, length)) {
        return false;
    }

    event->payload.text.offset = s->text_used;
    event->payload.text.length = length;
    if (length != 0) {
        memcpy(s->event_text + s->text_used, text, length);
    }
    s->text_used += length;
    return true;
}

static void push_event(struct session* s, struct event event, const char* text) {
    if (event.id < 0) {
        return;
    }
    if (!reserve_event(s) || (text && !snapshot_text(s, &event, text))) {
        s->event_oom = true;
        return;
    }

    s->events[s->count++] = event;
}

struct key_capture {
    struct session* session;
    char            keysym[32], caption[80];
    int             modifiers;
    bool            armed, unsupported;
    float           scale;
};

static bool key_name_equal(const char* left, const char* right) {
    while (*left && *right) {
        if (tolower((unsigned char)*left++) != tolower((unsigned char)*right++)) return false;
    }
    return *left == *right;
}

static bool valid_capture_name(const char* key) {
    const size_t length = strlen(key);
    if (length < 1 || length > 31) return false;
    for (size_t i = 0; i < length; ++i)
        if ((unsigned char)key[i] < 33 || (unsigned char)key[i] > 126 ||
            (key[i] == '+' && length != 1))
            return false;
    return true;
}

static void capture_caption(struct key_capture* capture) {
    if (!capture->keysym[0]) {
        strcpy(capture->caption, "None");
        return;
    }
    static const struct {
        const char* key;
        const char* text;
    } names[] = {
        {"Return",       "Enter"    },
        {"Escape",       "Escape"   },
        {"BackSpace",    "Backspace"},
        {"ISO_Left_Tab", "Tab"      },
        {"Tab",          "Tab"      },
        {"space",        "Space"    },
        {"Prior",        "Page Up"  },
        {"Next",         "Page Down"},
        {"Left",         "Left"     },
        {"Right",        "Right"    },
        {"Up",           "Up"       },
        {"Down",         "Down"     },
        {"Home",         "Home"     },
        {"End",          "End"      },
        {"Delete",       "Delete"   },
        {"Insert",       "Insert"   }
    };
    const char* text      = capture->keysym;
    char        single[2] = {0};
    if (strlen(text) == 1) {
        single[0] = (char)toupper((unsigned char)text[0]);
        text      = single;
    } else
        for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i)
            if (key_name_equal(text, names[i].key)) {
                text = names[i].text;
                break;
            }
    snprintf(capture->caption, sizeof(capture->caption), "%s%s%s%s",
             capture->modifiers & 1 ? "Ctrl+" : "", capture->modifiers & 2 ? "Shift+" : "",
             capture->modifiers & 4 ? "Alt+" : "", text);
}

static int capture_event(void* data, BKNode* node, const BKCustomEvent* event) {
    struct key_capture* capture = data;
    if (event->type == BK_CUSTOM_BLUR) {
        capture->armed       = false;
        capture->unsupported = false;
        BK_node_invalidate(node);
        return 0;
    }
    if (!BK_get_num(node, "enabled")) return 0;
    if (event->type == BK_CUSTOM_PRESS && event->button == 1) {
        capture->armed       = true;
        capture->unsupported = false;
        BK_node_invalidate(node);
        return 1;
    }
    if (event->type != BK_CUSTOM_KEY || !capture->armed || !BK_custom_has_focus(node)) return 0;
    const char* key = event->keysym ? event->keysym : "";
    if (key_name_equal(key, "Escape")) {
        capture->armed = false;
        BK_focus_node(BK_node_context(node), NULL);
        BK_node_invalidate(node);
        return 1;
    }
    static const char* modifiers[] = {"Shift_L", "Shift_R", "Control_L", "Control_R",
                                      "Alt_L",   "Alt_R",   "Caps_Lock"};
    for (size_t i = 0; i < sizeof(modifiers) / sizeof(modifiers[0]); ++i)
        if (key_name_equal(key, modifiers[i])) return 1;
    static const char* unsupported[] = {"Meta_L", "Meta_R", "Super_L",          "Super_R",
                                        "Win_L",  "Win_R",  "ISO_Level3_Shift", "ISO_Level5_Shift"};
    for (size_t i = 0; i < sizeof(unsupported) / sizeof(unsupported[0]); ++i)
        if (key_name_equal(key, unsupported[i])) {
            capture->armed = false;
            BK_focus_node(BK_node_context(node), NULL);
            BK_node_invalidate(node);
            return 1;
        }
    if (!key[0]) return 1; /* text-only input is not a physical key */
    if (!valid_capture_name(key)) {
        capture->unsupported = true;
        BK_node_invalidate(node);
        return 1;
    }
    const int mask = ((event->mods & BK_CTRL) ? 1 : 0) | ((event->mods & BK_SHIFT) ? 2 : 0) |
                     ((event->mods & BK_ALT) ? 4 : 0);
    const bool changed = !key_name_equal(key, capture->keysym) || mask != capture->modifiers;
    strcpy(capture->keysym, key);
    capture->modifiers   = mask;
    capture->armed       = false;
    capture->unsupported = false;
    capture_caption(capture);
    if (changed) {
        const struct listener* listener = BK_node_ref(node);
        if (listener)
            push_event(capture->session,
                       (struct event){.id  = listener->ids[ON_KEY_CAPTURE],
                                      .tag = EVENT_KEY_CAPTURED,
                                      .row = mask},
                       key);
    }
    BK_focus_node(BK_node_context(node), NULL);
    BK_node_invalidate(node);
    return 1;
}

static void capture_draw(void* data, BKNode* node, BuiRaster* raster, const int* rect) {
    struct key_capture* capture = data;
    BKContext*          ctx     = BK_node_context(node);
    const bool          active  = capture->armed && BK_custom_has_focus(node);
    BKWidgetDraw        draw    = {
                  .kind = BK_WIDGET_BUTTON, .corners = (int)BK_get_num(node, "corners"), .align = -1};
    for (int i = 0; i < 4; ++i)
        draw.rect[i] = (float)rect[i];
    if (ctx && BK_hover(ctx) == node) draw.state |= BK_WS_HOVER;
    if (active) draw.state |= BK_WS_SELECTED;
    if (!BK_get_num(node, "enabled")) draw.state |= BK_WS_DISABLED;
    draw.text = active ? (capture->unsupported ? "Unsupported key; try another" : "Press a key")
                       : capture->caption;
    BK_draw_widget(raster, &draw);
}

static void capture_free(void* data, BKNode* node) {
    (void)node;
    free(data);
}
static void          capture_frame(void* data, BKNode* node);
static BKCustomClass capture_class(float scale) {
    return (BKCustomClass){.event     = capture_event,
                           .draw      = capture_draw,
                           .frame     = capture_frame,
                           .free      = capture_free,
                           .natural_w = (int)(160 * scale + 0.5f),
                           .natural_h = (int)(20 * scale + 0.5f)};
}
static void capture_frame(void* data, BKNode* node) {
    struct key_capture* capture = data;
    const float         scale   = BK_scale();
    if (scale != capture->scale) {
        capture->scale          = scale;
        const BKCustomClass cls = capture_class(scale);
        BK_custom_set(node, &cls, capture);
    }
}

CAMLprim value ocaml_bui_init_key_capture(value handle, value node) {
    struct key_capture* capture = calloc(1, sizeof(*capture));
    if (!capture) caml_raise_out_of_memory();
    capture->session = Session_val(handle);
    capture->scale   = BK_scale();
    capture_caption(capture);
    const BKCustomClass cls = capture_class(capture->scale);
    if (!BK_custom_set(Node_val(node), &cls, capture)) {
        free(capture);
        caml_failwith("Bui: The C kit could not initialize key capture.");
    }
    BK_custom_set_cursor(Node_val(node), BK_CURSOR_HAND);
    return Val_unit;
}

CAMLprim value ocaml_bui_set_key_capture(value node, value keysym, value modifiers) {
    BKNode*             n       = Node_val(node);
    struct key_capture* capture = BK_custom_data(n);
    const char*         key     = String_val(keysym);
    const intnat        mask    = Long_val(modifiers);
    if (!capture || mask < 0 || mask > 7 || (key[0] && !valid_capture_name(key)))
        caml_invalid_argument("Bui: Invalid key capture value.");
    capture->armed       = false;
    capture->unsupported = false;
    BKContext* ctx       = BK_node_context(n);
    if (ctx && BK_custom_has_focus(n)) BK_focus_node(ctx, NULL);
    strcpy(capture->keysym, key);
    capture->modifiers = (int)mask;
    capture_caption(capture);
    BK_node_invalidate(n);
    return Val_unit;
}

static void sample_tree_expansion(struct session* s, const struct input_watch* watch) {
    struct tree_items* tree = watch->listener->tree;
    for (int i = 0; i < tree->count && !s->event_oom; ++i) {
        struct tree_entry* entry = &tree->entries[i];
        if (BK_tree_item_child_count(entry->item) == 0) continue;
        const bool expanded = BK_tree_item_get(entry->item, "expanded") != 0;
        if (expanded != entry->observed_expanded) {
            entry->observed_expanded = expanded;
            const struct event event = {
                .id = watch->id, .tag = EVENT_EXPANDED, .row = i, .payload.expanded = expanded};
            push_event(s, event, NULL);
        }
    }
}

/* Sample states without a complete native notification. The expansion setter
   records its own baseline. After model refresh, also remember text selections
   silently, including a selection cleared by blur. */
static void sample_input_state(struct session* s, bool notify) {
    for (struct input_watch* watch = s->watches; watch && !s->event_oom; watch = watch->next) {
        if (watch->kind == WATCH_TREE_EXPANSION) {
            if (notify) sample_tree_expansion(s, watch);
            continue;
        }
        int anchor, caret;
        text_selection(watch->node, &anchor, &caret);
        if (notify && (anchor != watch->anchor || caret != watch->caret)) {
            const struct event event = {
                .id                = watch->id,
                .tag               = EVENT_SELECTION_CHANGED,
                .payload.selection = {anchor, caret}
            };
            push_event(s, event, NULL);
        }
        watch->anchor = anchor;
        watch->caret  = caret;
    }
}

CAMLprim value ocaml_bui_sample_input_state(value handle, value notify) {
    sample_input_state(Session_val(handle), Bool_val(notify));
    return Val_unit;
}

static void push_file_results(struct session* s, BKNode* node, intnat id) {
    const int count = BK_strs_count(node, "result");
    if (count <= 0) {
        return;
    }
    if (!reserve_event(s)) {
        s->event_oom = true;
        return;
    }

    /* A path cannot contain NUL. Join the paths in the event text buffer so
       the next native choice cannot replace any part of this result. */
    const size_t start = s->text_used;
    for (int i = 0; i < count; ++i) {
        const char* path = BK_strs_get(node, "result", i);
        if (!path || !path[0]) {
            s->text_used = start;
            return;
        }
        const size_t bytes = strlen(path) + 1;
        if (!reserve_event_text(s, bytes)) {
            s->text_used = start;
            s->event_oom = true;
            return;
        }
        memcpy(s->event_text + s->text_used, path, bytes);
        s->text_used += bytes;
    }

    struct event event        = {.id = id, .tag = EVENT_TEXT};
    event.payload.text.offset = start;
    event.payload.text.length = s->text_used - start - 1; /* omit the last NUL */
    s->events[s->count++]     = event;
}

static void push_ramp_snapshot(struct session* s, BKNode* node, intnat id) {
    const int count  = BK_ramp_count(node);
    const int active = BK_ramp_active(node);
    if (count < 1 || count > MAX_RAMP_STOPS || active < 0 || active >= count) {
        return;
    }

    const size_t length = (size_t)count * RAMP_FIELDS * sizeof(float);
    if (!reserve_event(s) || !reserve_event_text(s, length)) {
        s->event_oom = true;
        return;
    }

    /* Reuse the event byte buffer. memcpy does not require aligned offsets. */
    struct event event        = {.id = id, .tag = EVENT_RAMP_CHANGED, .row = active};
    event.payload.text.offset = s->text_used;
    event.payload.text.length = length;
    for (int i = 0; i < count; ++i) {
        float stop[RAMP_FIELDS];
        BK_ramp_get(node, i, &stop[0], &stop[1]);
        memcpy(s->event_text + s->text_used, stop, sizeof(stop));
        s->text_used += sizeof(stop);
    }
    s->events[s->count++] = event;
}

static void push_curve_snapshot(struct session* s, BKNode* node, intnat id) {
    const int channel = (int)BK_get_num(node, "channel");
    if (channel < 0 || channel > 3) {
        return;
    }
    const int count = BK_curve_count(node, channel);
    if (count < 2 || count > MAX_CURVE_POINTS) {
        return;
    }
    const size_t length = (size_t)count * 2 * sizeof(float);
    if (!reserve_event(s) || !reserve_event_text(s, length)) {
        s->event_oom = true;
        return;
    }
    struct event event        = {.id = id, .tag = EVENT_CURVE_CHANGED, .row = channel};
    event.payload.text.offset = s->text_used;
    event.payload.text.length = length;
    for (int i = 0; i < count; ++i) {
        float point[2];
        BK_curve_get(node, channel, i, point);
        memcpy(s->event_text + s->text_used, point, sizeof(point));
        s->text_used += sizeof(point);
    }
    s->events[s->count++] = event;
}

static intnat registered_call_id(const intnat* ids, size_t count, const void* ref) {
    if (!ref || !count) {
        return -1;
    }

    const uintptr_t address = (uintptr_t)ref, base = (uintptr_t)ids;
    if (address < base) {
        return -1;
    }
    const uintptr_t offset = address - base;
    if (offset % sizeof(*ids) != 0 || offset / sizeof(*ids) >= count) {
        return -1;
    }
    return ids[offset / sizeof(*ids)];
}

static const struct tree_entry* live_tree_entry(const struct listener* listener, const void* ref) {
    const struct tree_entry* entry = ref;
    if (!entry || !listener->tree || entry->index < 0 || entry->index >= listener->tree->count ||
        listener->tree->entries[entry->index].item != entry->item)
        return NULL;
    return entry;
}

/* Runs inside the C kit. It must not touch the OCaml runtime. */
static void emit(void* data, BKNode* node, int kind, void* ref, double a, double b) {
    struct session* s = data;
    if (s->event_oom) {
        return;
    }

    if (kind == BK_EV_CALL) {
        /* Match a shortcut or a menu owned by this node, not other kit calls. */
        intnat id = -1;
        if (!node) {
            id = registered_call_id(s->shortcut_ids, s->shortcut_count, ref);
        } else {
            const struct listener* owner = BK_node_ref(node);
            if (owner && owner->menu) {
                id = registered_call_id(owner->menu->ids, owner->menu->count, ref);
            }
        }
        push_event(s, (struct event){.tag = EVENT_CLICKED, .id = id}, NULL);
        return;
    }

    if (!node || (kind != BK_EV_CLICK && kind != BK_EV_CHANGE && kind != BK_EV_SUBMIT &&
                  kind != BK_EV_RENAME && kind != BK_EV_ACTIVATE && kind != BK_EV_TOGGLE &&
                  kind != BK_EV_SCROLL)) {
        return;
    }
    struct listener* l = BK_node_ref(node);
    if (!l) {
        return;
    }

    struct event event = {0};
    const char*  text  = NULL;
    if (kind == BK_EV_CLICK) {
        event.tag = EVENT_CLICKED;
        event.id  = l->ids[ON_CLICK];
    } else if (kind == BK_EV_ACTIVATE) {
        if (l->ids[ON_GRID_ACTIVATE] < 0 || !(a >= 0 && a < BK_strs_count(node, "items")) ||
            a != (int)a) {
            return; /* Enter can arrive with no selected tile. */
        }
        event.tag            = EVENT_NUMBER;
        event.id             = l->ids[ON_GRID_ACTIVATE];
        event.payload.number = a;
    } else if (kind == BK_EV_SCROLL) {
        /* The kit uses 0 for moveto, 1 for units, and 2 for pages. */
        if (a != 0 && a != 1 && a != 2) {
            return;
        }
        event.tag            = EVENT_SCROLL_REQUESTED;
        event.id             = l->ids[ON_SCROLL_REQUEST];
        event.row            = (int)a;
        event.payload.number = b;
    } else if (kind == BK_EV_SUBMIT) {
        const bool   multiple = l->ids[ON_FILE_RESULTS] >= 0;
        const intnat file_id  = l->ids[multiple ? ON_FILE_RESULTS : ON_FILE_RESULT];
        if (file_id >= 0) {
            event.id = file_id;
            /* The browser reports -1 for cancellation and 1 for a choice. */
            if (a == -1) {
                event.tag = EVENT_CLICKED; /* no path payload */
            } else if (a == 1) {
                if (multiple) {
                    push_file_results(s, node, file_id);
                    return;
                }
                event.tag = EVENT_TEXT;
                text      = BK_get_str(node, "path");
                if (!text || !text[0]) {
                    return;
                }
            } else {
                return;
            }
        } else {
            event.tag = EVENT_TEXT;
            event.id  = l->ids[ON_TEXT_SUBMIT];
            text =
                BK_get_str(node, "edit"); /* Return emits before BUI closes the editing buffer. */
        }
    } else if (kind == BK_EV_TOGGLE) {
        /* Both kinds retain the registered item identity, not a visible row. */
        if (!l->tree || !ref) {
            return;
        }
        const struct tree_entry* entry = live_tree_entry(l, ref);
        if (!entry) return;
        event.row = entry->index;
        if (a == -1 && l->ids[ON_TREE_EXPANSION] >= 0) {
            event.tag              = EVENT_EXPANDED;
            event.id               = l->ids[ON_TREE_EXPANSION];
            event.payload.expanded = b != 0;
        } else if (a >= 0 && a < 4 && a == (int)a && l->ids[ON_TREE_TOGGLE] >= 0) {
            event.tag                   = EVENT_TREE_TOGGLED;
            event.id                    = l->ids[ON_TREE_TOGGLE];
            event.payload.toggle.column = (int)a;
            event.payload.toggle.state  = b != 0;
        } else {
            return;
        }
    } else if (kind == BK_EV_RENAME) {
        const int count = l->tree ? l->tree->count : BK_strs_count(node, "items");
        if (l->ids[ON_ROW_RENAME] < 0 || !(a >= 0 && a < count)) {
            return;
        }
        const int row = (int)a;
        if (a != row) {
            return;
        }

        event.tag = EVENT_RENAME;
        event.id  = l->ids[ON_ROW_RENAME];
        if (l->tree) {
            BKTreeItem*              item = BK_tree_row(node, row);
            const struct tree_entry* entry =
                live_tree_entry(l, item ? BK_tree_item_ref(item) : NULL);
            if (!entry) {
                return;
            }
            event.row = entry->index;
            text      = BK_tree_item_label(item);
        } else {
            event.row = row;
            text      = BK_strs_get(node, "items", row);
        }
    } else if (l->ids[ON_CURVE_CHANGE] >= 0) {
        push_curve_snapshot(s, node, l->ids[ON_CURVE_CHANGE]);
        return;
    } else if (l->ids[ON_RAMP_CHANGE] >= 0) {
        push_ramp_snapshot(s, node, l->ids[ON_RAMP_CHANGE]);
        return;
    } else if (l->ids[ON_RADIO_PICK] >= 0) {
        if (a == 0) {
            /* Native undo can clear a single radio, but a group needs a selection. */
            BK_set_num(node, "value", 1);
            return;
        }
        BKNode* group = BK_node_parent(node);
        if (a != 1 || !group) {
            return;
        }
        /* Keep the native choices exclusive before another click can reach them. */
        const int count = BK_node_child_count(group);
        for (int i = 0; i < count; ++i) {
            BKNode* sibling = BK_node_child(group, i);
            if (sibling != node) {
                BK_set_num(sibling, "value", 0);
            }
        }
        event.tag = EVENT_CLICKED;
        event.id  = l->ids[ON_RADIO_PICK];
    } else if (l->ids[ON_TREE_SELECT] >= 0) {
        BKTreeItem*              item  = BK_tree_selected(node);
        const struct tree_entry* entry = live_tree_entry(l, item ? BK_tree_item_ref(item) : NULL);
        if (!entry) {
            return;
        }
        event.tag = EVENT_INDEX;
        event.id  = l->ids[ON_TREE_SELECT];
        event.row = entry->index;
    } else if (l->ids[ON_TAB_CHANGE] >= 0) {
        event.tag            = EVENT_NUMBER;
        event.id             = l->ids[ON_TAB_CHANGE];
        event.payload.number = a;

        const int previous = l->tab_page;
        const int current  = (int)BK_get_num(node, "value");
        l->tab_page        = current;
        if (previous != current) {
            hide_tab_page(node, previous);
        }
    } else if (l->ids[ON_TEXT_CHANGE] >= 0) {
        event.tag = EVENT_TEXT;
        event.id  = l->ids[ON_TEXT_CHANGE];
        text      = BK_get_str(node, "value");
    } else if (l->ids[ON_COLOR_CHANGE] >= 0) {
        event.tag = EVENT_COLOR;
        event.id  = l->ids[ON_COLOR_CHANGE];
        if (!BK_get_color(node, "value", event.payload.rgba)) {
            return;
        }
    } else {
        event.tag            = EVENT_NUMBER;
        event.id             = l->ids[ON_NUMBER];
        event.payload.number = a;
    }

    push_event(s, event, text);
}

CAMLprim value ocaml_bui_next_event(value handle) {
    struct session* s = Session_val(handle);
    if (s->event_oom) {
        caml_raise_out_of_memory();
    }
    if (s->timer_error) caml_failwith("Bui: The native window could not schedule a timer.");
    if (!s->count) {
        return Val_int(0);
    }
    const struct event event = s->events[s->read];

    CAMLparam0();
    CAMLlocal2(payload, block);

    if (event.tag == EVENT_CLICKED) {
        block = caml_alloc_small(1, EVENT_CLICKED);
    } else if (event.tag == EVENT_INDEX) {
        block           = caml_alloc_small(2, EVENT_INDEX);
        Field(block, 1) = Val_int(event.row);
    } else if (event.tag == EVENT_SELECTION_CHANGED) {
        block           = caml_alloc_small(3, EVENT_SELECTION_CHANGED);
        Field(block, 1) = Val_int(event.payload.selection.anchor);
        Field(block, 2) = Val_int(event.payload.selection.caret);
    } else if (event.tag == EVENT_KEY_CAPTURED) {
        payload         = caml_alloc_initialized_string(event.payload.text.length,
                                                        s->event_text + event.payload.text.offset);
        block           = caml_alloc_small(3, EVENT_KEY_CAPTURED);
        Field(block, 1) = payload;
        Field(block, 2) = Val_int(event.row);
    } else if (event.tag == EVENT_TREE_TOGGLED) {
        block           = caml_alloc_small(4, EVENT_TREE_TOGGLED);
        Field(block, 1) = Val_int(event.row);
        Field(block, 2) = Val_int(event.payload.toggle.column);
        Field(block, 3) = Val_bool(event.payload.toggle.state);
    } else if (event.tag == EVENT_EXPANDED) {
        block           = caml_alloc_small(3, EVENT_EXPANDED);
        Field(block, 1) = Val_int(event.row);
        Field(block, 2) = Val_bool(event.payload.expanded);
    } else if (event.tag == EVENT_RESIZED) {
        block           = caml_alloc_small(3, EVENT_RESIZED);
        Field(block, 1) = Val_int(event.payload.size.width);
        Field(block, 2) = Val_int(event.payload.size.height);
    } else if (event.tag == EVENT_FOCUSED) {
        block           = caml_alloc_small(2, EVENT_FOCUSED);
        Field(block, 1) = Val_bool(event.payload.focused);
    } else {
        if (event.tag == EVENT_TEXT || event.tag == EVENT_RENAME) {
            const size_t length = event.payload.text.length;
            const char*  text   = length ? s->event_text + event.payload.text.offset : "";
            payload             = caml_alloc_initialized_string(length, text);
        } else if (event.tag == EVENT_COLOR) {
            /* Float.Array.t is flat even in OCaml builds with boxed float arrays. */
            payload = caml_alloc_small(4 * Double_wosize, Double_array_tag);
            for (int i = 0; i < 4; ++i) {
                Store_double_flat_field(payload, i, event.payload.rgba[i]);
            }
        } else if (event.tag == EVENT_RAMP_CHANGED || event.tag == EVENT_CURVE_CHANGED) {
            const size_t count = event.payload.text.length / sizeof(float);
            const char*  data  = s->event_text + event.payload.text.offset;
            payload            = caml_alloc_float_array(count);
            for (size_t i = 0; i < count; ++i) {
                float component;
                memcpy(&component, data + i * sizeof(component), sizeof(component));
                Store_double_flat_field(payload, i, (double)component);
            }
        } else {
            payload = caml_copy_double(event.payload.number);
        }

        if (event.tag == EVENT_RENAME || event.tag == EVENT_SCROLL_REQUESTED ||
            event.tag == EVENT_RAMP_CHANGED || event.tag == EVENT_CURVE_CHANGED) {
            block           = caml_alloc_small(3, event.tag);
            Field(block, 1) = Val_int(event.row);
            Field(block, 2) = payload;
        } else {
            block           = caml_alloc_small(2, event.tag);
            Field(block, 1) = payload;
        }
    }

    Field(block, 0) = Val_long(event.id);
    if (++s->read == s->count) {
        s->read = s->count = s->text_used = 0;
    }
    CAMLreturn(block);
}

CAMLprim value ocaml_bui_context(value handle) {
    struct session* s = Session_val(handle);
    s->context        = BK_context_new(s->root);
    if (!s->context) {
        caml_failwith("Bui: The C kit could not create a context.");
    }

    const BKHost host = {.data = s, .emit = emit};
    BK_context_set_host(s->context, &host);
    return Val_unit;
}

CAMLprim value ocaml_bui_bind_shortcuts(value handle, value bindings) {
    struct session* s     = Session_val(handle);
    const mlsize_t  count = Wosize_val(bindings);
    /* The pinned kit silently ignores BK_bind calls beyond BK_MAX_KEYS. */
    if (count > 64) {
        caml_invalid_argument("Bui: A session supports at most 64 shortcuts.");
    }
    if (!s->context || s->shortcut_ids) {
        caml_failwith("Bui: Shortcuts need a new context.");
    }
    if (count == 0) {
        return Val_unit;
    }

    s->shortcut_ids = malloc(count * sizeof(*s->shortcut_ids));
    if (!s->shortcut_ids) {
        caml_raise_out_of_memory();
    }

    for (mlsize_t i = 0; i < count; ++i) {
        const value binding = Field(bindings, i);
        s->shortcut_ids[i]  = Long_val(Field(binding, 1));
        BK_bind(s->context, String_val(Field(binding, 0)), &s->shortcut_ids[i]);
    }
    s->shortcut_count = count;
    return Val_unit;
}

CAMLprim value ocaml_bui_watch_window_size(value handle, value id) {
    Session_val(handle)->resize_id = Long_val(id);
    return Val_unit;
}

CAMLprim value ocaml_bui_watch_window_close(value handle, value id) {
    Session_val(handle)->close_id = Long_val(id);
    return Val_unit;
}

CAMLprim value ocaml_bui_watch_window_focus(value handle, value id) {
    Session_val(handle)->focus_id = Long_val(id);
    return Val_unit;
}

static void start_app_timer(struct session* s, struct app_timer* timer) {
    timer->native_id = BK_window_timer(s->window, timer->delay);
    if (timer->native_id < 0) s->timer_error = true;
}

CAMLprim value ocaml_bui_bind_timers(value handle, value descriptions) {
    struct session* s     = Session_val(handle);
    const mlsize_t  count = Wosize_val(descriptions);
    if (s->window || s->timers || count < 1 || count > 16)
        caml_invalid_argument("Bui: Invalid application timer configuration.");
    for (mlsize_t i = 0; i < count; ++i) {
        const intnat delay = Long_val(Field(Field(descriptions, i), 0));
        if (delay < 1 || delay > INT_MAX) caml_invalid_argument("Bui: Invalid timer delay.");
    }
    s->timers = calloc(count, sizeof(*s->timers));
    if (!s->timers) caml_raise_out_of_memory();
    s->timer_count = count;
    for (mlsize_t i = 0; i < count; ++i) {
        const value d = Field(descriptions, i);
        s->timers[i]  = (struct app_timer){.delay     = Int_val(Field(d, 0)),
                                           .native_id = -1,
                                           .id        = Long_val(Field(d, 2)),
                                           .repeat    = Bool_val(Field(d, 1))};
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_timer_enabled(value handle, value index, value enabled) {
    struct session* s = Session_val(handle);
    const intnat    i = Long_val(index);
    if (i < 0 || (size_t)i >= s->timer_count) caml_invalid_argument("Bui: Invalid timer index.");
    struct app_timer* timer  = &s->timers[i];
    const bool        active = Bool_val(enabled);
    if (active == timer->enabled) return Val_unit;
    timer->enabled = active;
    if (s->window) {
        if (timer->native_id >= 0) BK_window_cancel_timer(s->window, timer->native_id);
        timer->native_id = -1;
        if (active) start_app_timer(s, timer);
    }
    if (s->timer_error) caml_failwith("Bui: The native window could not schedule a timer.");
    return Val_unit;
}

/* Runs within BUI's timer loop. Queue an index only; never call OCaml here. */
static void emit_app_timer(void* data, BKWindow* window, int native_id) {
    (void)window;
    struct session* s = data;
    for (size_t i = 0; i < s->timer_count; ++i) {
        struct app_timer* timer = &s->timers[i];
        if (timer->native_id != native_id || !timer->enabled) continue;
        timer->native_id = -1;
        if (timer->repeat) start_app_timer(s, timer);
        if (!s->event_oom)
            push_event(s, (struct event){.id = timer->id, .tag = EVENT_CLICKED}, NULL);
        break;
    }
}

static void emit_window_focus(void* data, BKWindow* window, int active) {
    (void)window;
    struct session* s       = data;
    const int       focused = active != 0;
    if (!focused) {
        BKNode* node = BK_focus(s->context);
        if (node && strcmp(BK_node_type(node), "custom") == 0) {
            const struct listener* listener = BK_node_ref(node);
            if (listener && listener->ids[ON_KEY_CAPTURE] >= 0) {
                struct key_capture* capture = BK_custom_data(node);
                capture->armed              = false;
                capture->unsupported        = false;
                BK_focus_node(s->context, NULL);
                BK_node_invalidate(node);
            }
        }
    }
    if (s->last_focus == focused || s->event_oom) {
        return;
    }

    s->last_focus         = focused;
    struct event event    = {.id = s->focus_id, .tag = EVENT_FOCUSED};
    event.payload.focused = focused != 0;
    push_event(s, event, NULL);
}

static int emit_close_request(void* data, BKWindow* window) {
    (void)window;
    struct session* s = data;
    if (!s->event_oom) {
        push_event(s, (struct event){.id = s->close_id, .tag = EVENT_CLICKED}, NULL);
    }
    return 0; /* OCaml decides after the native loop returns. */
}

/* Sample the host's window size, not the root widget's layout height. */
static void report_window_size(struct session* s) {
    if (s->resize_id < 0 || s->event_oom) {
        return;
    }

    int w, h;
    BK_window_get_size(s->window, &w, &h);
    if (w <= 0 || h <= 0 || (w == s->last_width && h == s->last_height)) {
        return;
    }

    s->last_width             = w;
    s->last_height            = h;
    struct event event        = {.id = s->resize_id, .tag = EVENT_RESIZED};
    event.payload.size.width  = w;
    event.payload.size.height = h;
    push_event(s, event, NULL);
}

CAMLprim value ocaml_bui_open_window(value handle, value title, value width, value height,
                                     value gpu) {
    struct session* s = Session_val(handle);
    if (!BK_window_supported()) {
        caml_failwith("Bui: No native display is available. Use Bui.Offscreen for rendering "
                      "without a display.");
    }

    s->window = BK_window_new(s->context, String_val(title), Int_val(width), Int_val(height));
    if (!s->window) {
        caml_failwith("Bui: The C kit could not open a window.");
    }

    if (Is_block(gpu)) {
        BK_window_set_gpu(s->window, Bool_val(Field(gpu, 0)));
    }
    {
        const BKWindowCallbacks callbacks = {
            .data     = s,
            .on_timer = s->timer_count ? emit_app_timer : NULL,
            .on_close = s->close_id >= 0 ? emit_close_request : NULL,
            .on_focus = emit_window_focus,
        };
        BK_window_set_callbacks(s->window, &callbacks);
    }

    BK_window_show(s->window);
    for (size_t i = 0; i < s->timer_count; ++i)
        if (s->timers[i].enabled) start_app_timer(s, &s->timers[i]);
    if (s->timer_error) caml_failwith("Bui: The native window could not schedule a timer.");
    report_window_size(s);
    return Val_unit;
}

CAMLprim value ocaml_bui_window_open(value handle) {
    return Val_bool(BK_window_is_open(Session_val(handle)->window));
}

struct clipboard_buffer {
    char* text;
};

#define Clipboard_buffer_val(v) (*(struct clipboard_buffer**)Data_custom_val(v))

static void free_clipboard_buffer(value guard) {
    struct clipboard_buffer* buffer = Clipboard_buffer_val(guard);
    if (buffer) {
        free(buffer->text);
        free(buffer);
        Clipboard_buffer_val(guard) = NULL;
    }
}

static struct custom_operations clipboard_ops = {.identifier = "ocaml_bui.clipboard_buffer",
                                                 .finalize   = free_clipboard_buffer};

CAMLprim value ocaml_bui_clipboard_get(value handle) {
    CAMLparam1(handle);
    CAMLlocal3(guard, text, result);
    BKContext* ctx = Session_val(handle)->context;
    guard          = caml_alloc_custom(&clipboard_ops, sizeof(struct clipboard_buffer*), 0, 1);
    struct clipboard_buffer* buffer = calloc(1, sizeof(*buffer));
    Clipboard_buffer_val(guard)     = buffer;
    if (!buffer) caml_raise_out_of_memory();

    /* The host may wait for another application. The guard owns only malloc
       memory, including if reacquiring the runtime or copying text raises. */
    caml_enter_blocking_section();
    buffer->text = BK_clipboard_get(ctx);
    caml_leave_blocking_section();
    if (!buffer->text) {
        free_clipboard_buffer(guard);
        CAMLreturn(Val_int(0));
    }
    text = caml_copy_string(buffer->text);
    free_clipboard_buffer(guard);
    result           = caml_alloc_small(1, 0);
    Field(result, 0) = text;
    CAMLreturn(result);
}

CAMLprim value ocaml_bui_clipboard_set(value handle, value text) {
    BK_clipboard_set(Session_val(handle)->context, String_val(text));
    return Val_unit;
}

CAMLprim value ocaml_bui_inbox_enable(value unit) {
    (void)unit;
    if (!BK_window_wake_init(NULL)) {
        caml_failwith("Bui: The window host could not initialize wakeups.");
    }
    return Val_unit;
}

/* The OCaml inbox mutex keeps the session alive for these two calls. A
   producer never reads the context or runs BUI input or drawing code. */
CAMLprim value ocaml_bui_inbox_wake(value handle) {
    atomic_store_explicit(&Session_val(handle)->posted, true, memory_order_release);
    BK_window_wake();
    return Val_unit;
}

CAMLprim value ocaml_bui_inbox_clear(value handle) {
    atomic_store_explicit(&Session_val(handle)->posted, false, memory_order_release);
    return Val_unit;
}

/* BUI's stop predicate is process-wide and takes no user data. Only the UI
   thread can run the loop or read this pointer. */
static struct session* waiting;

static int pending(void) {
    report_window_size(waiting);
    sample_input_state(waiting, true);
    return waiting->count != 0 || waiting->event_oom || waiting->timer_error ||
           atomic_load_explicit(&waiting->posted, memory_order_acquire);
}

CAMLprim value ocaml_bui_wait(value handle) {
    struct session* s = Session_val(handle);
    if (atomic_load_explicit(&s->posted, memory_order_acquire)) {
        /* Take a native turn even if a producer always keeps the inbox full. */
        caml_enter_blocking_section();
        BK_window_pump();
        report_window_size(s);
        sample_input_state(s, true);
        caml_leave_blocking_section();
    } else if (!s->count && !s->event_oom) {
        caml_enter_blocking_section();
        waiting = s;
        BK_window_set_stop_check(pending);
        BK_window_run();
        BK_window_set_stop_check(NULL);
        waiting = NULL;
        caml_leave_blocking_section();
    }
    return Val_unit;
}

static BuiRaster* create_raster(int width, int height) {
    BuiRaster* raster = BUI_raster_create(width, height);
    if (raster && !BUI_raster_pixels(raster)) {
        BUI_raster_free(raster);
        return NULL;
    }
    return raster;
}

CAMLprim value ocaml_bui_open_raster(value handle, value width, value height) {
    struct session* s = Session_val(handle);
    s->previous_scale = BK_scale();
    s->raster         = create_raster(Int_val(width), Int_val(height));
    if (!s->raster) {
        caml_raise_out_of_memory();
    }

    BK_set_scale(1.0f);
    return Val_unit;
}

CAMLprim value ocaml_bui_resize_raster(value handle, value width, value height) {
    struct session* s = Session_val(handle);
    const int       w = Int_val(width), h = Int_val(height);
    BuiRaster*      old = s->raster;
    if (w == BUI_raster_width(old) && h == BUI_raster_height(old)) {
        return Val_unit;
    }

    caml_enter_blocking_section();
    /* Allocate before changing the context. BUI's in-place resize drops
       its old pixels before it tries to allocate new ones. */
    BuiRaster* raster = create_raster(w, h);
    if (raster) {
        BK_render(s->context, raster, w, h, 1);
        s->raster = raster;
        /* The context uses the last drawn raster for eyedropper input. */
        BUI_raster_free(old);
    }
    caml_leave_blocking_section();

    if (!raster) {
        caml_raise_out_of_memory();
    }
    return Val_unit;
}

CAMLprim value ocaml_bui_raster_contains(value handle, value x, value y) {
    BuiRaster*   raster = Session_val(handle)->raster;
    const intnat px = Long_val(x), py = Long_val(y);
    return Val_bool(px >= 0 && px < BUI_raster_width(raster) && py >= 0 &&
                    py < BUI_raster_height(raster));
}

static int render(struct session* s) {
    return BK_render(s->context, s->raster, BUI_raster_width(s->raster),
                     BUI_raster_height(s->raster), 0);
}

CAMLprim value ocaml_bui_render(value handle) {
    struct session* s = Session_val(handle);
    caml_enter_blocking_section();
    int regions = render(s);
    caml_leave_blocking_section();
    return Val_int(regions);
}

CAMLprim value ocaml_bui_rgb(value handle) {
    BuiRaster*      raster = Session_val(handle)->raster;
    size_t          count  = (size_t)BUI_raster_width(raster) * (size_t)BUI_raster_height(raster);
    const uint32_t* pixels = BUI_raster_pixels(raster);

    value          bytes = caml_alloc_string(3 * count);
    unsigned char* out   = Bytes_val(bytes);
    for (size_t i = 0; i < count; ++i) {
        const uint32_t pixel = pixels[i];
        *out++               = (unsigned char)(pixel >> 16);
        *out++               = (unsigned char)(pixel >> 8);
        *out++               = (unsigned char)pixel;
    }
    return bytes;
}

CAMLprim value ocaml_bui_gesture(value handle, value x0, value y0, value x1, value y1) {
    struct session* s = Session_val(handle);
    /* Layout and the last frame must exist before simulating a pointer. */
    (void)render(s);

    BK_press(s->context, Int_val(x0), Int_val(y0), BK_BUTTON1);
    if (x0 != x1 || y0 != y1) {
        BK_motion(s->context, Int_val(x1), Int_val(y1), BK_BUTTON1);
    }
    BK_release(s->context, Int_val(x1), Int_val(y1), 0);
    return Val_unit;
}

CAMLprim value ocaml_bui_move_pointer(value handle, value x, value y) {
    struct session* s = Session_val(handle);
    (void)render(s);

    BK_motion(s->context, Int_val(x), Int_val(y), 0);
    return Val_unit;
}

CAMLprim value ocaml_bui_context_menu(value handle, value x, value y) {
    struct session* s = Session_val(handle);
    (void)render(s);

    const int px = Int_val(x), py = Int_val(y);
    BK_context_menu(s->context, px, py, 0);
    BK_button(s->context, px, py, 3, 1, 0);
    return Val_unit;
}

CAMLprim value ocaml_bui_wheel(value handle, value x, value y, value delta, value ctrl) {
    struct session* s = Session_val(handle);
    (void)render(s);

    BK_wheel(s->context, Int_val(x), Int_val(y), Int_val(delta), Bool_val(ctrl) ? BK_CTRL : 0);
    return Val_unit;
}

CAMLprim value ocaml_bui_scroll_px(value handle, value x, value y, value dy, value ctrl) {
    struct session* s = Session_val(handle);
    (void)render(s);

    BK_scroll_px(s->context, Int_val(x), Int_val(y), 0.0f, (float)Double_val(dy),
                 Bool_val(ctrl) ? BK_CTRL : 0);
    return Val_unit;
}

CAMLprim value ocaml_bui_key(value handle, value text, value keysym, value modifiers) {
    BKContext*  ctx  = Session_val(handle)->context;
    const char* key  = String_val(keysym);
    const int   mask = Int_val(modifiers); /* Shortcut.make: Ctrl, Shift, Alt */
    const int   mods =
        ((mask & 1) ? BK_CTRL : 0) | ((mask & 2) ? BK_SHIFT : 0) | ((mask & 4) ? BK_ALT : 0);

    BK_key(ctx, String_val(text), key, mods);
    if (key[0]) {
        BK_key_release(ctx, key, mods);
    }
    return Val_unit;
}

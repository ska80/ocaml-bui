/* Private OCaml stubs for the BUI 0.6.0 C kit. */
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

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

struct listener {
  BKNode *node;
  int kind;
  intnat id;
  struct listener *next;
};

struct event {
  intnat id;
  double number;
};

struct session {
  BKNode *root;
  BKContext *context;
  BKWindow *window;
  BuiRaster *raster;
  float previous_scale;
  struct listener *listeners;
  struct event *events;
  size_t capacity, count, read;
  bool event_oom;
};

/* No finalizers: only the UI thread frees BUI objects at the end of a session. */
static struct custom_operations session_ops = {.identifier = "ocaml_bui.session"};
static struct custom_operations node_ops = {.identifier = "ocaml_bui.node"};
#define Session_val(v) (*(struct session **)Data_custom_val(v))
#define Node_val(v) (*(BKNode **)Data_custom_val(v))

static void require_version(void)
{
  if (BK_version() != BUI_KIT_VERSION) {
    caml_failwith("Bui: Load libbui_kit from BUI v0.6.0.");
  }
}

CAMLprim value ocaml_bui_version(value unit)
{
  (void)unit;
  require_version();
  return caml_copy_string(BK_version_string());
}

CAMLprim value ocaml_bui_create(value unit)
{
  (void)unit;
  require_version();
  value handle = caml_alloc_custom(&session_ops, sizeof(struct session *), 0, 1);
  Session_val(handle) = calloc(1, sizeof(struct session));
  if (!Session_val(handle)) {
    caml_raise_out_of_memory();
  }
  return handle;
}

CAMLprim value ocaml_bui_destroy(value handle)
{
  struct session *s = Session_val(handle);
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
  /* A non-null node ref means the host owns the node. Clear the listener
     refs so BK_node_free will free every descendant of the root. */
  while (s->listeners) {
    struct listener *l = s->listeners;
    s->listeners = l->next;
    BK_node_set_ref(l->node, NULL);
    free(l);
  }
  BK_node_free(s->root);
  free(s->events);
  free(s);
  Session_val(handle) = NULL;
  return Val_unit;
}

CAMLprim value ocaml_bui_node(value handle, value parent, value kind)
{
  CAMLparam3(handle, parent, kind);
  CAMLlocal1(node_handle);
  struct session *s = Session_val(handle);
  if (!Is_block(parent) && s->root) {
    caml_failwith("Bui: The view already has a root.");
  }
  node_handle = caml_alloc_custom(&node_ops, sizeof(BKNode *), 0, 1);
  BKNode *node = BK_node_new(String_val(kind));
  if (!node) {
    caml_failwith("Bui: The C kit could not create a widget.");
  }
  if (Is_block(parent)) {
    if (!BK_node_add(Node_val(Field(parent, 0)), node, -1)) {
      BK_node_free(node);
      caml_failwith("Bui: The C kit refused a child widget.");
    }
  }
  else {
    s->root = node;
  }
  Node_val(node_handle) = node;
  CAMLreturn(node_handle);
}

CAMLprim value ocaml_bui_set_number(value node, value key, value number)
{
  if (!BK_set_num(Node_val(node), String_val(key), Double_val(number))) {
    caml_failwith("Bui: The C kit refused a numeric property.");
  }
  return Val_unit;
}

CAMLprim value ocaml_bui_set_text(value node, value key, value text)
{
  if (!BK_set_str(Node_val(node), String_val(key), String_val(text))) {
    caml_failwith("Bui: The C kit refused a text property.");
  }
  return Val_unit;
}

CAMLprim value ocaml_bui_listen(value handle, value node, value event_kind, value id)
{
  struct session *s = Session_val(handle);
  struct listener *l = malloc(sizeof(*l));
  if (!l) {
    caml_raise_out_of_memory();
  }
  /* Native.event_kind has two constant constructors: Click, then Change. */
  *l = (struct listener){Node_val(node), Int_val(event_kind) == 0 ? BK_EV_CLICK : BK_EV_CHANGE,
                         Long_val(id), s->listeners};
  s->listeners = l;
  BK_node_set_ref(l->node, l);
  return Val_unit;
}

/* Runs inside the C kit. It must not touch the OCaml runtime. */
static void emit(void *data, BKNode *node, int kind, void *ref, double a, double b)
{
  (void)ref;
  (void)b;
  struct session *s = data;
  if (!node || (kind != BK_EV_CLICK && kind != BK_EV_CHANGE) || s->event_oom) {
    return;
  }
  const struct listener *l = BK_node_ref(node);
  if (!l || l->kind != kind) {
    return;
  }
  if (s->count == s->capacity) {
    if (s->capacity > SIZE_MAX / sizeof(*s->events) / 2) {
      s->event_oom = true;
      return;
    }
    const size_t capacity = s->capacity ? 2 * s->capacity : 16;
    struct event *events = realloc(s->events, capacity * sizeof(*events));
    if (!events) {
      s->event_oom = true;
      return;
    }
    s->events = events;
    s->capacity = capacity;
  }
  s->events[s->count++] = (struct event){l->id, a};
}

CAMLprim value ocaml_bui_next_event(value handle)
{
  struct session *s = Session_val(handle);
  if (s->event_oom) {
    caml_raise_out_of_memory();
  }
  if (!s->count) {
    return Val_int(0);
  }
  const struct event event = s->events[s->read++];
  if (s->read == s->count) {
    s->read = s->count = 0;
  }

  CAMLparam0();
  CAMLlocal3(number, pair, some);
  number = caml_copy_double(event.number);
  pair = caml_alloc_small(2, 0);
  Field(pair, 0) = Val_long(event.id);
  Field(pair, 1) = number;
  some = caml_alloc_small(1, 0);
  Field(some, 0) = pair;
  CAMLreturn(some);
}

CAMLprim value ocaml_bui_context(value handle)
{
  struct session *s = Session_val(handle);
  s->context = BK_context_new(s->root);
  if (!s->context) {
    caml_failwith("Bui: The C kit could not create a context.");
  }
  const BKHost host = {.data = s, .emit = emit};
  BK_context_set_host(s->context, &host);
  return Val_unit;
}

CAMLprim value ocaml_bui_open_window(value handle, value title, value width, value height, value gpu)
{
  struct session *s = Session_val(handle);
  if (!BK_window_supported()) {
    caml_failwith("Bui: No native display is available. Use Bui.Offscreen for rendering without a display.");
  }
  s->window = BK_window_new(s->context, String_val(title), Int_val(width), Int_val(height));
  if (!s->window) {
    caml_failwith("Bui: The C kit could not open a window.");
  }
  if (Is_block(gpu)) {
    BK_window_set_gpu(s->window, Bool_val(Field(gpu, 0)));
  }
  BK_window_show(s->window);
  return Val_unit;
}

CAMLprim value ocaml_bui_window_open(value handle)
{
  return Val_bool(BK_window_is_open(Session_val(handle)->window));
}

/* BUI's stop predicate is process-wide and takes no user data. Only the UI
   thread can run the loop or read this pointer. */
static struct session *waiting;

static int pending(void)
{
  return waiting->count != 0 || waiting->event_oom;
}

CAMLprim value ocaml_bui_wait(value handle)
{
  struct session *s = Session_val(handle);
  if (!s->count && !s->event_oom) {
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

CAMLprim value ocaml_bui_open_raster(value handle, value width, value height)
{
  struct session *s = Session_val(handle);
  s->previous_scale = BK_scale();
  s->raster = BUI_raster_create(Int_val(width), Int_val(height));
  if (!s->raster || !BUI_raster_pixels(s->raster)) {
    caml_raise_out_of_memory();
  }
  BK_set_scale(1.0f);
  return Val_unit;
}

static int render(struct session *s)
{
  return BK_render(s->context, s->raster, BUI_raster_width(s->raster), BUI_raster_height(s->raster), 0);
}

CAMLprim value ocaml_bui_render(value handle)
{
  struct session *s = Session_val(handle);
  caml_enter_blocking_section();
  int regions = render(s);
  caml_leave_blocking_section();
  return Val_int(regions);
}

CAMLprim value ocaml_bui_rgb(value handle)
{
  BuiRaster *raster = Session_val(handle)->raster;
  size_t count = (size_t)BUI_raster_width(raster) * (size_t)BUI_raster_height(raster);
  const uint32_t *pixels = BUI_raster_pixels(raster);
  value bytes = caml_alloc_string(3 * count);
  unsigned char *out = Bytes_val(bytes);
  for (size_t i = 0; i < count; ++i) {
    const uint32_t pixel = pixels[i];
    *out++ = (unsigned char)(pixel >> 16);
    *out++ = (unsigned char)(pixel >> 8);
    *out++ = (unsigned char)pixel;
  }
  return bytes;
}

CAMLprim value ocaml_bui_gesture(value handle, value x0, value y0, value x1, value y1)
{
  struct session *s = Session_val(handle);
  /* Layout and the last frame must exist before simulating a pointer. */
  (void)render(s);
  BK_press(s->context, Int_val(x0), Int_val(y0), BK_BUTTON1);
  if (x0 != x1 || y0 != y1) {
    BK_motion(s->context, Int_val(x1), Int_val(y1), BK_BUTTON1);
  }
  BK_release(s->context, Int_val(x1), Int_val(y1), 0);
  return Val_unit;
}

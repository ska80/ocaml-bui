# Binding specification

The upstream contract is [`BUI_kit.h` at v0.6.0](https://github.com/ppmpreetham/BUI/blob/v0.6.0/kit/include/BUI_kit.h).
Use the C kit for widgets. Do not use the lower-level render sink API, which receives drawing
commands but does not implement kit widgets.

## Elements, state, and messages

A model holds application state. A message describes an action from the user. An element is a
first-class module, which is a module you can pass as a value. `('model, 'msg) Bui.element` packages
`Bui.Element` with those two types. Children of a container share the root model and message types.

Each element holds a description, not a native object. You can create it before you start an
application. You can also place the same element twice. Each use then makes a separate native
widget. Use `Bui.spec` to define an `Element` from existing widgets. See [the composable
example](examples.md#compose-a-dashboard).

`App.run` takes the initial model, an update function, and the root element. It mounts the root
once. To mount a tree is to create its native widgets. For each message, the update function
receives the current model and returns `App.Continue model` or `App.Quit`. On `Quit`, the
application stops and drops any remaining input for the session.

`Value.const` sets a property at mount. `Value.from_model` reads a property at mount and after a
batch that delivers messages and completes without `Quit`. A batch can include native input and
messages from the inbox. If the model value differs from the native value, the binding sets it
without sending another message. Model projections must not change state. Keep application state in
the model that `update` returns.

`Value.map` derives one value from another. `Value.map2` combines two values for the same model.
Mapping constants computes a constant result immediately. If any input reads the model, the result
also reads the model when its property refreshes. Mapping functions must be pure.  Sharing a mapped
description does not memoize projections across widgets.

Keyed rows, columns, and grids read their child keys from the final model of a batch. They can add,
remove, or reorder those children without rebuilding the root. See [widget identity](identity.md)
for the rules on reuse, focus, and removal.

## Native ownership and thread rules

The module uses one UI thread. Load `Bui` on the main thread and run sessions on that thread. A
domain is an OCaml unit of parallel execution. Use `App.Inbox.post` to send messages from another
thread or domain. Do not call window or view functions from a worker. Look up built-in icons with
`Icon.of_name` on the UI thread because BUI shares the icon table across sessions. Do not run
another BUI binding or nest sessions in the same process.

A session owns the root widget, a BUI context, and a native window or a software raster. The context
holds layout and input state. A raster is a buffer of pixels. The binding frees the window first,
then the context, then any offscreen raster, then the tree. The OCaml garbage collector does not
free BUI objects.

The C code passes no pointers or string property keys to callers. A listener is a record of the
events that a widget sends to OCaml. Each record attaches to a native node and stores indices, not
OCaml values. The binding clears these records before it frees a tree or removes a child.  BUI
treats a non-null node reference as a mark of host ownership.

`Offscreen.with_view` limits a raster session to a function call. Calls on the view fail during
input dispatch and after that function returns. If sending input or processing a batch raises an
exception, the view becomes unusable. Invalid input arguments that fail before dispatch do not end
the session. `Quit` stops input, but the function can still read the model and draw the view.  An
exception exits `App.run` after it frees the window and tree.

## Native timer messages

Pass `(Timer.after ~milliseconds (), message)` or `(Timer.every ~milliseconds (), message)` pairs as
`App.run ~timers`. A session accepts up to 16 application timers. Delays are fixed for the session
and range from 1 to 2147483647 milliseconds.  Enabled timers arm after the window opens, before
`on_ready`. The native callback queues a listener index. OCaml applies the typed message only after
BUI returns. No OCaml code runs inside the timer callback.

Use `~enabled:(Value.from_model ...)` to pause or cancel a timer. A false-to-true transition starts
a full new delay. A one-shot timer that stays enabled after firing does not fire again.  A repeating
timer schedules its next delay from the native callback. It does not replay missed intervals.
Callbacks depend on the window event loop and are not real-time deadlines.

Disabling cancels future callbacks, not messages already queued in the current batch.  `Quit`, a
native close, or an exception destroys the window and its timers. Timer messages do not cross into a
later session. Offscreen views do not run native window timers.

## Background messages

An inbox is a queue of messages for one session. `App.run ~on_ready` gives the caller its inbox
after opening the window. Start background work from this function and return promptly. A worker can
use `App.Inbox.post` without touching a widget. The binding uses BUI's wake signal when the queue
changes from empty to nonempty. The queue holds OCaml values, not C pointers.

At each turn, the binding takes a snapshot of the inbox. It applies native input first, then posted
messages in the order they entered the queue. It refreshes widgets once after the batch.  Messages
posted during `update` wait for the next turn. BUI can still process window input while posted
messages wait.

A session closes its inbox before freeing the window. `post` returns false once the inbox is
closed. A successful post can still be dropped if the session ends before delivery. The caller owns
its workers. The binding does not wait for them to finish.

In a headless test, get the inbox with `Offscreen.inbox`. Use `Offscreen.flush` to run one batch
without input. Input calls also drain posted messages, even when they send no native event.  Drawing
does not drain the inbox.

## Window size messages

Pass `~on_resize` to `App.run` to turn a window size into a message. The binding reports the initial
size and later changes. On X11 it reports client pixels. These can differ from the logical width and
height passed to `App.run` on a scaled display.

The C loop samples the native size at the end of a turn and skips repeats. Several changes in one
turn can give one message. A change to the root widget's layout alone does not count as a window
resize. The binding calls `on_resize` only after native input returns, before it delivers the posted
messages for that batch.

## Window close requests

Pass `~on_close_request` to `App.run` to handle the window manager's Close request as a message.
The native callback queues the message and keeps the window open. OCaml receives it after the native
loop returns. Use `App.Continue` to keep the window open or `App.Quit` to close it.

If you omit `~on_close_request`, the window host closes the window directly. `App.Quit` does not
send another close request.

## Window focus messages

`App.run ~on_focus_change` sends a message when the native window gains or loses keyboard focus.
The callback receives `true` for a gain and `false` for a loss. The binding skips repeated reports
of the same state. OCaml receives the messages after native input returns. A headless view has no
native window focus messages.

## Keyboard shortcuts

A shortcut pairs a key combination with a message. `Shortcut.make` takes a key and optional Ctrl,
Shift, or Alt modifiers. A modifier is a key held with another key.  Keys include letters, digits,
F1 through F12, Escape, Enter, Tab, Space, Backspace, Delete, Insert, and navigation keys. Use
`Page_up` and `Page_down` for the page keys.  Pass the pairs as `~shortcuts` to `App.run` or
`Offscreen.with_view`. A session accepts up to 64 different combinations.  `Shortcut.Named` accepts
backend-specific key symbols, including punctuation names and additional function keys.  Names are
limited to 31 printable ASCII bytes, with no whitespace or embedded plus sign.  A lone plus sign is
valid. Validation checks syntax, not whether the current keyboard has that key.  `Shortcut.equal`
compares normalized symbols and modifiers, ignoring ASCII case.

BUI gives focused editors and open popups priority. A widget under the pointer can also handle a key
first. For example, Ctrl+C over a value widget copies its value. Escape closes an open popup before
it can send an application message. These shortcuts do not register keys outside the app.

The C kit matches the key and queues a message index. OCaml runs `update` after the native input
batch returns. No shortcut calls application code from inside BUI. Native menu actions use the same
message queue. The binding keeps their native indices until BUI frees both the button and its
popups.

## Key capture

`Widget.key_capture` uses a C-owned BUI custom node with BUI's button painter and focus events.  Its
event callback records the key symbol and reported Ctrl, Shift, and Alt modifiers in the native
queue.  OCaml creates a `Shortcut.t` only after BUI returns. Drawing never calls OCaml.

Escape, blur, and window focus loss end capture without a message. Hidden or removed controls cannot
capture keys.  A changed configured combination ends capture. Other model changes do not disturb it.
The custom-node focus contract keeps input independent of pointer position, including inside
popovers.  Captured combinations are data, not live shortcut registrations. Session shortcut lists
remain fixed.

## Multiline text selection

`Widget.text_area` can report a typed selection. BUI v0.6.0 does not send an event for caret
movement. The stubs sample only the text areas that subscribe to selection changes. A subscription
belongs to the node's listener and ends before the node is freed, including an open popover body.

The stubs append at most one changed selection per subscribed text area after a native turn.
Offscreen input samples once per input call. These messages follow native text edits and precede
posted messages. They describe the final native text in that batch, not intermediate edits.

The binding applies model text before model selection. After all model writes, the stubs remember
the current selection without sending a message. This also covers a model change that clears focus
and collapses a selection. A widget with neither selection option keeps its existing behavior.

## Multiline text styles

`Text_span` describes foreground and background colors over UTF-8 byte ranges. The binding checks
that each range fits the current text before BUI copies the spans into the widget. BUI draws them
and adjusts its copy during native editing. The OCaml descriptions do not change.

Model-controlled spans refresh after text, so their offsets match the final displayed value. A
native edit or a model text write marks the old span data stale. The binding reapplies the projected
spans after the batch, even if the list is unchanged. It skips writes when neither changed. Style
updates do not send messages, change the selection, or replace the editor.

## Text reveal requests

`Text_reveal` asks BUI to bring the line at a byte offset into the text area's viewport. The stubs
validate the offset against the current native text and call BUI's scroll operation. They do not
move the caret or focus, send input, or force a layout. The operation uses the current native
geometry. It runs after the binding applies text, spans, and selection for that widget.

The binding compares the request's offset and revision with the previous model value. An equal value
does not scroll again, even after the user scrolls or the window resizes. Mounting a new widget
applies its initial request. No native reveal state is stored outside the widget.

## Clipboard text

`Clipboard.get_text` and `Clipboard.set_text` use the clipboard of an open BUI window. Call them on
the UI thread, outside native input and rendering. For example, call them from `update` after a user
requests Copy or Paste. No clipboard operation sends a widget message by itself.

The binding enables this API after opening the window. It disables the API before freeing the
window, including on an exception. Offscreen views return `Clipboard.Unavailable`. The API does not
change BUI's existing copy and paste keys.

A desktop read waits for the clipboard owner. The UI cannot process other input while it waits.  The
binding releases the OCaml runtime lock so background work can continue. If the owner does not
supply text, BUI can return an empty string or its in-process copy. That copy can outlast the
window. The API cannot tell which source supplied a string. BUI v0.6.0 does not support X11
clipboard reads that split large text into several transfers.

A write checks the UTF-8 text and length before it calls BUI. BUI does not confirm desktop ownership
or promise that the desktop will keep the text after the window exits.

## Popover ownership

A popover button owns its body for the session. The body stays mounted while closed.  When the popup
opens, BUI borrows the body and temporarily changes its native parent.  Closing the popup returns
the body to its button without freeing it.  The binding keeps the same OCaml child descriptions and
listeners throughout this change.

Removing the button closes its popups before BUI frees the body. The binding clears listeners from
the owned tree before native teardown. Native input messages reach `update` before a posted removal
in the same batch.

## Themes

A theme is a preset that controls how widgets look. `Theme.Dark` and `Theme.Light` select the
built-in Blender themes. If you omit `~theme`, BUI uses its default. Set `BUI_THEME=light` before
starting the program to change that default.

`App.run` and `Offscreen.with_view` both accept `~theme`. Use `Value.const` to set one theme for the
session. Use `Value.from_model` to change the theme when the application state changes. The binding
applies the new theme after the input batch, before it refreshes the widgets. BUI redraws the view
without replacing widgets or clearing keyboard focus.

BUI stores the theme and default font size for the whole process. The binding restores the previous
values when the session ends, even if application code raises an exception.

`App.run` and `Offscreen.with_view` accept `~font_size` to override the default text size in points.
The binding applies the size after the theme, both at mount and after model updates. BUI uses the
new size for text measurement, drawing, and input. The binding asks BUI to lay out and redraw the
view without remounting widgets. The range is 6 to 14 points because BUI keeps its standard row and
line heights. The override does not change display scale or BUI's fixed-size browser-style text.

Labels and buttons can also multiply the default text size per widget. This uses no global font
setting. The binding does not expose per-widget scaling on editable fields because the pinned kit
does not scale their pointer-to-caret measurements.

## Rendering and input costs

BUI handles layout, rendering, and window events in C. It draws only regions that need it. The
native loop waits without the OCaml runtime lock. No OCaml callback runs during drawing or inside a
BUI event. The C stubs queue only subscribed events, in a buffer that they reuse. They stop the
window loop at the next boundary BUI provides and return to OCaml to deliver messages in order.

For text edits and submits, the stubs copy the text into a reusable buffer at the time of the native
event. A later edit cannot change a message that is already queued. Dispatch copies the text into an
OCaml string. The stubs also copy every chosen file path before native input can replace the
selection. The binding builds the path list after BUI returns. Cancellation has no path.  Buttons
and numeric events do not use the text buffer. For a swatch edit, the stubs store the four color
channels in the event itself. Each drag event keeps its own color. A direction edit uses the same
snapshot buffer, with signed vector coordinates instead of color channels. A list rename records the
row index and copies the new label before BUI can change it again.

A color ramp event stores the active index and copies all stop positions and colors into the
reusable event buffer. A later drag cannot change an earlier snapshot.

A curve event records the originating channel and copies its points into the same reusable buffer.
An insertion and drag in one native batch each keep their own snapshot. Changing the model's
selected color-curve channel cannot change the channel in an event that is already queued.

BUI stores list rows and grid tiles by index. A selection, rename, or activation keeps its native
index at the time of input. For keyed views, the binding keeps the old lookup until it delivers all
queued messages. It validates the new keys, labels, and model selection before it writes new
items. A retained selection key moves to its new index without sending an event. A change to the key
order clears the view's native undo, so an old index cannot select a different item.

`Widget.keyed_grid_view` also updates color previews and icon choices. BUI v0.6.0 does not adjust a
grid's scroll position when its contents shrink. The binding returns to the top instead of
recalculating BUI's layout. Enter with no selection does not queue an activation.

A tree event for selection, rename, or expansion records an item lookup index, not its visible row.
That lookup stays fixed throughout message delivery. An expansion event also records the open state
at input time.  Later input in the same batch cannot change the item or state that a message
describes.  Fixed trees clear their item references before native teardown.  Keyed trees use stable,
C-only reference-counted entries. Native selection and rename targets can keep a removed item alive
until BUI releases it. The records hold no OCaml values.

Tree columns and optional model-controlled labels use the same item lookup.  Their projections run
at mount and after message batches, including for collapsed items.  The binding writes only changed
text and does not rebuild the tree. A native rename records its new label before the model refresh,
so the model can accept or reject it. Replacing the label of an item being renamed cancels that
draft. Other label and cell updates leave the editor intact.

An optional icon projection uses the same item lookup. The stubs update the icon on the native item,
including under a closed branch. Only a changed icon needs a redraw. This does not change focus,
selection, or the active rename. It does not affect toggle columns.

A tree toggle event records the item lookup index, column index, and boolean at input time.  The
stubs distinguish these events from branch expansion. The binding routes the event to the column's
typed handler after native input returns. Accepting the model value skips a native write.  Rejecting
it restores the old flag without another message.

Model-controlled expansion uses the same lookup. The stubs sample only opted-in trees after each
native input turn. They compare branch state with the last observation, including descendants that
BUI does not report. Snapshots enter the queue after other native events and before posted
messages. Model writes update the baseline without a message. A write that changes a branch's
expansion cancels an unfinished rename because BUI's editor uses its original visible row.

`Widget.keyed_tree_view` reads its forest after message delivery. It validates keys, projected
contents, and model selection before changing native links. Retained keys reuse their native items.
Structural changes cancel a rename, detach old links, attach the new hierarchy, and preserve a
surviving native selection. Item lookup tables change only after the native event queue is drained.
Removed items release the binding's ownership reference. BUI's remaining references control their
final lifetime. No application callback runs during this native reconciliation.

If native input changes tabs, the C stubs clear focus in the old page before they queue the
selection. A key that arrives in the same native batch cannot edit the hidden page.

When input selects a radio button, the C stubs clear its siblings before they queue the choice.  The
next click can select a different button without waiting for the OCaml update.

In v0.6.0, a drag across native panel headers can change their state without a change event for each
panel. `Widget.panel` uses a native button and box instead. Its header sends a toggle request, and
the binding reads the body's visibility from the final model of the batch.

The binding reads model-dependent properties and child keys after each batch. It skips native writes
for values that did not change. It does not rebuild the root or unpack modules on each frame. A call
to `Offscreen.rgb` copies one frame into an OCaml byte buffer. A window does not copy its frames
through OCaml.

`Offscreen.resize` allocates a new raster and draws into it before it frees the old one. The context
still owns input state and refers to the last frame for the eyedropper. Resizing keeps the same
context, widgets, and model. It does not drain the inbox.

An image is an immutable buffer of decoded pixels. BUI copies a new buffer into the widget and owns
that copy. The binding skips that copy when the model returns the same image value. It does not
compare all the pixels on each update.

Histogram values hold immutable normalized bin heights. The binding compares values after each batch
and copies changed data into the native widget. BUI owns that copy and draws the channels.  The
binding does not calculate counts or normalize data.

The image decoder runs synchronously on its calling thread. It copies encoded bytes to native memory
and releases the OCaml runtime lock while BUI decodes the first frame. It frees the native image
before it returns an `Image.t`. To avoid blocking the window, decode before `App.run` or on another
domain. These rules describe costs, not measured speed.

## Release scope

Version 1.0 supports one active session per process. Use `App.run` for one window at a time on
Linux/X11. Use `Offscreen.with_view` to draw without a display using the CPU renderer. A new session
can start after the previous one ends. Do not run a window and an offscreen view at the same time.

Use OCaml 5.5.2 or a newer OCaml 5 release. Use Dune and `dune-configurator` 3.25.0 or later.  The
binding requires the BUI v0.6.0 C kit. Follow the [build guide](build.md) to build it.  `Bui.version
()` reports the C kit version, not the binding release version.

The public API is the OCaml interface in [`lib/bui.mli`](../lib/bui.mli). It does not expose the
full C kit. The C stubs, native handles, and property names are not part of the public API.

### Known limits

- Native Wayland and non-Linux platforms are outside the 1.0 support scope. The binding leaves
  backend selection to BUI. On a Wayland desktop with XWayland, set `BUI_WINDOW_BACKEND=x11` if you
  need the tested X11 backend. This override is optional.
- BUI can fall back to software rendering if a window requests a GPU. `Offscreen` always draws on
  the CPU.
- Multiple windows, arbitrary widget replacement, and accessibility extensions are outside 1.0.
  Each session has one root. Keyed layouts can add, remove, or move children. Keyed list, grid, and
  tree views can update their items without replacing the widget. Other containers keep their
  declared structure. A scroll view clips its child and keeps it mounted.
- GIF decoding is disabled with BUI v0.6.0. The [image decoder](widgets.md#images) reports
  `Image.Unsupported_format "GIF"` for that format.
- [Curve insertion](widgets.md#curves) near the visible curve can place a point at a different
  height in BUI v0.6.0. Drag the point to place it, or Ctrl+click away from the curve.
- Without [model-controlled expansion](widgets.md#model-controlled-expansion), tree notifications
  are partial for recursive operations. BUI reports only the branch that the user acts on, and only
  if its state changes. It does not report changes to descendants.

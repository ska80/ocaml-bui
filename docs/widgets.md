# Widget specification

`Bui.Widget` constructors return elements with no live C handles. Each constructor accepts only the
parameters for its widget. See [`bui.mli`](../lib/bui.mli) for the full signatures.

| Constructor | Parameters | Native kit node |
| --- | --- | --- |
| `column` | Children in top-to-bottom order | `column` |
| `keyed_column` | A function that reads child keys and a function that describes each child | `column` |
| `row` | Children in left-to-right order | `row` |
| `keyed_row` | A function that reads child keys and a function that describes each child | `row` |
| `box` | Children in a column with a background and border | `box` |
| `grid` | Children arranged in a fixed number of equal-width columns | `grid` |
| `keyed_grid` | Keyed children and a column count that can follow the model | `grid` |
| `scroll` | One child and an optional height in standard button heights | `scroll` |
| `scrollbar` | Visible fractions, a request handler, optional orientation and enabled state | `scrollbar` |
| `tabs` | A fixed list of pages, a selected value, an equality function, and a change handler | `tabs` |
| `side_tabs` | Like `tabs`, with an icon for each page | `sidetabs` |
| `panel` | A title, a function that reads the open state, a toggle message, and one body | `column`, `button`, `box` |
| `label` | A string `Value.t`, optional alignment, text color, bold state, text scale, and icon | `label` |
| `separator` | No parameters apart from `()` | `separator` |
| `button` | Text, a click message, optional text scale, icon, and enabled state | `button` |
| `menu_button` | Text, a fixed list of menu entries, and an optional icon | `menubutton` |
| `popover` | Button text, one persistent body, and optional icon and enabled state | `popover` |
| `menu_bar` | Titled menus and optional status text | `menubar`, `menubutton` |
| `checkbox` | Label, `bool` value, `bool`-to-message function, and optional enabled state | `checkbox` |
| `toggle` | Label, `bool` value, change handler, and optional enabled state and icons | `toggle` |
| `decorator` | A `bool` value, change handler, and optional enabled state | `decorator` |
| `slider` | Label, limits, `float` value, `float`-to-message function, and optional enabled state | `slider` |
| `float_input` | Label, limits, `float` value, change handler, and optional step and precision | `number` |
| `int_input` | Label, limits, `int` value, change handler, and optional step | `number` |
| `swatch` | Label, `Color.t` value, color change handler, and optional enabled state | `swatch` |
| `color_ramp` | `Ramp.t` value, change handler, and optional interpolation and enabled state | `ramp` |
| `curve` | Single-channel `Curve.t` value, change handler, and optional enabled state | `curve` |
| `color_curves` | Combined, red, green, and blue `Curve.t` values, a selected channel, and a change handler | `curve` |
| `direction` | A `Direction.t` value, change handler, and optional enabled state | `normal` |
| `histogram` | A single-channel or RGB `Histogram.t` value | `histogram` |
| `image` | An `Image.t` value, optional fit mode, and optional size request | `image` |
| `file_browser` | One file choice or cancellation, with an optional initial directory and filters | `filebrowser` |
| `file_browser_multiple` | One or more file choices or cancellation, with the same options as `file_browser` | `filebrowser` |
| `directory_browser` | One folder choice or cancellation, with an optional initial directory | `filebrowser` |
| `save_file_browser` | A proposed save path or cancellation, with an optional suggested file name | `filebrowser` |
| `key_capture` | Optional `Shortcut.t` value, capture handler, and optional enabled state | `custom` with BUI's button painter |
| `text_input` | Text value and edit handler, plus optional placeholder, submit handler, and enabled state | `text` |
| `search_input` | Query value and edit handler, with the same options as `text_input` | `search` |
| `text_area` | Multiline text and edit handler, with optional color spans, caret and selection, and reveal requests | `textarea` |
| `dropdown` | Label, fixed choices, equality function, selected value, change message, and optional enabled state | `dropdown` |
| `segmented` | Label, fixed choices, equality function, selected value, change handler, and optional orientation and enabled state | `enum` |
| `radio_group` | Fixed choices, equality function, selected value, change handler, and optional orientation and enabled state | `radio` in a `column` or `row` |
| `list_view` | Fixed rows with optional icons, a selected value, handlers for selection and rename, and an optional row count | `list` |
| `keyed_list_view` | Model-controlled rows, labels, icons, and selection, with stable row keys | `list` |
| `grid_view` | Fixed tiles, optional color or icon previews, a selected value, and handlers for selection and activation | `gridview` |
| `keyed_grid_view` | Model-controlled tiles, labels, previews, and selection, with stable tile keys | `gridview` |
| `tree_view` | Fixed tree items, typed text and toggle columns, model-controlled labels and expansion, and selection and rename handlers | `tree` |
| `keyed_tree_view` | A model-dependent forest with stable item keys and the same columns and handlers as `tree_view` | `tree` |
| `progress` | A fraction between `0.` and `1.` | `progress` |
| `meter` | Reading, limits, optional thresholds, and optional optimum | `meter` |

`column`, `keyed_column`, `row`, `keyed_row`, and `box` take optional `~padding` and `~spacing`.
Padding is the space inside a container around its children. Spacing is the gap between children.
Both use integer pixels from 0 to 4096. Omit them for BUI defaults. BUI calculates widget sizes.

Use `keyed_column` or `keyed_row` if the list of children can change. Each child has a unique string
key within its parent. A child that moves keeps the same native widget. See [widget
identity](identity.md) for how to choose keys and update child properties.

Use `Widget.row_weight` on a direct child of `Widget.row` or `Widget.keyed_row` to control its
width. The default weight is 1. A weight of 0 keeps the child's requested width. Positive weights
divide the space left after padding, gaps, and zero-weight children. For example, weights 2 and 1
divide the remaining width into two thirds and one third.

Pass `Value.const` for a fixed weight or `Value.from_model` to change it at runtime. A weight must
be an integer from 0 to 4096. Changing it does not replace the child. If there is not enough room, a
positive weight does not guarantee the child's requested width.

Use `Widget.size_request` to set the width or height that a child asks for. Each supplied size must
be from 1 to 4096 pixels. Pass `Value.const` for a fixed request or `Value.from_model` to change it
later. BUI still assigns the actual size. For example, a row uses a child's requested width when its
weight is zero.

Use `Widget.visible` with a boolean `Value.t` to hide or show a widget without removing it.  Rows,
columns, and grids lay out the remaining children without reserving space for it. Hiding clears
keyboard focus and closes the widget's popups. Hidden widgets still read model-dependent
properties. Tabs control their page roots. To hide content on a tab, apply `Widget.visible` to a
child inside the page.

A `grid` places its children in list order, from left to right across each row. Set `~columns` from
1 to 4096. BUI uses the same width for every column and its own gaps between cells. A partial final
row leaves the unused cells empty. To add padding, place the grid inside a `box` or a `column`.

Use `Widget.keyed_grid` if the list of children can change. The keys give the order from left to
right, then top to bottom. Pass `Value.const` for a fixed column count or `Value.from_model` to read
it from the model. A change to the count moves the children without recreating them.

Use valid UTF-8 for display text, without NUL bytes (`'\000'`). Fixed button, checkbox, and slider
labels are checked at construction. Label and menu-status values are checked before the binding
writes them to BUI, at mount or after a model update. Malformed text raises `Invalid_argument`.  A
failed model refresh makes an offscreen view unusable, like other exceptions during a batch.

A slider requires finite limits with `min < max` and a finite difference.  An initial or model value
outside those limits raises `Invalid_argument`.

The optional `~enabled` parameter takes a `bool` value description. The default is `Value.const
true`. Pass `Value.from_model` to change it when the model changes. BUI sends `BK_EV_CLICK` for
buttons and `BK_EV_CHANGE` for changes to editable values. Writes from the model do not send either
event.

If an editable value uses `Value.const`, BUI keeps the edited value. If it uses `Value.from_model`,
the model controls the value. When an update returns the old model, the binding restores the old
value if input changed it. Use the value from `on_change` to accept the edit.

## Labels

`Widget.label` shows text with an optional fixed icon. Pass `~alignment` to place the text within
the space that BUI assigns to the label.  Use `Widget.Left`, `Widget.Center`, or `Widget.Right`. The
default is `Value.const Widget.Left`.  Use `Value.from_model` to change alignment without replacing
the widget.

Pass `~color` with a `Color.t` value to set the text color. Use `Value.from_model` for
status-dependent colors.  The color affects text, not an optional icon. BUI rounds its channels to 8
bits, including alpha for opacity.  An explicit color stays explicit across theme changes. Omit
`~color` to use the theme's text color.

Pass `~bold` with a boolean `Value.t` to emphasize a label without an icon.  The default is false. A
model change updates the native font and layout without replacing the widget.  A neighboring editor
keeps its focus and text. In BUI v0.6.0, labels with icons draw text in the regular font even when
`~bold` is true.

Alignment does not increase the label's requested width. Give the label enough space to see the
difference.  For example, a column gives its labels the available width.

In BUI v0.6.0, an icon with nonempty text supports left or centered group alignment.  `Widget.Right`
with an icon behaves like `Widget.Left`. A label with only an icon stays centered for all three
values.

## Text scale

Pass `~text_scale` to `Widget.label` or `Widget.button` to multiply the session's default text size
for that widget. Use `Value.const 1.` for the default size. Use `Value.from_model` to change the
size while the app runs. The factor must be finite and in 0.5 to 4. Invalid values raise
`Invalid_argument`.

BUI measures and draws the scaled widget. A button uses its new bounds for clicks, but a scale
change does not send a click. The scale does not change other widgets or the global font. The
binding does not expose it on editable fields because BUI v0.6.0 measures their pointer position
with the unscaled font. See the [label example](examples.md#align-label-text).

Use `App.run ~font_size` or `Offscreen.with_view ~font_size` to set the default size for the whole
session, including editable fields. Sizes are in points, from 6 to 14. The explicit size overrides
the theme's size. See the [Preferences example](examples.md#switch-between-preferences-pages).

## Tooltips

Use `Widget.tooltip` to attach help text to an interactive widget. It does not add a widget or
change its layout or messages. BUI shows the hint after the pointer rests on the widget in a native
window. Headless views do not run tooltip timers.

Use valid UTF-8 text without NUL bytes. Use `\n` for line breaks. The empty string removes the
hint. If you apply `Widget.tooltip` twice, the outer text replaces the inner text.

## Icons

`Icon.of_name` looks up a built-in BUI icon by its case-sensitive name. It returns `None` for an
unknown name. Look up the icon on the UI thread. Pass the result with `?icon` to `Widget.label` or
`Widget.button`. The icon does not change the button message.

## Toggle buttons

`Widget.toggle` is an on/off button. It looks pressed when its value is true. Use `~icon` for a
fixed icon. If you also pass `~pressed_icon`, BUI uses that icon when the button is pressed. Use an
empty label to show only the icon.

`on_change` receives the new `bool` when input changes the value. Pass `Value.from_model` to let the
model accept or reject the change. A change from the model does not send another message.

## Property decorators

`Widget.decorator` displays a small property marker. It shows a dot when its value is false and a
keyframe diamond when true.  Click the marker to toggle its value. A keyframe is a saved property
value at a chosen time or frame.  The marker does not save values or animate a property. The
application decides what its boolean state means.

Place the marker beside a property control in a row. Use `Widget.row_weight (Value.const 0)` to keep
the marker at its requested width.  Use `Widget.tooltip` to explain its action because the marker
has no text label.

`on_change` receives the new boolean value. Use `Value.from_model` to accept or reject the change.
Model updates send no messages. Like other native boolean controls, a drag across markers can toggle
several of them in one batch.  Pass `~enabled` to disable the marker when the property cannot
change.

## Scroll views

A viewport is the visible part of a scroll view. `Widget.scroll` puts one child inside a vertical
viewport and clips the parts outside it. Wrap several widgets in a `column` to scroll them together.

`~height_units` requests a height from 1 to 4096 standard button heights. The default is five.  At
scale 1, one unit is 20 pixels. The parent can give the scroll view more height. Use a `column`
around the scroll view if you want the requested height instead of the full window height.

BUI keeps the scroll position and shows a scrollbar when the child is taller than the viewport.  An
inner scroll view passes wheel input to its parent when it reaches the end in that direction.
Scrolling does not send a position message. The child stays mounted and can still send its own
messages, such as a click or slider change.

## Stand-alone scrollbars

Use `Widget.scrollbar` when the application controls which part of its content to show. The thumb
marks the visible part. Pass its first and last fractions in `~range`, with `0 <= first <= last <=
1`. The bar is vertical by default. Use `Widget.Horizontal` for a horizontal bar.

Dragging the thumb or clicking the track sends `Move_to` with a requested first fraction. The wheel
sends `Scroll_units` with a signed count. Positive counts move toward the end of the content.
`Scroll_pages` is part of the native request format, but the v0.6.0 scrollbar does not send it.

The bar does not move the content or change its own range. Use `update` to handle a request. Pass
`Value.from_model` to display the new range. Use [a scroll view](#scroll-views) if BUI needs to
scroll a child for you.

## Tabs

A tab set shows one page at a time. Pass a nonempty list of `(value, title, child)` triples.
Use `~equal` to compare page values. Each value and each title must be distinct. Use nonempty
UTF-8 titles without NUL bytes or line breaks. The selected value must match a page.

Click a tab title or use Ctrl+wheel over the tab bar to select a page. `on_change` receives the
page value, not its index. Selecting the current page again does not send a message. A selection
that comes from the model does not send a message either.

BUI requests room for the largest page. Hidden pages stay mounted and can update from the model.
Their values stay with them. Leaving a page ends its active edit, and keyboard input no longer
reaches that editor. If you reject the selection in `update`, the binding restores the old page.
It does not restore the edit that ended.

`Widget.side_tabs` puts an icon strip on the left. Each entry is a `(value, title, icon, child)`
tuple. Move the pointer over an icon to see its title. Click an icon or use the wheel over the strip
to switch pages. Hidden pages stay mounted as in `Widget.tabs`. Side tabs request room for the
selected page rather than the largest one.

## Collapsible panels

`Widget.panel` has a header and one body. The header click sends `on_toggle`. Use `update` to change
the boolean that `expanded` reads. If the model keeps the same value, the panel keeps its current
state. Use a `column` in the body to hold several controls.

A collapsed body takes no layout space. It loses keyboard focus but stays mounted and keeps its
widget values. The binding still reads model-dependent properties of a collapsed body. The panel
uses native BUI buttons and boxes. It does not animate the body or drag other panels open or closed.

## Numeric inputs

Use `float_input` for decimals and `int_input` for whole numbers. Click the center to type a number
or an expression such as `5 / 2`. Press Enter to commit the result, or Escape to discard the
edit. BUI ignores invalid expressions and clamps valid results to the given limits.

Click either edge of the field or use Ctrl+wheel to step the value. Drag sideways to change the
number without typing it. `~step` sets the arrow and wheel step. A float step is positive and at
most `1e30`. An integer step is a positive signed 32-bit value. The defaults are `0.1` and `1`.

Float limits must increase within -1e30 to 1e30. Precision requests 0 to 16 decimal places for
display. It does not round the stored value. Integer limits use signed 32-bit values. BUI rounds a
typed integer result to the nearest integer and rounds ties toward positive infinity. The initial
and model values must be within their limits.

## Meters

`Widget.meter` displays a reading on a read-only bar. The limits must increase and have a finite
positive difference. The reading must be finite and within the limits. Use `Value.from_model` to
change the reading when the model changes.

`~low` and `~high` divide the range into bands. They must be ordered and within the limits. They
default to the minimum and maximum. The optimum defaults to the midpoint and must be within the
limits. BUI colors the reading as follows:

- If the optimum is below `low`, readings at or below `low` are green. Readings above `low` through
  `high` are amber. Readings above `high` are red.
- If the optimum is above `high`, readings at or above `high` are green. Readings below `high` down
  to `low` are amber. Readings below `low` are red.
- If the optimum is between `low` and `high`, including the boundaries, readings in that band are
  green. Other readings are amber.

The binding uses BUI's browser-style meter, which draws these colors. Use `Widget.progress` for
ordinary progress between `0.` and `1.`.

## Color swatches

A swatch is a color sample. Click it to open BUI's color picker. Build an opaque color with
`Color.rgb`. Use `Color.rgba` to set alpha, which controls opacity. Every channel takes a finite
number from 0 to 1. The binding rounds channels to the precision BUI uses.

`on_change` receives a `Color.t` for each edit, including edits during a drag. Use `Color.channels`
to read the red, green, blue, and alpha channels. If the model accepts the color, the picker can
stay open. If the model sets a different color, the binding closes the picker. Reopening it shows
the new color.

The eyedropper reads a color from a pixel in the window. If the picker closes while the eyedropper
waits for a click, the binding cancels the sample.

## Color ramps

A color ramp is a gradient made of color stops. Use `Ramp.make` with 1 to 32 pairs of positions and
colors. A position is a fraction from 0 to 1. `~active` selects a stop by its index in that list,
starting at 0. The list order does not change when you move a stop past another stop.

Click the ramp to select the nearest stop. Drag to move it. Use Ctrl+click to add a stop with the
color at that position. Press Delete over the ramp to remove the active stop. At least one stop
stays in the ramp.

`on_change` receives a snapshot of all stops and the active index. A selection can send a message
even if no color or position changes. Use `Value.from_model` to accept an edit or restore a previous
ramp. To change a stop's color, build a new ramp from `Ramp.stops` and keep the active index with
`Ramp.active`. Model updates do not send messages.

Use `~interpolation` with `Ramp.Linear`, `Ramp.Ease`, or `Ramp.Constant`.  Linear blends evenly
between stops. Ease uses a smooth transition with flat ends.  Constant uses the left stop's color
between successive stops. The default is Linear.  The mode controls both the displayed gradient and
the color sampled when Ctrl+click adds a stop.

Interpolation is a widget property, not part of `Ramp.t`. Store it separately in the model if it
must change.  A mode change sends no message and preserves the stops and active index.

## Curves

A curve maps an input coordinate to an output coordinate. `Widget.curve` edits one channel with
BUI's native smooth curve display.  Use `Curve.make` with 2 to 64 pairs of x and y coordinates. Each
coordinate must be finite and between 0 and 1.  Points keep their list order, even when their x
coordinates repeat or cross during a drag.  BUI sorts a copy by x when it draws the curve.

Click a point to select it. Drag it to change both coordinates. Hold Ctrl during a drag to snap to
eighths.  Click near the curve, or Ctrl+click elsewhere, to add a point. Delete removes the selected
point while at least two remain.  In BUI v0.6.0, insertion near the curve can use a different height
from the visible curve.  Drag the new point to place it, or Ctrl+click away from the curve to use
the pointer height.

`on_change` receives an immutable snapshot of all points for each insertion, drag, or deletion.
Selection alone sends no message. Use `Value.from_model` to accept or reject edits.  A model write
sends no message and clears the native point selection. Accepting the native value keeps that
selection.  Use `Curve.points` to read the points and `Curve.equal` to compare two values.

## Color curves

`Widget.color_curves` shows four native curves: combined, red, green, and blue.  Pass a `Curve.t`
value for each channel. Each curve uses the point limits and editing rules described in
[Curves](#curves).  BUI draws all four channels and highlights the selected one.

Use `~channel` with `Widget.Combined`, `Widget.Red`, `Widget.Green`, or `Widget.Blue` to choose the
editable curve.  The widget does not add channel buttons. Use a radio group or another control to
change the channel in the model.

`on_change channel curve` receives the originating channel and an immutable snapshot of its points.
Each event keeps that channel even if an earlier message in the same batch changes the model's
selected channel.  Use `update` to replace only the reported channel's value. Accepting the native
value keeps the selected point.

Channel changes and model writes send no messages. A model write to any of the four curves clears
the native point selection.  A change to the selected channel also clears it. Pass `~enabled` to
control input for the whole widget.  The widget displays and edits curve data. It does not process
an image or apply the combined curve to the other channels.

## Directions

A direction is a vector with a length of one. `Direction.make ~x ~y ~z` normalizes finite
coordinates and rounds them to BUI's single precision.  The zero vector is not a direction and
raises `Invalid_argument`. Negative coordinates keep their signs.  Use `Direction.coordinates` to
read x, y, and z, and `Direction.equal` to compare values.

`Widget.direction` displays BUI's shaded sphere. Click or drag to choose a direction.  Positive x
points right, positive y points up, and positive z points toward the viewer.  Input chooses the
front hemisphere, where z is nonnegative. Input outside the sphere projects to its rim, where z is
zero.  The model can supply directions on either hemisphere.

Each input event sends an independent snapshot to `on_change`. Use `Value.from_model` to accept or
reject edits.  An accepted edit keeps the native value. A model update changes the direction without
sending a message.  Pass `~enabled` to disable input while keeping the sphere visible.

## Histograms

A histogram displays the distribution of values across horizontal samples, called bins.
`Widget.histogram` displays data but does not calculate it or send input messages.  Use
`Histogram.single` for one neutral-colored channel. Use `Histogram.rgb` for red, green, and blue
channels drawn over each other.  Each RGB bin is a triple of heights in that order.

Supply 2 to 4096 bins. Each height must be finite and between 0 and 1.  The binding rounds heights
to BUI's single precision. It does not normalize raw counts.  BUI places bins at equal intervals
from left to right and joins their heights with lines.

Use `Value.from_model` to update the display. An update can change the bin count or switch between
single-channel and RGB data.  The widget keeps its native identity. The binding copies data into BUI
only when the histogram value changes.  Use `Histogram.bin_count` to read the number of bins and
`Histogram.equal` to compare values.

## Images

`Image.rgba8` takes raw pixels from memory. A pixel has four bytes: red, green, blue, and alpha.
Alpha is opacity. Do not multiply the colors by alpha before you pass them to BUI. Put the rows in
top-to-bottom order. Width and height must be in 1 to 4096, and the buffer length must equal `4 *
width * height`.

`Image.rgba8` keeps an immutable string. Use `Image.rgba8_of_bytes` to make a copy of mutable
bytes. `Widget.image` uses the source size as its layout request. Set `~width` or `~height` to
request a different size in pixels. The parent still decides the space that the widget gets.

| Fit | Result |
| --- | --- |
| `Contain` | Scales the whole image to fit without stretching. This is the default. |
| `Cover` | Scales without stretching and crops to fill the box. |
| `Fill` | Stretches to fill the box. |
| `Center` | Keeps the original size and clips to the box. |
| `Scale_down` | Fits the whole image without enlarging it. |

Reuse the same `Image.t` when the pixels do not change. BUI copies the pixels when the widget gets a
new image, not on each frame.

Use `Image.decode` for encoded data, such as a PNG or JPEG string. Use `Image.load_file` to read a
regular file. If the path points to a directory or pipe, `Image.load_file` returns `Read_error`.
Both calls return the first frame as an `Image.t` on success. BUI reads the formats that its build
turns on. The decoded image fits within `~max_width` and `~max_height` without growing. Each limit
defaults to 4096 pixels.

The decoder accepts at most 32 MiB of encoded input and 32 Mi pixels at the source size. GIF returns
`Unsupported_format` because the pinned BUI decoder reads uninitialized memory. Both calls return
`Error` if they cannot produce an image. Use `Image.error_message` for a diagnostic.

## File browser

`Widget.file_browser` shows BUI's browser for picking one existing file. If you omit `~directory`,
it starts in the working directory. Select a file, then choose Open or press Enter over the
list. Double-click a folder to browse it or a file to choose it.

Use `File_filter.extensions` to list files with certain suffixes, such as `png` or `.jpg`.  Matching
ignores uppercase and lowercase differences for ASCII letters. Pass `File_filter.all ()` as a choice
to remove the suffix filter. The first entry in `~filters` is selected at mount.  Suffix filters do
not hide directories. If you omit the filters, the browser shows no filter menu.

`on_result` receives `Some path` for a choice or `None` for Cancel. The widget does not read the
chosen file or close the window. Filters change the listing only. A user can still type a file name
that does not match. Use `update` to decide what to do with the path.

With `Widget.file_browser_multiple`, use Ctrl+click to add or remove a file from the selection.
Press A over the list to select all shown files. Open sends `Some paths` in the browser's list
order, even if you chose only one file. Cancel still sends `None`.

`Widget.directory_browser` lists folders instead of files. Double-click a folder to enter it.
Choose Accept to return the selected folder, or the current folder if you did not select one.
`on_result` receives `Some path` when you accept and `None` when you cancel.

`Widget.save_file_browser` can return a path that does not exist. Pass `~suggested_name` to fill in
the file name field when the chooser opens. The name cannot include a directory. The file filter
does not add a suffix or restrict the name you enter.

BUI labels the button Overwrite when the path names an existing file. The widget returns the path
but does not create or overwrite the file. The application decides how to write to the path.

The browser does not save bookmarks or recent directories. Its native commands can still create
folders and rename files. It requires a C kit built with `BUI_FILEBROWSER` enabled.

## Popovers

A popover is a popup that holds controls. `Widget.popover ~text body` displays a native button with
one persistent body.  Use a container such as `Widget.column` for several controls. Pass `~icon` for
a button icon and `~enabled` to control input.

Click the button to open the body. Click outside the popup or press Escape to close it.  If a text
field is editing, Escape ends that edit before it closes the popup.  Opening and closing do not send
messages. Controls inside the body send their usual messages and do not automatically close it.

The body stays mounted while closed. Native edits survive reopening, and model-dependent properties
still update while hidden. You can reuse one body description in several popovers. Each use mounts
separate native controls.  Keyed layouts inside the body can change their children without replacing
the button.  Hiding, disabling, or removing the button closes its popups and clears keyboard focus
from the body.  Removing the button discards its native state. If a keyed button returns, it gets a
new body.

Use `Widget.menu_button` for a list of actions instead of a body with controls.

## Menu buttons

`Widget.menu_button` opens a BUI menu. Use `Menu.action` to give an entry a label and a message.
Use `Menu.separator` to divide groups. Use `Menu.submenu` to place entries in a separate menu under
a label. A menu button, action, or submenu can also have an `~icon`.

Pick an entry with the mouse or with Up, Down, and Enter. Right opens a highlighted submenu, and
Left returns to its parent menu. Set `~enabled:false` on an action or submenu to disable it.
Actions under a disabled submenu stay disabled in menu search results.

Menu entries stay fixed for the life of the button. An action's `~shortcut` displays a hint only.
Register the key separately with `~shortcuts` to send the same message from the keyboard.

`Widget.menu_bar` groups menu buttons on the left. Pass a nonempty list of `(title, entries)` pairs.
Titles must be nonempty and distinct, and each menu must have at least one entry. If a menu is open,
move the pointer to another title to switch menus.

Pass `~status` to show text on the right. Use `Value.from_model` if the text changes with the
model. Give the bar enough width for the menu titles and the status text.

## Key capture

`Widget.key_capture` records a key combination. Its value is `Shortcut.t option`.  `None` displays
an unassigned control. Click the control to show Press a key, then press a key with optional Ctrl,
Shift, or Alt.  The change handler receives a typed `Shortcut.t` after native input returns.
Capturing the existing combination sends no change.

Ctrl, Shift, or Alt alone keeps capture active. Escape cancels it without changing the value.
Clicking another widget, closing its popup, hiding or disabling the control, and window focus loss
also cancel capture.  Reported Super, Meta, and AltGr modifier keys cancel because BUI's shortcut
API does not represent those modifiers.  Do not use unsupported modifiers during capture. BUI
reports only Ctrl, Shift, and Alt modifier bits.  Text-only input is not a physical key. For
headless tests, use `Offscreen.Chord`.

Use `Value.from_model` to accept or reject the captured combination. Set the model value to `None`
to clear it.  A changed model value ends capture without sending a message. An unrelated model
update leaves capture active.  Use a label beside the control to explain its purpose.

Capture does not install or replace application shortcuts. Register the result with `App.run
~shortcuts` in a later session.  The control uses BUI's custom-node focus events and native button
painter. Drawing stays in C, with no OCaml frame callback.

## Text input

`text_input` edits one line. Use valid UTF-8 with no NUL bytes or line breaks for the value and
placeholder. A placeholder is a hint that BUI shows when the field is empty. `on_change` receives
the entire line after each change, not just the inserted or removed text.

The optional `on_submit` receives the line when the user presses Enter (`BK_EV_SUBMIT`). It runs
even when the line did not change. Escape ends editing without a submit and keeps the edits.  When
the model replaces the line during an edit, the binding moves the caret to the end. The caret marks
where BUI inserts the next character. Accepting the native value does not move it.

`search_input` uses the same edit and submit rules. BUI draws a search icon and shows `Search` when
the field is empty, unless you pass a different `~placeholder`. The field does not filter anything
on its own. Use the query in the model to decide which rows to show.

## Multiline text

`text_area` edits more than one line. Use UTF-8 without NUL bytes. Use `\n` to separate lines.
`~rows` sets the height that the widget requests, not a limit on the text. It takes a number from 1
to 4096 and defaults to eight.

Enter inserts a line break. Tab inserts four spaces. Each edit sends the entire text to
`on_change`. The area does not send a submit message. Without a model-controlled selection, a model
text replacement during an edit moves the caret to the end of the document.

### Caret and selection

A `Text_selection.t` holds an anchor and a caret. The anchor stays fixed as the selection extends.
The caret is the end that moves. Both positions are byte offsets from the start of the UTF-8 text.
Use `Text_selection.cursor` when no text is selected. `Text_selection.range` gives the start and end
of the selected range in order, even if the selection extends backward.

Pass `~selection:(Value.const selection)` to set the initial selection. Pass `Value.from_model` to
control it after each message batch. A selection from the model also needs
`~on_selection_change`. Both offsets must fall between UTF-8 characters or at either end of the
text. Invalid offsets raise `Invalid_argument`. If the text changes, update the selection to match
it.

Use `~on_selection_change` with or without `~selection` to report mouse or keyboard changes. It
receives at most one changed selection per native turn or offscreen input call. Text edits arrive
first, so the offsets match the last edit in that batch. Model changes send no selection message.
The model can accept or reject native text and selection together.

Use `Text_selection.replace`, `insert`, and `delete` in `update` to edit the model. They return the
new text and a cursor at the end of the insertion or at the start of the deleted range. They do not
write directly to the widget. Try the [text selection example](examples.md#edit-a-text-selection).

### Text color spans

A span colors a byte range of the text. Use `Text_span.make ~first ~last` with a foreground color,
a background color, or both. The range includes `first` but excludes `last`. It cannot be empty.
Both offsets must fall between UTF-8 characters or at either end of the text. Use at most 4096 spans.

BUI paints backgrounds in list order. If foreground colors overlap, the last color wins. An opaque
background can cover the selection highlight. Use a background with alpha below `1.` to keep the
highlight visible.

Pass `~spans:(Value.const spans)` for initial styles. BUI moves these spans as text is edited. A
whole-text replacement, including native undo, clears them. Use `Value.from_model` for styles that
the model controls. The binding applies them to the final text after a batch and restores them
after text changes, even if the span values stay the same. Use an empty list to clear all styles.
Style changes do not move the caret or send messages.

### Reveal a text position

Pass `~reveal:(Value.from_model (fun model -> model.reveal))` to scroll inside the text area. Store
`Some (Text_reveal.at offset)` in the model to bring that line into view. The offset counts bytes.
It must be a UTF-8 boundary in the final text of the batch. Use `String.length text` to show the
end.

The request changes only the text area's own scroll position. It does not move the caret, change the
selection, or send a message. It does not scroll an outer container or open a hidden widget.  Pass
`Value.const (Some request)` if you only need an initial reveal. BUI uses its current layout.  If
the same batch changes the widget size, the request can use the previous size. Before the first
layout, BUI can put the requested line at the top.

The binding applies the request after text, styles, and selection. Leaving it in the model does not
repeat it. User scrolling and resizing do not replay it. To repeat the same offset, change
`~revision` in `Text_reveal.at`. You can also set the model to `None` in one batch and request the
same offset in a later batch. Use Show last line in the [Edit Selection
example](examples.md#edit-a-text-selection) to try it.

### Copy and paste commands

Use `Clipboard.set_text` to copy an explicit string. For a selection, use `Text_selection.range` to
find the bytes to copy from the model. Writes allow up to `Clipboard.max_write_bytes` bytes of valid
UTF-8 with no NUL bytes. The limit keeps a write within one X11 request with BUI v0.6.0.

Use `Clipboard.get_text` to read text when the user asks to paste. The call waits for BUI to return.
BUI can fall back to its in-process text or an empty string. The call does not guarantee that the
text came from the desktop. If it returns an empty string, decide whether to leave the model as it
is. `Text_selection.replace` can apply nonempty text to the current selection.

The functions return `Error Clipboard.Unavailable` if no native window is open. They do not change
the native editor's Ctrl+C and Ctrl+V behavior. See [clipboard ownership](design.md#clipboard-text)
for the lifetime rules.

## Dropdowns

A dropdown shows a menu of choices. Pass `~choices` as a nonempty list of `(value, label)` pairs.
Use `~equal` to tell the binding when two values are the same. The equality function must not change
state. Each value and each display label must be distinct. A display label cannot be empty.  BUI
uses `"-"` as a menu separator, so you cannot use it as a choice label.

Use the same OCaml type for the selected value and the choices. The selected value must match a
choice under `equal`. The binding sends the selected OCaml value to `on_change`, not its position in
the menu. If the user picks the current choice again, BUI does not send a change message.

## Segmented controls

`Widget.segmented` shows all choices as joined buttons and highlights the selected choice. It uses
the same `(value, label)` pairs as `Widget.dropdown`. Choices stay fixed. Use a pure `~equal`
function to compare distinct values. Choice labels must be nonempty and distinct.

The default orientation is `Widget.Horizontal`. Pass `~orientation:Widget.Vertical` to stack the
buttons. Pass `~label:""` to omit the group label. Selecting a different button sends its OCaml
value. Selecting the same button or changing the value from the model does not send a message.

## Radio groups

`Widget.radio_group` shows a dot beside the selected choice. Pass the same `(value, label)` pairs as
for `Widget.segmented`. The buttons form a column by default. Pass `~orientation:Widget.Horizontal`
for a row.

Click a different choice to send its value to `on_change`. A click on the current choice sends no
message. The group keeps exactly one choice selected, even when several clicks arrive in one native
batch.

Use `Value.from_model` to let the model accept or reject a selection. A model change does not send a
message. Native undo does not clear the group. If the application needs to undo a selection, keep
that history in the model.

## List views

`Widget.list_view` shows rows of text in one native widget. Pass a nonempty list of `(value, label)`
pairs as `~items`. Values must be distinct under `~equal`. Labels must be nonempty and can
repeat. The selected value must match one item. `~rows` requests a height of 1 to 4096 rows and
defaults to five.

Pass `~icon_of` to choose an icon for each row by its value. The binding calls the function once per
item when you describe the list. Return `None` to leave a row without an icon.

Click a row to select it. With the pointer over the list, use Up, Down, Home, or End. The wheel
moves the visible rows without selecting one. A model change to the selected value scrolls that row
into view without sending a message. A user change sends the row's value to `on_change`.

Double-click a row or press F2 to edit its label. Press Enter to keep the label, or Escape to cancel
the edit. BUI keeps the renamed label in the list. If you set `on_rename`, it receives the row's
value and new label. The value and icon do not change. `~items` supplies only the initial labels.

### Keyed list rows

Use `Widget.keyed_list_view` if rows come and go. `items` reads the current `(value, label)` pairs
from the model. The list can be empty. `key` gives each value a distinct, stable string. Do not use
a row number as a key. Labels are nonempty, single-line UTF-8 and can repeat. The binding also reads
`icon_of` for the current values if you supply it.

`selected` uses `None` for no selection. A model selection must match a key in the new list. If you
use a constant, it sets only the initial selection. That native selection follows its key when it
moves and clears if the key disappears. A returning key does not restore the selection. Changes from
the model do not send messages. `on_change` receives `Some item` for a selection or `None` if native
undo clears it.

A rename sends the current item value and proposed label to `on_rename`. To accept it, update the
label in the model. Updating a different label leaves an unfinished edit in place. Changing the
edited label cancels the draft. Adding, removing, or moving rows cancels the draft and clears native
selection undo for the list. Input already queued still uses the row order at the time of input.
Try the [live list example](examples.md#update-a-live-list).

## Grid views

`Widget.grid_view` shows a scrollable grid of tiles. Each tile has a value, a label, and an optional
`Color.t` preview. Pass `~icon_of` to choose an icon by item value. BUI uses that icon when the
color is `None` or has zero alpha. If there is no color or icon to draw, the preview is blank.  The
list must contain at least one item. Values must be distinct under `~equal`, but labels can repeat.

Click a tile to select it. With the pointer over the grid, use the arrow keys to move the
selection. Use the wheel to scroll without changing the selection. `~rows` requests the height in
tile rows and defaults to two. BUI chooses the column count from the available width.

`on_change` receives the selected value when input changes it. A selection from the model does not
send a message or move the grid's scroll position. `on_activate` receives the value when you
double-click a tile or press Enter over the grid. A double-click on a different tile selects it
before it sends the activation.

### Keyed grid tiles

Use `Widget.keyed_grid_view` if the set or order of tiles changes. `items` reads the current
`(value, label, color option)` entries from the model. The grid can be empty. `key` gives each tile
a distinct, stable string. Labels are nonempty, single-line UTF-8 and can repeat. The binding also
reads `icon_of` for the current values if you supply it. An absent or transparent color uses the
icon.

`selected` uses `None` for no selection. A model selection must match a key in the new grid. A
constant sets only the initial selection. A native selection follows its key when tiles move and
clears if that key disappears. A model selection does not scroll the grid. The grid returns to the
top if it loses tiles, so it cannot stay scrolled past the last row.

`on_change` receives `Some item` for a selection or `None` if native undo clears it. Enter sends no
activation when nothing is selected. Queued messages use the tile values at the time of input. A
change to the key order clears the grid's native selection undo. Try the [live grid
example](examples.md#update-a-live-grid).

## Tree views

Use `Tree.item` to give an item a label, a value, and a list of children. Pass `~icon` to show a
fixed icon beside its label. A branch is an item with children. Branches start open unless you set
`~expanded:false`. A key identifies an item. Pass a `~key` function that returns a distinct, stable
string for each item in the tree.

Click the arrow on a branch to open or close it. With the pointer over the tree, use Left or Right
on a selected branch. BUI keeps the items when a branch closes. Selection messages give the item's
OCaml value, not its visible row number. F2 and double-click edit a label as in a list view. If you
set `on_rename`, it receives the item value and new label.

Without `expanded_of`, BUI controls expansion. If you set `on_expansion_change`, it receives a
branch's value and new state. It does not run at mount. For a recursive operation, BUI v0.6.0
reports only the branch you act on. If that branch stays open or stays closed, BUI sends no message,
even when its descendants change.

Use `None` in `selected` to clear the selection. Use `Some item` to select an item in the model.  A
selection change from the model does not open a branch or scroll to the item. The tree can be
empty. `~rows` requests its height in rows and defaults to eight.

### Model-controlled expansion

Pass `~expanded_of:(fun model item -> ...)` to keep the open state in the model. This option
requires `~on_expansion_change`. The function reads each item at mount and after message batches,
even when an ancestor is closed. If a model write changes a branch's expansion, it cancels an
unfinished rename without submitting it. It sends no selection or expansion message.

In this mode, Shift+Right and other recursive actions report the descendants that changed. Each
changed branch reports its final state once per native turn or offscreen input call. Parents come
before their children. Intermediate changes in the same turn are not reported. The expansion
messages follow other native events and precede posted messages.

To accept an edit, store the new state in the model. To reject it, keep the old state. Try the [live
outliner example](examples.md#change-a-live-scene-tree).

### Text columns

Pass `~columns` with up to 15 `Tree.Column.t` descriptions to show extra read-only fields.  Use
`Tree.Column.text` for string values. Use `Tree.Column.make` to pair a typed value projection with a
matching formatter.  For example, an integer projection uses `string_of_int`. Each projection
receives the model and the item's declared value.  The projection and formatter must be pure. They
run at mount and after message batches, including for collapsed items, not during rendering.  The
binding copies only changed cell values into BUI.

Extra columns add a header row. The first header defaults to `Name`. Pass `~label_header` to change
it or show a header without extra columns.  Header titles must be nonempty, distinct, single-line
UTF-8 without NUL bytes. There are at most 16 headers including the item-label header.  BUI assigns
column widths. Headers do not sort rows, and cell values are not editable.  Clicking a cell selects
its row's item. Without columns or an explicit label header, the tree keeps its original headerless
layout.

### Model-controlled labels

Pass `~label_of:(fun model item -> ...)` to read each label from the model.  Labels must remain
nonempty, single-line UTF-8 without NUL bytes. This option requires `~on_rename`.  Accept a native
rename by storing its text in the model. Return the old model to reject it and restore the old
label.  Model writes send no rename messages. Replacing a label while that item is being renamed
cancels the draft.  Updating another item's label or any extra cells keeps the current rename
active.

If you omit `~label_of`, labels keep native renames as before, even when extra cells update.  These
options do not change tree structure, icons, or expansion control. Adding and removing native tree
items is supported by `Widget.keyed_tree_view`.

### Model-controlled row icons

Pass `~icon_of:(fun model item -> ...)` to choose the icon beside each item's label. Return `Some
icon` to show it, or `None` to remove it. The pure projection reads all items at mount and after
message batches, including items under closed branches. Without this option, the row icon comes from
`Tree.item`.

Changing an icon does not send a message, change selection, or end a rename. Row icons are separate
from the icons in toggle columns. Use Show row icons in the [live outliner
example](examples.md#change-a-live-scene-tree) to try a model update.

### Keyed tree items

Use `Widget.keyed_tree_view ~roots:(fun model -> ...)` when the hierarchy can change.  The function
returns `Tree.item` descriptions at mount and after message batches. It must be pure.  Keys must be
unique across the entire forest, not only among siblings.  The native tree widget stays
mounted. Retained keys reuse native items through insertion, removal, reordering, and reparenting.

Descriptions give new keys their initial labels, icons, and expansion state. Retained keys keep
those values unless the model controls them. Use `~expanded_of`, `~label_of`, `~icon_of`, text
columns, and toggle projections for model-controlled data. Callbacks receive the latest declared
value for the key. If a key disappears and later returns, it gets fresh native state.

Changing the hierarchy ends an active rename without submitting its draft. If the hierarchy stays
the same, the label and expansion rules still apply.  A `Value.from_model` selection must be `None`
or identify a live key in the new forest.  Update selection together with removal. Constant
selection is initial-only: native selection survives for retained keys and clears silently when its
key disappears.  A model selection does not open collapsed ancestors or scroll to its item.

### Toggle columns

Pass `~toggles` with up to four `Tree.Toggle.make` descriptions. Each has an off icon, an on icon, a
pure `value model item` projection, and an `on_change item state` message function.  The native tree
draws these columns at its right edge in list order.

Click an icon to toggle its boolean. Dragging applies the originating column's state to rows reached
by pointer motion.  Toggle input does not select the row or emit an expansion message. Each message
keeps its item identity, column, and new boolean even if later input changes the native flag.
Accept an edit by storing its value in the model, or reject it by keeping the old model value.
Model writes send no messages. Collapsed items still read their model values.

Flags do not automatically hide rows, lock editors, or change descendants. The application owns
those effects.  The [tree-flags example](examples.md#change-tree-flags) stores hidden and locked
flags without a scene renderer.

In BUI v0.6.0, text-column headers do not reserve space for toggle icons, although row cells do.
Combining text headers and toggles can therefore misalign headings. Headerless toggle trees avoid
this native layout limit.

# Examples

Follow the [build guide](build.md) before you run an example. Run the commands from the repository
root. Dune finds the local kit without extra shell variables. BUI selects the window backend by
default.  On a Wayland desktop with XWayland, set `BUI_WINDOW_BACKEND=x11` if you need the tested
X11 backend.  The override is optional. See [missing title bars on
GNOME](build.md#missing-title-bars-on-gnome) for decoration limits.

## Create a label and button

Run [`examples/hello.ml`](../examples/hello.ml). It mounts a column with a label above a button. The
button sends `Close` to the update function. `App.Quit` closes the window.

```sh
dune exec ./examples/hello.exe
```

```ocaml
open Bui

type message = Close

let view : (unit, message) element =
  Widget.column ~padding:12 ~spacing:8
    [ Widget.label (Value.const "Hello from OCaml 5!");
      Widget.button ~text:"Close" ~on_click:Close () ]

let () =
  App.run ~title:"BUI hello" ~width:320 ~height:100 ~init:()
    ~update:(fun () Close -> App.Quit) view
```

## Align label text

Run [`examples/text_alignment.ml`](../examples/text_alignment.ml). Choose Left, Center, or Right,
and select Bold to emphasize the label. Choose 75%, 100%, or 200% to scale the label and the Close
button. The model holds the alignment, weight, and scale.

```sh
dune exec ./examples/text_alignment.exe
```

The box gives the label room to move. BUI measures, draws, and aligns the scaled text without
replacing the widget.

```ocaml
Widget.label ~alignment:(Value.from_model (fun m -> m.alignment))
  ~bold:(Value.from_model (fun m -> m.bold))
  ~text_scale:(Value.from_model (fun m -> m.scale)) (Value.const "Styled by BUI")
```

See [labels](widgets.md#labels) and [text scale](widgets.md#text-scale) for sizing and the limits
of labels with icons.

## Compose a dashboard

Run [`examples/dashboard.ml`](../examples/dashboard.ml) to use a layout with more widgets. The two
buttons in the row change the counter. Clear the checkbox to disable the slider. Drag the slider to
set the progress fraction.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/dashboard.exe
```

The dashboard defines `Controls` as an `Element`. `state` and `message` are the types of the
dashboard model and its messages. Put `(module Controls)` in the same list as built-in elements. Use
`Bui.spec` to get the description inside a built-in element for your own module.

```ocaml
module Controls : Bui.Element with type model = state and type msg = message = struct
  type model = state
  type msg = message

  let spec =
    Bui.spec
      (Bui.Widget.box ~padding:10 ~spacing:6
         [ Bui.Widget.checkbox ~label:"Enable slider"
             ~value:(Bui.Value.from_model (fun m -> m.enabled))
             ~on_change:(fun enabled -> Enable enabled) ();
           Bui.Widget.slider ~label:"Amount" ~min:0. ~max:100.
             ~value:(Bui.Value.from_model (fun m -> m.amount))
             ~enabled:(Bui.Value.from_model (fun m -> m.enabled))
             ~on_change:(fun amount -> Set_amount amount) ();
           Bui.Widget.progress (Bui.Value.from_model (fun m -> m.amount /. 100.)) ])
end
```

The update branch for `Set_amount` returns `App.Continue { model with amount }`. This changes both
the slider value and the progress fraction. `~gpu:true` requests a GPU for the window. If BUI cannot
use one, it still draws on the CPU.

## Derive values for an order total

Run [`examples/order_total.ml`](../examples/order_total.ml) to combine two model-dependent values.
Change Quantity or Unit price to update the total. The model stores whole US cents to avoid
fractional-cent arithmetic.  This example does not place an order.

```sh
dune exec ./examples/order_total.exe
```

The inputs share typed value descriptions with the total. `Value.map2` multiplies the quantity and
price.  `Value.map` turns the result into label text.

```ocaml
let quantity = Value.from_model (fun m -> m.quantity)
let unit_price = Value.from_model (fun m -> m.unit_price)
let total = Value.map2 ( * ) quantity unit_price
let total_text =
  Value.map
    (fun cents -> Printf.sprintf "Total: $%d.%02d" (cents / 100) (cents mod 100))
    total
```

Mapping constants produces a constant value immediately. If either input reads the model, the
derived value also reads the model.  Mapping functions must be pure. Reusing a description does not
share its computed results between widgets.  See [the value
rules](design.md#elements-state-and-messages) for refresh timing.

## Bind keyboard shortcuts

The dashboard accepts Ctrl+I to add one, Ctrl+R or Home to reset, and Escape to close the window.
The shortcuts send the same messages as the buttons. A widget under the pointer can handle Home
before the application receives it.

```ocaml
let shortcuts =
  [ (Shortcut.make ~ctrl:true (Shortcut.Letter 'i'), Increment);
    (Shortcut.make ~ctrl:true (Shortcut.Letter 'r'), Reset);
    (Shortcut.make Shortcut.Home, Reset);
    (Shortcut.make Shortcut.Escape, Close) ]

let () =
  App.run ~shortcuts ~title:"BUI dashboard" ~width:360 ~height:240
    ~init ~update view
```

Use `Shortcut.Enter`, `Shortcut.Space`, or an arrow key such as `Shortcut.Left` for other
application actions.  `Shortcut.label` gives readable menu hints such as `Ctrl+Enter` and `Page
Down`.

Pass the same pairs to `Offscreen.with_view` for a test. Use `Offscreen.keys` with a `Chord` to send
a key with modifiers. Native editors and popups still get priority. See [Keyboard
shortcuts](design.md#keyboard-shortcuts) for the rules.

## Capture and test a shortcut

Run [`examples/capture_shortcut.ml`](../examples/capture_shortcut.ml) to choose a key combination.
Click the capture control, then press a key with optional Ctrl, Shift, or Alt. Escape cancels
capture.  Clear removes the configured combination. Test in next window closes the settings window
and registers the chosen shortcut in another session.

```sh
dune exec ./examples/capture_shortcut.exe
```

The model stores `Shortcut.t option`. The capture handler receives a typed combination:

```ocaml
Widget.key_capture ~value:(Value.from_model (fun m -> m.key))
  ~on_change:(fun key -> Capture key) ()
```

In the test window, move the pointer over the label and press the chosen combination.  Focused
editors and hovered widgets still have priority over application shortcuts.  Captured
backend-specific symbols use `Shortcut.Named`, so keys such as punctuation and F13 can be
represented.  See [Key capture](widgets.md#key-capture) for focus, model updates, and modifier
limits.

## Drive a counter with native timers

Run [`examples/timed_counter.ml`](../examples/timed_counter.ml) to deliver a Tick message every 250
milliseconds.  Clear Run the repeating timer to pause it. Select it again to start a new interval.
A separate one-shot timer changes the notice after three seconds, even while the counter is paused.

```sh
dune exec ./examples/timed_counter.exe
```

The enabled projection reads the model after each message batch. Timer callbacks do not run the
OCaml update function from inside BUI.

```ocaml
let timers =
  [ (Timer.every ~milliseconds:250
       ~enabled:(Value.from_model (fun m -> m.running)) (), Tick);
    (Timer.after ~milliseconds:3000 (), Notice) ]
```

Pass the list as `App.run ~timers`. Closing the session cancels all native timers.  The counter
counts delivered messages, not elapsed wall-clock time.  See [Native timer
messages](design.md#native-timer-messages) for cancellation, rearming, and timing limits.

## Group actions in a menu

In the dashboard menu bar, open Actions. It offers Add one and Reset, plus a Slider submenu. The
Reset entry shows Ctrl+R and sends the same `Reset` message as the shortcut. Open Window to close
the app. The click count and window focus state appear at the right of the menu bar.

```ocaml
let reset_key = Shortcut.make ~ctrl:true (Shortcut.Letter 'r')

let actions =
  [ Menu.action ?icon:(Icon.of_name "LOOP_BACK") ~label:"Reset" ~shortcut:reset_key Reset;
    Menu.separator;
    Menu.submenu ?icon:(Icon.of_name "PREFERENCES") ~label:"Slider"
      [ Menu.action ~label:"Enable slider" (Enable true);
        Menu.action ~label:"Disable slider" (Enable false) ] ]

let bar =
  Widget.menu_bar
    ~menus:[ ("Actions", actions); ("Window", [ Menu.action ~label:"Close" Close ]) ]
    ~status:(Value.from_model status) ()
```

`Icon.of_name` adds icons beside the menu labels. For a stand-alone button, pass `~text:"Actions"`
and `~items:actions` to `Widget.menu_button`.

The shortcut hint is only text on the menu. Pass `(reset_key, Reset)` in `~shortcuts` to bind
Ctrl+R. See [Menu buttons](widgets.md#menu-buttons) for menu navigation.

The Dashboard uses `App.run ~on_focus_change:(fun focused -> Focus focused)`. Switch to another
window to see Not focused in the status text. Returning to the Dashboard shows Focused.

## Put settings in a popover

Run [`examples/quick_settings.ml`](../examples/quick_settings.ml) to edit a title, grid state, and
opacity inside a popup.  Open Settings to show the controls. Changes update the label above the
button through the model.  Click outside the popup to close it. Reopen Settings to continue with the
same values.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/quick_settings.exe
```

The body is an ordinary column of widgets. The popover keeps it mounted while closed.  Its child
controls send the same typed messages as controls outside the popup.

```ocaml
Widget.popover ?icon:(Icon.of_name "PREFERENCES") ~text:"Settings" settings
```

Escape ends a text edit before it closes the popup. See [Popovers](widgets.md#popovers) for lifetime
and input rules.

## Add a text field and a dropdown

Run [`examples/form.ml`](../examples/form.ml) to preview an image file name. Type a name and pick
PNG, JPEG, or WebP. Press Enter in the text field or select Preview to see the full name. This
example does not write a file.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/form.exe
```

`Fields` groups the two inputs. `Name` and `Submit` carry strings. `Format` carries an OCaml value
of type `format`, such as `Png`. The update function stores the draft name and format in the
model. The preview uses the current format. The format picker requests 150 pixels and has a row
weight of zero. The file name field takes the remaining width.

```ocaml
let name =
  W.text_input ~placeholder:"File name"
    ~value:(V.from_model (fun m -> m.name)) ~on_change:(fun name -> Name name)
    ~on_submit:(fun name -> Submit name) ()
in
let format =
  W.dropdown ~label:"Format" ~equal:( = )
    ~choices:[Png, "PNG"; Jpeg, "JPEG"; Webp, "WebP"]
    ~value:(V.from_model (fun m -> m.format))
    ~on_change:(fun format -> Format format) ()
  |> W.size_request ~width:(V.const 150)
  |> W.row_weight (V.const 0)
in
W.box ~padding:10 [ W.row ~spacing:8 [ name; format ] ]
```

## Edit notes below a grid

Run [`examples/notes.ml`](../examples/notes.ml). The toolbar places the line count and three buttons
in a two-column grid. Click the text area to edit the notes. Press Enter to add a line and Tab to
insert four spaces. Use Reset to restore the example text.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/notes.exe
```

The model stores the notes and whether the confirmation is visible. `Edit text` replaces the notes,
and the line count reads the same text. `Icon.of_name` adds built-in icons to the toolbar without
changing the button messages.

```ocaml
Widget.column ~padding:12 ~spacing:8
  [ Widget.grid ~columns:2
      [ Widget.label (Value.from_model (fun m -> line_count m.text));
        Widget.button ?icon:(Icon.of_name "REMOVE") ~text:"Clear" ~on_click:Clear ();
        Widget.button ?icon:(Icon.of_name "LOOP_BACK") ~text:"Reset" ~on_click:Reset ();
        Widget.button ?icon:(Icon.of_name "CANCEL") ~text:"Close" ~on_click:Close () ];
    confirm_close;
    Widget.text_area ~rows:8 ~value:(Value.from_model (fun m -> m.text))
      ~on_change:(fun text -> Edit text) () ]
```

Both the toolbar Close button and `App.run ~on_close_request:Close` send the same message. If there
are edits, Notes asks whether to discard them. Keep editing leaves the draft in place.  Discard
returns `App.Quit`. This example does not save the notes.

## Edit a text selection

Run [`examples/edit_selection.ml`](../examples/edit_selection.ml). Drag across text or hold Shift
with an arrow key to select it. The status line shows both positions as UTF-8 byte offsets. Press F5
to select the first line from the model. Press F6 to replace the selected text with `✓`.  Press F7
to copy the selection. Press F8 to paste clipboard text over the selection. Click Show last line to
scroll to the end without moving the caret. F9 does the same when the editor does not have focus.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/edit_selection.exe
```

The first line has a different text and background color. Edit it or press Enter to split it. The
highlight follows the first line of the new model text. The example uses `Text_span.make` and reads
its end offset from that text. See [text color spans](widgets.md#text-color-spans).

The model holds both the text and the selection. Each shortcut posts a command for the next batch.
This lets the text edits and the final selection reach the model before the command uses them.
`Text_selection.replace` returns the updated text and caret together. The app reports clipboard
errors on the last line. If the clipboard returns no text, Paste leaves the document unchanged.  See
the [selection rules](widgets.md#caret-and-selection) and [clipboard
commands](widgets.md#copy-and-paste-commands).

Show last line stores a `Text_reveal` request at the end of the current text. Scroll back up and
click it again. The app changes the request revision so the same offset can scroll again.  See
[reveal a text position](widgets.md#reveal-a-text-position).

## Scroll a list

Run [`examples/scroll_list.ml`](../examples/scroll_list.ml). The app shows 30 buttons in a scroll
view. Use the wheel over the list or drag its scrollbar to reach later items. Click a button to show
its number above the list. The Close button stays below the list.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/scroll_list.exe
```

The list uses a `column` as the one child of `Widget.scroll`. The scroll view requests a height of
eight standard buttons. It keeps all the rows mounted while BUI shows only the visible part.

```ocaml
let rows =
  List.init 30 (fun index ->
      let item = index + 1 in
      Widget.button ~text:(Printf.sprintf "Item %02d" item)
        ~on_click:(Select item) ())
in
Widget.scroll ~height_units:8 (Widget.column ~spacing:4 rows)
```

## Scroll a row of cards

Run [`examples/card_strip.ml`](../examples/card_strip.ml) to see four cards at a time. Drag the
horizontal scrollbar or click its track to move through the cards. Use the wheel over the bar to
move by one card per notch.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/card_strip.exe
```

The model holds the first visible card's index. The `range` function describes the visible four
cards as a fraction of the full strip. The bar sends `Scroll request` to `update`, which changes
that index. A keyed row keeps the cards that remain visible.

```ocaml
Widget.scrollbar ~orientation:Widget.Horizontal ~range:(Value.from_model range)
  ~on_scroll:(fun request -> Scroll request) ()
```

The bar never scrolls the row itself. See [Stand-alone
scrollbars](widgets.md#stand-alone-scrollbars) for the request types.

## Change a task list

Run [`examples/tasks.ml`](../examples/tasks.ml). Type a title in a task row. Use Add task and Remove
to change the list. Use Reverse to change the order without recreating the existing rows.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/tasks.exe
```

The model stores the order separately from the titles. Each task gets a new string key when you add
it. The `task` function builds a row, and the text field reads its title by key. The number of rows
can change without changing the scroll view or toolbar.

In Filter by title, type `draft` to show only tasks whose title starts with that text. The example
ignores uppercase and lowercase differences for ASCII letters. Clear filter appears next to the
search field when the query is not empty. Select it to show all rows again. Add task also clears the
filter so that the new row is visible.

```ocaml
let filter_keys m = if m.query = "" then [ "query" ] else [ "query"; "clear" ] in
let filter_item = function
  | "query" ->
      Widget.search_input ~placeholder:"Filter by title"
        ~value:(Value.from_model (fun m -> m.query))
        ~on_change:(fun query -> Filter query) ()
  | "clear" ->
      Widget.row_weight (Value.const 0)
        (Widget.button ~text:"Clear filter" ~on_click:(Filter "") ())
  | _ -> assert false
in
Widget.keyed_row ~spacing:8 ~keys:filter_keys ~item:filter_item ()
```

The search field keeps its key when the button appears or disappears. Adding the button does not
interrupt typing. The zero weight keeps the button at its requested width. Each task row uses the
same weights for its title field and Remove button.

The `Filter` message stores the query in the model. The `visible_keys` function reads the query and
returns the matching task keys. Matching rows stay mounted as the query changes. When a row returns,
its title comes from the model.

```ocaml
Widget.scroll ~height_units:9
  (Widget.keyed_column ~spacing:4 ~keys:visible_keys ~item:task ())
```

If you use a list index as a key, a move can make one widget look like a different task. Use a key
that belongs to the task instead. See [widget identity](identity.md) for the behavior of focused
fields when rows move or disappear.

## Reflow an editable card grid

Run [`examples/cards.ml`](../examples/cards.ml) and type a draft in one of the cards. Use Reverse to
change the order. Resize the window to switch to three columns at 650 pixels or wider, and to two
columns below that. The draft stays with its card. Remove deletes that card without touching drafts
on the other cards.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/cards.exe
```

`App.run ~on_resize` sends `Window_resized width` to `update`. The update changes the column count
in the model. You can also use Switch columns to change it until the next
resize. `Widget.keyed_grid` reads the keys and column count after each batch. BUI rearranges the
fields and keeps their drafts.

```ocaml
Widget.keyed_grid ~columns:(Value.from_model (fun m -> m.columns))
  ~keys:(fun m -> m.order) ~item:card ()
```

## Switch between preferences pages

Run [`examples/preferences.ml`](../examples/preferences.ml). Enter a name on Profile. Switch to
Display, select Light under Theme, and choose 14 pt under Text size. Go back to Profile to see the
same name in the new theme and size.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/preferences.exe
```

`Profile` and `Display` are OCaml values of type `page`. `profile` and `display` describe their
contents. The `Choose` message updates `model.page`. Switching pages does not rebuild their
widgets.

```ocaml
Widget.tabs ~equal:( = )
  ~pages:[ (Profile, "Profile", profile); (Display, "Display", display) ]
  ~selected:(Value.from_model (fun m -> m.page))
  ~on_change:(fun page -> Choose page) ()
```

`Widget.segmented` shows both theme choices at once. `Set_theme` carries a `Theme.t` to `update`,
which stores the choice in `model.theme`:

```ocaml
Widget.segmented ~label:"Theme" ~equal:( = )
  ~choices:[ (Theme.Dark, "Dark"); (Theme.Light, "Light") ]
  ~value:(Value.from_model (fun m -> m.theme))
  ~on_change:(fun theme -> Set_theme theme) ()
```

The app reads `model.theme` through `~theme` and `model.font_size` through `~font_size`:

```ocaml
App.run ~theme:(Value.from_model (fun m -> m.theme))
  ~font_size:(Value.from_model (fun m -> m.font_size))
  ~title:"BUI preferences" ~width:420 ~height:220 ~init ~update view
```

For a fixed light theme, pass `~theme:(Value.const Theme.Light)`. If you omit `~theme`, BUI uses its
default. The default text size applies to this session and stays set when the theme changes.  See
[themes](design.md#themes) for the size and precedence rules.

Run Preferences with `--side` to put the tabs on the left:

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/preferences.exe -- --side
```

The side tabs use the same page values and contents. Click the user icon for Profile or the window
icon for Display. Hover over an icon to see its title. The wheel over the icon strip also switches
pages.

## Choose a theme with radio buttons

Run [`examples/radio_theme.ml`](../examples/radio_theme.ml). Click Dark or Light to change the
window's theme. The dot moves to the new choice. Click the same choice again to leave it selected.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/radio_theme.exe
```

The model is a `Theme.t`. The `Choose_theme` message stores the choice in the model. Both the radio
group and `App.run ~theme` read the same value.

```ocaml
Widget.radio_group ~equal:( = )
  ~choices:[ (Theme.Dark, "Dark"); (Theme.Light, "Light") ]
  ~value:(Value.from_model Fun.id)
  ~on_change:(fun theme -> Choose_theme theme) ()
```

See [Radio groups](widgets.md#radio-groups) for the selection rules.

## Collapse inspector sections

Run [`examples/inspector.ml`](../examples/inspector.ml). Open Notes and type into the editor.  Close
and reopen Notes to see the same text. The Appearance header controls a separate panel.  Click the
center of Grid spacing and type `2 * 12`. Try `1 / 3` in Opacity. Press Enter to apply an edit.
Hover over Show grid to read its tooltip. Click it to hide Grid spacing. Click it again to see the
previous value.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/inspector.exe
```

The `Toggle_notes` message flips the `notes_open` field. The panel reads that field to decide
whether to show the editor. It hides the editor without removing it.

```ocaml
Widget.panel ~title:"Notes" ~expanded:(fun m -> m.notes_open)
  ~on_toggle:Toggle_notes
  (Widget.text_area ~rows:4 ~value:(Value.from_model (fun m -> m.notes))
     ~on_change:(fun text -> Notes text) ())
```

Show grid uses a [toggle button](widgets.md#toggle-buttons). It looks pressed when `show_grid` is
true. The pressed state shows an open eye, and the other state shows a crossed-out eye.

```ocaml
Widget.toggle ~label:"Show grid"
  ?icon:(Icon.of_name "HIDE_ON")
  ?pressed_icon:(Icon.of_name "HIDE_OFF")
  ~value:(Value.from_model (fun m -> m.show_grid))
  ~on_change:(fun shown -> Grid shown) ()
|> Widget.tooltip "Grid spacing\nShow or hide the spacing field."
```

The [tooltip](widgets.md#tooltips) does not change the button's message.

Grid spacing uses `Widget.visible (Value.from_model (fun m -> m.show_grid))`. The field gives up its
layout space when hidden, but it stays mounted. Grid spacing sends an `int`, and Opacity sends a
`float`. See [Numeric inputs](widgets.md#numeric-inputs) for limits and editing.

## Mark saved property values

Run [`examples/keyframes.ml`](../examples/keyframes.ml) to save opacity values at chosen frames.
Set Frame and Opacity, then click the dot beside the slider. The dot becomes a diamond, and the
model saves the value.  Changing opacity on a marked frame updates its saved value. Returning to
that frame restores the value.  Click the diamond to remove the saved value. Frames without a saved
value keep the current opacity.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/keyframes.exe
```

The model owns the saved values. `keyed` reads whether the current frame has a value.  The decorator
sends `Keyframe present` to add or remove that value.

```ocaml
Widget.decorator ~value:(Value.from_model keyed)
  ~on_change:(fun present -> Keyframe present) ()
|> Widget.tooltip "Save or remove the opacity at this frame."
|> Widget.row_weight (Value.const 0)
```

This example does not interpolate between frames or play an animation. See [Property
decorators](widgets.md#property-decorators) for marker behavior.

## Show a capacity reading

Run [`examples/capacity.ml`](../examples/capacity.ml). Drag Usage to simulate a capacity reading.
The meter is green through 60 percent, amber above 60 through 85 percent, and red above 85 percent.
The label uses the same thresholds for its text color. It also names the state as Normal, High, or
Critical.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/capacity.exe
```

The slider sends `Set_usage usage` to `update`. The meter and the text label read the same model.
The optimum is below the low threshold because lower usage is better in this example.

```ocaml
Widget.meter ~min:0. ~max:100. ~low:60. ~high:85. ~optimum:0.
  (Value.from_model Fun.id)
```

The label selects one of three prebuilt `Color.t` values from the model:

```ocaml
let usage = Value.from_model Fun.id in
Widget.label ~color:(Value.map reading_color usage)
  (Value.map (fun percent -> Printf.sprintf "Capacity in use: %.0f%%" percent) usage)
```

An explicit text color does not change the theme or other widgets. See [Labels](widgets.md#labels)
for color behavior and [Meters](widgets.md#meters) for the threshold rules.

## Pick an accent color

Run [`examples/palette.ml`](../examples/palette.ml). Click Accent to open the color picker. Drag in
the color wheel or move the alpha slider. The line below the swatch shows the four channels.  Close
the picker before clicking Reset or choosing a preset.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/palette.exe
```

The model stores the accent as a `Color.t`. `Set_color` carries the current color back to the update
function. Reset or the Default tile restores the starting color.

```ocaml
Widget.swatch ~label:"Accent" ~value:(Value.from_model (fun m -> m.accent))
  ~on_change:(fun color -> Set_color color) ()
```

Click a preset to highlight it. Double-click it, or press Enter with the pointer over the grid, to
apply it to the swatch. The grid sends the same preset value for either action, but selection uses
`Select` and activation uses `Apply`.

```ocaml
Widget.grid_view ~equal:(fun a b -> String.equal a.label b.label) ~items
  ~icon_of:(fun p -> if is_default p then reset_icon else None)
  ~value:(Value.from_model (fun m -> m.selected))
  ~on_change:(fun p -> Select p)
  ~on_activate:(fun p -> Apply p) ()
```

Each entry in `items` holds a preset, its label, and an optional preview color. The Default tile
uses `None` for its color preview, so BUI draws `reset_icon` instead. The other tiles use `Some
color`. See [Grid views](widgets.md#grid-views) for navigation and size.

## Update a live grid

Run [`examples/live_grid.ml`](../examples/live_grid.ml). Select a tile and click Reverse order.  The
highlight follows the tile. Click Toggle preview to switch between its color and its icon.
Double-click a tile or press Enter over the grid to show its ID. Use Add tile or Remove selected to
change the contents.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/live_grid.exe
```

The model stores tile IDs, labels, and preview colors. `on_change` sets the selected ID, and
`on_activate` records the last activated tile. See [keyed grid tiles](widgets.md#keyed-grid-tiles)
for the selection and scroll rules.

## Edit a gradient

Run [`examples/gradient.ml`](../examples/gradient.ml). Drag a stop to move it. Use Ctrl+click to add
a stop. Press Delete with the pointer over the ramp to remove the selected stop. Use Active stop to
change its color. Choose Linear, Ease, or Constant to change the transition between stops.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/gradient.exe
```

The model stores the whole ramp, its active stop, and the interpolation mode.  Native input sends
`Edit ramp` with the new snapshot. The color picker reads the active stop.  When its color changes,
`update` replaces that stop's color and keeps its position.  Interpolation changes preserve all
stops. A new stop samples the color using the current mode.

```ocaml
Widget.color_ramp ~value:(Value.from_model (fun m -> m.ramp))
  ~interpolation:(Value.from_model (fun m -> m.interpolation))
  ~on_change:(fun ramp -> Edit ramp) ()
```

See [Color ramps](widgets.md#color-ramps) for the stop limits and editing rules.

## Edit a curve

Run [`examples/curve_mapping.ml`](../examples/curve_mapping.ml) to edit a single-channel curve.
Drag a point to move it. Ctrl+click away from the curve to add a point at the pointer.  Press Delete
over the curve to remove the selected point. Reset restores the three starting points.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/curve_mapping.exe
```

The model stores a `Curve.t`. Each `Edit curve` message replaces it with a snapshot from native
input.  The label reads the point count from the same model.

```ocaml
Widget.curve ~value:(Value.from_model Fun.id)
  ~on_change:(fun curve -> Edit curve) ()
```

See [Curves](widgets.md#curves) for coordinate limits and the native insertion quirk.

## Edit color curves

Run [`examples/color_curves.ml`](../examples/color_curves.ml) to edit combined, red, green, and blue
curves in one view.  Select a channel with the radio buttons, then drag its points. Reset all
restores the four starting curves.

```sh
dune exec ./examples/color_curves.exe
```

The model stores one `Curve.t` per channel and a selected channel.  Each `Edit (channel, curve)`
message replaces only the curve that native input changed.

```ocaml
Widget.color_curves
  ~combined:(Value.from_model (fun m -> m.combined))
  ~red:(Value.from_model (fun m -> m.red))
  ~green:(Value.from_model (fun m -> m.green))
  ~blue:(Value.from_model (fun m -> m.blue))
  ~channel:(Value.from_model (fun m -> m.channel))
  ~on_change:(fun channel curve -> Edit (channel, curve)) ()
```

This example edits curve data but does not transform an image.  See [Color
curves](widgets.md#color-curves) for channel and selection rules.

## Choose a light direction

Run [`examples/lighting.ml`](../examples/lighting.ml) to choose a direction with a shaded sphere.
Drag over the sphere to move the light direction. The label shows its x, y, and z coordinates.  Flip
depth reverses the z coordinate from the model. Reset restores the starting direction.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/lighting.exe
```

The model holds a `Direction.t`. Each `Aim direction` message stores a snapshot from native input.
The widget and the label read the same model.

```ocaml
Widget.direction ~value:(Value.from_model Fun.id)
  ~on_change:(fun direction -> Aim direction) ()
```

Dragging chooses the front hemisphere. Flip depth also demonstrates a model value on the back
hemisphere.  See [Directions](widgets.md#directions) for coordinate rules and normalization.

## Show a tonal distribution

Run [`examples/tonal_distribution.ml`](../examples/tonal_distribution.ml) to display simulated
histogram data.  Choose Shadows, Balanced, or Highlights to move the distribution. Clear Show RGB
channels to display a single neutral-colored channel.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/tonal_distribution.exe
```

The example builds all data before the window opens. The model selects a preset and a channel mode.
The widget reads the selected histogram after each batch of messages.

```ocaml
Widget.histogram (Value.from_model histogram)
```

The example does not read an image or calculate pixel counts. See
[Histograms](widgets.md#histograms) for the data format and limits.

## Browse a catalog

Run [`examples/catalog.ml`](../examples/catalog.ml). Scroll through the mesh names and select a
row. Use Jump to last to set the selection from the model. Double-click a row or press F2 over the
list to rename it. The status line shows that the asset keeps its ID.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/catalog.exe
```

Each item pairs an asset ID with its initial label. BUI scrolls the rows without creating one button
per item. `icon_of` supplies the mesh icon for each row. A rename changes the label, not the icon or
the ID passed to the callbacks.

```ocaml
let mesh_icon = Icon.of_name "OUTLINER_OB_MESH" in
Widget.list_view ~rows:6 ~equal:( = ) ~items
  ~icon_of:(fun _ -> mesh_icon)
  ~value:(Value.from_model (fun m -> m.selected))
  ~on_change:(fun item -> Choose item)
  ~on_rename:(fun item title -> Rename (item, title)) ()
```

## Update a live list

Run [`examples/live_list.ml`](../examples/live_list.ml). Select a sample and click Reverse order.
The selection keeps its sample ID as the row moves. Press F2 over the list to rename the selected
sample. Click Remove selected to clear that selection, or Add sample to create a new row.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/live_list.exe
```

The model stores sample IDs, labels, and the selected ID. The same ID identifies a sample even when
its name or position changes. `on_rename` updates the label in the model. See [keyed list
rows](widgets.md#keyed-list-rows) for the rules on selection and edits.

## Expand a scene tree

Run [`examples/outliner.ml`](../examples/outliner.ml). Open Collection to see Cube and Sphere.  The
second status line shows when you open or close a branch. Click an item, then press F2 to rename
it. The first status line shows the same item ID after the rename. Use Clear selection to remove the
highlight. Type and Vertices are read-only columns. Update counts changes simulated vertex counts
from the model. Mark selected appends an asterisk to the selected item's model-controlled name.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/outliner.exe
```

A tree describes a hierarchy of items. Each item can have its own icon. The example starts
Collection closed and uses entry values such as `Cube`. BUI can change their visible row numbers
without changing these values.

```ocaml
let mesh = Icon.of_name "OUTLINER_OB_MESH" in
let collection =
  Tree.item ?icon:(Icon.of_name "OUTLINER_COLLECTION")
    ~label:"Collection" ~expanded:false Collection
    [ Tree.item ?icon:mesh ~label:"Cube" Cube [];
      Tree.item ?icon:mesh ~label:"Sphere" Sphere [] ]
in
Widget.tree_view ~rows:7 ~key ~roots:[collection]
  ~columns ~label_header:"Object" ~label_of:display_name
  ~selected:(Value.from_model (fun m -> m.selected))
  ~on_change:(fun item -> Select item)
  ~on_rename:(fun item title -> Rename (item, title))
  ~on_expansion_change:(fun branch open_ -> Expansion (branch, open_)) ()
```

The example's `columns` pair model projections with formatters. The vertex projection returns `int
option`, and its formatter leaves non-mesh cells empty:

```ocaml
Tree.Column.make ~title:"Vertices"
  ~value:(fun model -> function
    | Cube -> Some (8 + model.extra_vertices)
    | Sphere -> Some (482 + model.extra_vertices)
    | _ -> None)
  ~format:(function None -> "" | Some count -> string_of_int count) ()
```

`display_name` reads the model's saved names. The `Rename` branch stores the new name, so the model
accepts the edit. Column updates keep an ongoing rename intact. A programmatic replacement of the
edited item's label cancels that draft.

`Expansion` carries the branch and a boolean that tells you whether the branch is open. See [Tree
views](widgets.md#tree-views) for column limits, controlled labels, and partial recursive
notifications.

## Change a live scene tree

Run [`examples/live_outliner.ml`](../examples/live_outliner.ml) to add, remove, and reverse objects
in a persistent native tree.  Rename an object, then reverse the order. The name stays with its key.
Select an object and choose Remove to drop it. Add creates a fresh key instead of reusing a list
index.

```sh
dune exec ./examples/live_outliner.exe
```

The model stores object IDs, names, order, selection, and whether Objects is open. It also stores
whether to show row icons. The `roots` function builds the hierarchy. The binding reuses items whose
keys remain and updates their native parent links.

```ocaml
Widget.keyed_tree_view ~key:Fun.id ~roots ~columns ~label_header:"Object"
  ~label_of:name
  ~icon_of:(fun m id ->
    if not m.show_icons then None
    else if id = "objects" then collection_icon else object_icon)
  ~selected:(Value.from_model (fun m -> m.selected))
  ~on_change:(fun id -> Select id)
  ~on_rename:(fun id text -> Rename (id, text))
  ~expanded_of:(fun m id -> id = "objects" && m.expanded)
  ~on_expansion_change:(fun id open_ -> Expansion (id, open_)) ()
```

Click Close group, then add an object. The branch stays closed until you click Open group or its
arrow. Both actions update the same model state. Clear Show row icons to hide the icons without
changing the selection. Removing the selected object clears the model selection. See [keyed tree
items](widgets.md#keyed-tree-items) for the row label, icon, and expansion rules.

## Change tree flags

Run [`examples/tree_flags.ml`](../examples/tree_flags.ml) to change hidden and locked flags with
icon columns.  The eye and padlock icons sit at the right of each row. Clicking them changes the
flag without changing the selected item.  Drag along a column to apply the same state to another
row. Reset flags restores both columns from the model.

```sh
dune exec ./examples/tree_flags.exe
```

Each column has its own typed handler. For example, the hidden flag uses:

```ocaml
Tree.Toggle.make ~off_icon:(icon "HIDE_OFF") ~on_icon:(icon "HIDE_ON")
  ~value:(fun m item -> List.mem item m.hidden)
  ~on_change:(fun item state -> Hide (item, state)) ()
```

Here `icon` looks up a built-in icon and requires a successful result.  The example stores flags
only. It does not hide rows, prevent renaming, or render a scene.  See [Toggle
columns](widgets.md#toggle-columns) for model updates, drag behavior, and native header-layout
limits.

## Preview image fits

Run [`examples/image_preview.ml`](../examples/image_preview.ml). Choose Landscape or Portrait to
display the same source image in two ways. Contain shows the whole image. Cover crops the image to
fill the box.

```sh
BUI_WINDOW_BACKEND=x11 dune exec ./examples/image_preview.exe
```

The example builds each image from a string of raw pixels. Each pixel stores red, green, blue, and
alpha in four bytes. The model picks one of those two image values. The widgets reuse the values
instead of building new buffers on each update.

```ocaml
Widget.row ~spacing:8
  [ Widget.image ~fit:Image.Contain ~height:128 selected;
    Widget.image ~fit:Image.Cover ~height:128 selected ]
```

`selected` is a `Value.from_model` expression that returns the image for the current choice.  See
[Images](widgets.md#images) for the pixel format and fit modes.

## Open an image file

Run [`examples/image_file.ml`](../examples/image_file.ml) with a path to a PNG, JPEG, or another
image that BUI reads. The example decodes the file before it opens a window. It shows the first
frame and limits the decoded size to 768 by 512 pixels. GIF decoding is disabled with BUI v0.6.0.

```sh
dune exec ./examples/image_file.exe -- /path/to/image.png
```

The following commands make a two-by-two test image if you do not have a file to hand:

```sh
sample=$(mktemp)
printf 'P6\n2 2\n255\n\377\000\000\000\377\000\000\000\377\377\377\377' > "$sample"
dune exec ./examples/image_file.exe -- "$sample"
rm "$sample"
```

Call `Image.decode` instead if you already have the encoded bytes in a string. Both functions return
the same `Image.t` that `Widget.image` accepts.

## Load an image in the background

Run [`examples/background_image.ml`](../examples/background_image.ml) without a path to choose an
image in BUI's file browser:

```sh
dune exec ./examples/background_image.exe
```

The chooser starts with Common images selected. Choose All files to see files with other suffixes or
no suffix. Open sends `Some path` to `update`, and Cancel sends `None`. The chooser closes before
the preview opens. If you cancel, no preview opens.

```ocaml
let filters =
  [ File_filter.extensions ~label:"Common images"
      [ "png"; "jpg"; "jpeg"; "webp"; "bmp"; "ppm"; "pnm"; "qoi" ];
    File_filter.all () ]
in
Widget.file_browser ~filters ~on_result:Fun.id ()
```

If you already have a path, pass it to skip the chooser:

```sh
dune exec ./examples/background_image.exe -- /path/to/image.png
```

The preview opens with a loading message. An OCaml domain decodes the file and posts the result.
The update function then displays the image or shows a read error.

The example starts the worker from `App.run ~on_ready`. The worker calls `App.Inbox.post` but does
not touch widgets. If you close the window before decoding finishes, the inbox rejects the
result. The example joins its worker after the window closes.

```ocaml
let on_ready inbox =
  worker := Some (Domain.spawn (fun () ->
      let result = Image.load_file ~max_width:768 ~max_height:512 path in
      ignore (App.Inbox.post inbox (Loaded result))))
```

See [Background messages](design.md#background-messages) for the delivery order and how to test
posted results without a display.

## Select several files

Run [`examples/select_files.ml`](../examples/select_files.ml) to choose several files. Hold Ctrl
while clicking to add or remove a file. With the pointer over the list, press A to select all shown
files. Choose Open to print the selected paths, one quoted path per line. Cancel prints nothing.

```sh
dune exec ./examples/select_files.exe -- /path/to/directory
```

Omit the directory to start in the working directory. `Widget.file_browser_multiple` sends `Some
paths` for a choice or `None` for Cancel. The paths follow the order shown in the browser.  The
example does not read the chosen files.

## Choose a folder

Run the same example with `--folder` to use `Widget.directory_browser`. The browser lists folders
and hides files. Select a folder and choose Accept to print its path. If you choose Accept without
selecting a row, the example prints the current folder instead.

```sh
dune exec ./examples/select_files.exe -- --folder /path/to/directory
```

Omit the directory to start in the working directory. Double-click a folder to enter it.  Cancel
closes the chooser without printing a path.

## Choose a save path

Run [`examples/select_files.ml`](../examples/select_files.ml) with `--save` to use
`Widget.save_file_browser`. The file name field starts with `untitled.txt`. Edit the name and choose
Save to print the proposed path. The path need not exist.

```sh
dune exec ./examples/select_files.exe -- --save /path/to/directory
```

If you pick an existing file, BUI labels the button Overwrite. The example still only prints the
path. It does not create or change the file. Cancel prints nothing.

## Draw without a display

The dashboard also writes a PPM image, a file that holds raw color pixels. This mode uses
`Offscreen.with_view` in place of `App.run`. It uses the same tree and initial model.

```sh
dune exec ./examples/dashboard.exe -- --ppm dashboard.ppm
```

`Offscreen.rgb` returns red, green, and blue bytes for each pixel. The example writes a PPM header
before the bytes. Use `Offscreen.resize t ~width:480 ~height:320` inside the view callback to redraw
at another size. The widgets and model stay in place. See
[`test/test_row_layout.ml`](../test/test_row_layout.ml) for a layout and focus test across sizes.

For pointer tests, use `Offscreen.click` or `Offscreen.drag`. To hover without clicking, use
`Offscreen.move_pointer`. Use `Offscreen.context_menu` to send a right click. See
[`test/test_menu.ml`](../test/test_menu.ml) for menu switching on hover and
[`test/test_tree_view.ml`](../test/test_tree_view.ml) for a context menu test.

Click the text field before sending `Offscreen.keys t [Text "flower"; Enter]`. Open a dropdown with
a click, then send `[Down; Enter]` to pick the next choice. See
[`test/test_inputs.ml`](../test/test_inputs.ml) for complete tests that read the model after input.
To scroll a view without a mouse, send `Offscreen.scroll t ~x:20 ~y:48 (Notches 1)`. Set the point
inside the viewport and use a positive delta to see later rows. Use `Pixels` for a precise delta,
such as `Pixels 20.5`. Pass `~ctrl:true` with a point on the tab bar to test Ctrl+wheel tab
selection.

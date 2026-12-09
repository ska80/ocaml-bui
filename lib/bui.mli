(** Typed widget trees for BUI v0.6.0. Load this module on the main thread. Use
    [App.run], [Offscreen], and [Icon.of_name] on that thread. Only one window
    or offscreen session can run at a time. Workers can send messages with
    [App.Inbox.post]. *)

val version : unit -> string
(** The loaded C kit version (["0.6.0"]), not the binding release version. A
    different kit version raises [Failure]. *)

module Value : sig
  type ('model, 'a) t

  val const : 'a -> ('model, 'a) t
  (** Set the initial value once. Editable widgets then keep their own value. *)

  val from_model : ('model -> 'a) -> ('model, 'a) t
  (** Read a value from the model. The function must have no side effects. The
      binding reads it at mount and after a batch of native or posted messages
      that completes without [App.Quit]. *)

  val map : ('a -> 'b) -> ('model, 'a) t -> ('model, 'b) t
  (** Transform a value with a pure function. A constant input produces a
      constant output and evaluates the function immediately. A model input
      applies the function whenever the binding reads that property. *)

  val map2 :
    ('a -> 'b -> 'c) -> ('model, 'a) t -> ('model, 'b) t -> ('model, 'c) t
  (** Combine two values for the same model with a pure function. Two constants
      produce a constant output immediately. Otherwise the result reads the
      model. Reusing a mapped description does not memoize its projections
      across widgets. *)
end

module Theme : sig
  type t = Dark | Light  (** The two built-in Blender themes. *)
end

module Icon : sig
  type t
  (** A built-in BUI icon. *)

  val of_name : string -> t option
  (** Look up a case-sensitive icon name such as ["FILE_FOLDER"]. Return [None]
      for an unknown name or one that contains a NUL byte. Call on the UI
      thread, which is the thread that loaded [Bui]. *)
end

module Color : sig
  type t
  (** Red, green, blue, and alpha channels with BUI's single precision. Alpha is
      opacity: 0 is transparent and 1 is opaque. *)

  val rgba : r:float -> g:float -> b:float -> a:float -> t
  (** The channels must be finite and between 0 and 1, inclusive. *)

  val rgb : r:float -> g:float -> b:float -> t
  (** An opaque color. *)

  val channels : t -> float * float * float * float
  (** Read the red, green, blue, and alpha channels in that order. *)

  val equal : t -> t -> bool
end

module Direction : sig
  type t
  (** An immutable unit vector with signed x, y, and z coordinates. *)

  val make : x:float -> y:float -> z:float -> t
  (** Normalize finite coordinates to length one, then round to BUI's single
      precision. Reject the zero vector. *)

  val coordinates : t -> float * float * float

  val equal : t -> t -> bool
end

module Ramp : sig
  type interpolation =
    | Linear
    | Ease
    | Constant
        (** [Linear] blends evenly. [Ease] uses a smooth transition with flat
            ends. [Constant] uses the left stop's color between successive
            stops. *)

  type t
  (** An immutable color ramp, with stop positions, colors, and an active stop.
  *)

  val make : ?active:int -> (float * Color.t) list -> t
  (** Give 1 to 32 stops. Positions must be finite and in [0, 1]. The ramp
      rounds positions to BUI's single precision. [active] is an index in the
      list and defaults to 0. Stops stay in list order even if their positions
      are not sorted or two stops share a position. *)

  val active : t -> int

  val stops : t -> (float * Color.t) list

  val equal : t -> t -> bool
end

module Curve : sig
  type t
  (** An immutable single-channel curve. *)

  val make : (float * float) list -> t
  (** Give 2 to 64 points with finite coordinates in [0, 1]. Coordinates round
      to BUI's single precision. Points keep their list order, including when x
      coordinates repeat or cross during a drag. *)

  val points : t -> (float * float) list

  val equal : t -> t -> bool
end

module Histogram : sig
  type t
  (** Immutable normalized histogram data. A bin is one horizontal sample. *)

  val single : float list -> t
  (** Give 2 to 4096 bin heights for a single neutral-colored channel. Each
      height must be finite and in [0, 1]. Heights round to BUI's single
      precision. The binding does not normalize raw counts. *)

  val rgb : (float * float * float) list -> t
  (** The same limits, with a red, green, and blue height for each bin. BUI
      overlays the three channels. *)

  val bin_count : t -> int

  val equal : t -> t -> bool
end

module Image : sig
  type t
  (** An immutable array of pixels. *)

  type fit =
    | Contain
    | Cover
    | Fill
    | Center
    | Scale_down
        (** [Contain] fits the whole image without changing its proportions.
            [Cover] keeps proportions but crops to fill the box. [Fill]
            stretches to fill the box. [Center] uses the original size and clips
            to the box. [Scale_down] contains the image without enlarging it. *)

  val rgba8 : width:int -> height:int -> string -> t
  (** Read four bytes per pixel, in red, green, blue, alpha order. The rows run
      from top to bottom. The color bytes must not already be multiplied by
      alpha. Dimensions must be in 1 to 4096 and the length must match. The
      image keeps the immutable string without copying it. *)

  val rgba8_of_bytes : width:int -> height:int -> bytes -> t
  (** The same format as {!rgba8}. The image takes a copy of the bytes. *)

  val size : t -> int * int
  (** The width and height of the stored pixels. *)

  type decode_error =
    | Invalid_image
    | Too_large
    | Unsupported_format of string
    | Read_error of string

  val decode :
    ?max_width:int -> ?max_height:int -> string -> (t, decode_error) result
  (** Decode the first frame of an encoded image that BUI reads. It fits within
      the given dimensions without enlarging it. Each limit defaults to 4096 and
      must be in 1 to 4096. Input is limited to 32 MiB and the source to 32 Mi
      pixels. GIF decoding is disabled. A recognized GIF returns
      [Error (Unsupported_format "GIF")]. The call raises [Failure] if the
      loaded C kit is not v0.6.0. It can run on another domain. *)

  val load_file :
    ?max_width:int -> ?max_height:int -> string -> (t, decode_error) result
  (** Read a regular file and apply {!decode}'s limits. Paths to directories,
      pipes, or other non-regular files return [Error (Read_error _)]. A path
      that contains a NUL byte raises [Invalid_argument]. This call can run on
      another domain. *)

  val error_message : decode_error -> string
end

module File_filter : sig
  type t
  (** A named choice in a file browser. Labels must be nonempty UTF-8 text
      without tabs, line breaks, or NUL bytes. A single hyphen is not a label.
  *)

  val extensions : label:string -> string list -> t
  (** Match any listed suffix, without regard to ASCII case. Pass a nonempty
      list such as [[ "png"; ".jpg"; "tar.gz" ]]. A suffix can start with one
      dot. Each dot-separated part must contain only ASCII letters, digits,
      hyphens, or underscores, and must not be empty. *)

  val all : ?label:string -> unit -> t
  (** Do not limit the listing by suffix. The default label is ["All files"]. *)
end

module Tree : sig
  module Toggle : sig
    type ('model, 'item, 'msg) t
    (** A model-controlled boolean column rendered with two native icons. *)

    val make :
      off_icon:Icon.t ->
      on_icon:Icon.t ->
      value:('model -> 'item -> bool) ->
      on_change:('item -> bool -> 'msg) ->
      unit ->
      ('model, 'item, 'msg) t
    (** [value] is pure. [on_change] receives the fixed item value and the new
        boolean after native input returns. Accept or reject the edit through
        the model. Changing the model sends no message. *)
  end

  module Column : sig
    type ('model, 'item) t
    (** A read-only text column with a typed model and item projection. *)

    val make :
      title:string ->
      value:('model -> 'item -> 'a) ->
      format:('a -> string) ->
      unit ->
      ('model, 'item) t
    (** Format a typed cell value as single-line UTF-8 text. The title must be
        nonempty. Both functions must be pure. Cells are read at mount and after
        message batches, not during rendering. *)

    val text :
      title:string ->
      value:('model -> 'item -> string) ->
      unit ->
      ('model, 'item) t
    (** A string column without an additional formatting step. *)
  end

  type 'item t
  (** A tree item description with no native resources. *)

  val item :
    ?expanded:bool ->
    ?icon:Icon.t ->
    label:string ->
    'item ->
    'item t list ->
    'item t
  (** Give an item a label, value, children, and an optional icon. The initial
      expansion state defaults to true. Labels must be nonempty UTF-8 on one
      line. *)
end

type ('model, 'msg) spec
(** A widget description. It holds no native resources. *)

module type Element = sig
  type model

  type msg

  val spec : (model, msg) spec
end

type ('model, 'msg) element =
  (module Element with type model = 'model and type msg = 'msg)

val spec : ('model, 'msg) element -> ('model, 'msg) spec
(** Use the description of a built-in element to define your own [Element]. *)

module Shortcut : sig
  type key =
    | Letter of char
    | Digit of int
    | Function of int
    | Escape
    | Enter
    | Tab
    | Backspace
    | Delete
    | Insert
    | Space
    | Left
    | Right
    | Up
    | Down
    | Home
    | End
    | Page_up
    | Page_down
    | Named of string

  type t

  val make : ?ctrl:bool -> ?shift:bool -> ?alt:bool -> key -> t
  (** Combine a key with modifiers. Letters are ASCII and ignore case. Digits
      are in 0 to 9 and cannot use Shift. Function keys are in 1 to 12. Invalid
      keys raise [Invalid_argument]. [Named] accepts a backend key symbol with 1
      to 31 printable ASCII bytes, no spaces, and no embedded [+]. A lone [+] is
      valid. Names and availability are backend-specific. Named Shift+Tab uses
      the X11 shifted-Tab symbol. *)

  val label : t -> string
  (** The display text for a shortcut, such as ["Ctrl+R"]. *)

  val equal : t -> t -> bool
  (** Compare normalized key symbols and modifiers, ignoring ASCII case. *)
end

module Timer : sig
  type 'model t
  (** A native-window timer description with no live handle. *)

  val after :
    ?enabled:('model, bool) Value.t -> milliseconds:int -> unit -> 'model t
  (** Send one message after the delay. Enabled defaults to true. A
      false-to-true transition arms a new one-shot timer. Staying true after
      firing does not rearm it. Delays are from 1 to 2147483647 milliseconds. *)

  val every :
    ?enabled:('model, bool) Value.t -> milliseconds:int -> unit -> 'model t
  (** Repeat while enabled. Changing enabled to false cancels future callbacks.
      A message already queued can still be delivered. The next delay starts at
      the native callback, with no catch-up for missed intervals. *)
end

module Text_selection : sig
  type t
  (** A selection in a multiline UTF-8 document. The anchor is the fixed end.
      The caret is the movable end. It marks the insertion point when no text is
      selected. Both positions count bytes from the start of the document. *)

  val make : anchor:int -> caret:int -> t
  (** Keep both positions, even if the caret comes before the anchor. Each
      offset must be in 0 to 2147483647. Otherwise raise [Invalid_argument]. *)

  val cursor : int -> t
  (** Put both positions at the given offset, with no text selected. *)

  val anchor : t -> int

  val caret : t -> int

  val range : t -> int * int
  (** The ordered half-open byte range, from its first byte to just past its
      last byte. *)

  val equal : t -> t -> bool
  (** Compare both positions, including the selection direction. *)

  val replace : text:string -> selection:t -> string -> string * t
  (** Replace the selected range and return the new text and a cursor after the
      insertion. This does not change a widget. Text and replacement must be
      valid UTF-8 without NUL bytes. Both offsets must be in the text at UTF-8
      character boundaries. The end of the text counts as a boundary. Invalid
      input or a cursor that exceeds the offset limit raises [Invalid_argument].
  *)

  val insert : text:string -> at:int -> string -> string * t
  (** Replace an empty selection at [at]. The same rules as {!replace} apply. *)

  val delete : text:string -> first:int -> last:int -> string * t
  (** Replace the range with empty text. The same rules as {!replace} apply, and
      [first] must not exceed [last]. *)
end

module Text_span : sig
  type t
  (** A foreground color, background color, or both over a byte range in a
      multiline UTF-8 document. *)

  val make :
    ?foreground:Color.t ->
    ?background:Color.t ->
    first:int ->
    last:int ->
    unit ->
    t
  (** The range includes [first] and excludes [last]. Give at least one color
      and offsets in 0 to 2147483647, with [first < last]. Invalid input raises
      [Invalid_argument]. The text area checks the range against its text. *)

  val range : t -> int * int

  val foreground : t -> Color.t option

  val background : t -> Color.t option

  val equal : t -> t -> bool
end

module Text_reveal : sig
  type t
  (** A one-shot request to bring a text area line into view. *)

  val at : ?revision:int -> int -> t
  (** Give a byte offset in 0 to 2147483647. Otherwise raise [Invalid_argument].
      The text area checks the offset against its text. [revision] defaults to
      zero. Change it to repeat a request at the same offset. *)

  val offset : t -> int

  val equal : t -> t -> bool
  (** Compare the byte offset and revision. *)
end

module Clipboard : sig
  (** Text on the active window's clipboard. Use these functions on the UI
      thread, for example in [update] or [on_ready]. A call from another thread
      raises [Invalid_argument]. Offscreen views do not use this API. *)

  type error = Unavailable | Invalid_text | Text_too_large | Read_failed

  val max_write_bytes : int
  (** The maximum write size is 16360 bytes. The limit fits one X11 clipboard
      transfer with BUI v0.6.0. *)

  val get_text : unit -> (string, error) result
  (** Read the UTF-8 text that BUI returns. The request is synchronous. If a
      desktop read fails, BUI can return its in-process copy or an empty string.
      The API cannot distinguish that fallback from desktop text. [Read_failed]
      means BUI returned no string. Malformed UTF-8 gives [Invalid_text].
      Without an open window, return [Unavailable]. *)

  val set_text : string -> (unit, error) result
  (** Give BUI valid UTF-8 text without NUL bytes. Without an open window,
      return [Unavailable]. A string longer than [max_write_bytes] gives
      [Text_too_large]. A malformed or NUL-containing string gives
      [Invalid_text]. [Ok ()] means BUI accepted the call, not that the desktop
      granted ownership or will keep the text after the window closes. *)

  val error_message : error -> string
end

module Menu : sig
  type 'msg t

  val action :
    ?enabled:bool ->
    ?icon:Icon.t ->
    ?shortcut:Shortcut.t ->
    label:string ->
    'msg ->
    'msg t
  (** An action sends its message when picked. The label must be nonempty and
      cannot be ["-"]. An optional icon appears beside the label. [shortcut]
      only adds a display hint. Register the binding with {!App.run} to handle
      the key. *)

  val submenu :
    ?enabled:bool -> ?icon:Icon.t -> label:string -> 'msg t list -> 'msg t
  (** A nonempty group of entries that opens as a submenu, with an optional
      icon. *)

  val separator : 'msg t
end

(** Declarative native widgets. Display text arguments require valid UTF-8
    without NUL bytes. Fixed text is checked at construction. Text properties
    are checked before writes to BUI. Some controls also require a single line.
*)
module Widget : sig
  val column :
    ?padding:int ->
    ?spacing:int ->
    ('model, 'msg) element list ->
    ('model, 'msg) element

  val keyed_column :
    ?padding:int ->
    ?spacing:int ->
    keys:('model -> string list) ->
    item:(string -> ('model, 'msg) element) ->
    unit ->
    ('model, 'msg) element
  (** Read unique sibling keys from the model, in display order. Call [item]
      once each time a key appears. A key that stays keeps its native widget and
      focus, even when it moves. Use {!Value.from_model} for changes to a
      retained child's properties. Duplicate keys raise [Invalid_argument]. *)

  val row :
    ?padding:int ->
    ?spacing:int ->
    ('model, 'msg) element list ->
    ('model, 'msg) element

  val keyed_row :
    ?padding:int ->
    ?spacing:int ->
    keys:('model -> string list) ->
    item:(string -> ('model, 'msg) element) ->
    unit ->
    ('model, 'msg) element
  (** Like [keyed_column], but the children are in a row from left to right. *)

  val row_weight :
    ('model, int) Value.t -> ('model, 'msg) element -> ('model, 'msg) element
  (** Set an element's width weight inside a [row] or [keyed_row], without
      adding a widget. Weights must be in 0 to 4096. Zero uses the child's
      requested width. Positive weights divide the width that remains after
      padding, spacing, and zero-weight children. The default is 1. A model
      change adjusts width without replacing the child. If applied twice, the
      outer weight replaces the inner one. *)

  val visible :
    ('model, bool) Value.t -> ('model, 'msg) element -> ('model, 'msg) element
  (** Hide or show an element without remounting it. Hiding clears focus and
      closes its popups. Hidden children take no layout space in rows, columns,
      or grids. If applied twice, the outer value takes precedence. Tabs control
      their own pages' visibility. Use this on a child within a page. Passing a
      page that sets its own visibility raises [Invalid_argument]. *)

  val tooltip : string -> ('model, 'msg) element -> ('model, 'msg) element
  (** Attach fixed UTF-8 help text to an interactive widget. Use ['\n'] for line
      breaks or the empty string for no hint. The outer text wins if applied
      twice. This does not add a widget or change its messages. Native windows
      show the hint after the pointer rests on the widget. [Offscreen] does not
      run tooltip timers. *)

  val size_request :
    ?width:('model, int) Value.t ->
    ?height:('model, int) Value.t ->
    ('model, 'msg) element ->
    ('model, 'msg) element
  (** Override the element's requested size without adding a widget. Each
      supplied dimension must be in 1 to 4096 pixels. An omitted dimension keeps
      its existing request. The parent still decides the actual size. Model
      updates change the request without replacing the child. *)

  val box :
    ?padding:int ->
    ?spacing:int ->
    ('model, 'msg) element list ->
    ('model, 'msg) element
  (** A column with a background and a border. [column], [keyed_column], [row],
      [keyed_row], and [box] take padding and spacing from 0 to 4096 pixels.
      Omit them for BUI defaults. *)

  val grid :
    columns:int -> ('model, 'msg) element list -> ('model, 'msg) element
  (** Lay out children left to right, then top to bottom, in equal-width
      columns. [columns] must be in 1 to 4096. BUI sets the gaps. *)

  val keyed_grid :
    columns:('model, int) Value.t ->
    keys:('model -> string list) ->
    item:(string -> ('model, 'msg) element) ->
    unit ->
    ('model, 'msg) element
  (** Lay out keyed children as in [grid]. [keys] gives their order from left to
      right, then top to bottom. [columns] must be in 1 to 4096. A change to
      [columns] or to a surviving key's position keeps its native widget and
      focus. Duplicate keys raise [Invalid_argument]. *)

  val scroll :
    ?height_units:int -> ('model, 'msg) element -> ('model, 'msg) element
  (** A vertical viewport for one child. The viewport clips the part of the
      child outside its bounds. [height_units] requests a height in standard
      button heights (1 to 4096, default 5). The parent can give it more room.
      BUI owns the scroll position and shows a scrollbar when the child exceeds
      the viewport height. The viewport does not send scroll-position messages.
      Its child can still handle scroll input. *)

  type text_alignment = Left | Center | Right

  val label :
    ?icon:Icon.t ->
    ?color:('model, Color.t) Value.t ->
    ?bold:('model, bool) Value.t ->
    ?text_scale:('model, float) Value.t ->
    ?alignment:('model, text_alignment) Value.t ->
    ('model, string) Value.t ->
    ('model, 'msg) element
  (** Show text with an optional fixed icon. Align it within the space BUI
      assigns to the label. The default is [Left]. Alignment can follow the
      model without replacing the widget. With an icon and nonempty text, BUI
      centers the group for [Center] but uses left alignment for both [Left] and
      [Right]. An icon-only label stays centered. Omit [color] to use the theme
      text color. An explicit color controls text only, not the icon, and
      remains explicit across theme changes. BUI rounds its channels to 8 bits.
      [bold] defaults to false and can follow the model. BUI v0.6.0 does not
      draw bold text on labels with icons. [text_scale] multiplies the theme's
      text size for this label only. It defaults to [1.] and must be finite and
      in [0.5] to [4.]. Invalid values raise [Invalid_argument] at mount or
      model refresh. BUI measures and draws the scaled label. *)

  val separator : unit -> ('model, 'msg) element

  val button :
    ?enabled:('model, bool) Value.t ->
    ?icon:Icon.t ->
    ?text_scale:('model, float) Value.t ->
    text:string ->
    on_click:'msg ->
    unit ->
    ('model, 'msg) element
  (** Show a button with text and an optional fixed icon. [text_scale] follows
      the same rules as for [label]. BUI updates the button's bounds for input.
      A change to the scale does not send a click message. *)

  val menu_button :
    ?icon:Icon.t ->
    text:string ->
    items:'msg Menu.t list ->
    unit ->
    ('model, 'msg) element
  (** Open a native menu with a fixed, nonempty list of entries. The optional
      icon appears on the button. Use [Menu.action] and [Menu.submenu] to set
      icons on entries. *)

  val popover :
    ?enabled:('model, bool) Value.t ->
    ?icon:Icon.t ->
    text:string ->
    ('model, 'msg) element ->
    ('model, 'msg) element
  (** A native popup button with one persistent body. Use a container for
      several controls. Clicking the button opens the body. Escape or an outside
      click closes it. Children keep their values while closed and still read
      model-dependent properties. Opening and closing send no messages. Child
      controls send their usual messages. *)

  val menu_bar :
    ?status:('model, string) Value.t ->
    menus:(string * 'msg Menu.t list) list ->
    unit ->
    ('model, 'msg) element
  (** Lay out native menu buttons on the left and optional status text on the
      right. Pass a nonempty list of menus with distinct, nonempty titles and
      nonempty entry lists. Titles and entries stay fixed for the life of the
      bar. Menu actions send the same typed messages as [menu_button]. *)

  val checkbox :
    ?enabled:('model, bool) Value.t ->
    label:string ->
    value:('model, bool) Value.t ->
    on_change:(bool -> 'msg) ->
    unit ->
    ('model, 'msg) element

  val toggle :
    ?enabled:('model, bool) Value.t ->
    ?icon:Icon.t ->
    ?pressed_icon:Icon.t ->
    label:string ->
    value:('model, bool) Value.t ->
    on_change:(bool -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A native on/off button that looks pressed when [value] is true. Use a
      single-line UTF-8 label or the empty string for an icon-only button.
      [pressed_icon] replaces [icon] when the button is pressed. The change
      handler receives the new value from input. A model update does not send a
      message. *)

  val decorator :
    ?enabled:('model, bool) Value.t ->
    value:('model, bool) Value.t ->
    on_change:(bool -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A native property marker: a dot for false and a keyframe diamond for true.
      Clicking toggles its value. Model updates do not send messages. The
      application owns any keyframe storage or animation. *)

  val slider :
    ?enabled:('model, bool) Value.t ->
    label:string ->
    min:float ->
    max:float ->
    value:('model, float) Value.t ->
    on_change:(float -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** The limits and their difference must be finite. [min] must be less than
      [max]. The initial and model values must be within these limits. *)

  val float_input :
    ?enabled:('model, bool) Value.t ->
    ?step:float ->
    ?precision:int ->
    label:string ->
    min:float ->
    max:float ->
    value:('model, float) Value.t ->
    on_change:(float -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** An editable number. Click the center to type a number or expression. Enter
      commits it and Escape discards the edit. The limits must increase within
      -1e30 to 1e30. Model values must be finite and within the limits. The step
      is positive, at most 1e30, and defaults to 0.1. Precision requests 0 to 16
      decimal places for display and defaults to 3. *)

  val int_input :
    ?enabled:('model, bool) Value.t ->
    ?step:int ->
    label:string ->
    min:int ->
    max:int ->
    value:('model, int) Value.t ->
    on_change:(int -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** An editable integer. Limits must increase within the signed 32-bit range.
      Model values must be within the limits. BUI clamps typed values and rounds
      to an integer, with ties toward positive infinity. The step is positive,
      in the signed 32-bit range, and defaults to 1. *)

  val key_capture :
    ?enabled:('model, bool) Value.t ->
    value:('model, Shortcut.t option) Value.t ->
    on_change:(Shortcut.t -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Click to capture one key with BUI's reported Ctrl, Shift, and Alt
      modifiers. Ctrl, Shift, or Alt alone waits. Reported Super/Meta/AltGr keys
      cancel. Escape or widget/window focus loss cancels without a message.
      Capturing the current combination sends no change. Set the model value to
      [None] to clear it. A changed model value ends capture without an event.
      The control uses BUI's custom-node focus and native button painter, with
      no OCaml rendering callback. It does not register application shortcuts.
  *)

  val text_input :
    ?enabled:('model, bool) Value.t ->
    ?placeholder:string ->
    ?on_submit:(string -> 'msg) ->
    value:('model, string) Value.t ->
    on_change:(string -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A single-line input. [on_change] receives the full text after each edit.
      [on_submit] receives the text when the user presses Enter, even if it did
      not change. Use UTF-8 with no NUL or line breaks. If the model replaces
      the text during an edit, the caret moves to the end. *)

  val search_input :
    ?enabled:('model, bool) Value.t ->
    ?placeholder:string ->
    ?on_submit:(string -> 'msg) ->
    value:('model, string) Value.t ->
    on_change:(string -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A single-line input with BUI's search icon and a default ["Search"]
      placeholder. Edit, submit, and model updates work as in [text_input]. The
      application decides how to use the query, such as filtering rows. *)

  val text_area :
    ?enabled:('model, bool) Value.t ->
    ?rows:int ->
    ?spans:('model, Text_span.t list) Value.t ->
    ?selection:('model, Text_selection.t) Value.t ->
    ?on_selection_change:(Text_selection.t -> 'msg) ->
    ?reveal:('model, Text_reveal.t option) Value.t ->
    value:('model, string) Value.t ->
    on_change:(string -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A multiline input. [rows] sets the natural height and defaults to 8. It
      must be in 1 to 4096. Use UTF-8 without NUL bytes, with ['\n'] for line
      breaks. [on_change] receives the full text. Enter inserts a line break
      instead of submitting. Without a model-controlled selection, a model text
      replacement during an edit moves the caret to the end of the text.

      A constant [selection] sets the initial selection only. A selection from
      the model requires [on_selection_change]. It applies after the text, so
      each offset must be a UTF-8 boundary in the resulting text, including its
      end. Invalid offsets raise [Invalid_argument]. Keep the model text and
      selection consistent when accepting or rejecting edits.

      [on_selection_change] receives at most one changed selection per native
      turn or offscreen input call. Its offsets refer to the final native text
      in that batch. Text edit messages arrive first. Mounting the widget and
      applying model changes do not send selection messages.

      [spans] can contain up to 4096 spans. Offsets must fall at UTF-8 character
      boundaries in the text, including its end, or the binding raises
      [Invalid_argument]. BUI paints backgrounds in list order. The last
      foreground color at a position wins. An empty list clears styling.

      A constant sets the starting spans. BUI shifts them as the user edits and
      clears them when it replaces the whole text, including on native undo. A
      model projection is pure and controls the spans after each message batch.
      The binding reapplies them after text changes, even if the span list is
      unchanged. Style writes do not send messages or move the caret.
      [on_change] still receives only text.

      [reveal] scrolls the text area's own viewport, without changing focus,
      selection, or the caret. It sends no messages. The binding applies a new
      request after text, spans, and selection. The offset must be a UTF-8
      boundary in the current text, including its end. An invalid offset raises
      [Invalid_argument]. Use [None] for no request. A retained equal request
      does not scroll again. An earlier request does not repeat on resize. BUI
      uses its current layout, so an initial reveal can put the line at the top
      before the widget has its final size. *)

  val dropdown :
    ?enabled:('model, bool) Value.t ->
    label:string ->
    equal:('choice -> 'choice -> bool) ->
    choices:('choice * string) list ->
    value:('model, 'choice) Value.t ->
    on_change:('choice -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Choose from a fixed, nonempty list of values and their display labels.
      [equal] must be a pure equality test. Values must be distinct under
      [equal] and their display labels must also be distinct. A display label
      cannot be empty or a single hyphen. The selected value must match one of
      the choices. [on_change] receives the value, not an index. *)

  type orientation = Horizontal | Vertical

  type scroll_request =
    | Move_to of float
    | Scroll_units of int
    | Scroll_pages of int
        (** [Move_to] requests a new first fraction. Positive unit and page
            counts request movement toward the end. The application decides how
            far a unit or page moves its content. *)

  val scrollbar :
    ?enabled:('model, bool) Value.t ->
    ?orientation:orientation ->
    range:('model, float * float) Value.t ->
    on_scroll:(scroll_request -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A stand-alone scrollbar, vertical by default. The range gives the first
      and last visible fractions of the content. It must satisfy
      [0 <= first <= last <= 1]. Input sends requests to [on_scroll] but does
      not move content or change the range. Use {!Value.from_model} to move the
      thumb when the model accepts a request. *)

  val segmented :
    ?enabled:('model, bool) Value.t ->
    ?orientation:orientation ->
    label:string ->
    equal:('choice -> 'choice -> bool) ->
    choices:('choice * string) list ->
    value:('model, 'choice) Value.t ->
    on_change:('choice -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Show a fixed, nonempty list of choices as joined buttons. The default
      orientation is [Horizontal]. The group label can be empty. The choice
      labels must be nonempty and distinct. Values must be distinct under the
      pure test [equal], and [value] must match one of them. Selecting a
      different button sends its value to [on_change]. A selection from the
      model does not send a message. *)

  val radio_group :
    ?enabled:('model, bool) Value.t ->
    ?orientation:orientation ->
    equal:('choice -> 'choice -> bool) ->
    choices:('choice * string) list ->
    value:('model, 'choice) Value.t ->
    on_change:('choice -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A fixed, nonempty list of native radio buttons, vertical by default.
      Values must be distinct under the pure test [equal]. Labels must be
      nonempty and distinct, and [value] must match one choice. The group keeps
      exactly one selected button. Clicking another button sends its value.
      Selecting the same button or changing the value from the model does not
      send a message. Native undo does not clear the selection. *)

  val list_view :
    ?enabled:('model, bool) Value.t ->
    ?rows:int ->
    ?icon_of:('item -> Icon.t option) ->
    ?on_rename:('item -> string -> 'msg) ->
    equal:('item -> 'item -> bool) ->
    items:('item * string) list ->
    value:('model, 'item) Value.t ->
    on_change:('item -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A scrollable single-selection list. [items] must be nonempty, with
      distinct values under the pure test [equal]. [value] must match a row.
      Labels must be nonempty but can repeat. The binding calls [icon_of] once
      per item when you describe the list. Return [None] for no icon. The
      requested height is [rows] (1 to 4096, default 5). Choosing a different
      row sends its value to [on_change]. A double click or F2 edits a row label
      in BUI. [on_rename] gets that row's value and new label. Renaming does not
      change its value. *)

  val keyed_list_view :
    ?enabled:('model, bool) Value.t ->
    ?rows:int ->
    ?icon_of:('item -> Icon.t option) ->
    key:('item -> string) ->
    items:('model -> ('item * string) list) ->
    selected:('model, 'item option) Value.t ->
    on_change:('item option -> 'msg) ->
    on_rename:('item -> string -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A native list whose contents come from the model. [items] can be empty.
      Each item must have a distinct stable [key] and a nonempty single-line
      UTF-8 label. [items], [key], and [icon_of] must be pure. The binding reads
      them at mount and after message batches. [rows] is the requested height in
      rows (1 to 4096, default 5).

      A selection from the model must be [None] or match a key in the new list.
      A constant selection is initial-only. Native selection follows a retained
      key and clears when the key leaves. The binding sends selection and rename
      messages for the values at input time. Model changes send no message. A
      newly selected model key scrolls into view.

      To accept a native rename, update the model label. Leaving the old label
      rejects the rename. Replacing the edited label cancels the draft.
      Inserting, removing, or moving rows cancels an unfinished rename and
      clears the list's native selection undo history. Other label changes leave
      the draft intact. *)

  val grid_view :
    ?rows:int ->
    ?icon_of:('item -> Icon.t option) ->
    ?on_activate:('item -> 'msg) ->
    equal:('item -> 'item -> bool) ->
    items:('item * string * Color.t option) list ->
    value:('model, 'item) Value.t ->
    on_change:('item -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A scrollable grid of tiles. Each item pairs a value and label with an
      optional color preview. If the color is [None] or has zero alpha, BUI
      draws the icon from [icon_of], or leaves the preview blank. The binding
      calls [icon_of] once per item when you describe the grid. Items must be
      nonempty and distinct under the pure test [equal]. Labels must be nonempty
      but can repeat. [value] must match an item. [rows] requests the height in
      tile rows (1 to 4096, default 2). Click or use the arrow keys to change
      the selection. A double-click or Enter over the grid sends the item's
      value to [on_activate], if given. A selection from the model does not send
      a message or scroll the grid. *)

  val keyed_grid_view :
    ?enabled:('model, bool) Value.t ->
    ?rows:int ->
    ?icon_of:('item -> Icon.t option) ->
    ?on_activate:('item -> 'msg) ->
    key:('item -> string) ->
    items:('model -> ('item * string * Color.t option) list) ->
    selected:('model, 'item option) Value.t ->
    on_change:('item option -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A native grid whose tiles come from the model. [items] can be empty. Each
      value has a distinct stable [key] and a nonempty single-line UTF-8 label.
      [items], [key], and [icon_of] must be pure. The binding reads them and the
      color previews at mount and after message batches. An absent or
      transparent color uses the optional icon, as in [grid_view]. [rows]
      requests a height in tile rows (1 to 4096, default 2).

      A model selection must be [None] or match a key in the new grid. A
      constant selection is initial-only. Selection follows a retained key and
      clears if it leaves. Changing the model does not send a message or scroll
      to the selected tile. The view returns to the top if the number of tiles
      decreases. A change to the key order clears native selection undo for the
      grid.

      Both callbacks use the item values at input time. [on_activate] receives
      the tile after a double-click or Enter. With no selection, Enter does not
      send a message. *)

  val tree_view :
    ?enabled:('model, bool) Value.t ->
    ?rows:int ->
    ?columns:('model, 'item) Tree.Column.t list ->
    ?toggles:('model, 'item, 'msg) Tree.Toggle.t list ->
    ?label_header:string ->
    ?label_of:('model -> 'item -> string) ->
    ?icon_of:('model -> 'item -> Icon.t option) ->
    ?on_rename:('item -> string -> 'msg) ->
    ?expanded_of:('model -> 'item -> bool) ->
    ?on_expansion_change:('item -> bool -> 'msg) ->
    key:('item -> string) ->
    roots:'item Tree.t list ->
    selected:('model, 'item option) Value.t ->
    on_change:('item -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A native tree with fixed items. [key] must give each item a distinct,
      stable string. The requested height is [rows] (1 to 4096, default 8).
      [selected] can be [None] or match an item key. A model selection does not
      expand a branch or scroll the view. Selection and rename messages refer to
      the item, not its visible row.

      Without [expanded_of], [on_expansion_change] reports native changes in
      order. Recursive input reports only the branch acted on, and only if its
      state changed. With [expanded_of], a pure model projection controls each
      item's expansion at mount and after message batches. Supply
      [on_expansion_change] to receive changes and accept or reject them. Each
      changed branch, including a descendant, reports its final state once per
      native turn or offscreen input call. These messages follow other native
      events and put parents before their children. Model changes send no
      messages. A model write that changes a branch's expansion cancels an
      unfinished rename.

      [columns] adds up to 15 read-only text columns. Headers are nonempty and
      distinct, including [label_header] (default ["Name"] when columns exist).
      With no columns or explicit label header, the tree stays headerless.
      [label_of] controls labels from the model and requires [on_rename]. Accept
      a rename by updating that projection, or return the old model to reject
      it. Programmatic label replacement cancels that item's rename. Updating
      other labels or column values preserves the active editor. [toggles] adds
      up to four icon columns at the right edge. Clicking or dragging changes
      booleans without changing selection. Each change retains its item, column,
      and boolean across later input. BUI v0.6.0 does not reserve toggle width
      when drawing text-column headers, so combined views can have misaligned
      headings. Item structure remains fixed.

      [icon_of] is a pure projection that reads each row icon at mount and after
      message batches, including for collapsed items. [None] removes the icon.
      Changes send no messages and do not affect selection or a rename. Without
      [icon_of], the icon comes from the item's description. *)

  val keyed_tree_view :
    ?enabled:('model, bool) Value.t ->
    ?rows:int ->
    ?columns:('model, 'item) Tree.Column.t list ->
    ?toggles:('model, 'item, 'msg) Tree.Toggle.t list ->
    ?label_header:string ->
    ?label_of:('model -> 'item -> string) ->
    ?icon_of:('model -> 'item -> Icon.t option) ->
    ?on_rename:('item -> string -> 'msg) ->
    ?expanded_of:('model -> 'item -> bool) ->
    ?on_expansion_change:('item -> bool -> 'msg) ->
    key:('item -> string) ->
    roots:('model -> 'item Tree.t list) ->
    selected:('model, 'item option) Value.t ->
    on_change:('item -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Read a forest at mount and after message batches. Keys are unique across
      the forest and identify native items through insertion, reordering, and
      reparenting. Descriptions initialize new keys only. Retained keys keep any
      icons, labels, flags, or expansion state that the model does not control.
      [icon_of], [expanded_of], and [on_expansion_change] work as in
      [tree_view]. Use [label_of], columns, and toggles for other
      model-controlled contents. Structural changes cancel an active rename
      without submitting it. Removing a key discards its native state; returning
      that key creates a new item. A model-selected key must exist in the new
      forest. Constant selection is initial-only; native selection survives for
      retained keys and clears on removal, without a message. Callbacks receive
      the latest declared value for their key. Root and projection functions
      must be pure. *)

  val tabs :
    equal:('page -> 'page -> bool) ->
    pages:('page * string * ('model, 'msg) element) list ->
    selected:('model, 'page) Value.t ->
    on_change:('page -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A nonempty fixed list of pages. Each entry gives a value, a title, and a
      child. Values must be distinct under the pure test [equal], and titles
      must be nonempty and distinct. [selected] must match a page. [on_change]
      receives the page value when native input selects a new page. Hidden pages
      stay mounted, but leaving a page ends its edit. *)

  val side_tabs :
    equal:('page -> 'page -> bool) ->
    pages:('page * string * Icon.t * ('model, 'msg) element) list ->
    selected:('model, 'page) Value.t ->
    on_change:('page -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Like [tabs], but each entry also gives an icon. BUI draws the icons in a
      strip on the left and shows the titles on hover. Click an icon or scroll
      over the strip to switch pages. The requested size follows the selected
      page rather than the largest page. *)

  val swatch :
    ?enabled:('model, bool) Value.t ->
    label:string ->
    value:('model, Color.t) Value.t ->
    on_change:(Color.t -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A color sample that opens BUI's picker. [on_change] receives the color at
      each edit. Accepting an edit can leave the picker open. Replacing the
      color from the model closes its picker. *)

  val color_ramp :
    ?enabled:('model, bool) Value.t ->
    ?interpolation:('model, Ramp.interpolation) Value.t ->
    value:('model, Ramp.t) Value.t ->
    on_change:(Ramp.t -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A native gradient editor. Click to select a stop, drag to move it, use
      Ctrl+click to add a stop, and press Delete to remove the active stop.
      [on_change] receives the stop values and active index at the time of each
      selection or edit. Model updates do not send messages. [interpolation]
      defaults to [Ramp.Linear]. It controls rendering and the sampled color of
      a new stop. Changing it preserves the stops and active index. *)

  val curve :
    ?enabled:('model, bool) Value.t ->
    value:('model, Curve.t) Value.t ->
    on_change:(Curve.t -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A native single-channel curve editor. Drag points to move them. Click near
      the curve, or Ctrl+click anywhere, to add a point. Delete removes the
      selected point while at least two remain. Each change receives an
      independent snapshot. Selecting a point alone sends no message. Model
      writes clear the native selection. In BUI v0.6.0, insertion near the curve
      can use a different height from the visible curve. Drag the new point to
      place it, or Ctrl+click away from the curve to use the pointer height. *)

  type curve_channel = Combined | Red | Green | Blue

  val color_curves :
    ?enabled:('model, bool) Value.t ->
    combined:('model, Curve.t) Value.t ->
    red:('model, Curve.t) Value.t ->
    green:('model, Curve.t) Value.t ->
    blue:('model, Curve.t) Value.t ->
    channel:('model, curve_channel) Value.t ->
    on_change:(curve_channel -> Curve.t -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Four native curves with one editable channel. Each change reports its
      channel and an independent point snapshot. Select [channel] from the
      model, for example with radio buttons. Selection and model writes send no
      messages. A channel change or a model write to any curve clears the
      selected point. Native editing and insertion limits match [curve]. *)

  val direction :
    ?enabled:('model, bool) Value.t ->
    value:('model, Direction.t) Value.t ->
    on_change:(Direction.t -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** A native direction sphere. Click or drag to choose a direction with
      nonnegative z. Positive x points right and positive y points up. Model
      values can use either sign of z. Each edit sends a snapshot. Model updates
      do not send messages. *)

  val histogram : ('model, Histogram.t) Value.t -> ('model, 'msg) element
  (** A read-only native histogram. Model updates can change the bin count and
      switch between single-channel and RGB data. *)

  val image :
    ?fit:Image.fit ->
    ?width:int ->
    ?height:int ->
    ('model, Image.t) Value.t ->
    ('model, 'msg) element
  (** Display pixels in the box assigned by BUI. The default fit is
      {!Image.Contain}. Optional dimensions request a layout size from 1 to 4096
      pixels. If omitted, the request comes from the source size. Reuse an image
      value to skip the native copy on model updates. *)

  val file_browser :
    ?directory:string ->
    ?filters:File_filter.t list ->
    on_result:(string option -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Browse directories and choose one existing file. [directory] sets the
      initial directory, which defaults to the working directory. The path must
      not contain NUL bytes and must be shorter than 4096 bytes. Nonempty
      [filters] show a chooser with the first filter selected. Filter labels
      must be distinct. Filters affect the file listing only. A user can still
      type the name of a file that does not match. [on_result] receives
      [Some path] when the user confirms a file, or [None] after canceling. The
      widget does not read the file or close the window. It does not save recent
      directories or bookmarks. Mounting requires a C kit with [BUI_FILEBROWSER]
      enabled. *)

  val file_browser_multiple :
    ?directory:string ->
    ?filters:File_filter.t list ->
    on_result:(string list option -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Like [file_browser], but the user can select several files. Confirming
      sends [Some paths] with a nonempty list in the browser's listing order.
      One selected file gives a one-element list. Canceling sends [None]. *)

  val directory_browser :
    ?directory:string ->
    on_result:(string option -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Like [file_browser], but only directories appear in the list. Confirming
      sends [Some path] for the selected directory, or for the current directory
      if none is selected. Canceling sends [None]. *)

  val save_file_browser :
    ?directory:string ->
    ?suggested_name:string ->
    ?filters:File_filter.t list ->
    on_result:(string option -> 'msg) ->
    unit ->
    ('model, 'msg) element
  (** Like [file_browser], but the path need not exist. Confirming does not
      create or overwrite the chosen file. [suggested_name] sets the initial
      name in the file name field. It must be nonempty UTF-8 shorter than 4096
      bytes, with no path separators, leading tilde, line breaks, or NUL bytes.
      It cannot be ["."] or [".."]. Filters only change the listing. *)

  val panel :
    title:string ->
    expanded:('model -> bool) ->
    on_toggle:'msg ->
    ('model, 'msg) element ->
    ('model, 'msg) element
  (** A collapsible panel with one body. Clicking the header sends [on_toggle].
      The model decides whether the body opens or closes. Closing hides the body
      and clears its keyboard focus without removing it. The body keeps its
      values when it opens again. *)

  val progress : ('model, float) Value.t -> ('model, 'msg) element
  (** The fraction must be finite and between 0 and 1, inclusive. *)

  val meter :
    ?low:float ->
    ?high:float ->
    ?optimum:float ->
    min:float ->
    max:float ->
    ('model, float) Value.t ->
    ('model, 'msg) element
  (** A read-only gauge with BUI's threshold colors. The limits and their
      difference must be finite, with [min < max]. The reading and optimum must
      be within the limits. Thresholds satisfy [min <= low <= high <= max]. They
      default to the limits, and the optimum defaults to the midpoint. The meter
      does not send messages. *)
end

module App : sig
  type 'model action = Continue of 'model | Quit

  module Inbox : sig
    type 'msg t

    val post : 'msg t -> 'msg -> bool
    (** Queue a message from any OCaml thread or domain. Return false if the
        inbox is closed. A successful post is not a delivery guarantee: closing
        the session drops any messages still in the queue. *)
  end

  val run :
    ?gpu:bool ->
    ?theme:('model, Theme.t) Value.t ->
    ?font_size:('model, float) Value.t ->
    ?shortcuts:(Shortcut.t * 'msg) list ->
    ?timers:('model Timer.t * 'msg) list ->
    ?on_ready:('msg Inbox.t -> unit) ->
    ?on_resize:(width:int -> height:int -> 'msg) ->
    ?on_close_request:'msg ->
    ?on_focus_change:(bool -> 'msg) ->
    title:string ->
    width:int ->
    height:int ->
    init:'model ->
    update:('model -> 'msg -> 'model action) ->
    ('model, 'msg) element ->
    unit
  (** Run one native window on the main thread, until it closes or [update]
      returns [Quit]. Linux/X11 is the supported window host. Starting while
      another window or offscreen session is active raises [Invalid_argument].
      Width and height are in logical pixels (1 to 4096). The title must be
      valid UTF-8 without NUL bytes. Invalid titles raise [Invalid_argument]
      before a window opens. Omit [gpu] and [theme] for the BUI defaults. An
      explicit theme applies only to this session. [font_size] overrides the
      default text size in points, separate from display scaling. It must be
      finite and in 6 to 14. Invalid values raise [Invalid_argument] at mount or
      model refresh. The explicit size takes precedence over theme changes. BUI
      retains focus and updates layout and drawing. The binding restores the
      previous size when the session ends, including on an exception. At most 64
      distinct [shortcuts] send typed messages after BUI gives editors, popups,
      and widgets priority. Duplicate or excess shortcuts raise
      [Invalid_argument]. Up to 16 [timers] queue typed messages after native
      input returns. Enabled timers start after the window opens, before
      [on_ready]. All timers end with the session. Offscreen views do not run
      window timers. A missing window host raises [Failure]. An exception from
      user code leaves the loop and frees the window. [on_ready] receives the
      session inbox on the UI thread after the window opens. Return promptly
      from this function so the loop can run. [on_resize] sends a message for
      the initial window size and for later changes. It receives the size
      reported by the native host, in pixels on X11. Intermediate sizes within
      one native turn can be skipped. If you set [on_close_request], a native
      close request sends that message instead of closing the window. Return
      [Quit] from [update] to close it. [on_focus_change] receives [true] when
      the native window gains keyboard focus and [false] when it loses focus. It
      reports only native notifications and skips repeats. *)
end

module Offscreen : sig
  type ('model, 'msg) t

  type key =
    | Text of string
    | Chord of Shortcut.t
    | Enter
    | Escape
    | Tab
    | Backspace
    | Delete
    | F2
    | Left
    | Right
    | Up
    | Down
    | Home
    | End

  type scroll_delta = Notches of int | Pixels of float

  val with_view :
    ?theme:('model, Theme.t) Value.t ->
    ?font_size:('model, float) Value.t ->
    ?shortcuts:(Shortcut.t * 'msg) list ->
    width:int ->
    height:int ->
    init:'model ->
    update:('model -> 'msg -> 'model App.action) ->
    ('model, 'msg) element ->
    (('model, 'msg) t -> 'a) ->
    'a
  (** Mount a view without a display, at scale 1. Each dimension must be in 1 to
      4096 pixels. Use the view only during the given function, on the thread
      that loaded [Bui]. Do not nest sessions or call back into the view from
      [update]. The optional [theme], [font_size], and [shortcuts] work as in
      {!App.run}.

      If sending input or processing a batch raises an exception, the view
      becomes unusable. Rejected input arguments do not invalidate the view.
      After [App.Quit], the input functions and [inbox] raise
      [Invalid_argument], but the function can still read the model and draw the
      view. *)

  val model : ('model, 'msg) t -> 'model

  val inbox : ('model, 'msg) t -> 'msg App.Inbox.t
  (** Get the inbox on the UI thread. Only {!App.Inbox.post} can run on another
      thread or domain. The inbox closes on [App.Quit], when input invalidates
      the view, or when the function passed to {!with_view} ends. *)

  val flush : ('model, 'msg) t -> unit
  (** Dispatch a snapshot of posted messages without sending input. Input calls
      also take such a snapshot and deliver native messages first. Messages
      posted during an update wait for the next batch. *)

  val resize : ('model, 'msg) t -> width:int -> height:int -> unit
  (** Change the raster size and redraw without remounting the widgets. Each
      dimension must be in 1 to 4096 pixels. Resizing does not call [update] or
      drain posted messages. A request for the current size does nothing. *)

  val render : ('model, 'msg) t -> int
  (** Draw changed regions and return their count. *)

  val rgb : ('model, 'msg) t -> bytes
  (** Render, then return a copy of the pixels as packed RGB bytes, in rows from
      top to bottom. Each pixel takes three bytes. *)

  val click : ('model, 'msg) t -> x:int -> y:int -> unit
  (** Click inside the raster. Coordinates are pixels from the top left. See
      {!with_view} for input and session rules. *)

  val drag : ('model, 'msg) t -> from:int * int -> to_:int * int -> unit
  (** Press at [from], move to [to_], and release. Both points must be inside
      the raster. Coordinates and session rules are the same as for [click]. *)

  val move_pointer : ('model, 'msg) t -> x:int -> y:int -> unit
  (** Move the pointer without pressing a button. Coordinates and session rules
      are the same as for [click]. *)

  val context_menu : ('model, 'msg) t -> x:int -> y:int -> unit
  (** Send a right click to request BUI's context menu at the point. Coordinates
      and session rules are the same as for [click]. *)

  val scroll :
    ?ctrl:bool -> ('model, 'msg) t -> x:int -> y:int -> scroll_delta -> unit
  (** Send one vertical scroll event at a point inside the raster. Positive
      deltas scroll toward the bottom. Negative deltas scroll toward the top.
      [Notches] sends a wheel delta. [Pixels] sends a precise delta, and BUI can
      accumulate fractions of a pixel. Set [ctrl] to simulate holding Ctrl.
      Deltas must be finite and in -4096 to 4096. Zero sends no scroll event but
      still delivers posted messages. The same rules for [App.Quit] and
      exceptions apply. *)

  val keys : ('model, 'msg) t -> key list -> unit
  (** Send keyboard input in order. [Chord] sends a key with its modifiers but
      no typed text. [Text] takes UTF-8 with no NUL or line breaks. Use [click]
      to focus a text field or open a dropdown first. The view delivers the
      resulting messages as one batch. The same rules for [App.Quit] and
      exceptions apply. *)
end

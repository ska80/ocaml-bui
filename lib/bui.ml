module Native = struct
  type session

  type node

  type image_fit = Contain | Cover | Fill | Center | Scale_down

  type image_decode =
    | Invalid_data
    | Image_limit
    | Disabled_gif
    | Decoded of int * int * string
  [@@warning "-37"]

  type menu_entry =
    | Menu_separator
    | Menu_action of string * bool * int * string * int
    | Menu_submenu of string * bool * int * menu_entry array

  type _ event_kind =
    | Click : unit event_kind
    | Number_change : float event_kind
    | Text_change : string event_kind
    | Submit : string event_kind
    | Tab_change : float event_kind
    | Color_change : Float.Array.t event_kind
    | Row_rename : (int * string) event_kind
    | Tree_select : int event_kind
    | Grid_activate : float event_kind
    | Tree_expansion : (int * bool) event_kind
    | File_result : string option event_kind
    | File_results : string list option event_kind
    | Scroll_request : (int * float) event_kind
    | Radio_pick : unit event_kind
    | Ramp_change : (int * Float.Array.t) event_kind
    | Curve_change : (int * Float.Array.t) event_kind
    | Tree_toggle : (int * int * bool) event_kind
    | Key_capture : (string * int) event_kind
    | Text_selection : (int * int) event_kind
    | Window_resize : (int * int) event_kind
    | Window_focus : bool event_kind

  (* Only the C stubs construct these events. *)
  type event =
    | Empty
    | Clicked of int
    | Number of int * float
    | Text of int * string
    | Color of int * Float.Array.t
    | Rename of int * int * string
    | Index of int * int
    | Expanded of int * int * bool
    | Resized of int * int * int
    | Focused of int * bool
    | Scroll_requested of int * int * float
    | Ramp_changed of int * int * Float.Array.t
    | Curve_changed of int * int * Float.Array.t
    | Tree_toggled of int * int * int * bool
    | Key_captured of int * string * int
    | Selection_changed of int * int * int
  [@@warning "-37"]

  external version : unit -> string = "ocaml_bui_version"

  external icon_id : string -> int = "ocaml_bui_icon_id"

  external create : unit -> session = "ocaml_bui_create"

  external destroy : session -> unit = "ocaml_bui_destroy"

  external set_theme : session -> bool -> unit = "ocaml_bui_set_theme"

  external set_font_size : session -> float -> unit = "ocaml_bui_set_font_size"

  external node : session -> node option -> string -> node = "ocaml_bui_node"

  external remove : node -> unit = "ocaml_bui_remove"

  external move : node -> node -> int -> unit = "ocaml_bui_move"

  external set_number : node -> string -> float -> unit = "ocaml_bui_set_number"

  external set_text : node -> string -> string -> unit = "ocaml_bui_set_text"

  external set_text_value : session -> node -> string -> unit
    = "ocaml_bui_set_text_value"

  type text_span = int * int * Float.Array.t option * Float.Array.t option

  external set_text_spans : node -> text_span array -> unit
    = "ocaml_bui_set_text_spans"

  external set_items : node -> string array -> unit = "ocaml_bui_set_items"

  external set_view_items : node -> string array -> reordered:bool -> unit
    = "ocaml_bui_set_view_items"

  external set_icons : node -> string array -> unit = "ocaml_bui_set_icons"

  external file_filters : node -> string array -> unit
    = "ocaml_bui_file_filters"

  external grid_colors : node -> Float.Array.t option array -> unit
    = "ocaml_bui_grid_colors"

  external set_swatch : node -> Float.Array.t -> unit = "ocaml_bui_set_swatch"

  external set_label_color : node -> Float.Array.t -> unit
    = "ocaml_bui_set_label_color"

  external set_direction : node -> Float.Array.t -> unit
    = "ocaml_bui_set_direction"

  external set_ramp : node -> Float.Array.t -> int -> unit
    = "ocaml_bui_set_ramp"

  external set_curve : node -> int -> Float.Array.t -> unit
    = "ocaml_bui_set_curve_channel"

  external set_histogram : node -> Float.Array.t -> int -> unit
    = "ocaml_bui_set_histogram"

  external request_size : node -> int -> int -> unit = "ocaml_bui_request_size"

  external image_layout : node -> image_fit -> int -> int -> unit
    = "ocaml_bui_image_layout"

  external set_image : node -> int -> int -> string -> unit
    = "ocaml_bui_set_image"

  external decode_image : string -> int -> int -> image_decode
    = "ocaml_bui_decode_image"

  external select_tab : node -> int -> unit = "ocaml_bui_select_tab"

  external select_list_row : node -> int -> unit = "ocaml_bui_select_list_row"

  external tree_items : node -> (string * bool * int * int) array -> unit
    = "ocaml_bui_tree_items"

  external reconcile_tree :
    node -> (int * string * bool * int * int) array -> unit
    = "ocaml_bui_reconcile_tree"

  external select_tree_item : node -> int -> unit = "ocaml_bui_select_tree_item"

  external tree_headers : node -> string array -> unit
    = "ocaml_bui_tree_headers"

  external set_tree_label : node -> int -> string -> unit
    = "ocaml_bui_set_tree_label"

  external set_tree_icons : node -> int array -> unit
    = "ocaml_bui_set_tree_icons"

  external set_tree_expansion : node -> bool array -> unit
    = "ocaml_bui_set_tree_expansion"

  external watch_tree_expansion : session -> node -> int -> unit
    = "ocaml_bui_watch_tree_expansion"

  external set_tree_values : node -> int -> string array -> unit
    = "ocaml_bui_set_tree_values"

  external set_tree_toggle : node -> int -> int -> bool -> unit
    = "ocaml_bui_set_tree_toggle"

  external listen : node -> 'a event_kind -> int -> unit = "ocaml_bui_listen"

  external next_event : session -> event = "ocaml_bui_next_event"

  external context : session -> unit = "ocaml_bui_context"

  external bind_shortcuts : session -> (string * int) array -> unit
    = "ocaml_bui_bind_shortcuts"

  external menu_items : node -> menu_entry array -> int -> unit
    = "ocaml_bui_menu_items"

  external open_window : session -> string -> int -> int -> bool option -> unit
    = "ocaml_bui_open_window"

  external watch_window_size : session -> int -> unit
    = "ocaml_bui_watch_window_size"

  external watch_window_close : session -> int -> unit
    = "ocaml_bui_watch_window_close"

  external watch_window_focus : session -> int -> unit
    = "ocaml_bui_watch_window_focus"

  external bind_timers : session -> (int * bool * int) array -> unit
    = "ocaml_bui_bind_timers"

  external timer_enabled : session -> int -> bool -> unit
    = "ocaml_bui_timer_enabled"

  external init_key_capture : session -> node -> unit
    = "ocaml_bui_init_key_capture"

  external set_key_capture : node -> string -> int -> unit
    = "ocaml_bui_set_key_capture"

  external set_text_selection : node -> int -> int -> unit
    = "ocaml_bui_set_text_selection"

  external reveal_text : node -> int -> unit = "ocaml_bui_reveal_text"

  external watch_text_selection : session -> node -> int -> unit
    = "ocaml_bui_watch_text_selection"

  external sample_input_state : session -> notify:bool -> unit
    = "ocaml_bui_sample_input_state"

  external window_open : session -> bool = "ocaml_bui_window_open"

  external clipboard_get : session -> string option = "ocaml_bui_clipboard_get"

  external clipboard_set : session -> string -> unit = "ocaml_bui_clipboard_set"

  external wait : session -> unit = "ocaml_bui_wait"

  external inbox_enable : unit -> unit = "ocaml_bui_inbox_enable"

  external inbox_wake : session -> unit = "ocaml_bui_inbox_wake"

  external inbox_clear : session -> unit = "ocaml_bui_inbox_clear"

  external open_raster : session -> int -> int -> unit = "ocaml_bui_open_raster"

  external resize_raster : session -> int -> int -> unit
    = "ocaml_bui_resize_raster"

  external raster_contains : session -> int -> int -> bool
    = "ocaml_bui_raster_contains"
  [@@noalloc]

  external render : session -> int = "ocaml_bui_render"

  external rgb : session -> bytes = "ocaml_bui_rgb"

  external gesture : session -> int -> int -> int -> int -> unit
    = "ocaml_bui_gesture"

  external move_pointer : session -> int -> int -> unit
    = "ocaml_bui_move_pointer"

  external context_menu : session -> int -> int -> unit
    = "ocaml_bui_context_menu"

  external wheel : session -> int -> int -> int -> bool -> unit
    = "ocaml_bui_wheel"

  external scroll_px : session -> int -> int -> float -> bool -> unit
    = "ocaml_bui_scroll_px"

  external key : session -> string -> string -> int -> unit = "ocaml_bui_key"
end

let version = Native.version

module Value = struct
  type ('model, 'a) t = Const of 'a | From_model of ('model -> 'a)

  let const x = Const x

  let from_model f = From_model f

  let map f = function
    | Const value -> Const (f value)
    | From_model project -> From_model (fun model -> f (project model))

  let map2 f left right =
    match (left, right) with
    | Const left, Const right -> Const (f left right)
    | Const left, From_model right ->
        From_model (fun model -> f left (right model))
    | From_model left, Const right ->
        From_model (fun model -> f (left model) right)
    | From_model left, From_model right ->
        From_model
          (fun model ->
            let left = left model in
            let right = right model in
            f left right)
end

module Theme = struct
  type t = Dark | Light
end

let invalid what = invalid_arg ("Bui: " ^ what)

(* Keep process-wide BUI state on the thread that loaded this module. *)
let ui_domain = Domain.self ()

let ui_thread = Thread.id (Thread.self ())

let check_thread () =
  if Domain.self () <> ui_domain || Thread.id (Thread.self ()) <> ui_thread then
    invalid "Use BUI on the thread that loaded the module."

module Icon = struct
  type t = { id : int; name : string }

  let of_name name =
    check_thread ();
    if String.contains name '\000' then None
    else
      match Native.icon_id name with
      | 0 -> None
      | id -> Some { id; name }

  let name icon = icon.name

  let optional_name = function
    | None -> ""
    | Some icon -> icon.name

  let optional_id = function
    | None -> 0
    | Some icon -> icon.id

  let install node = function
    | None -> ()
    | Some icon -> Native.set_number node "icon" (float_of_int icon.id)
end

module Shortcut = struct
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

  type t = { keysym : string; modifiers : int; combo : string }

  let make ?(ctrl = false) ?(shift = false) ?(alt = false) key =
    let keysym =
      match key with
      | Letter c ->
          let c = Char.lowercase_ascii c in
          if c < 'a' || c > 'z' then
            invalid "Shortcut letters must be ASCII A to Z.";
          String.make 1 c
      | Digit n ->
          if n < 0 || n > 9 then invalid "Shortcut digits must be in 0 to 9.";
          if shift then invalid "Shortcut digits do not support Shift.";
          string_of_int n
      | Function n ->
          if n < 1 || n > 12 then
            invalid "Shortcut function keys must be in F1 to F12.";
          "F" ^ string_of_int n
      | Escape -> "Escape"
      | Enter -> "Return"
      | Tab -> if shift then "ISO_Left_Tab" else "Tab"
      | Backspace -> "BackSpace"
      | Delete -> "Delete"
      | Insert -> "Insert"
      | Space -> "space"
      | Left -> "Left"
      | Right -> "Right"
      | Up -> "Up"
      | Down -> "Down"
      | Home -> "Home"
      | End -> "End"
      | Page_up -> "Prior"
      | Page_down -> "Next"
      | Named name ->
          let length = String.length name in
          if
            length < 1 || length > 31
            || not
                 (String.for_all
                    (fun c -> c >= '!' && c <= '~' && (c <> '+' || name = "+"))
                    name)
          then
            invalid
              "Native key names need 1 to 31 printable ASCII bytes without \
               spaces or embedded +.";
          if shift && String.lowercase_ascii name = "tab" then "ISO_Left_Tab"
          else name
    in
    let modifiers =
      (if ctrl then 1 else 0)
      lor (if shift then 2 else 0)
      lor if alt then 4 else 0
    in
    let combo =
      (if ctrl then "ctrl+" else "")
      ^ (if shift then "shift+" else "")
      ^ (if alt then "alt+" else "")
      ^ String.lowercase_ascii keysym
    in
    { keysym; modifiers; combo }

  let label t =
    let prefix bit text = if t.modifiers land bit <> 0 then text else "" in
    let key =
      match String.lowercase_ascii t.keysym with
      | "return" -> "Enter"
      | "escape" -> "Escape"
      | "backspace" -> "Backspace"
      | "iso_left_tab" | "tab" -> "Tab"
      | "space" -> "Space"
      | "prior" -> "Page Up"
      | "next" -> "Page Down"
      | "left" -> "Left"
      | "right" -> "Right"
      | "up" -> "Up"
      | "down" -> "Down"
      | "home" -> "Home"
      | "end" -> "End"
      | "delete" -> "Delete"
      | "insert" -> "Insert"
      | _ when String.length t.keysym = 1 -> String.uppercase_ascii t.keysym
      | _ -> t.keysym
    in
    prefix 1 "Ctrl+" ^ prefix 2 "Shift+" ^ prefix 4 "Alt+" ^ key

  let equal left right = left.combo = right.combo

  let of_native keysym modifiers =
    if modifiers < 0 || modifiers > 7 then
      failwith "Bui: Invalid captured key modifiers.";
    make
      ~ctrl:(modifiers land 1 <> 0)
      ~shift:(modifiers land 2 <> 0)
      ~alt:(modifiers land 4 <> 0)
      (Named keysym)
end

module Timer = struct
  type 'model t = {
    milliseconds : int;
    repeat : bool;
    enabled : ('model, bool) Value.t;
  }

  let make repeat ?(enabled = Value.const true) ~milliseconds () =
    if milliseconds < 1 || Int64.of_int milliseconds > 2_147_483_647L then
      invalid "Timer delays must be in 1 to 2147483647 milliseconds.";
    { milliseconds; repeat; enabled }

  let after ?enabled ~milliseconds () = make false ?enabled ~milliseconds ()

  let every ?enabled ~milliseconds () = make true ?enabled ~milliseconds ()
end

module Color = struct
  (* The native picker uses single-precision channels. Keep that precision
     in the model so accepting a color never looks like a replacement. *)
  type t = Float.Array.t

  let valid x = 0. <= x && x <= 1.

  let channel x =
    if not (valid x) then invalid "Color channels must be finite and in 0 to 1.";
    Int32.float_of_bits (Int32.bits_of_float x)

  let rgba ~r ~g ~b ~a =
    Float.Array.of_list [ channel r; channel g; channel b; channel a ]

  let rgb ~r ~g ~b = rgba ~r ~g ~b ~a:1.

  let channels color =
    let get = Float.Array.get color in
    (get 0, get 1, get 2, get 3)

  let equal (left : t) (right : t) = left = right

  let of_native channels =
    if not (Float.Array.for_all valid channels) then
      failwith "Bui: The C kit returned an invalid color.";
    channels
end

module Direction = struct
  type t = Float.Array.t

  let make ~x ~y ~z =
    if not (Float.is_finite x && Float.is_finite y && Float.is_finite z) then
      invalid "Direction coordinates must be finite.";
    (* Scale first so normalization handles both huge and tiny inputs. *)
    let scale = max (abs_float x) (max (abs_float y) (abs_float z)) in
    if scale = 0. then invalid "A direction must not be the zero vector.";
    let x = x /. scale and y = y /. scale and z = z /. scale in
    let length = sqrt ((x *. x) +. (y *. y) +. (z *. z)) in
    let channel v = Int32.float_of_bits (Int32.bits_of_float (v /. length)) in
    Float.Array.of_list [ channel x; channel y; channel z; 1. ]

  let coordinates direction =
    let get = Float.Array.get direction in
    (get 0, get 1, get 2)

  let equal (left : t) (right : t) = left = right

  let of_native data =
    let valid v = Float.is_finite v && v >= -1. && v <= 1. in
    if Float.Array.length data <> 4 || not (Float.Array.for_all valid data) then
      failwith "Bui: The C kit returned an invalid direction.";
    let x, y, z = coordinates data in
    if abs_float ((x *. x) +. (y *. y) +. (z *. z) -. 1.) > 1e-5 then
      failwith "Bui: The C kit returned a non-unit direction.";
    data
end

module Ramp = struct
  type interpolation = Linear | Ease | Constant

  (* Each stop has a position followed by four color channels. *)
  type t = { active : int; data : Float.Array.t }

  let fields = 5

  let max_stops = 32 (* BUI v0.6.0's ramp limit. *)

  let make ?(active = 0) stops =
    let count = List.length stops in
    if count < 1 || count > max_stops then
      invalid "A color ramp needs 1 to 32 stops.";
    if active < 0 || active >= count then
      invalid "The active ramp stop is out of range.";
    let data = Float.Array.make (count * fields) 0. in
    List.iteri
      (fun i (position, color) ->
        if not (Color.valid position) then
          invalid "Ramp stop positions must be in 0 to 1.";
        let offset = i * fields in
        Float.Array.set data offset
          (Int32.float_of_bits (Int32.bits_of_float position));
        Float.Array.blit color 0 data (offset + 1) 4)
      stops;
    { active; data }

  let active ramp = ramp.active

  let stops ramp =
    List.init
      (Float.Array.length ramp.data / fields)
      (fun i ->
        let offset = i * fields in
        ( Float.Array.get ramp.data offset,
          Float.Array.sub ramp.data (offset + 1) 4 ))

  let equal (left : t) (right : t) = left = right

  let of_native active data =
    let length = Float.Array.length data in
    let count = length / fields in
    if
      length mod fields <> 0
      || count < 1 || count > max_stops || active < 0 || active >= count
      || not (Float.Array.for_all Color.valid data)
    then failwith "Bui: The C kit returned an invalid color ramp.";
    { active; data }
end

module Curve = struct
  type t = Float.Array.t

  let make points =
    let count = List.length points in
    if count < 2 || count > 64 then invalid "A curve needs 2 to 64 points.";
    let data = Float.Array.make (2 * count) 0. in
    List.iteri
      (fun i (x, y) ->
        if not (Color.valid x && Color.valid y) then
          invalid "Curve coordinates must be in 0 to 1.";
        let single x = Int32.float_of_bits (Int32.bits_of_float x) in
        Float.Array.set data (2 * i) (single x);
        Float.Array.set data ((2 * i) + 1) (single y))
      points;
    data

  let points data =
    List.init
      (Float.Array.length data / 2)
      (fun i ->
        (Float.Array.get data (2 * i), Float.Array.get data ((2 * i) + 1)))

  let equal (left : t) (right : t) = left = right

  let of_native data =
    let length = Float.Array.length data in
    if
      length mod 2 <> 0
      || length < 4 || length > 128
      || not (Float.Array.for_all Color.valid data)
    then failwith "Bui: The C kit returned an invalid curve.";
    data
end

module Histogram = struct
  type t = { channels : int; data : Float.Array.t }

  let allocate channels count =
    if count < 2 || count > 4096 then
      invalid "A histogram needs 2 to 4096 bins.";
    Float.Array.make (channels * count) 0.

  let put data index height =
    if not (Color.valid height) then
      invalid "Histogram heights must be in 0 to 1.";
    Float.Array.set data index
      (Int32.float_of_bits (Int32.bits_of_float height))

  let single bins =
    let data = allocate 1 (List.length bins) in
    List.iteri (put data) bins;
    { channels = 1; data }

  let rgb bins =
    let data = allocate 3 (List.length bins) in
    List.iteri
      (fun i (r, g, b) ->
        put data (3 * i) r;
        put data ((3 * i) + 1) g;
        put data ((3 * i) + 2) b)
      bins;
    { channels = 3; data }

  let bin_count histogram =
    Float.Array.length histogram.data / histogram.channels

  let equal (left : t) (right : t) = left = right
end

let no_nul text =
  if String.contains text '\000' then invalid "Text must not contain NUL bytes."

let utf8_text text =
  no_nul text;
  if not (String.is_valid_utf_8 text) then invalid "Use valid UTF-8 text."

let text_line text =
  utf8_text text;
  if String.contains text '\n' || String.contains text '\r' then
    invalid "Text must not contain line breaks."

let valid_text_offset offset =
  offset >= 0 && Int64.of_int offset <= 2_147_483_647L

module Text_selection = struct
  type t = { anchor : int; caret : int }

  let make ~anchor ~caret =
    if not (valid_text_offset anchor && valid_text_offset caret) then
      invalid "Text offsets must be nonnegative signed 32-bit byte offsets.";
    { anchor; caret }

  let cursor caret = make ~anchor:caret ~caret

  let anchor selection = selection.anchor

  let caret selection = selection.caret

  let range selection =
    (min selection.anchor selection.caret, max selection.anchor selection.caret)

  let equal left right = left = right

  let validate text selection =
    utf8_text text;
    let length = String.length text in
    let boundary offset =
      offset <= length
      && (offset = length || Char.code text.[offset] land 0xc0 <> 0x80)
    in
    if not (boundary selection.anchor && boundary selection.caret) then
      invalid "Text offsets must be within the document at UTF-8 boundaries."

  let replace ~text ~selection replacement =
    validate text selection;
    utf8_text replacement;
    let first, last = range selection in
    let selection = cursor (first + String.length replacement) in
    let prefix = String.sub text 0 first in
    let suffix = String.sub text last (String.length text - last) in
    (String.concat "" [ prefix; replacement; suffix ], selection)

  let insert ~text ~at insertion =
    replace ~text ~selection:(cursor at) insertion

  let delete ~text ~first ~last =
    if first > last then invalid "A deletion range must be ordered.";
    replace ~text ~selection:(make ~anchor:first ~caret:last) ""
end

module Text_span = struct
  type t = Native.text_span

  let make ?foreground ?background ~first ~last () =
    if first >= last || not (valid_text_offset first && valid_text_offset last)
    then invalid "A text span requires 0 <= first < last <= 2147483647.";
    if Option.is_none foreground && Option.is_none background then
      invalid "A text span needs a foreground or background color.";
    (first, last, foreground, background)

  let range (first, last, _, _) = (first, last)

  let foreground (_, _, color, _) = color

  let background (_, _, _, color) = color

  let equal (left : t) (right : t) = left = right
end

module Text_reveal = struct
  type t = { offset : int; revision : int }

  let at ?(revision = 0) offset =
    if not (valid_text_offset offset) then
      invalid "Text offsets must be nonnegative signed 32-bit byte offsets.";
    { offset; revision }

  let offset request = request.offset

  let equal (left : t) (right : t) = left = right
end

module Menu = struct
  type 'msg t =
    | Separator
    | Action of {
        label : string;
        enabled : bool;
        icon : Icon.t option;
        shortcut : Shortcut.t option;
        message : 'msg;
      }
    | Submenu of {
        label : string;
        enabled : bool;
        icon : Icon.t option;
        children : 'msg t list;
      }

  let check_label label =
    text_line label;
    if label = "" || label = "-" then
      invalid "A menu label must not be empty or a single hyphen."

  let action ?(enabled = true) ?icon ?shortcut ~label message =
    check_label label;
    Action { label; enabled; icon; shortcut; message }

  let submenu ?(enabled = true) ?icon ~label children =
    check_label label;
    if children = [] then invalid "A submenu must contain an entry.";
    Submenu { label; enabled; icon; children }

  let separator = Separator
end

module File_filter = struct
  type t = { label : string; spec : string }

  let make label patterns =
    text_line label;
    if label = "" || label = "-" || String.contains label '\t' then
      invalid
        "A file filter label must not be empty, a single hyphen, or contain a \
         tab.";
    { label; spec = label ^ "\t" ^ String.concat " " patterns }

  let extensions ~label suffixes =
    if suffixes = [] then
      invalid "An extension filter must contain at least one suffix.";
    let valid_char = function
      | 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' -> true
      | _ -> false
    in
    let pattern suffix =
      let suffix =
        if String.starts_with ~prefix:"." suffix then
          String.sub suffix 1 (String.length suffix - 1)
        else suffix
      in
      let valid part = part <> "" && String.for_all valid_char part in
      if not (List.for_all valid (String.split_on_char '.' suffix)) then
        invalid
          "Use literal file extensions with letters, digits, hyphens, \
           underscores, or dots.";
      "." ^ suffix
    in
    make label (List.map pattern suffixes)

  let all ?(label = "All files") () = make label [ "*" ]

  let encode filters =
    let labels = Hashtbl.create (List.length filters) in
    Array.of_list
      (List.map
         (fun filter ->
           if Hashtbl.mem labels filter.label then
             invalid "File filter labels must be distinct.";
           Hashtbl.add labels filter.label ();
           filter.spec)
         filters)
end

module Tree = struct
  module Toggle = struct
    type ('model, 'item, 'msg) t = {
      off_icon : Icon.t;
      on_icon : Icon.t;
      value : 'model -> 'item -> bool;
      on_change : 'item -> bool -> 'msg;
    }

    let make ~off_icon ~on_icon ~value ~on_change () =
      { off_icon; on_icon; value; on_change }
  end

  module Column = struct
    type ('model, 'item) t = {
      title : string;
      text : 'model -> 'item -> string;
    }

    let make ~title ~value ~format () =
      text_line title;
      if title = "" then invalid "Tree column titles must not be empty.";
      { title; text = (fun model item -> format (value model item)) }

    let text ~title ~value () = make ~title ~value ~format:Fun.id ()
  end

  type 'item t = {
    value : 'item;
    label : string;
    expanded : bool;
    icon : Icon.t option;
    children : 'item t list;
  }

  let item ?(expanded = true) ?icon ~label value children =
    text_line label;
    if label = "" then invalid "Tree item labels must not be empty.";
    { value; label; expanded; icon; children }
end

let max_dimension = 4096

let dimensions width height =
  if min width height < 1 || max width height > max_dimension then
    invalid "Width and height must be in 1 to 4096."

module Image = struct
  type fit = Native.image_fit = Contain | Cover | Fill | Center | Scale_down

  type t = { width : int; height : int; pixels : string }

  type decode_error =
    | Invalid_image
    | Too_large
    | Unsupported_format of string
    | Read_error of string

  let check width height length =
    dimensions width height;
    if length <> width * height * 4 then
      invalid "An RGBA image needs exactly four bytes per pixel."

  let rgba8 ~width ~height pixels =
    check width height (String.length pixels);
    { width; height; pixels }

  let rgba8_of_bytes ~width ~height pixels =
    check width height (Bytes.length pixels);
    { width; height; pixels = Bytes.to_string pixels }

  let size image = (image.width, image.height)

  let decode_within width height data =
    match Native.decode_image data width height with
    | Native.Invalid_data -> Error Invalid_image
    | Native.Image_limit -> Error Too_large
    | Native.Disabled_gif -> Error (Unsupported_format "GIF")
    | Native.Decoded (width, height, pixels) -> Ok { width; height; pixels }

  let decode ?(max_width = max_dimension) ?(max_height = max_dimension) data =
    dimensions max_width max_height;
    decode_within max_width max_height data

  (* Match the native decoder's encoded byte limit. *)
  let max_file_bytes = Int64.of_int (32 * 1024 * 1024)

  let load_file ?(max_width = max_dimension) ?(max_height = max_dimension) path
      =
    dimensions max_width max_height;
    if String.contains path '\000' then
      invalid "An image path must not contain NUL bytes.";
    let encoded =
      (* Do not wait for a writer on a FIFO. Check the open file, not the path. *)
      try
        In_channel.with_open_gen [ Open_rdonly; Open_binary; Open_nonblock ]
          0 path (fun channel ->
            let stat =
              Unix.LargeFile.fstat (Unix.descr_of_in_channel channel)
            in
            let length = stat.st_size in
            if stat.st_kind <> Unix.S_REG then
              Error (Read_error "The image path does not name a regular file.")
            else if length < 0L then
              Error (Read_error "Could not read the image file size.")
            else if length > max_file_bytes then Error Too_large
            else
              match
                In_channel.really_input_string channel (Int64.to_int length)
              with
              | Some data when In_channel.input_char channel = None -> Ok data
              | _ ->
                  Error
                    (Read_error "The image file size changed while reading it."))
      with
      | Sys_error message -> Error (Read_error message)
      | Unix.Unix_error (error, _, _) ->
          Error
            (Read_error
               (Printf.sprintf "%s: %s" path (Unix.error_message error)))
    in
    match encoded with
    | Ok data -> decode_within max_width max_height data
    | Error _ as error -> error

  let error_message = function
    | Invalid_image -> "BUI could not decode this image."
    | Too_large -> "The image exceeds the encoded size or pixel limit."
    | Unsupported_format format ->
        Printf.sprintf "%s decoding is disabled with BUI v0.6.0." format
    | Read_error message -> message
end

let finite what v = if not (Float.is_finite v) then invalid what

let set_bool node key value =
  Native.set_number node key (if value then 1. else 0.)

let set_text node key text =
  utf8_text text;
  Native.set_text node key text

type 'msg listener =
  | Listen : 'a Native.event_kind * ('a -> 'msg) -> 'msg listener

type 'msg runtime = {
  native : Native.session;
  listeners : (int, 'msg listener) Hashtbl.t;
  mutable next_id : int;
}

type ('model, 'msg) mounting = {
  runtime : 'msg runtime;
  initial : 'model;
  mutable refresh : ('model -> unit) list;
  mutable listener_ids : int list;
  mutable forget_children : (unit -> unit) list;
}

type ('model, 'msg) spec = {
  kind : string;
  install : ('model, 'msg) mounting -> Native.node -> unit;
  children : ('model, 'msg) children;
  row_weight : ('model, int) Value.t option;
  requested_size :
    (('model, int) Value.t option * ('model, int) Value.t option) option;
  visibility : ('model, bool) Value.t option;
}

and ('model, 'msg) children =
  | Fixed of ('model, 'msg) spec list
  | Keyed of ('model -> string list) * (string -> ('model, 'msg) spec)

module type Element = sig
  type model

  type msg

  val spec : (model, msg) spec
end

type ('model, 'msg) element =
  (module Element with type model = 'model and type msg = 'msg)

let spec (type model msg)
    (module E : Element with type model = model and type msg = msg) =
  E.spec

let element (type model msg) (s : (model, msg) spec) : (model, msg) element =
  (module struct
    type nonrec model = model

    type nonrec msg = msg

    let spec = s
  end)

(* Return a function that records a native edit before the next refresh.
   A property with a user-defined type supplies its own equality test. *)
let bind ?(equal = ( = )) mounting expr write =
  match expr with
  | Value.Const value ->
      write value;
      fun _ -> ()
  | Value.From_model project ->
      let last = ref (project mounting.initial) in
      write !last;
      let refresh model =
        let value = project model in
        if not (equal value !last) then (
          write value;
          last := value)
      in
      mounting.refresh <- refresh :: mounting.refresh;
      fun value -> last := value

let property ?equal mounting expr write =
  let _record_edit = bind ?equal mounting expr write in
  ()

let register runtime listener =
  let id = runtime.next_id in
  if id = max_int then
    failwith "Bui: Too many event subscriptions in this session.";
  runtime.next_id <- id + 1;
  Hashtbl.add runtime.listeners id listener;
  id

let register_mounted mounting kind to_message =
  let id = register mounting.runtime (Listen (kind, to_message)) in
  mounting.listener_ids <- id :: mounting.listener_ids;
  id

let listen mounting node kind to_message =
  Native.listen node kind (register_mounted mounting kind to_message)

module Widget = struct
  let node_spec kind install children =
    {
      kind;
      install;
      children;
      row_weight = None;
      requested_size = None;
      visibility = None;
    }

  let layout kind ?padding ?spacing children =
    let valid n =
      if n < 0 || n > max_dimension then
        invalid "Padding and spacing must be in 0 to 4096."
    in
    Option.iter valid padding;
    Option.iter valid spacing;
    let install _ node =
      let set key n = Native.set_number node key (float_of_int n) in
      Option.iter (set "padding") padding;
      Option.iter (set "spacing") spacing
    in
    element (node_spec kind install children)

  let stack kind ?padding ?spacing children =
    layout kind ?padding ?spacing (Fixed (List.map spec children))

  let column ?padding ?spacing children =
    stack "column" ?padding ?spacing children

  let row ?padding ?spacing children = stack "row" ?padding ?spacing children

  let box ?padding ?spacing children = stack "box" ?padding ?spacing children

  let row_weight weight child =
    element { (spec child) with row_weight = Some weight }

  let visible show child = element { (spec child) with visibility = Some show }

  let tooltip text child =
    utf8_text text;
    let s = spec child in
    let install m node =
      s.install m node;
      Native.set_text node "description" text
    in
    element { s with install }

  let size_request ?width ?height child =
    match (width, height) with
    | None, None -> child
    | _ ->
        let s = spec child in
        let old_width, old_height =
          Option.value s.requested_size ~default:(None, None)
        in
        let merge request previous =
          match request with
          | None -> previous
          | Some _ -> request
        in
        element
          {
            s with
            requested_size =
              Some (merge width old_width, merge height old_height);
          }

  let keyed_stack kind ?padding ?spacing ~keys ~item () =
    layout kind ?padding ?spacing (Keyed (keys, fun key -> spec (item key)))

  let keyed_column ?padding ?spacing ~keys ~item () =
    keyed_stack "column" ?padding ?spacing ~keys ~item ()

  let keyed_row ?padding ?spacing ~keys ~item () =
    keyed_stack "row" ?padding ?spacing ~keys ~item ()

  let grid_layout columns children =
    let check n =
      if n < 1 || n > max_dimension then
        invalid "Grid columns must be in 1 to 4096."
    in
    (match columns with
    | Value.Const n -> check n
    | Value.From_model _ -> ());
    let install m node =
      property m columns (fun n ->
          check n;
          Native.set_number node "columns" (float_of_int n))
    in
    element (node_spec "grid" install children)

  let grid ~columns children =
    grid_layout (Value.const columns) (Fixed (List.map spec children))

  let keyed_grid ~columns ~keys ~item () =
    grid_layout columns (Keyed (keys, fun key -> spec (item key)))

  let scroll ?(height_units = 5) child =
    if height_units < 1 || height_units > max_dimension then
      invalid "Scroll height must be in 1 to 4096 widget units.";
    let install _ node =
      Native.set_number node "height" (float_of_int height_units)
    in
    element (node_spec "scroll" install (Fixed [ spec child ]))

  let leaf kind install = element (node_spec kind install (Fixed []))

  type text_alignment = Left | Center | Right

  let bind_text_scale m n =
    Option.iter (fun scale ->
        property m scale (fun factor ->
            if not (Float.is_finite factor && 0.5 <= factor && factor <= 4.)
            then invalid "Text scale must be finite and in 0.5 to 4.";
            Native.set_number n "font_scale" factor))

  let label ?icon ?color ?bold ?text_scale ?(alignment = Value.const Left) text
      =
    leaf "label" (fun m n ->
        Icon.install n icon;
        Option.iter
          (fun color ->
            property ~equal:Color.equal m color (Native.set_label_color n))
          color;
        Option.iter (fun bold -> property m bold (set_bool n "bold")) bold;
        bind_text_scale m n text_scale;
        property m alignment (fun alignment ->
            Native.set_text n "text_align"
              (match alignment with
              | Left -> "left"
              | Center -> "center"
              | Right -> "right"));
        property m text (set_text n "text"))

  let separator () = leaf "separator" (fun _ _ -> ())

  let button ?(enabled = Value.const true) ?icon ?text_scale ~text ~on_click ()
      =
    utf8_text text;
    leaf "button" (fun m n ->
        Icon.install n icon;
        Native.set_text n "text" text;
        bind_text_scale m n text_scale;
        property m enabled (set_bool n "enabled");
        listen m n Native.Click (fun () -> on_click))

  let menu_button ?icon ~text ~items () =
    text_line text;
    if items = [] then invalid "A menu button must contain an entry.";
    leaf "menubutton" (fun m n ->
        Icon.install n icon;
        Native.set_text n "text" text;
        let action_count = ref 0 in
        let rec pack enabled entries =
          Array.of_list (List.map (entry enabled) entries)
        and entry parent_enabled = function
          | Menu.Separator -> Native.Menu_separator
          | Menu.Action { label; enabled; icon; shortcut; message } ->
              incr action_count;
              let id = register_mounted m Native.Click (fun () -> message) in
              let hint =
                match shortcut with
                | None -> ""
                | Some key -> Shortcut.label key
              in
              Native.Menu_action
                ( label,
                  parent_enabled && enabled,
                  Icon.optional_id icon,
                  hint,
                  id )
          | Menu.Submenu { label; enabled; icon; children } ->
              (* Native menu search flattens submenus into individual actions. *)
              let enabled = parent_enabled && enabled in
              Native.Menu_submenu
                (label, enabled, Icon.optional_id icon, pack enabled children)
        in
        let native_items = pack true items in
        Native.menu_items n native_items !action_count)

  let popover ?(enabled = Value.const true) ?icon ~text body =
    text_line text;
    let install m n =
      Native.set_text n "text" text;
      Icon.install n icon;
      property m enabled (set_bool n "enabled")
    in
    element (node_spec "popover" install (Fixed [ spec body ]))

  let menu_bar ?status ~menus () =
    if menus = [] then invalid "A menu bar must contain a menu.";
    let titles = Hashtbl.create (List.length menus) in
    let buttons =
      List.map
        (fun (title, items) ->
          if title = "" then invalid "Menu titles must not be empty.";
          if Hashtbl.mem titles title then
            invalid "Menu titles must be distinct.";
          Hashtbl.add titles title ();
          spec (menu_button ~text:title ~items ()))
        menus
    in
    let children =
      match status with
      | None -> buttons
      | Some text -> buttons @ [ spec (label text) ]
    in
    element (node_spec "menubar" (fun _ _ -> ()) (Fixed children))

  let bind_bool m n ~enabled ~value ~on_change =
    property m enabled (set_bool n "enabled");
    let edited = bind m value (set_bool n "value") in
    listen m n Native.Number_change (fun number ->
        let state = number <> 0. in
        edited state;
        on_change state)

  let checkbox ?(enabled = Value.const true) ~label ~value ~on_change () =
    utf8_text label;
    leaf "checkbox" (fun m n ->
        Native.set_text n "label" label;
        bind_bool m n ~enabled ~value ~on_change)

  let toggle ?(enabled = Value.const true) ?icon ?pressed_icon ~label ~value
      ~on_change () =
    text_line label;
    leaf "toggle" (fun m n ->
        Native.set_text n "label" label;
        Icon.install n icon;
        Option.iter
          (fun icon -> Native.set_text n "icon_on" (Icon.name icon))
          pressed_icon;
        bind_bool m n ~enabled ~value ~on_change)

  let decorator ?(enabled = Value.const true) ~value ~on_change () =
    leaf "decorator" (fun m n -> bind_bool m n ~enabled ~value ~on_change)

  let slider ?(enabled = Value.const true) ~label ~min ~max ~value ~on_change ()
      =
    utf8_text label;
    let bad_range =
      "Slider limits must be finite and have a finite positive range."
    in
    finite bad_range min;
    finite bad_range max;
    finite bad_range (max -. min);
    if min >= max then invalid bad_range;
    leaf "slider" (fun m n ->
        Native.set_text n "label" label;
        Native.set_number n "min" min;
        Native.set_number n "max" max;
        property m enabled (set_bool n "enabled");
        let edited =
          bind m value (fun x ->
              if not (Float.is_finite x && min <= x && x <= max) then
                invalid "A slider value must be finite and within its limits.";
              Native.set_number n "value" x)
        in
        listen m n Native.Number_change (fun number ->
            edited number;
            on_change number))

  let number_input ~enabled ~label ~min ~max ~step ~precision ~integer ~encode
      ~decode ~value ~on_change =
    text_line label;
    leaf "number" (fun m n ->
        Native.set_text n "label" label;
        Native.set_number n "min" min;
        Native.set_number n "max" max;
        Native.set_number n "step" step;
        Native.set_number n "precision" (float_of_int precision);
        set_bool n "integer" integer;
        property m enabled (set_bool n "enabled");
        let edited =
          bind m value (fun x -> Native.set_number n "value" (encode x))
        in
        listen m n Native.Number_change (fun number ->
            let value = decode number in
            edited value;
            on_change value))

  let float_input ?(enabled = Value.const true) ?(step = 0.1) ?(precision = 3)
      ~label ~min ~max ~value ~on_change () =
    if not (-1e30 <= min && min < max && max <= 1e30) then
      invalid "Float input limits must increase within -1e30 to 1e30.";
    if not (0. < step && step <= 1e30) then
      invalid "A float input step must be positive and at most 1e30.";
    if precision < 0 || precision > 16 then
      invalid "Float input precision must be in 0 to 16.";
    let within x = min <= x && x <= max in
    let encode x =
      if not (within x) then
        invalid "A float input value must be finite and within its limits.";
      x
    in
    let decode x =
      if not (within x) then
        failwith "Bui: The C kit returned an invalid float input value.";
      x
    in
    number_input ~enabled ~label ~min ~max ~step ~precision ~integer:false
      ~encode ~decode ~value ~on_change

  let int_input ?(enabled = Value.const true) ?(step = 1) ~label ~min ~max
      ~value ~on_change () =
    (* The kit formats integers using C's signed 32-bit int, not OCaml's int. *)
    let int32_range x =
      let x = Int64.of_int x in
      -2147483648L <= x && x <= 2147483647L
    in
    if min >= max || not (int32_range min && int32_range max) then
      invalid
        "Integer input limits must increase within the signed 32-bit range.";
    if step < 1 || not (int32_range step) then
      invalid
        "An integer input step must be positive and in the signed 32-bit range.";
    let encode x =
      if x < min || x > max then
        invalid "An integer input value must be within its limits.";
      float_of_int x
    in
    let min = float_of_int min and max = float_of_int max in
    let decode x =
      if not (min <= x && x <= max && Float.is_integer x) then
        failwith "Bui: The C kit returned an invalid integer input value.";
      int_of_float x
    in
    number_input ~enabled ~label ~min ~max ~step:(float_of_int step)
      ~precision:0 ~integer:true ~encode ~decode ~value ~on_change

  let bind_text ?(text_changed = ignore) m n validate value on_change =
    let native = m.runtime.native in
    let edited =
      bind m value (fun text ->
          validate text;
          Native.set_text_value native n text;
          text_changed ())
    in
    listen m n Native.Text_change (fun text ->
        edited text;
        text_changed ();
        on_change text)

  let line_input kind ?(enabled = Value.const true) ?placeholder ?on_submit
      ~value ~on_change () =
    Option.iter text_line placeholder;
    leaf kind (fun m n ->
        Option.iter (Native.set_text n "placeholder") placeholder;
        Native.set_number n "live" 1.;
        property m enabled (set_bool n "enabled");
        bind_text m n text_line value on_change;
        Option.iter
          (fun submit ->
            Native.set_number n "events" 1.;
            listen m n Native.Submit submit)
          on_submit)

  let key_capture ?(enabled = Value.const true) ~value ~on_change () =
    leaf "custom" (fun m n ->
        Native.init_key_capture m.runtime.native n;
        property m enabled (set_bool n "enabled");
        let edited =
          bind ~equal:(Option.equal Shortcut.equal) m value (function
            | None -> Native.set_key_capture n "" 0
            | Some key ->
                Native.set_key_capture n key.Shortcut.keysym key.modifiers)
        in
        listen m n Native.Key_capture (fun (keysym, modifiers) ->
            let key = Shortcut.of_native keysym modifiers in
            edited (Some key);
            on_change key))

  let text_input ?enabled ?(placeholder = "") ?on_submit ~value ~on_change () =
    line_input "text" ?enabled ~placeholder ?on_submit ~value ~on_change ()

  let search_input ?enabled ?placeholder ?on_submit ~value ~on_change () =
    line_input "search" ?enabled ?placeholder ?on_submit ~value ~on_change ()

  let bind_text_with_spans m n spans value on_change =
    let write spans =
      if List.compare_length_with spans 4096 > 0 then
        invalid "A text area supports at most 4096 text spans.";
      Native.set_text_spans n (Array.of_list spans)
    in
    match spans with
    | None -> bind_text m n utf8_text value on_change
    | Some (Value.Const spans) ->
        bind_text m n utf8_text value on_change;
        write spans
    | Some (Value.From_model project) ->
        let dirty = ref true and last = ref [] in
        let refresh model =
          let spans = project model in
          if !dirty || not (List.equal Text_span.equal spans !last) then (
            write spans;
            last := spans;
            dirty := false)
        in
        (* BUI shifts spans on edits and clears them on whole-text writes. *)
        bind_text
          ~text_changed:(fun () -> dirty := true)
          m n utf8_text value on_change;
        refresh m.initial;
        m.refresh <- refresh :: m.refresh

  let text_area ?(enabled = Value.const true) ?(rows = 8) ?spans ?selection
      ?on_selection_change ?reveal ~value ~on_change () =
    (match (selection, on_selection_change) with
    | Some (Value.From_model _), None ->
        invalid
          "Model-controlled text selection requires an on_selection_change \
           handler."
    | _ -> ());
    if rows < 1 || rows > max_dimension then
      invalid "Text area rows must be in 1 to 4096.";
    leaf "textarea" (fun m n ->
        Native.set_number n "rows" (float_of_int rows);
        property m enabled (set_bool n "enabled");
        bind_text_with_spans m n spans value on_change;
        let write selection =
          Native.set_text_selection n
            (Text_selection.anchor selection)
            (Text_selection.caret selection)
        in
        (* A text write can reset selection even if its model value did not change. *)
        Option.iter
          (function
            | Value.Const selection -> write selection
            | Value.From_model project ->
                let refresh model = write (project model) in
                refresh m.initial;
                m.refresh <- refresh :: m.refresh)
          selection;
        Option.iter
          (fun request ->
            property
              ~equal:(Option.equal Text_reveal.equal)
              m request
              (Option.iter (fun reveal ->
                   Native.reveal_text n (Text_reveal.offset reveal))))
          reveal;
        Option.iter
          (fun changed ->
            let id =
              register_mounted m Native.Text_selection (fun (anchor, caret) ->
                  changed (Text_selection.make ~anchor ~caret))
            in
            Native.watch_text_selection m.runtime.native n id)
          on_selection_change)

  let check_choices ?(distinct_labels = true) ~name ~equal ~allow_dash entries =
    let choices = Array.of_list entries in
    if Array.length choices = 0 then
      invalid (name ^ " needs at least one choice.");
    Array.iteri
      (fun i (choice, text) ->
        text_line text;
        if text = "" then invalid (name ^ " labels must not be empty.");
        if (not allow_dash) && text = "-" then
          invalid (name ^ " labels must not be a single hyphen.");
        for j = 0 to i - 1 do
          let other, other_text = choices.(j) in
          if equal choice other then
            invalid (name ^ " choices must be distinct.");
          if distinct_labels && String.equal text other_text then
            invalid (name ^ " labels must be distinct.")
        done)
      choices;
    choices

  let choice_at ~name choices i =
    if
      not
        (0. <= i
        && i < float_of_int (Array.length choices)
        && Float.is_integer i)
    then failwith ("Bui: The C kit returned an invalid index for " ^ name ^ ".");
    fst choices.(int_of_float i)

  let bind_choice_value m ~name ~equal choices write value =
    let count = Array.length choices in
    let rec index choice i =
      if i = count then
        invalid (name ^ " selection must match one of its choices.");
      if equal choice (fst choices.(i)) then i else index choice (i + 1)
    in
    bind ~equal m value (fun choice -> write (index choice 0))

  let bind_choice m n ~name ~equal ~kind choices write value on_change =
    let edited = bind_choice_value m ~name ~equal choices write value in
    listen m n kind (fun i ->
        let choice = choice_at ~name choices i in
        edited choice;
        on_change choice)

  let labelled_choice ?(enabled = Value.const true) ?(vertical = false) ~kind
      ~name ~allow_dash ~label ~equal ~choices ~value ~on_change () =
    text_line label;
    let choices = check_choices ~name ~equal ~allow_dash choices in
    let labels = Array.map snd choices in
    leaf kind (fun m n ->
        Native.set_text n "label" label;
        if vertical then set_bool n "vertical" true;
        Native.set_items n labels;
        Native.set_number n "max" (float_of_int (Array.length choices - 1));
        property m enabled (set_bool n "enabled");
        let write i = Native.set_number n "value" (float_of_int i) in
        bind_choice m n ~name ~equal ~kind:Native.Number_change choices write
          value on_change)

  let dropdown ?enabled ~label ~equal ~choices ~value ~on_change () =
    labelled_choice ?enabled ~kind:"dropdown" ~name:"Dropdown" ~allow_dash:false
      ~label ~equal ~choices ~value ~on_change ()

  type orientation = Horizontal | Vertical

  type scroll_request =
    | Move_to of float
    | Scroll_units of int
    | Scroll_pages of int

  let scrollbar ?(enabled = Value.const true) ?(orientation = Vertical) ~range
      ~on_scroll () =
    leaf "scrollbar" (fun m n ->
        set_bool n "vertical" (orientation = Vertical);
        property m enabled (set_bool n "enabled");
        property m range (fun (first, last) ->
            if not (0. <= first && first <= last && last <= 1.) then
              invalid
                "Scrollbar fractions must satisfy 0 <= first <= last <= 1.";
            Native.set_number n "first" first;
            Native.set_number n "last" last);
        listen m n Native.Scroll_request (fun (kind, amount) ->
            let request =
              match kind with
              | 0 when 0. <= amount && amount <= 1. -> Move_to amount
              | (1 | 2)
                when Float.is_integer amount
                     && float_of_int min_int <= amount
                     && amount < -.float_of_int min_int ->
                  let count = int_of_float amount in
                  if kind = 1 then Scroll_units count else Scroll_pages count
              | _ ->
                  failwith "Bui: The C kit returned an invalid scroll request."
            in
            on_scroll request))

  let segmented ?enabled ?(orientation = Horizontal) ~label ~equal ~choices
      ~value ~on_change () =
    labelled_choice ?enabled ~vertical:(orientation = Vertical) ~kind:"enum"
      ~name:"Segmented control" ~allow_dash:true ~label ~equal ~choices ~value
      ~on_change ()

  let radio_group ?(enabled = Value.const true) ?(orientation = Vertical) ~equal
      ~choices ~value ~on_change () =
    let name = "Radio group" in
    let choices = check_choices ~name ~equal ~allow_dash:true choices in
    let kind =
      match orientation with
      | Horizontal -> "row"
      | Vertical -> "column"
    in
    leaf kind (fun m group ->
        let radios =
          Array.map
            (fun (_, label) ->
              let radio = Native.node m.runtime.native (Some group) "radio" in
              Native.set_text radio "label" label;
              radio)
            choices
        in
        property m enabled (fun enabled ->
            Array.iter (fun radio -> set_bool radio "enabled" enabled) radios);
        let select index =
          Array.iteri (fun i radio -> set_bool radio "value" (i = index)) radios
        in
        let edited = bind_choice_value m ~name ~equal choices select value in
        Array.iteri
          (fun i radio ->
            let choice = fst choices.(i) in
            listen m radio Native.Radio_pick (fun () ->
                edited choice;
                on_change choice))
          radios)

  let choice_icons choices icon_of =
    Option.map
      (fun choose_icon ->
        Array.map
          (fun (item, _) -> Icon.optional_name (choose_icon item))
          choices)
      icon_of

  let list_view ?(enabled = Value.const true) ?(rows = 5) ?icon_of ?on_rename
      ~equal ~items ~value ~on_change () =
    let name = "List view" in
    if rows < 1 || rows > max_dimension then
      invalid "List rows must be in 1 to 4096.";
    let choices =
      check_choices ~distinct_labels:false ~name ~equal ~allow_dash:true items
    in
    let labels = Array.map snd choices in
    let icons = choice_icons choices icon_of in
    leaf "list" (fun m n ->
        Native.set_items n labels;
        Option.iter (Native.set_icons n) icons;
        Native.set_number n "rows" (float_of_int rows);
        Native.set_number n "max" (float_of_int (Array.length choices - 1));
        property m enabled (set_bool n "enabled");
        bind_choice m n ~name ~equal ~kind:Native.Number_change choices
          (Native.select_list_row n) value on_change;
        Option.iter
          (fun rename ->
            listen m n Native.Row_rename (fun (row, title) ->
                rename (fst choices.(row)) title))
          on_rename)

  type keyed_view_kind = List_rows | Grid_tiles

  type 'item live_view_item = {
    item_key : string;
    item_value : 'item;
    mutable item_label : string;
    item_icon : string;
    item_preview : Color.t option;
  }

  let bind_keyed_view m n kind ~icon_of ~key ~items ~describe ~selected
      ~on_change =
    let name, entry =
      match kind with
      | List_rows -> ("List", "row")
      | Grid_tiles -> ("Grid", "tile")
    in
    Native.set_number n "min" (-1.);
    let live = ref [||] and selection = ref (-1) and started = ref false in
    let item_at i = !live.(i) in
    let selected_key () =
      if !selection < 0 then None else Some (item_at !selection).item_key
    in
    let refresh model =
      let next = Array.of_list (items model) in
      let indexes = Hashtbl.create (Array.length next) in
      let next =
        Array.mapi
          (fun index description ->
            let item_value, item_label, item_preview = describe description in
            let item_key = key item_value in
            if Hashtbl.mem indexes item_key then
              invalid
                (Printf.sprintf "Duplicate %s %s key %S."
                   (String.lowercase_ascii name)
                   entry item_key);
            Hashtbl.add indexes item_key index;
            text_line item_label;
            if item_label = "" then
              invalid (name ^ " " ^ entry ^ " labels must not be empty.");
            let icon =
              Option.bind icon_of (fun project -> project item_value)
            in
            {
              item_key;
              item_value;
              item_label;
              item_icon = Icon.optional_name icon;
              item_preview;
            })
          next
      in
      let previous_key = selected_key () in
      let next_key =
        match selected with
        | Value.Const item when not !started -> Option.map key item
        | Value.Const _ -> (
            match previous_key with
            | Some k when Hashtbl.mem indexes k -> previous_key
            | _ -> None)
        | Value.From_model project -> Option.map key (project model)
      in
      let target =
        match next_key with
        | None -> -1
        | Some item_key -> (
            match Hashtbl.find_opt indexes item_key with
            | Some i -> i
            | None ->
                invalid
                  (name ^ " selection must match a live " ^ entry ^ " key."))
      in
      let same equal field =
        Array.length !live = Array.length next
        && Array.for_all2
             (fun left right -> equal (field left) (field right))
             !live next
      in
      let reordered =
        (not !started) || not (same String.equal (fun item -> item.item_key))
      in
      (* The old lookup remains valid until the native batch has drained. *)
      if reordered || not (same String.equal (fun item -> item.item_label)) then
        Native.set_view_items n
          (Array.map (fun item -> item.item_label) next)
          ~reordered;
      if
        Option.is_some icon_of
        && (reordered || not (same String.equal (fun item -> item.item_icon)))
      then Native.set_icons n (Array.map (fun item -> item.item_icon) next);
      if
        kind = Grid_tiles
        && (reordered
           || not
                (same (Option.equal Color.equal) (fun item -> item.item_preview))
           )
      then Native.grid_colors n (Array.map (fun item -> item.item_preview) next);
      (if reordered || target <> !selection then
         match kind with
         | List_rows when target >= 0 && previous_key <> next_key ->
             Native.select_list_row n target
         | _ -> Native.set_number n "value" (float_of_int target));
      live := next;
      selection := target;
      started := true
    in
    refresh m.initial;
    m.refresh <- refresh :: m.refresh;
    listen m n Native.Number_change (fun i ->
        if
          not
            (-1. <= i
            && i < float_of_int (Array.length !live)
            && Float.is_integer i)
        then
          failwith
            ("Bui: The C kit returned an invalid "
            ^ String.lowercase_ascii name
            ^ " selection.");
        let i = int_of_float i in
        selection := i;
        on_change (if i < 0 then None else Some (item_at i).item_value));
    item_at

  let keyed_list_view ?(enabled = Value.const true) ?(rows = 5) ?icon_of ~key
      ~items ~selected ~on_change ~on_rename () =
    if rows < 1 || rows > max_dimension then
      invalid "List rows must be in 1 to 4096.";
    leaf "list" (fun m n ->
        Native.set_number n "rows" (float_of_int rows);
        property m enabled (set_bool n "enabled");
        let item_at =
          bind_keyed_view m n List_rows ~icon_of ~key ~items ~selected
            ~on_change ~describe:(fun (item, label) -> (item, label, None))
        in
        listen m n Native.Row_rename (fun (i, label) ->
            let row = item_at i in
            row.item_label <- label;
            on_rename row.item_value label))

  let grid_view ?(rows = 2) ?icon_of ?on_activate ~equal ~items ~value
      ~on_change () =
    let name = "Grid view" in
    if rows < 1 || rows > max_dimension then
      invalid "Grid view rows must be in 1 to 4096.";
    let entries = List.map (fun (item, label, _) -> (item, label)) items in
    let choices =
      check_choices ~distinct_labels:false ~name ~equal ~allow_dash:true entries
    in
    let labels = Array.map snd choices in
    let icons = choice_icons choices icon_of in
    let colors = Array.of_list (List.map (fun (_, _, color) -> color) items) in
    leaf "gridview" (fun m n ->
        Native.set_items n labels;
        Option.iter (Native.set_icons n) icons;
        Native.grid_colors n colors;
        Native.set_number n "height" (float_of_int rows);
        Native.set_number n "max" (float_of_int (Array.length choices - 1));
        let write i = Native.set_number n "value" (float_of_int i) in
        bind_choice m n ~name ~equal ~kind:Native.Number_change choices write
          value on_change;
        Option.iter
          (fun activate ->
            listen m n Native.Grid_activate (fun i ->
                activate (choice_at ~name choices i)))
          on_activate)

  let keyed_grid_view ?(enabled = Value.const true) ?(rows = 2) ?icon_of
      ?on_activate ~key ~items ~selected ~on_change () =
    if rows < 1 || rows > max_dimension then
      invalid "Grid view rows must be in 1 to 4096.";
    leaf "gridview" (fun m n ->
        Native.set_number n "height" (float_of_int rows);
        property m enabled (set_bool n "enabled");
        let item_at =
          bind_keyed_view m n Grid_tiles ~icon_of ~key ~items ~selected
            ~on_change ~describe:Fun.id
        in
        Option.iter
          (fun activate ->
            listen m n Native.Grid_activate (fun index ->
                activate (item_at (int_of_float index)).item_value))
          on_activate)

  let tree_configuration ~rows ~columns ~toggles ~label_header ~label_of
      ~on_rename ~expanded_of ~on_expansion_change =
    if rows < 1 || rows > max_dimension then
      invalid "Tree rows must be in 1 to 4096.";
    if List.length columns > 15 then
      invalid "A tree supports at most 15 extra text columns.";
    if List.length toggles > 4 then
      invalid "A tree supports at most four toggle columns.";
    let toggles = Array.of_list toggles in
    if Option.is_some label_of && Option.is_none on_rename then
      invalid "Model-controlled tree labels require an on_rename handler.";
    if Option.is_some expanded_of && Option.is_none on_expansion_change then
      invalid
        "Model-controlled tree expansion requires an on_expansion_change \
         handler.";
    let headers =
      match (label_header, columns) with
      | None, [] -> [||]
      | header, _ ->
          let first = Option.value header ~default:"Name" in
          let titles =
            first :: List.map (fun column -> column.Tree.Column.title) columns
          in
          let used = Hashtbl.create (List.length titles) in
          List.iter
            (fun title ->
              text_line title;
              if title = "" then invalid "Tree column titles must not be empty.";
              if Hashtbl.mem used title then
                invalid "Tree column titles must be distinct.";
              Hashtbl.add used title ())
            titles;
          Array.of_list titles
    in
    (headers, Array.of_list columns, toggles)

  let describe_tree key roots =
    let indexes = Hashtbl.create 16 in
    let entries = ref [] in
    let rec visit parent Tree.{ value; label; expanded; icon; children } =
      let item_key = key value in
      if Hashtbl.mem indexes item_key then
        invalid (Printf.sprintf "Duplicate tree item key %S." item_key);
      let index = Hashtbl.length indexes in
      Hashtbl.add indexes item_key index;
      entries :=
        (value, (label, expanded, parent, Icon.optional_id icon)) :: !entries;
      List.iter (visit index) children
    in
    List.iter (visit (-1)) roots;
    let entries = Array.of_list (List.rev !entries) in
    (Array.map fst entries, Array.map snd entries, indexes)

  let listen_tree_expansion m n ~controlled to_message =
    if controlled then
      let id = register_mounted m Native.Tree_expansion to_message in
      Native.watch_tree_expansion m.runtime.native n id
    else listen m n Native.Tree_expansion to_message

  let tree_icon_ids project model items =
    Array.map (fun item -> Icon.optional_id (project model item)) items

  let tree_view ?(enabled = Value.const true) ?(rows = 8) ?(columns = [])
      ?(toggles = []) ?label_header ?label_of ?icon_of ?on_rename ?expanded_of
      ?on_expansion_change ~key ~roots ~selected ~on_change () =
    let headers, columns, toggles =
      tree_configuration ~rows ~columns ~toggles ~label_header ~label_of
        ~on_rename ~expanded_of ~on_expansion_change
    in
    let items, descriptors, indexes = describe_tree key roots in
    let index = function
      | None -> -1
      | Some item -> (
          match Hashtbl.find_opt indexes (key item) with
          | Some i -> i
          | None -> invalid "Tree selection must match an item key.")
    in
    let equal left right = index left = index right in
    leaf "tree" (fun m n ->
        Native.tree_items n descriptors;
        if Array.length headers > 0 then Native.tree_headers n headers;
        if Array.length toggles > 0 then
          Native.set_icons n
            (Array.init
               (Array.length toggles * 2)
               (fun i ->
                 let toggle = toggles.(i / 2) in
                 Icon.name
                   (if i mod 2 = 0 then toggle.Tree.Toggle.off_icon
                    else toggle.on_icon)));
        Native.set_number n "rows" (float_of_int rows);
        property m enabled (set_bool n "enabled");
        let edited_labels =
          Option.map
            (fun label_of ->
              Array.mapi
                (fun i item ->
                  bind m
                    (Value.from_model (fun model ->
                         let label = label_of model item in
                         text_line label;
                         if label = "" then
                           invalid "Tree item labels must not be empty.";
                         label))
                    (Native.set_tree_label n i))
                items)
            label_of
        in
        if Array.length columns > 0 then
          Array.iteri
            (fun i item ->
              property m
                (Value.from_model (fun model ->
                     Array.map
                       (fun column ->
                         let text = column.Tree.Column.text model item in
                         text_line text;
                         text)
                       columns))
                (Native.set_tree_values n i))
            items;
        let edited_toggles =
          if Array.length toggles = 0 then [||]
          else
            Array.mapi
              (fun i item ->
                Array.mapi
                  (fun column toggle ->
                    bind m
                      (Value.from_model (fun model ->
                           toggle.Tree.Toggle.value model item))
                      (Native.set_tree_toggle n i column))
                  toggles)
              items
        in
        Option.iter
          (fun project ->
            property m
              (Value.from_model (fun model -> tree_icon_ids project model items))
              (Native.set_tree_icons n))
          icon_of;
        if Array.length toggles > 0 then
          listen m n Native.Tree_toggle (fun (i, column, state) ->
              if column < 0 || column >= Array.length toggles then
                failwith
                  "Bui: The C kit returned an invalid tree toggle column.";
              edited_toggles.(i).(column) state;
              toggles.(column).Tree.Toggle.on_change items.(i) state);
        Option.iter
          (fun project ->
            let refresh model =
              Native.set_tree_expansion n (Array.map (project model) items)
            in
            refresh m.initial;
            m.refresh <- refresh :: m.refresh)
          expanded_of;
        let edited =
          bind ~equal m selected (fun item ->
              Native.select_tree_item n (index item))
        in
        listen m n Native.Tree_select (fun i ->
            let item = items.(i) in
            edited (Some item);
            on_change item);
        Option.iter
          (fun rename ->
            listen m n Native.Row_rename (fun (i, label) ->
                Option.iter (fun edited -> edited.(i) label) edited_labels;
                rename items.(i) label))
          on_rename;
        Option.iter
          (fun change ->
            listen_tree_expansion m n ~controlled:(Option.is_some expanded_of)
              (fun (i, expanded) -> change items.(i) expanded))
          on_expansion_change)

  type 'item live_tree_row = {
    tree_key : string;
    mutable tree_value : 'item;
    mutable tree_label : string;
    mutable tree_cells : string array;
    tree_flags : bool array;
  }

  let keyed_tree_view ?(enabled = Value.const true) ?(rows = 8) ?(columns = [])
      ?(toggles = []) ?label_header ?label_of ?icon_of ?on_rename ?expanded_of
      ?on_expansion_change ~key ~roots ~selected ~on_change () =
    let headers, columns, toggles =
      tree_configuration ~rows ~columns ~toggles ~label_header ~label_of
        ~on_rename ~expanded_of ~on_expansion_change
    in
    leaf "tree" (fun m n ->
        if Array.length headers > 0 then Native.tree_headers n headers;
        if Array.length toggles > 0 then
          Native.set_icons n
            (Array.init
               (Array.length toggles * 2)
               (fun i ->
                 let toggle = toggles.(i / 2) in
                 Icon.name
                   (if i mod 2 = 0 then toggle.Tree.Toggle.off_icon
                    else toggle.on_icon)));
        Native.set_number n "rows" (float_of_int rows);
        property m enabled (set_bool n "enabled");
        let live = ref [||] and shape = ref [||] in
        let indexes = ref (Hashtbl.create 0) in
        let selection_key = ref None and started = ref false in
        let refresh model =
          let values, descriptions, next_indexes =
            describe_tree key (roots model)
          in
          let keys = Array.map key values in
          let next_shape =
            Array.mapi
              (fun i (_, _, parent, _) -> (keys.(i), parent))
              descriptions
          in
          let target =
            match selected with
            | Value.Const value when not !started -> Some value
            | Value.Const _ -> None
            | Value.From_model project -> Some (project model)
          in
          let target =
            Option.map
              (fun value ->
                let item_key = Option.map key value in
                let index =
                  match item_key with
                  | None -> -1
                  | Some key -> (
                      match Hashtbl.find_opt next_indexes key with
                      | Some i -> i
                      | None ->
                          invalid "Tree selection must match a live item key.")
                in
                (item_key, index))
              target
          in
          (* Evaluate and validate all user projections before native mutation. *)
          let projected =
            Array.map
              (fun item ->
                let label =
                  Option.map
                    (fun project ->
                      let text = project model item in
                      text_line text;
                      if text = "" then
                        invalid "Tree item labels must not be empty.";
                      text)
                    label_of
                in
                let cells =
                  Array.map
                    (fun column ->
                      let text = column.Tree.Column.text model item in
                      text_line text;
                      text)
                    columns
                in
                let flags =
                  Array.map
                    (fun toggle -> toggle.Tree.Toggle.value model item)
                    toggles
                in
                (label, cells, flags))
              values
          in
          let icons =
            Option.map
              (fun project -> tree_icon_ids project model values)
              icon_of
          in
          let expansion =
            Option.map
              (fun project -> Array.map (project model) values)
              expanded_of
          in
          let previous =
            Array.map
              (fun key ->
                Option.value (Hashtbl.find_opt !indexes key) ~default:(-1))
              keys
          in
          let next =
            Array.mapi
              (fun i item ->
                if previous.(i) >= 0 then !live.(previous.(i))
                else
                  let initial_label, _, _, _ = descriptions.(i) in
                  let label, _, _ = projected.(i) in
                  {
                    tree_key = keys.(i);
                    tree_value = item;
                    tree_label = Option.value label ~default:initial_label;
                    tree_cells = [||];
                    tree_flags = Array.make (Array.length toggles) false;
                  })
              values
          in
          let structural = (not !started) || !shape <> next_shape in
          if structural then
            Native.reconcile_tree n
              (Array.mapi
                 (fun i (label, expanded, parent, icon) ->
                   ( previous.(i),
                     (if previous.(i) < 0 then next.(i).tree_label else label),
                     expanded,
                     parent,
                     icon ))
                 descriptions);
          Array.iteri (fun i row -> row.tree_value <- values.(i)) next;
          live := next;
          indexes := next_indexes;
          shape := next_shape;
          Array.iteri
            (fun i row ->
              let label, cells, flags = projected.(i) in
              Option.iter
                (fun text ->
                  if text <> row.tree_label then (
                    Native.set_tree_label n i text;
                    row.tree_label <- text))
                label;
              if cells <> row.tree_cells then (
                Native.set_tree_values n i cells;
                row.tree_cells <- cells);
              Array.iteri
                (fun column state ->
                  if state <> row.tree_flags.(column) then (
                    Native.set_tree_toggle n i column state;
                    row.tree_flags.(column) <- state))
                flags)
            next;
          Option.iter (Native.set_tree_icons n) icons;
          Option.iter (Native.set_tree_expansion n) expansion;
          (match !selection_key with
          | Some key when not (Hashtbl.mem next_indexes key) ->
              selection_key := None
          | _ -> ());
          Option.iter
            (fun (item_key, index) ->
              if structural || item_key <> !selection_key then
                Native.select_tree_item n index;
              selection_key := item_key)
            target;
          started := true
        in
        refresh m.initial;
        m.refresh <- refresh :: m.refresh;
        listen m n Native.Tree_select (fun i ->
            let row = !live.(i) in
            selection_key := Some row.tree_key;
            on_change row.tree_value);
        Option.iter
          (fun rename ->
            listen m n Native.Row_rename (fun (i, label) ->
                let row = !live.(i) in
                row.tree_label <- label;
                rename row.tree_value label))
          on_rename;
        Option.iter
          (fun change ->
            listen_tree_expansion m n ~controlled:(Option.is_some expanded_of)
              (fun (i, expanded) -> change !live.(i).tree_value expanded))
          on_expansion_change;
        if Array.length toggles > 0 then
          listen m n Native.Tree_toggle (fun (i, column, state) ->
              if column < 0 || column >= Array.length toggles then
                failwith
                  "Bui: The C kit returned an invalid tree toggle column.";
              let row = !live.(i) in
              row.tree_flags.(column) <- state;
              toggles.(column).Tree.Toggle.on_change row.tree_value state))

  let tab_set kind ?icons ~equal ~pages ~selected ~on_change () =
    let name = "Tab set" in
    let choices = List.map (fun (choice, label, _) -> (choice, label)) pages in
    let choices = check_choices ~name ~equal ~allow_dash:true choices in
    let labels = Array.map snd choices in
    let install m n =
      Native.set_items n labels;
      Option.iter (Native.set_icons n) icons;
      bind_choice m n ~name ~equal ~kind:Native.Tab_change choices
        (Native.select_tab n) selected on_change
    in
    let children =
      List.map
        (fun (_, _, page) ->
          let child = spec page in
          if Option.is_some child.visibility then
            invalid
              "Set visibility on a child within a tab page, not on the page \
               itself.";
          child)
        pages
    in
    element (node_spec kind install (Fixed children))

  let tabs ~equal ~pages ~selected ~on_change () =
    tab_set "tabs" ~equal ~pages ~selected ~on_change ()

  let side_tabs ~equal ~pages ~selected ~on_change () =
    let icons =
      Array.of_list (List.map (fun (_, _, icon, _) -> Icon.name icon) pages)
    in
    let pages =
      List.map (fun (value, title, _, page) -> (value, title, page)) pages
    in
    tab_set "sidetabs" ~icons ~equal ~pages ~selected ~on_change ()

  let swatch ?(enabled = Value.const true) ~label ~value ~on_change () =
    text_line label;
    leaf "swatch" (fun m n ->
        Native.set_text n "label" label;
        property m enabled (set_bool n "enabled");
        let edited = bind ~equal:Color.equal m value (Native.set_swatch n) in
        listen m n Native.Color_change (fun channels ->
            let color = Color.of_native channels in
            edited color;
            on_change color))

  let direction ?(enabled = Value.const true) ~value ~on_change () =
    leaf "normal" (fun m n ->
        property m enabled (set_bool n "enabled");
        let edited =
          bind ~equal:Direction.equal m value (Native.set_direction n)
        in
        listen m n Native.Color_change (fun data ->
            let direction = Direction.of_native data in
            edited direction;
            on_change direction))

  let color_ramp ?(enabled = Value.const true)
      ?(interpolation = Value.const Ramp.Linear) ~value ~on_change () =
    leaf "ramp" (fun m n ->
        property m enabled (set_bool n "enabled");
        property m interpolation (fun mode ->
            Native.set_number n "interpolation"
              (match mode with
              | Ramp.Linear -> 0.
              | Ramp.Ease -> 1.
              | Ramp.Constant -> 3.));
        let edited =
          bind ~equal:Ramp.equal m value (fun Ramp.{ active; data } ->
              Native.set_ramp n data active)
        in
        listen m n Native.Ramp_change (fun (active, data) ->
            let ramp = Ramp.of_native active data in
            edited ramp;
            on_change ramp))

  let curve ?(enabled = Value.const true) ~value ~on_change () =
    leaf "curve" (fun m n ->
        property m enabled (set_bool n "enabled");
        let edited = bind ~equal:Curve.equal m value (Native.set_curve n 0) in
        listen m n Native.Curve_change (fun (_, data) ->
            let curve = Curve.of_native data in
            edited curve;
            on_change curve))

  type curve_channel = Combined | Red | Green | Blue

  let curve_channel_index = function
    | Combined -> 0
    | Red -> 1
    | Green -> 2
    | Blue -> 3

  let curve_channel_of_index = function
    | 0 -> Combined
    | 1 -> Red
    | 2 -> Green
    | 3 -> Blue
    | _ -> failwith "Bui: The C kit returned an invalid curve channel."

  let color_curves ?(enabled = Value.const true) ~combined ~red ~green ~blue
      ~channel ~on_change () =
    leaf "curve" (fun m n ->
        Native.set_number n "channels" 4.;
        property m enabled (set_bool n "enabled");
        let edited =
          Array.mapi
            (fun index value ->
              bind ~equal:Curve.equal m value (Native.set_curve n index))
            [| combined; red; green; blue |]
        in
        property m channel (fun channel ->
            Native.set_number n "channel"
              (float_of_int (curve_channel_index channel)));
        listen m n Native.Curve_change (fun (index, data) ->
            let channel = curve_channel_of_index index in
            let curve = Curve.of_native data in
            edited.(index) curve;
            on_change channel curve))

  let histogram value =
    leaf "histogram" (fun m n ->
        property ~equal:Histogram.equal m value
          (fun Histogram.{ channels; data } ->
            Native.set_histogram n data channels))

  let image ?(fit = Image.Contain) ?width ?height value =
    let requested = function
      | None -> 0
      | Some n when n >= 1 && n <= max_dimension -> n
      | Some _ -> invalid "An image size request must be in 1 to 4096 pixels."
    in
    let width = requested width and height = requested height in
    leaf "image" (fun m n ->
        Native.image_layout n fit width height;
        (* A retained immutable buffer does not need to cross into BUI again. *)
        property ~equal:( == ) m value (fun Image.{ width; height; pixels } ->
            Native.set_image n width height pixels))

  type _ browser_mode =
    | Open_file : string browser_mode
    | Open_files : string list browser_mode
    | Choose_directory : string browser_mode
    | Save_file : string option -> string browser_mode

  let browser : type result model msg.
      ?directory:string ->
      ?filters:File_filter.t list ->
      result browser_mode ->
      on_result:(result option -> msg) ->
      unit ->
      (model, msg) element =
   fun ?directory ?(filters = []) mode ~on_result () ->
    Option.iter
      (fun path ->
        if String.contains path '\000' then
          invalid "A directory path must not contain NUL bytes.";
        if String.length path >= 4096 then
          invalid "A file browser directory must be shorter than 4096 bytes.")
      directory;
    let filters = File_filter.encode filters in
    leaf "filebrowser" (fun m n ->
        Native.set_text n "bookmarks_file" "";
        let kind : result option Native.event_kind =
          match mode with
          | Open_file -> Native.File_result (* the kit's default mode *)
          | Open_files ->
              set_bool n "multiple" true;
              Native.File_results
          | Choose_directory ->
              Native.set_number n "mode" 2.;
              (* BUI directory mode *)
              Native.File_result
          | Save_file _ ->
              Native.set_number n "mode" 1.;
              (* BUI save mode *)
              Native.File_result
        in
        if Array.length filters <> 0 then Native.file_filters n filters;
        Option.iter (Native.set_text n "dir") directory;
        (match mode with
        | Save_file name -> Option.iter (Native.set_text n "file") name
        | _ -> ());
        listen m n kind on_result)

  let file_browser ?directory ?filters ~on_result () =
    browser ?directory ?filters Open_file ~on_result ()

  let file_browser_multiple ?directory ?filters ~on_result () =
    browser ?directory ?filters Open_files ~on_result ()

  let directory_browser ?directory ~on_result () =
    browser ?directory Choose_directory ~on_result ()

  let save_file_browser ?directory ?suggested_name ?filters ~on_result () =
    Option.iter
      (fun name ->
        text_line name;
        if
          name = "" || name = "." || name = ".."
          || name.[0] = '~'
          || String.contains name '/' || String.contains name '\\'
        then
          invalid
            "Use a nonempty file name, not a path, for the suggested name.";
        if String.length name >= 4096 then
          invalid "A suggested file name must be shorter than 4096 bytes.")
      suggested_name;
    browser ?directory ?filters (Save_file suggested_name) ~on_result ()

  let panel ~title ~expanded ~on_toggle child =
    text_line title;
    let opened = "▾ " ^ title and closed = "▸ " ^ title in
    let expanded = Value.from_model expanded in
    let header =
      leaf "button" (fun m n ->
          let caption show =
            Native.set_text n "text" (if show then opened else closed)
          in
          property m expanded caption;
          listen m n Native.Click (fun () -> on_toggle))
    in
    (* The kit's raw panel can change sibling states without an event during
       a drag. The model controls this body instead, without remounting it. *)
    let body = visible expanded (box [ child ]) in
    layout "column" ~spacing:0 (Fixed [ spec header; spec body ])

  let progress fraction =
    leaf "progress" (fun m n ->
        property m fraction (fun x ->
            if not (Float.is_finite x && 0. <= x && x <= 1.) then
              invalid "A progress fraction must be finite and in 0 to 1.";
            Native.set_number n "factor" x))

  let meter ?low ?high ?optimum ~min ~max value =
    let span = max -. min in
    if not (Float.is_finite span && span > 0.) then
      invalid "Meter limits must be finite and have a finite positive range.";
    let low = Option.value low ~default:min in
    let high = Option.value high ~default:max in
    let optimum = Option.value optimum ~default:(min +. (span /. 2.)) in
    if not (min <= low && low <= high && high <= max) then
      invalid "Meter thresholds must satisfy min <= low <= high <= max.";
    if not (min <= optimum && optimum <= max) then
      invalid "The meter optimum must be within its limits.";
    leaf "meter" (fun m n ->
        (* v0.6.0 draws threshold colors only in the native browser-style meter. *)
        set_bool n "html" true;
        Native.set_number n "min" min;
        Native.set_number n "max" max;
        Native.set_number n "low" low;
        Native.set_number n "high" high;
        Native.set_number n "optimum" optimum;
        property m value (fun reading ->
            if not (min <= reading && reading <= max) then
              invalid "A meter reading must be finite and within its limits.";
            Native.set_number n "value" reading))
end

(* The root and each keyed child own a scope. Ordinary descendants share
   that scope, so they do not add work to refresh when their props are static. *)
type 'model mounted = {
  node : Native.node;
  refreshes : ('model -> unit) list;
  forget : unit -> unit;
}

let refresh_all model hooks = List.iter (fun f -> f model) hooks

let distinct_keys keys =
  let set = Hashtbl.create (List.length keys) in
  List.iter
    (fun key ->
      if Hashtbl.mem set key then
        invalid (Printf.sprintf "Duplicate key %S in a keyed layout." key);
      Hashtbl.add set key ())
    keys;
  set

let bind_size scope node = function
  | None -> ()
  | Some (width, height) ->
      let bind_dimension horizontal =
        Option.iter (fun dimension ->
            property scope dimension (fun pixels ->
                if pixels < 1 || pixels > max_dimension then
                  invalid "Requested size must be in 1 to 4096 pixels.";
                if horizontal then Native.request_size node pixels 0
                else Native.request_size node 0 pixels))
      in
      bind_dimension true width;
      bind_dimension false height

let bind_appearance scope ~theme ~font_size =
  if Option.is_some theme || Option.is_some font_size then
    let optional = function
      | None -> Value.const None
      | Some value -> Value.map Option.some value
    in
    let appearance =
      Value.map2
        (fun theme size -> (theme, size))
        (optional theme) (optional font_size)
    in
    let native = scope.runtime.native in
    property scope appearance (fun (theme, size) ->
        Option.iter
          (fun points ->
            if not (Float.is_finite points && 6. <= points && points <= 14.)
            then
              invalid
                "The session font size must be finite and in 6 to 14 points.")
          size;
        Option.iter
          (function
            | Theme.Dark -> Native.set_theme native false
            | Theme.Light -> Native.set_theme native true)
          theme;
        (* A theme can set the default size. An explicit size takes precedence. *)
        Option.iter (Native.set_font_size native) size)

let rec mount_scope ?theme ?font_size runtime initial parent description =
  let scope =
    { runtime; initial; refresh = []; listener_ids = []; forget_children = [] }
  in
  bind_appearance scope ~theme ~font_size;
  let rec walk parent s =
    let node = Native.node runtime.native parent s.kind in
    s.install scope node;
    bind_size scope node s.requested_size;
    Option.iter
      (fun weight ->
        property scope weight (fun value ->
            if value < 0 || value > max_dimension then
              invalid "Row weight must be in 0 to 4096.";
            Native.set_number node "weight" (float_of_int value)))
      s.row_weight;
    Option.iter
      (fun show -> property scope show (set_bool node "visible"))
      s.visibility;
    (match s.children with
    | Fixed [] -> ()
    | Fixed children ->
        let parent = Some node in
        List.iter (fun child -> ignore (walk parent child)) children
    | Keyed (keys, item) -> mount_keyed scope node keys item);
    node
  in
  let node = walk parent description in
  let ids = scope.listener_ids and children = scope.forget_children in
  let forget () =
    List.iter (Hashtbl.remove runtime.listeners) ids;
    List.iter (fun f -> f ()) children
  in
  { node; refreshes = List.rev scope.refresh; forget }

and mount_keyed scope parent project item =
  let runtime = scope.runtime in
  let initial_keys = project scope.initial in
  ignore (distinct_keys initial_keys);
  let by_key = Hashtbl.create (List.length initial_keys) in
  let attach model key =
    let child = mount_scope runtime model (Some parent) (item key) in
    Hashtbl.add by_key key child;
    child
  in
  let refreshes_for keys =
    List.concat_map (fun key -> (Hashtbl.find by_key key).refreshes) keys
  in
  List.iter (fun key -> ignore (attach scope.initial key)) initial_keys;
  let order = ref initial_keys in
  let child_refreshes = ref (refreshes_for !order) in
  let refresh model =
    let next = project model in
    if next == !order || List.equal String.equal next !order then
      refresh_all model !child_refreshes
    else begin
      let wanted = distinct_keys next in
      List.iter
        (fun key ->
          if not (Hashtbl.mem wanted key) then begin
            let child = Hashtbl.find by_key key in
            child.forget ();
            Native.remove child.node;
            Hashtbl.remove by_key key
          end)
        !order;
      List.iteri
        (fun index key ->
          match Hashtbl.find by_key key with
          | child ->
              Native.move parent child.node index;
              refresh_all model child.refreshes
          | exception Not_found ->
              let child = attach model key in
              Native.move parent child.node index)
        next;
      order := next;
      child_refreshes := refreshes_for next
    end
  in
  scope.refresh <- refresh :: scope.refresh;
  scope.forget_children <-
    (fun () -> Hashtbl.iter (fun _ child -> child.forget ()) by_key)
    :: scope.forget_children

type 'model action = Continue of 'model | Quit

type ('model, 'msg) state = {
  session : Native.session;
  update : 'model -> 'msg -> 'model action;
  refresh : ('model -> unit) list;
  listeners : (int, 'msg listener) Hashtbl.t;
  mutable model : 'model;
  mutable stopped : bool;
}

let check_shortcuts shortcuts =
  let count = List.length shortcuts in
  if count > 64 then invalid "A session supports at most 64 shortcuts.";
  let seen = Hashtbl.create count in
  List.iter
    (fun (key, _) ->
      let combo = key.Shortcut.combo in
      if Hashtbl.mem seen combo then
        invalid (Printf.sprintf "Duplicate shortcut %S." combo);
      Hashtbl.add seen combo ())
    shortcuts

let mount session ?theme ?font_size ?on_resize ?on_close_request
    ?on_focus_change ?(timers = []) ~shortcuts initial update view =
  check_shortcuts shortcuts;
  if List.length timers > 16 then
    invalid "A session supports at most 16 application timers.";
  let runtime =
    { native = session; listeners = Hashtbl.create 16; next_id = 0 }
  in
  let root = mount_scope ?theme ?font_size runtime initial None (spec view) in
  Native.context session;
  let timer_scope =
    { runtime; initial; refresh = []; listener_ids = []; forget_children = [] }
  in
  if timers <> [] then (
    Native.bind_timers session
      (Array.of_list
         (List.map
            (fun (timer, message) ->
              let id =
                register runtime (Listen (Native.Click, fun () -> message))
              in
              (timer.Timer.milliseconds, timer.repeat, id))
            timers));
    List.iteri
      (fun i (timer, _) ->
        property timer_scope timer.Timer.enabled
          (Native.timer_enabled session i))
      timers);
  (if shortcuts <> [] then
     let bindings =
       List.map
         (fun (key, msg) ->
           let id = register runtime (Listen (Native.Click, fun () -> msg)) in
           (key.Shortcut.combo, id))
         shortcuts
     in
     Native.bind_shortcuts session (Array.of_list bindings));
  Option.iter
    (fun resize ->
      let id =
        register runtime
          (Listen
             (Native.Window_resize, fun (width, height) -> resize ~width ~height))
      in
      Native.watch_window_size session id)
    on_resize;
  Option.iter
    (fun message ->
      let id = register runtime (Listen (Native.Click, fun () -> message)) in
      Native.watch_window_close session id)
    on_close_request;
  Option.iter
    (fun focus ->
      let id = register runtime (Listen (Native.Window_focus, focus)) in
      Native.watch_window_focus session id)
    on_focus_change;
  {
    session;
    update;
    refresh = List.rev timer_scope.refresh @ root.refreshes;
    listeners = runtime.listeners;
    model = initial;
    stopped = false;
  }

let to_message : type msg. msg listener -> Native.event -> msg =
 fun (Listen (kind, f)) event ->
  match (kind, event) with
  | Native.Click, Native.Clicked _ -> f ()
  | Native.Radio_pick, Native.Clicked _ -> f ()
  | Native.Number_change, Native.Number (_, number) -> f number
  | Native.Tab_change, Native.Number (_, number) -> f number
  | Native.Text_change, Native.Text (_, text) -> f text
  | Native.Submit, Native.Text (_, text) -> f text
  | Native.Color_change, Native.Color (_, channels) -> f channels
  | Native.Row_rename, Native.Rename (_, row, title) -> f (row, title)
  | Native.Tree_select, Native.Index (_, index) -> f index
  | Native.Grid_activate, Native.Number (_, index) -> f index
  | Native.Tree_expansion, Native.Expanded (_, index, expanded) ->
      f (index, expanded)
  | Native.Tree_toggle, Native.Tree_toggled (_, item, column, state) ->
      f (item, column, state)
  | Native.File_result, Native.Text (_, path) -> f (Some path)
  | Native.File_result, Native.Clicked _ -> f None
  | Native.File_results, Native.Text (_, paths) ->
      f (Some (String.split_on_char '\000' paths))
  | Native.File_results, Native.Clicked _ -> f None
  | Native.Scroll_request, Native.Scroll_requested (_, kind, amount) ->
      f (kind, amount)
  | Native.Ramp_change, Native.Ramp_changed (_, active, data) -> f (active, data)
  | Native.Curve_change, Native.Curve_changed (_, channel, data) ->
      f (channel, data)
  | Native.Key_capture, Native.Key_captured (_, key, modifiers) ->
      f (key, modifiers)
  | Native.Text_selection, Native.Selection_changed (_, anchor, caret) ->
      f (anchor, caret)
  | Native.Window_resize, Native.Resized (_, width, height) -> f (width, height)
  | Native.Window_focus, Native.Focused (_, focused) -> f focused
  | _ -> failwith "Bui: The C kit returned an unexpected event payload."

module Inbox = struct
  type endpoint = Closed | Offscreen | Window of Native.session

  type 'msg t = {
    mutex : Mutex.t;
    messages : 'msg Queue.t;
    mutable endpoint : endpoint;
  }

  let create endpoint =
    { mutex = Mutex.create (); messages = Queue.create (); endpoint }

  let with_lock inbox f = Mutex.protect inbox.mutex f

  let post inbox message =
    with_lock inbox (fun () ->
        match inbox.endpoint with
        | Closed -> false
        | (Offscreen | Window _) as endpoint ->
            (* The reader also takes this lock. It cannot take the message
             before the wakeup or clear the wakeup before we append it. *)
            (match endpoint with
            | Window session when Queue.is_empty inbox.messages ->
                Native.inbox_wake session
            | _ -> ());
            Queue.add message inbox.messages;
            true)

  let clear_wake = function
    | Window session -> Native.inbox_clear session
    | Closed | Offscreen -> ()

  let take inbox =
    with_lock inbox (fun () ->
        clear_wake inbox.endpoint;
        if Queue.is_empty inbox.messages then None
        else
          let batch = Queue.create () in
          Queue.transfer inbox.messages batch;
          Some batch)

  let close inbox =
    with_lock inbox (fun () ->
        let endpoint = inbox.endpoint in
        inbox.endpoint <- Closed;
        Queue.clear inbox.messages;
        clear_wake endpoint)
end

let dispatch ?inbox state =
  let posted = Option.bind inbox Inbox.take in
  let apply message =
    match state.update state.model message with
    | Quit ->
        state.stopped <- true;
        false
    | Continue model ->
        state.model <- model;
        true
  in
  let finish changed =
    if changed then (
      refresh_all state.model state.refresh;
      Native.sample_input_state state.session ~notify:false)
  in
  let rec drain_posted batch changed =
    if Queue.is_empty batch then finish changed
    else if apply (Queue.take batch) then drain_posted batch true
  in
  let rec drain_native changed =
    match Native.next_event state.session with
    | Native.Empty -> (
        match posted with
        | None -> finish changed
        | Some batch -> drain_posted batch changed)
    | ( Native.Clicked id
      | Native.Number (id, _)
      | Native.Text (id, _)
      | Native.Color (id, _)
      | Native.Rename (id, _, _)
      | Native.Index (id, _)
      | Native.Expanded (id, _, _)
      | Native.Resized (id, _, _)
      | Native.Focused (id, _)
      | Native.Scroll_requested (id, _, _)
      | Native.Ramp_changed (id, _, _)
      | Native.Curve_changed (id, _, _)
      | Native.Tree_toggled (id, _, _, _)
      | Native.Key_captured (id, _, _)
      | Native.Selection_changed (id, _, _) ) as event -> (
        match Hashtbl.find state.listeners id with
        | exception Not_found -> drain_native changed
        | listener ->
            if apply (to_message listener event) then drain_native true)
  in
  drain_native false;
  if state.stopped then Option.iter Inbox.close inbox

let active = ref false

let with_session f =
  check_thread ();
  if !active then invalid "A BUI session is already active.";
  active := true;
  Fun.protect
    ~finally:(fun () -> active := false)
    (fun () ->
      let session = Native.create () in
      Fun.protect
        ~finally:(fun () -> Native.destroy session)
        (fun () -> f session))

module Clipboard = struct
  type error = Unavailable | Invalid_text | Text_too_large | Read_failed

  (* The X11 host sends the text in one ChangeProperty request. The minimum
     supported request size is 16384 bytes, including the 24-byte header. *)
  let max_write_bytes = 16_360

  let window = ref None

  let with_window session f =
    Fun.protect
      ~finally:(fun () -> window := None)
      (fun () ->
        window := Some session;
        f ())

  let access f =
    check_thread ();
    match !window with
    | Some session when Native.window_open session -> f session
    | _ -> Error Unavailable

  let get_text () =
    access (fun session ->
        match Native.clipboard_get session with
        | None -> Error Read_failed
        | Some text when String.is_valid_utf_8 text -> Ok text
        | Some _ -> Error Invalid_text)

  let set_text text =
    access (fun session ->
        if String.length text > max_write_bytes then Error Text_too_large
        else if String.contains text '\000' || not (String.is_valid_utf_8 text)
        then Error Invalid_text
        else (
          Native.clipboard_set session text;
          Ok ()))

  let error_message = function
    | Unavailable -> "The clipboard needs an open BUI window."
    | Invalid_text -> "The clipboard needs valid UTF-8 text without NUL bytes."
    | Text_too_large -> Printf.sprintf "Copy at most %d bytes." max_write_bytes
    | Read_failed -> "BUI could not read clipboard text."
end

module App = struct
  module Inbox = Inbox

  type nonrec 'model action = 'model action = Continue of 'model | Quit

  let run ?gpu ?theme ?font_size ?(shortcuts = []) ?(timers = []) ?on_ready
      ?on_resize ?on_close_request ?on_focus_change ~title ~width ~height ~init
      ~update view =
    dimensions width height;
    utf8_text title;
    with_session (fun session ->
        let state =
          mount session ?theme ?font_size ?on_resize ?on_close_request
            ?on_focus_change ~timers ~shortcuts init update view
        in
        Native.open_window session title width height gpu;
        let rec loop inbox =
          Native.wait session;
          if Native.window_open session then (
            dispatch ?inbox state;
            if not state.stopped then loop inbox)
        in
        Clipboard.with_window session (fun () ->
            match on_ready with
            | None -> loop None
            | Some start ->
                Native.inbox_enable ();
                let inbox = Inbox.create (Inbox.Window session) in
                Fun.protect
                  ~finally:(fun () -> Inbox.close inbox)
                  (fun () ->
                    start inbox;
                    loop (Some inbox))))
end

module Offscreen = struct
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

  type ('model, 'msg) t = {
    state : ('model, 'msg) state;
    mutable inbox : 'msg Inbox.t option;
    mutable live : bool;
    mutable busy : bool;
  }

  let with_view ?theme ?font_size ?(shortcuts = []) ~width ~height ~init ~update
      view f =
    dimensions width height;
    with_session (fun session ->
        let state =
          mount session ?theme ?font_size ~shortcuts init update view
        in
        Native.open_raster session width height;
        let t = { state; inbox = None; live = true; busy = false } in
        Fun.protect
          ~finally:(fun () ->
            t.live <- false;
            Option.iter Inbox.close t.inbox)
          (fun () -> f t))

  let access t f =
    check_thread ();
    if not t.live then invalid "This view is not live.";
    if t.busy then invalid "Do not enter the view during input or rendering.";
    t.busy <- true;
    Fun.protect ~finally:(fun () -> t.busy <- false) f

  let model t = access t (fun () -> t.state.model)

  let inbox t =
    access t (fun () ->
        if t.state.stopped then invalid "This view quit.";
        match t.inbox with
        | Some inbox -> inbox
        | None ->
            let inbox = Inbox.create Inbox.Offscreen in
            t.inbox <- Some inbox;
            inbox)

  let resize t ~width ~height =
    access t (fun () ->
        dimensions width height;
        Native.resize_raster t.state.session width height)

  let render t = access t (fun () -> Native.render t.state.session)

  let rgb t =
    access t (fun () ->
        ignore (Native.render t.state.session);
        Native.rgb t.state.session)

  let input t prepare send =
    access t (fun () ->
        if t.state.stopped then invalid "This view quit.";
        prepare ();
        try
          send t.state.session;
          Native.sample_input_state t.state.session ~notify:true;
          dispatch ?inbox:t.inbox t.state
        with exn ->
          t.live <- false;
          Option.iter Inbox.close t.inbox;
          raise exn)

  let flush t = input t (fun () -> ()) (fun _ -> ())

  let inside t x y =
    if not (Native.raster_contains t.state.session x y) then
      invalid "The pointer must be inside the raster."

  let drag t ~from:(x0, y0) ~to_:(x1, y1) =
    input t
      (fun () ->
        inside t x0 y0;
        inside t x1 y1)
      (fun session -> Native.gesture session x0 y0 x1 y1)

  let click t ~x ~y = drag t ~from:(x, y) ~to_:(x, y)

  let move_pointer t ~x ~y =
    input t
      (fun () -> inside t x y)
      (fun session -> Native.move_pointer session x y)

  let context_menu t ~x ~y =
    input t
      (fun () -> inside t x y)
      (fun session -> Native.context_menu session x y)

  let scroll ?(ctrl = false) t ~x ~y delta =
    let prepare () =
      inside t x y;
      match delta with
      | Notches n ->
          if n < -max_dimension || n > max_dimension then
            invalid "Wheel delta must be in -4096 to 4096."
      | Pixels dy ->
          if
            (not (Float.is_finite dy))
            || Float.abs dy > float_of_int max_dimension
          then invalid "Pixel scroll delta must be finite and in -4096 to 4096."
    in
    input t prepare (fun session ->
        (* The public sign is the change in position. BUI uses content motion. *)
        match delta with
        | Notches n -> if n <> 0 then Native.wheel session x y (-n) ctrl
        | Pixels dy -> if dy <> 0. then Native.scroll_px session x y (-.dy) ctrl)

  let keys t keys =
    let prepare () =
      List.iter
        (function
          | Text text -> text_line text
          | _ -> ())
        keys
    in
    let send session = function
      | Text text -> Native.key session text "" 0
      | Chord chord ->
          Native.key session "" chord.Shortcut.keysym chord.Shortcut.modifiers
      | Enter -> Native.key session "" "Return" 0
      | Escape -> Native.key session "" "Escape" 0
      | Tab -> Native.key session "" "Tab" 0
      | Backspace -> Native.key session "" "BackSpace" 0
      | Delete -> Native.key session "" "Delete" 0
      | F2 -> Native.key session "" "F2" 0
      | Left -> Native.key session "" "Left" 0
      | Right -> Native.key session "" "Right" 0
      | Up -> Native.key session "" "Up" 0
      | Down -> Native.key session "" "Down" 0
      | Home -> Native.key session "" "Home" 0
      | End -> Native.key session "" "End" 0
    in
    input t prepare (fun session ->
        if keys <> [] then ignore (Native.render session);
        List.iter (send session) keys)
end

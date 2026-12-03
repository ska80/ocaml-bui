module Native = struct
  type session
  type node
  type event_kind = Click | Change

  external version : unit -> string = "ocaml_bui_version"
  external create : unit -> session = "ocaml_bui_create"
  external destroy : session -> unit = "ocaml_bui_destroy"
  external node : session -> node option -> string -> node = "ocaml_bui_node"
  external set_number : node -> string -> float -> unit = "ocaml_bui_set_number"
  external set_text : node -> string -> string -> unit = "ocaml_bui_set_text"
  external listen : session -> node -> event_kind -> int -> unit = "ocaml_bui_listen"
  external next_event : session -> (int * float) option = "ocaml_bui_next_event"
  external context : session -> unit = "ocaml_bui_context"

  external open_window : session -> string -> int -> int -> bool option -> unit
    = "ocaml_bui_open_window"

  external window_open : session -> bool = "ocaml_bui_window_open"
  external wait : session -> unit = "ocaml_bui_wait"
  external open_raster : session -> int -> int -> unit = "ocaml_bui_open_raster"
  external render : session -> int = "ocaml_bui_render"
  external rgb : session -> bytes = "ocaml_bui_rgb"
  external gesture : session -> int -> int -> int -> int -> unit = "ocaml_bui_gesture"
end

let version = Native.version

module Value = struct
  type ('model, 'a) t = Const of 'a | From_model of ('model -> 'a)

  let const x = Const x
  let from_model f = From_model f
end

let invalid what = invalid_arg ("Bui: " ^ what)

let no_nul text =
  if String.contains text '\000' then invalid "Text must not contain NUL bytes."

let max_dimension = 4096

let dimensions width height =
  if min width height < 1 || max width height > max_dimension then
    invalid "Width and height must be in 1 to 4096."

let finite what v = if not (Float.is_finite v) then invalid what
let set_bool node key value = Native.set_number node key (if value then 1. else 0.)

let set_text node key text =
  no_nul text;
  Native.set_text node key text

type ('model, 'msg) mounting = {
  native : Native.session;
  initial : 'model;
  mutable refresh : ('model -> unit) list;
  mutable listeners : (float -> 'msg) list;
  mutable next_id : int;
}

type ('model, 'msg) spec = {
  kind : string;
  install : ('model, 'msg) mounting -> Native.node -> unit;
  children : ('model, 'msg) spec list;
}

module type Element = sig
  type model
  type msg

  val spec : (model, msg) spec
end

type ('model, 'msg) element =
  (module Element with type model = 'model and type msg = 'msg)

let spec (type model msg) (module E : Element with type model = model and type msg = msg) =
  E.spec

let element (type model msg) (s : (model, msg) spec) : (model, msg) element =
  (module struct
    type nonrec model = model
    type nonrec msg = msg

    let spec = s
  end)

(* Return a function that records a native edit before the next refresh.
   Only scalar properties use this function. *)
let bind mounting expr write =
  match expr with
  | Value.Const value ->
      write value;
      fun _ -> ()
  | Value.From_model project ->
      let last = ref (project mounting.initial) in
      write !last;
      let refresh model =
        let value = project model in
        if value <> !last then (
          write value;
          last := value)
      in
      mounting.refresh <- refresh :: mounting.refresh;
      fun value -> last := value

let property mounting expr write =
  let _record_edit = bind mounting expr write in
  ()

let listen mounting node kind to_message =
  let id = mounting.next_id in
  Native.listen mounting.native node kind id;
  mounting.next_id <- id + 1;
  mounting.listeners <- to_message :: mounting.listeners

module Widget = struct
  let layout kind ?padding ?spacing children =
    let valid n =
      if n < 0 || n > max_dimension then invalid "Padding and spacing must be in 0 to 4096."
    in
    Option.iter valid padding;
    Option.iter valid spacing;
    let install _ node =
      let set key n = Native.set_number node key (float_of_int n) in
      Option.iter (set "padding") padding;
      Option.iter (set "spacing") spacing
    in
    element { kind; install; children = List.map spec children }

  let column ?padding ?spacing children = layout "column" ?padding ?spacing children
  let row ?padding ?spacing children = layout "row" ?padding ?spacing children
  let box ?padding ?spacing children = layout "box" ?padding ?spacing children
  let leaf kind install = element { kind; install; children = [] }
  let label text = leaf "label" (fun m n -> property m text (set_text n "text"))
  let separator () = leaf "separator" (fun _ _ -> ())

  let button ?(enabled = Value.const true) ~text ~on_click () =
    no_nul text;
    leaf "button" (fun m n ->
      Native.set_text n "text" text;
      property m enabled (set_bool n "enabled");
      listen m n Native.Click (fun _ -> on_click))

  let checkbox ?(enabled = Value.const true) ~label ~value ~on_change () =
    no_nul label;
    leaf "checkbox" (fun m n ->
      Native.set_text n "label" label;
      property m enabled (set_bool n "enabled");
      let edited = bind m value (set_bool n "value") in
      listen m n Native.Change (fun number ->
        let checked = number <> 0. in
        edited checked;
        on_change checked))

  let slider ?(enabled = Value.const true) ~label ~min ~max ~value ~on_change () =
    no_nul label;
    let bad_range = "Slider limits must be finite and have a finite positive range." in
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
      listen m n Native.Change (fun number ->
        edited number;
        on_change number))

  let progress fraction =
    leaf "progress" (fun m n ->
      property m fraction (fun x ->
        if not (Float.is_finite x && 0. <= x && x <= 1.) then
          invalid "A progress fraction must be finite and in 0 to 1.";
        Native.set_number n "factor" x))
end

type 'model action = Continue of 'model | Quit

type ('model, 'msg) state = {
  session : Native.session;
  update : 'model -> 'msg -> 'model action;
  refresh : ('model -> unit) list;
  listeners : (float -> 'msg) array;
  mutable model : 'model;
  mutable stopped : bool;
}

let mount session initial update view =
  let m = { native = session; initial; refresh = []; listeners = []; next_id = 0 } in
  let rec walk parent s =
    let node = Native.node session parent s.kind in
    s.install m node;
    match s.children with
    | [] -> ()
    | children -> List.iter (walk (Some node)) children
  in
  walk None (spec view);
  Native.context session;
  { session; update; refresh = List.rev m.refresh;
    listeners = Array.of_list (List.rev m.listeners); model = initial; stopped = false }

let dispatch state =
  let rec drain changed =
    match Native.next_event state.session with
    | None -> if changed then List.iter (fun f -> f state.model) state.refresh
    | Some (id, number) ->
        let msg = state.listeners.(id) number in
        match state.update state.model msg with
        | Quit -> state.stopped <- true
        | Continue model ->
            state.model <- model;
            drain true
  in
  drain false

(* Keep process-wide BUI state on the thread that loaded this module. *)
let ui_domain = Domain.self ()
let ui_thread = Thread.id (Thread.self ())
let active = ref false

let check_thread () =
  if Domain.self () <> ui_domain || Thread.id (Thread.self ()) <> ui_thread then
    invalid "Use BUI on the thread that loaded the module."

let with_session f =
  check_thread ();
  if !active then invalid "A BUI session is already active.";
  active := true;
  Fun.protect ~finally:(fun () -> active := false) (fun () ->
    let session = Native.create () in
    Fun.protect ~finally:(fun () -> Native.destroy session) (fun () -> f session))

module App = struct
  type nonrec 'model action = 'model action = Continue of 'model | Quit

  let run ?gpu ~title ~width ~height ~init ~update view =
    dimensions width height;
    no_nul title;
    with_session (fun session ->
      let state = mount session init update view in
      Native.open_window session title width height gpu;
      while not state.stopped && Native.window_open session do
        Native.wait session;
        dispatch state
      done)
end

module Offscreen = struct
  type ('model, 'msg) t = {
    state : ('model, 'msg) state;
    width : int;
    height : int;
    mutable live : bool;
    mutable busy : bool;
  }

  let with_view ~width ~height ~init ~update view f =
    dimensions width height;
    with_session (fun session ->
      let state = mount session init update view in
      Native.open_raster session width height;
      let t = { state; width; height; live = true; busy = false } in
      Fun.protect ~finally:(fun () -> t.live <- false) (fun () -> f t))

  let access t f =
    check_thread ();
    if not t.live then invalid "This view is not live.";
    if t.busy then invalid "Do not enter the view during input or rendering.";
    t.busy <- true;
    Fun.protect ~finally:(fun () -> t.busy <- false) f

  let model t = access t (fun () -> t.state.model)
  let render t = access t (fun () -> Native.render t.state.session)

  let rgb t =
    access t (fun () ->
      ignore (Native.render t.state.session);
      Native.rgb t.state.session)

  let drag t ~from:(x0, y0) ~to_:(x1, y1) =
    access t (fun () ->
      if t.state.stopped then invalid "This view quit.";
      let point x y =
        if x < 0 || x >= t.width || y < 0 || y >= t.height then
          invalid "The pointer must be inside the raster."
      in
      point x0 y0;
      point x1 y1;
      try
        Native.gesture t.state.session x0 y0 x1 y1;
        dispatch t.state
      with exn ->
        t.live <- false;
        raise exn)

  let click t ~x ~y = drag t ~from:(x, y) ~to_:(x, y)
end

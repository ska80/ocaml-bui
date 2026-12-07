open Bui
module W = Widget
module V = Value

type state = { text : string; confirm_close : bool }

type message = Edit of string | Clear | Reset | Close | Keep_editing | Discard

let initial_text = "Meeting notes\n- Write down the next step.\n"

let initial = { text = initial_text; confirm_close = false }

let update model = function
  | Edit text -> App.Continue { model with text }
  | Clear -> App.Continue { model with text = "" }
  | Reset -> App.Continue initial
  | Close when String.equal model.text initial_text -> App.Quit
  | Close -> App.Continue { model with confirm_close = true }
  | Keep_editing -> App.Continue { model with confirm_close = false }
  | Discard -> App.Quit

let line_count text =
  let count =
    String.fold_left (fun n c -> if c = '\n' then n + 1 else n) 1 text
  in
  Printf.sprintf "%d %s" count (if count = 1 then "line" else "lines")

module Toolbar : Element with type model = state and type msg = message = struct
  type model = state

  type msg = message

  let spec =
    spec
      (W.grid ~columns:2
         [
           W.label (V.from_model (fun m -> line_count m.text));
           W.button ?icon:(Icon.of_name "REMOVE") ~text:"Clear" ~on_click:Clear
             ();
           W.button ?icon:(Icon.of_name "LOOP_BACK") ~text:"Reset"
             ~on_click:Reset ();
           W.button ?icon:(Icon.of_name "CANCEL") ~text:"Close" ~on_click:Close
             ();
         ])
end

let confirm_close =
  W.keyed_column
    ~keys:(fun m -> if m.confirm_close then [ "confirm" ] else [])
    ~item:(fun _ ->
      W.row ~spacing:8
        [
          W.label (V.const "Discard changes?");
          W.button ~text:"Keep editing" ~on_click:Keep_editing ();
          W.button ~text:"Discard" ~on_click:Discard ();
        ])
    ()

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.label ?icon:(Icon.of_name "FILE_TEXT") (V.const "Notes");
      (module Toolbar);
      confirm_close;
      W.text_area ~rows:8
        ~value:(V.from_model (fun m -> m.text))
        ~on_change:(fun text -> Edit text)
        ();
    ]

let () =
  App.run ~title:"BUI notes" ~width:420 ~height:280 ~init:initial ~update
    ~on_close_request:Close view

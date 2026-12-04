open Bui
module W = Widget
module V = Value

type message = Edit of string | Clear | Reset | Close

let initial = "Meeting notes\n- Write down the next step.\n"

let update _ = function
  | Edit text -> App.Continue text
  | Clear -> App.Continue ""
  | Reset -> App.Continue initial
  | Close -> App.Quit

let line_count text =
  let count =
    String.fold_left (fun n c -> if c = '\n' then n + 1 else n) 1 text
  in
  Printf.sprintf "%d %s" count (if count = 1 then "line" else "lines")

module Toolbar : Element with type model = string and type msg = message =
struct
  type model = string

  type msg = message

  let spec =
    spec
      (W.grid ~columns:2
         [
           W.label (V.from_model line_count);
           W.button ?icon:(Icon.of_name "REMOVE") ~text:"Clear" ~on_click:Clear
             ();
           W.button ?icon:(Icon.of_name "LOOP_BACK") ~text:"Reset"
             ~on_click:Reset ();
           W.button ?icon:(Icon.of_name "CANCEL") ~text:"Close" ~on_click:Close
             ();
         ])
end

let view : (string, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.label ?icon:(Icon.of_name "FILE_TEXT") (V.const "Notes");
      (module Toolbar);
      W.text_area ~rows:8 ~value:(V.from_model Fun.id)
        ~on_change:(fun text -> Edit text)
        ();
    ]

let () =
  App.run ~title:"BUI notes" ~width:420 ~height:250 ~init:initial ~update view

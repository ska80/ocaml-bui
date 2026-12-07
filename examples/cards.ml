open Bui
module W = Widget
module V = Value

type state = { order : string list; columns : int; status : string }

type message =
  | Reverse
  | Switch_columns
  | Window_resized of int
  | Remove of string
  | Edit of string * string
  | Close

let initial =
  { order = [ "Alpha"; "Beta"; "Gamma"; "Delta" ]; columns = 2; status = "" }

let update model = function
  | Reverse -> App.Continue { model with order = List.rev model.order }
  | Switch_columns ->
      App.Continue { model with columns = (if model.columns = 2 then 3 else 2) }
  | Window_resized width ->
      App.Continue { model with columns = (if width >= 650 then 3 else 2) }
  | Remove key ->
      App.Continue
        { model with order = List.filter (fun k -> k <> key) model.order }
  | Edit (key, text) -> App.Continue { model with status = key ^ ": " ^ text }
  | Close -> App.Quit

let card key =
  W.box ~padding:6 ~spacing:4
    [
      W.label (V.const key);
      W.text_input ~placeholder:"Draft" ~value:(V.const "")
        ~on_change:(fun text -> Edit (key, text))
        ();
      W.button ~text:"Remove" ~on_click:(Remove key) ();
    ]

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.row ~spacing:8
        [
          W.button ~text:"Reverse" ~on_click:Reverse ();
          W.button ~text:"Switch columns" ~on_click:Switch_columns ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
      W.label (V.from_model (fun m -> m.status));
      W.keyed_grid
        ~columns:(V.from_model (fun m -> m.columns))
        ~keys:(fun m -> m.order)
        ~item:card ();
    ]

let () =
  App.run ~title:"BUI cards" ~width:540 ~height:290 ~init:initial ~update
    ~on_resize:(fun ~width ~height:_ -> Window_resized width)
    view

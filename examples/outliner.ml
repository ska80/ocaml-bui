open Bui
module W = Widget
module V = Value

type entry = Scene | Collection | Cube | Sphere | Camera | Light

type message = Select of entry | Rename of entry * string | Clear | Close

type state = { selected : entry option; last_rename : (entry * string) option }

let key = function
  | Scene -> "scene"
  | Collection -> "collection"
  | Cube -> "cube"
  | Sphere -> "sphere"
  | Camera -> "camera"
  | Light -> "light"

let roots =
  [
    Tree.item ~label:"Scene" Scene
      [
        Tree.item ~label:"Collection" ~expanded:false Collection
          [
            Tree.item ~label:"Cube" Cube []; Tree.item ~label:"Sphere" Sphere [];
          ];
        Tree.item ~label:"Camera" Camera [];
      ];
    Tree.item ~label:"Light" Light [];
  ]

let init = { selected = None; last_rename = None }

let update model = function
  | Select item -> App.Continue { model with selected = Some item }
  | Rename (item, title) ->
      App.Continue { model with last_rename = Some (item, title) }
  | Clear -> App.Continue { model with selected = None }
  | Close -> App.Quit

let status model =
  let selection =
    match model.selected with
    | None -> "No selection"
    | Some item -> "Selected ID: " ^ key item
  in
  match model.last_rename with
  | None -> selection
  | Some (item, title) ->
      Printf.sprintf "%s  |  Renamed %s to %s" selection (key item) title

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.from_model status);
      W.tree_view ~rows:7 ~key ~roots
        ~selected:(V.from_model (fun m -> m.selected))
        ~on_change:(fun item -> Select item)
        ~on_rename:(fun item title -> Rename (item, title))
        ();
      W.row ~spacing:8
        [
          W.button ~text:"Clear selection" ~on_click:Clear ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () = App.run ~title:"BUI outliner" ~width:440 ~height:240 ~init ~update view

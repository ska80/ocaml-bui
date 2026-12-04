open Bui
module W = Widget
module V = Value

type entry = Scene | Collection | Cube | Sphere | Camera | Light

type message =
  | Select of entry
  | Rename of entry * string
  | Expansion of entry * bool
  | Clear
  | Close

type state = {
  selected : entry option;
  last_rename : (entry * string) option;
  last_expansion : (entry * bool) option;
}

let key = function
  | Scene -> "scene"
  | Collection -> "collection"
  | Cube -> "cube"
  | Sphere -> "sphere"
  | Camera -> "camera"
  | Light -> "light"

let roots =
  let mesh = Icon.of_name "OUTLINER_OB_MESH" in
  [
    Tree.item
      ?icon:(Icon.of_name "SCENE_DATA")
      ~label:"Scene" Scene
      [
        Tree.item
          ?icon:(Icon.of_name "OUTLINER_COLLECTION")
          ~label:"Collection" ~expanded:false Collection
          [
            Tree.item ?icon:mesh ~label:"Cube" Cube [];
            Tree.item ?icon:mesh ~label:"Sphere" Sphere [];
          ];
        Tree.item
          ?icon:(Icon.of_name "OUTLINER_OB_CAMERA")
          ~label:"Camera" Camera [];
      ];
    Tree.item ?icon:(Icon.of_name "OUTLINER_OB_LIGHT") ~label:"Light" Light [];
  ]

let init = { selected = None; last_rename = None; last_expansion = None }

let update model = function
  | Select item -> App.Continue { model with selected = Some item }
  | Rename (item, title) ->
      App.Continue { model with last_rename = Some (item, title) }
  | Expansion (item, open_) ->
      App.Continue { model with last_expansion = Some (item, open_) }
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

let expansion_status model =
  match model.last_expansion with
  | None -> "No branch changes yet"
  | Some (item, open_) ->
      Printf.sprintf "%s %s" (if open_ then "Opened" else "Closed") (key item)

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.from_model status);
      W.label (V.from_model expansion_status);
      W.tree_view ~rows:7 ~key ~roots
        ~selected:(V.from_model (fun m -> m.selected))
        ~on_change:(fun item -> Select item)
        ~on_rename:(fun item title -> Rename (item, title))
        ~on_expansion_change:(fun item open_ -> Expansion (item, open_))
        ();
      W.row ~spacing:8
        [
          W.button ~text:"Clear selection" ~on_click:Clear ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () = App.run ~title:"BUI outliner" ~width:440 ~height:270 ~init ~update view

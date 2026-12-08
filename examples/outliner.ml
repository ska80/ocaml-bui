open Bui
module W = Widget
module V = Value

type entry = Scene | Collection | Cube | Sphere | Camera | Light

type message =
  | Select of entry
  | Rename of entry * string
  | Expansion of entry * bool
  | Update_counts
  | Mark_selected
  | Clear
  | Close

type state = {
  selected : entry option;
  last_rename : (entry * string) option;
  last_expansion : (entry * bool) option;
  names : (entry * string) list;
  extra_vertices : int;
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

let init =
  {
    selected = None;
    last_rename = None;
    last_expansion = None;
    names = [];
    extra_vertices = 0;
  }

let display_name model item =
  Option.value
    (List.assoc_opt item model.names)
    ~default:(String.capitalize_ascii (key item))

let set_name model item title =
  (item, title) :: List.remove_assoc item model.names

let columns =
  [
    Tree.Column.text ~title:"Type"
      ~value:(fun _ -> function
        | Scene -> "Scene"
        | Collection -> "Collection"
        | Cube | Sphere -> "Mesh"
        | Camera -> "Camera"
        | Light -> "Light")
      ();
    Tree.Column.make ~title:"Vertices"
      ~value:(fun model -> function
        | Cube -> Some (8 + model.extra_vertices)
        | Sphere -> Some (482 + model.extra_vertices)
        | _ -> None)
      ~format:(function
        | None -> ""
        | Some count -> string_of_int count)
      ();
  ]

let update model = function
  | Select item -> App.Continue { model with selected = Some item }
  | Rename (item, title) ->
      App.Continue
        {
          model with
          last_rename = Some (item, title);
          names = set_name model item title;
        }
  | Expansion (item, open_) ->
      App.Continue { model with last_expansion = Some (item, open_) }
  | Update_counts ->
      App.Continue { model with extra_vertices = model.extra_vertices + 1 }
  | Mark_selected -> (
      match model.selected with
      | None -> App.Continue model
      | Some item ->
          App.Continue
            {
              model with
              names = set_name model item (display_name model item ^ " *");
            })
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
      W.label
        (V.const "Vertex counts are simulated. Update counts changes the model.");
      W.tree_view ~rows:7 ~key ~roots ~columns ~label_header:"Object"
        ~label_of:display_name
        ~selected:(V.from_model (fun m -> m.selected))
        ~on_change:(fun item -> Select item)
        ~on_rename:(fun item title -> Rename (item, title))
        ~on_expansion_change:(fun item open_ -> Expansion (item, open_))
        ();
      W.row ~spacing:8
        [
          W.button ~text:"Update counts" ~on_click:Update_counts ();
          W.button ~text:"Mark selected" ~on_click:Mark_selected
            ~enabled:(V.from_model (fun m -> Option.is_some m.selected))
            ();
          W.button ~text:"Clear selection" ~on_click:Clear ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () = App.run ~title:"BUI outliner" ~width:660 ~height:340 ~init ~update view

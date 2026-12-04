open Bui
module W = Widget
module V = Value

type asset = Asset of int

type state = { selected : asset; last_rename : (asset * string) option }

type message = Choose of asset | Rename of asset * string | Jump | Close

let items =
  List.init 24 (fun i -> (Asset (i + 1), Printf.sprintf "Mesh %02d" (i + 1)))

let mesh_icon = Icon.of_name "OUTLINER_OB_MESH"

let init = { selected = Asset 1; last_rename = None }

let update model = function
  | Choose selected -> App.Continue { model with selected }
  | Rename (item, title) ->
      App.Continue { model with last_rename = Some (item, title) }
  | Jump -> App.Continue { model with selected = Asset 24 }
  | Close -> App.Quit

let status model =
  let (Asset selected) = model.selected in
  match model.last_rename with
  | None -> Printf.sprintf "Selected ID: %02d" selected
  | Some (Asset id, title) ->
      Printf.sprintf "Selected ID: %02d   |   Renamed %02d to %s" selected id
        title

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.from_model status);
      W.list_view ~rows:6 ~equal:( = ) ~items
        ~icon_of:(fun _ -> mesh_icon)
        ~value:(V.from_model (fun m -> m.selected))
        ~on_change:(fun item -> Choose item)
        ~on_rename:(fun item title -> Rename (item, title))
        ();
      W.row ~spacing:8
        [
          W.button ~text:"Jump to last" ~on_click:Jump ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () = App.run ~title:"BUI catalog" ~width:420 ~height:230 ~init ~update view

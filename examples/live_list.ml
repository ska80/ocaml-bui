open Bui
module V = Value
module W = Widget

type model = {
  samples : (int * string) list;
  selected : int option;
  next : int;
}

type message =
  | Add
  | Remove
  | Reverse
  | Choose of int option
  | Rename of int * string

let initial =
  {
    samples = [ (1, "Kick"); (2, "Snare"); (3, "Hi-hat") ];
    selected = Some 1;
    next = 4;
  }

let update model = function
  | Add ->
      let id = model.next in
      let samples = model.samples @ [ (id, Printf.sprintf "Sample %d" id) ] in
      App.Continue { samples; selected = Some id; next = id + 1 }
  | Remove ->
      let samples =
        List.filter (fun (id, _) -> Some id <> model.selected) model.samples
      in
      App.Continue { model with samples; selected = None }
  | Reverse -> App.Continue { model with samples = List.rev model.samples }
  | Choose selected -> App.Continue { model with selected }
  | Rename (id, text) ->
      let samples =
        List.map
          (fun (key, old) -> (key, if key = id then text else old))
          model.samples
      in
      App.Continue { model with samples }

let view =
  let icon = Icon.of_name "FILE_SOUND" in
  let toolbar =
    W.row ~spacing:6
      [
        W.button ~text:"Add sample" ~on_click:Add ();
        W.button ~text:"Reverse order" ~on_click:Reverse ();
        W.button ~text:"Remove selected"
          ~enabled:(V.from_model (fun m -> Option.is_some m.selected))
          ~on_click:Remove ();
      ]
  in
  W.column ~padding:12 ~spacing:8
    [
      toolbar;
      W.keyed_list_view ~rows:6
        ~icon_of:(fun _ -> icon)
        ~key:string_of_int
        ~items:(fun m -> m.samples)
        ~selected:(V.from_model (fun m -> m.selected))
        ~on_change:(fun id -> Choose id)
        ~on_rename:(fun id text -> Rename (id, text))
        ();
      W.label
        (V.from_model (fun m ->
             match m.selected with
             | None -> "No sample selected"
             | Some id -> Printf.sprintf "Selected sample ID: %d" id));
    ]

let () =
  App.run ~title:"BUI live list" ~width:440 ~height:220 ~init:initial ~update
    view

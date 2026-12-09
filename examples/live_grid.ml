open Bui
module V = Value
module W = Widget

type model = {
  tiles : (int * string * Color.t option) list;
  selected : int option;
  activated : int option;
  next : int;
}

type message =
  | Add
  | Remove
  | Reverse
  | Toggle_preview
  | Select of int option
  | Activate of int

let colors =
  [|
    Color.rgb ~r:0.8 ~g:0.26 ~b:0.18;
    Color.rgb ~r:0.1 ~g:0.58 ~b:0.39;
    Color.rgb ~r:0.2 ~g:0.45 ~b:0.92;
  |]

let preview id = Some colors.((id - 1) mod Array.length colors)

let tile id = (id, Printf.sprintf "Tile %d" id, preview id)

let initial =
  {
    tiles = List.map tile [ 1; 2; 3; 4; 5 ];
    selected = Some 1;
    activated = None;
    next = 6;
  }

let update model = function
  | Add ->
      App.Continue
        {
          model with
          tiles = model.tiles @ [ tile model.next ];
          next = model.next + 1;
        }
  | Remove ->
      let tiles =
        List.filter (fun (id, _, _) -> Some id <> model.selected) model.tiles
      in
      App.Continue { model with tiles; selected = None }
  | Reverse -> App.Continue { model with tiles = List.rev model.tiles }
  | Select selected -> App.Continue { model with selected }
  | Activate id -> App.Continue { model with activated = Some id }
  | Toggle_preview ->
      let tiles =
        List.map
          (fun ((id, name, color) as entry) ->
            if Some id <> model.selected then entry
            else (id, name, if Option.is_some color then None else preview id))
          model.tiles
      in
      App.Continue { model with tiles }

let view =
  let selected = V.from_model (fun m -> m.selected) in
  let has_selection = V.map Option.is_some selected in
  let icon = Icon.of_name "FILE_IMAGE" in
  W.column ~padding:12 ~spacing:8
    [
      W.row ~spacing:8
        [
          W.button ~text:"Add tile" ~on_click:Add ();
          W.button ~text:"Reverse order" ~on_click:Reverse ();
          W.button ~text:"Toggle preview" ~enabled:has_selection
            ~on_click:Toggle_preview ();
          W.button ~text:"Remove selected" ~enabled:has_selection
            ~on_click:Remove ();
        ];
      W.keyed_grid_view ~rows:3 ~key:string_of_int
        ~icon_of:(fun _ -> icon)
        ~items:(fun m -> m.tiles)
        ~selected
        ~on_change:(fun id -> Select id)
        ~on_activate:(fun id -> Activate id)
        ();
      W.label
        (V.from_model (fun m ->
             match m.activated with
             | None -> "Double-click a tile or press Enter to activate it."
             | Some id -> Printf.sprintf "Last activated tile ID: %d" id));
    ]

let () =
  App.run ~title:"BUI live grid" ~width:470 ~height:350 ~init:initial ~update
    view

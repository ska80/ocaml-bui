open Bui
module W = Widget
module V = Value

type model = {
  order : string list;
  names : (string * string) list;
  selected : string option;
  expanded : bool;
  next : int;
}

type message =
  | Select of string
  | Rename of string * string
  | Expansion of string * bool
  | Add
  | Remove
  | Reverse
  | Close

let initial =
  {
    order = [ "item-1"; "item-2" ];
    names = [ ("objects", "Objects"); ("item-1", "Cube"); ("item-2", "Sphere") ];
    selected = None;
    expanded = true;
    next = 3;
  }

let name model id = List.assoc id model.names

let roots model =
  [
    Tree.item ~label:(name model "objects") "objects"
      (List.map (fun id -> Tree.item ~label:(name model id) id []) model.order);
  ]

let update model = function
  | Select id -> App.Continue { model with selected = Some id }
  | Rename (id, text) ->
      App.Continue
        { model with names = (id, text) :: List.remove_assoc id model.names }
  | Expansion ("objects", expanded) -> App.Continue { model with expanded }
  | Expansion _ -> App.Continue model
  | Add ->
      let id = Printf.sprintf "item-%d" model.next in
      App.Continue
        {
          model with
          order = model.order @ [ id ];
          names = (id, Printf.sprintf "Object %d" model.next) :: model.names;
          next = model.next + 1;
        }
  | Remove -> (
      match model.selected with
      | Some id when id <> "objects" ->
          App.Continue
            {
              model with
              order = List.filter (( <> ) id) model.order;
              names = List.remove_assoc id model.names;
              selected = None;
            }
      | _ -> App.Continue model)
  | Reverse -> App.Continue { model with order = List.rev model.order }
  | Close -> App.Quit

let columns = [ Tree.Column.text ~title:"ID" ~value:(fun _ id -> id) () ]

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.const "Add, remove, and reorder items without replacing the tree.");
      W.keyed_tree_view ~key:Fun.id ~roots ~columns ~label_header:"Object"
        ~label_of:name
        ~selected:(V.from_model (fun m -> m.selected))
        ~on_change:(fun id -> Select id)
        ~on_rename:(fun id text -> Rename (id, text))
        ~expanded_of:(fun m id -> id = "objects" && m.expanded)
        ~on_expansion_change:(fun id open_ -> Expansion (id, open_))
        ();
      W.label
        (V.from_model (fun m ->
             Printf.sprintf "%d objects. Selected: %s" (List.length m.order)
               (Option.value m.selected ~default:"none")));
      W.row ~spacing:8
        [
          W.button ~text:"Add" ~on_click:Add ();
          W.button ~text:"Remove" ~on_click:Remove
            ~enabled:
              (V.from_model (fun m ->
                   match m.selected with
                   | Some id -> id <> "objects"
                   | None -> false))
            ();
          W.button ~text:"Reverse" ~on_click:Reverse ();
          W.button ~text:"Open group" ~on_click:(Expansion ("objects", true)) ();
          W.button ~text:"Close group"
            ~on_click:(Expansion ("objects", false))
            ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~title:"BUI live outliner" ~width:580 ~height:300 ~init:initial
    ~update view

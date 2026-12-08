open Bui
module W = Widget
module V = Value

type entry = Collection | Cube | Sphere | Light

type model = {
  selected : entry option;
  hidden : entry list;
  locked : entry list;
  last : string;
}

type message =
  | Select of entry
  | Hide of entry * bool
  | Lock of entry * bool
  | Reset
  | Close

let key = function
  | Collection -> "collection"
  | Cube -> "cube"
  | Sphere -> "sphere"
  | Light -> "light"

let roots =
  [
    Tree.item ~label:"Collection" Collection
      [ Tree.item ~label:"Cube" Cube []; Tree.item ~label:"Sphere" Sphere [] ];
    Tree.item ~label:"Light" Light [];
  ]

let initial =
  { selected = None; hidden = []; locked = []; last = "No flag changes yet." }

let icon name =
  match Icon.of_name name with
  | Some icon -> icon
  | None -> failwith ("Missing icon " ^ name)

let flag items item state =
  if state then item :: List.filter (( <> ) item) items
  else List.filter (( <> ) item) items

let toggles =
  [
    Tree.Toggle.make ~off_icon:(icon "HIDE_OFF") ~on_icon:(icon "HIDE_ON")
      ~value:(fun m item -> List.mem item m.hidden)
      ~on_change:(fun item state -> Hide (item, state))
      ();
    Tree.Toggle.make ~off_icon:(icon "UNLOCKED") ~on_icon:(icon "LOCKED")
      ~value:(fun m item -> List.mem item m.locked)
      ~on_change:(fun item state -> Lock (item, state))
      ();
  ]

let update model = function
  | Select item -> App.Continue { model with selected = Some item }
  | Hide (item, state) ->
      App.Continue
        {
          model with
          hidden = flag model.hidden item state;
          last = Printf.sprintf "%s: hidden = %b" (key item) state;
        }
  | Lock (item, state) ->
      App.Continue
        {
          model with
          locked = flag model.locked item state;
          last = Printf.sprintf "%s: locked = %b" (key item) state;
        }
  | Reset ->
      App.Continue
        {
          model with
          hidden = [];
          locked = [];
          last = "Flags reset from the model.";
        }
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.const "Right columns: hidden (eye) and locked (padlock).");
      W.label
        (V.from_model (fun m ->
             Printf.sprintf "Selected: %s. %s"
               (match m.selected with
               | None -> "none"
               | Some item -> key item)
               m.last));
      W.tree_view ~key ~roots ~toggles ~rows:6
        ~selected:(V.from_model (fun m -> m.selected))
        ~on_change:(fun item -> Select item)
        ();
      W.row ~spacing:8
        [
          W.button ~text:"Reset flags" ~on_click:Reset ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~title:"BUI tree flags" ~width:560 ~height:260 ~init:initial ~update
    view

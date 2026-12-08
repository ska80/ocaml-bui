open Bui
module W = Widget
module V = Value

type state = {
  appearance_open : bool;
  notes_open : bool;
  opacity : float;
  show_grid : bool;
  grid_spacing : int;
  notes : string;
}

type message =
  | Toggle_appearance
  | Toggle_notes
  | Opacity of float
  | Grid of bool
  | Grid_spacing of int
  | Notes of string
  | Close

let init =
  {
    appearance_open = true;
    notes_open = false;
    opacity = 0.75;
    show_grid = true;
    grid_spacing = 16;
    notes = "Collapse Notes to keep the editor out of the way.";
  }

let update model = function
  | Toggle_appearance ->
      App.Continue { model with appearance_open = not model.appearance_open }
  | Toggle_notes ->
      App.Continue { model with notes_open = not model.notes_open }
  | Opacity opacity -> App.Continue { model with opacity }
  | Grid show_grid -> App.Continue { model with show_grid }
  | Grid_spacing grid_spacing -> App.Continue { model with grid_spacing }
  | Notes notes -> App.Continue { model with notes }
  | Close -> App.Quit

let appearance =
  W.panel ~title:"Appearance"
    ~expanded:(fun m -> m.appearance_open)
    ~on_toggle:Toggle_appearance
    (W.column ~spacing:6
       [
         W.tooltip "Grid spacing\nShow or hide the spacing field."
           (W.toggle ~label:"Show grid" ?icon:(Icon.of_name "HIDE_ON")
              ?pressed_icon:(Icon.of_name "HIDE_OFF")
              ~value:(V.from_model (fun m -> m.show_grid))
              ~on_change:(fun shown -> Grid shown)
              ());
         W.visible
           (V.from_model (fun m -> m.show_grid))
           (W.int_input ~label:"Grid spacing" ~min:1 ~max:128
              ~value:(V.from_model (fun m -> m.grid_spacing))
              ~on_change:(fun spacing -> Grid_spacing spacing)
              ());
         W.float_input ~label:"Opacity" ~min:0. ~max:1. ~step:0.05 ~precision:2
           ~value:(V.from_model (fun m -> m.opacity))
           ~on_change:(fun opacity -> Opacity opacity)
           ();
       ])

let notes =
  W.panel ~title:"Notes"
    ~expanded:(fun m -> m.notes_open)
    ~on_toggle:Toggle_notes
    (W.text_area ~rows:4
       ~value:(V.from_model (fun m -> m.notes))
       ~on_change:(fun notes -> Notes notes)
       ())

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [ appearance; notes; W.button ~text:"Close" ~on_click:Close () ]

let () =
  App.run ~title:"BUI inspector" ~width:420 ~height:280 ~init ~update view

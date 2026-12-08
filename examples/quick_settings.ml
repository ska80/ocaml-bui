open Bui
module W = Widget
module V = Value

type model = { title : string; grid : bool; opacity : float }

type message = Title of string | Grid of bool | Opacity of float | Close

let update model = function
  | Title title -> App.Continue { model with title }
  | Grid grid -> App.Continue { model with grid }
  | Opacity opacity -> App.Continue { model with opacity }
  | Close -> App.Quit

let settings =
  W.column ~spacing:6
    [
      W.text_input ~placeholder:"Title"
        ~value:(V.from_model (fun m -> m.title))
        ~on_change:(fun title -> Title title)
        ();
      W.checkbox ~label:"Show grid"
        ~value:(V.from_model (fun m -> m.grid))
        ~on_change:(fun grid -> Grid grid)
        ();
      W.slider ~label:"Opacity" ~min:0. ~max:1.
        ~value:(V.from_model (fun m -> m.opacity))
        ~on_change:(fun opacity -> Opacity opacity)
        ();
    ]

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.from_model (fun m ->
             Printf.sprintf "%s: grid %s, opacity %.2f" m.title
               (if m.grid then "on" else "off")
               m.opacity));
      W.popover ?icon:(Icon.of_name "PREFERENCES") ~text:"Settings" settings;
      W.label
        (V.const
           "Click outside the popup to close it. Reopen it to keep editing.");
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI quick settings" ~width:480 ~height:240
    ~init:{ title = "Preview"; grid = true; opacity = 0.75 }
    ~update view

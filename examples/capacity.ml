open Bui
module W = Widget
module V = Value

type message = Set_usage of float | Close

let update _ = function
  | Set_usage usage -> App.Continue usage
  | Close -> App.Quit

let usage = V.from_model Fun.id

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.from_model (fun percent ->
             Printf.sprintf "Capacity in use: %.0f%%" percent));
      W.meter ~min:0. ~max:100. ~low:60. ~high:85. ~optimum:0. usage;
      W.slider ~label:"Usage" ~min:0. ~max:100. ~value:usage
        ~on_change:(fun usage -> Set_usage usage)
        ();
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI capacity meter" ~width:360 ~height:128 ~init:45. ~update
    view

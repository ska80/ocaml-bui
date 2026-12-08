open Bui
module W = Widget
module V = Value

type message = Set_usage of float | Close

let update _ = function
  | Set_usage usage -> App.Continue usage
  | Close -> App.Quit

let usage = V.from_model Fun.id

let normal = Color.rgb ~r:0.2 ~g:0.8 ~b:0.3

let high = Color.rgb ~r:1. ~g:0.7 ~b:0.15

let critical = Color.rgb ~r:1. ~g:0.25 ~b:0.2

let reading_color percent =
  if percent <= 60. then normal else if percent <= 85. then high else critical

let reading_state percent =
  if percent <= 60. then "Normal"
  else if percent <= 85. then "High"
  else "Critical"

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        ~color:(V.map reading_color usage)
        (V.map
           (fun percent ->
             Printf.sprintf "Capacity in use: %.0f%% (%s)" percent
               (reading_state percent))
           usage);
      W.meter ~min:0. ~max:100. ~low:60. ~high:85. ~optimum:0. usage;
      W.slider ~label:"Usage" ~min:0. ~max:100. ~value:usage
        ~on_change:(fun usage -> Set_usage usage)
        ();
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI capacity meter" ~width:360 ~height:128 ~init:45. ~update
    view

open Bui
module W = Widget
module V = Value

type message = Set_color of Color.t | Reset | Close

let initial = Color.rgba ~r:0.18 ~g:0.48 ~b:0.85 ~a:0.8

let update _ = function
  | Set_color color -> App.Continue color
  | Reset -> App.Continue initial
  | Close -> App.Quit

let channels color =
  let r, g, b, a = Color.channels color in
  Printf.sprintf "Red %.2f   Green %.2f   Blue %.2f   Alpha %.2f" r g b a

let view : (Color.t, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.swatch ~label:"Accent" ~value:(V.from_model Fun.id)
        ~on_change:(fun color -> Set_color color)
        ();
      W.label (V.from_model channels);
      W.row ~spacing:8
        [
          W.button ~text:"Reset" ~on_click:Reset ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~title:"BUI palette" ~width:360 ~height:420 ~init:initial ~update view

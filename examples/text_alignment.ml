open Bui
module W = Widget
module V = Value

type message = Align of W.text_alignment | Close

let update _ = function
  | Align alignment -> App.Continue alignment
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.const "Choose the alignment inside the box.");
      W.radio_group ~orientation:W.Horizontal ~equal:( = )
        ~choices:[ (W.Left, "Left"); (W.Center, "Center"); (W.Right, "Right") ]
        ~value:(V.from_model Fun.id)
        ~on_change:(fun alignment -> Align alignment)
        ();
      W.box ~padding:12
        [ W.label ~alignment:(V.from_model Fun.id) (V.const "Aligned by BUI") ];
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI text alignment" ~width:420 ~height:160 ~init:W.Left
    ~update view

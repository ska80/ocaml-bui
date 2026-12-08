open Bui
module W = Widget
module V = Value

type model = { alignment : W.text_alignment; bold : bool }

type message = Align of W.text_alignment | Bold of bool | Close

let update model = function
  | Align alignment -> App.Continue { model with alignment }
  | Bold bold -> App.Continue { model with bold }
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.const "Choose the alignment inside the box.");
      W.radio_group ~orientation:W.Horizontal ~equal:( = )
        ~choices:[ (W.Left, "Left"); (W.Center, "Center"); (W.Right, "Right") ]
        ~value:(V.from_model (fun m -> m.alignment))
        ~on_change:(fun alignment -> Align alignment)
        ();
      W.checkbox ~label:"Bold"
        ~value:(V.from_model (fun m -> m.bold))
        ~on_change:(fun bold -> Bold bold)
        ();
      W.box ~padding:12
        [
          W.label
            ~alignment:(V.from_model (fun m -> m.alignment))
            ~bold:(V.from_model (fun m -> m.bold))
            (V.const "Styled by BUI");
        ];
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI text alignment" ~width:420 ~height:190
    ~init:{ alignment = W.Left; bold = false }
    ~update view

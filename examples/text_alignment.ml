open Bui
module W = Widget
module V = Value

type model = { alignment : W.text_alignment; bold : bool; scale : float }

type message =
  | Align of W.text_alignment
  | Bold of bool
  | Scale of float
  | Close

let update model = function
  | Align alignment -> App.Continue { model with alignment }
  | Bold bold -> App.Continue { model with bold }
  | Scale scale -> App.Continue { model with scale }
  | Close -> App.Quit

let view =
  let text_scale = V.from_model (fun m -> m.scale) in
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.const "Choose the alignment, weight, and size of the text.");
      W.radio_group ~orientation:W.Horizontal ~equal:( = )
        ~choices:[ (W.Left, "Left"); (W.Center, "Center"); (W.Right, "Right") ]
        ~value:(V.from_model (fun m -> m.alignment))
        ~on_change:(fun alignment -> Align alignment)
        ();
      W.checkbox ~label:"Bold"
        ~value:(V.from_model (fun m -> m.bold))
        ~on_change:(fun bold -> Bold bold)
        ();
      W.radio_group ~orientation:W.Horizontal ~equal:Float.equal
        ~choices:[ (0.75, "75%"); (1., "100%"); (2., "200%") ]
        ~value:text_scale
        ~on_change:(fun scale -> Scale scale)
        ();
      W.box ~padding:12
        [
          W.label ~text_scale
            ~alignment:(V.from_model (fun m -> m.alignment))
            ~bold:(V.from_model (fun m -> m.bold))
            (V.const "Styled by BUI");
        ];
      W.button ~text_scale ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI text alignment and size" ~width:440 ~height:275
    ~init:{ alignment = W.Left; bold = false; scale = 1. }
    ~update view

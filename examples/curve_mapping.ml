open Bui
module W = Widget
module V = Value

type message = Edit of Curve.t | Reset | Close

let initial = Curve.make [ (0., 0.); (0.5, 0.5); (1., 1.) ]

let update _ = function
  | Edit curve -> App.Continue curve
  | Reset -> App.Continue initial
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.const "Drag points. Ctrl+click away from the curve to add a point.");
      W.curve ~value:(V.from_model Fun.id)
        ~on_change:(fun curve -> Edit curve)
        ()
      |> W.size_request ~height:(V.const 240);
      W.label
        (V.from_model (fun curve ->
             Printf.sprintf "%d points. Delete removes the selected point."
               (List.length (Curve.points curve))));
      W.row ~spacing:8
        [
          W.button ~text:"Reset" ~on_click:Reset ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~title:"BUI curve mapping" ~width:520 ~height:340 ~init:initial
    ~update view

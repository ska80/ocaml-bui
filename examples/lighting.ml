open Bui
module W = Widget
module V = Value

type message = Aim of Direction.t | Reset | Flip_depth | Close

let initial = Direction.make ~x:(-1.) ~y:1. ~z:2.

let update direction = function
  | Aim direction -> App.Continue direction
  | Reset -> App.Continue initial
  | Flip_depth ->
      let x, y, z = Direction.coordinates direction in
      App.Continue (Direction.make ~x ~y ~z:(-.z))
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.const "Drag the sphere to choose the light direction.");
      W.direction ~value:(V.from_model Fun.id) ~on_change:(fun d -> Aim d) ()
      |> W.size_request ~height:(V.const 220);
      W.label
        (V.from_model (fun direction ->
             let x, y, z = Direction.coordinates direction in
             Printf.sprintf "x: %.3f   y: %.3f   z: %.3f" x y z));
      W.row ~spacing:8
        [
          W.button ~text:"Flip depth" ~on_click:Flip_depth ();
          W.button ~text:"Reset" ~on_click:Reset ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~title:"BUI light direction" ~width:420 ~height:340 ~init:initial
    ~update view

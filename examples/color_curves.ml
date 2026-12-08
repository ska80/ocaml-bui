open Bui
module W = Widget
module V = Value

type model = {
  channel : W.curve_channel;
  combined : Curve.t;
  red : Curve.t;
  green : Curve.t;
  blue : Curve.t;
}

type message =
  | Channel of W.curve_channel
  | Edit of W.curve_channel * Curve.t
  | Reset
  | Close

let identity = Curve.make [ (0., 0.); (1., 1.) ]

let initial =
  {
    channel = W.Combined;
    combined = identity;
    red = Curve.make [ (0., 0.); (0.5, 0.65); (1., 1.) ];
    green = identity;
    blue = Curve.make [ (0., 0.); (0.5, 0.35); (1., 1.) ];
  }

let update model = function
  | Channel channel -> App.Continue { model with channel }
  | Edit (channel, curve) ->
      App.Continue
        (match channel with
        | W.Combined -> { model with combined = curve }
        | W.Red -> { model with red = curve }
        | W.Green -> { model with green = curve }
        | W.Blue -> { model with blue = curve })
  | Reset -> App.Continue initial
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.radio_group ~orientation:W.Horizontal ~equal:( = )
        ~choices:
          [
            (W.Combined, "Combined");
            (W.Red, "Red");
            (W.Green, "Green");
            (W.Blue, "Blue");
          ]
        ~value:(V.from_model (fun m -> m.channel))
        ~on_change:(fun channel -> Channel channel)
        ();
      W.color_curves
        ~combined:(V.from_model (fun m -> m.combined))
        ~red:(V.from_model (fun m -> m.red))
        ~green:(V.from_model (fun m -> m.green))
        ~blue:(V.from_model (fun m -> m.blue))
        ~channel:(V.from_model (fun m -> m.channel))
        ~on_change:(fun channel curve -> Edit (channel, curve))
        ()
      |> W.size_request ~height:(V.const 240);
      W.label
        (V.const "Drag points. Ctrl+click away from a curve to add a point.");
      W.row ~spacing:8
        [
          W.button ~text:"Reset all" ~on_click:Reset ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~title:"BUI color curves" ~width:540 ~height:360 ~init:initial ~update
    view

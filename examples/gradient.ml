open Bui
module W = Widget
module V = Value

type model = { ramp : Ramp.t; interpolation : Ramp.interpolation }

type message =
  | Edit of Ramp.t
  | Color of Color.t
  | Interpolate of Ramp.interpolation
  | Close

let initial_ramp =
  Ramp.make
    [
      (0., Color.rgb ~r:0. ~g:0.3 ~b:0.85);
      (1., Color.rgb ~r:0.95 ~g:0.46 ~b:0.12);
    ]

let init = { ramp = initial_ramp; interpolation = Ramp.Linear }

let active_color ramp = snd (List.nth (Ramp.stops ramp) (Ramp.active ramp))

let update model = function
  | Edit ramp -> App.Continue { model with ramp }
  | Interpolate interpolation -> App.Continue { model with interpolation }
  | Color color ->
      let ramp = model.ramp in
      let active = Ramp.active ramp in
      let stops =
        Ramp.stops ramp
        |> List.mapi (fun i ((position, _) as stop) ->
            if i = active then (position, color) else stop)
      in
      App.Continue { model with ramp = Ramp.make ~active stops }
  | Close -> App.Quit

let view =
  W.column ~padding:16 ~spacing:8
    [
      W.label (V.const "Drag stops. Ctrl+click adds a stop.");
      W.segmented ~label:"Interpolation" ~equal:( = )
        ~choices:
          [
            (Ramp.Linear, "Linear");
            (Ramp.Ease, "Ease");
            (Ramp.Constant, "Constant");
          ]
        ~value:(V.from_model (fun m -> m.interpolation))
        ~on_change:(fun mode -> Interpolate mode)
        ();
      W.color_ramp
        ~value:(V.from_model (fun m -> m.ramp))
        ~interpolation:(V.from_model (fun m -> m.interpolation))
        ~on_change:(fun ramp -> Edit ramp)
        ();
      W.swatch ~label:"Active stop"
        ~value:(V.from_model (fun m -> active_color m.ramp))
        ~on_change:(fun color -> Color color)
        ();
      W.label
        (V.from_model (fun m ->
             Printf.sprintf "Selected stop: %d" (Ramp.active m.ramp + 1)));
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI gradient editor" ~width:420 ~height:220 ~init ~update view

open Bui
module W = Widget
module V = Value

type message = Edit of Ramp.t | Color of Color.t | Close

let init =
  Ramp.make
    [
      (0., Color.rgb ~r:0. ~g:0.3 ~b:0.85);
      (1., Color.rgb ~r:0.95 ~g:0.46 ~b:0.12);
    ]

let active_color ramp = snd (List.nth (Ramp.stops ramp) (Ramp.active ramp))

let update ramp = function
  | Edit ramp -> App.Continue ramp
  | Color color ->
      let active = Ramp.active ramp in
      let stops =
        Ramp.stops ramp
        |> List.mapi (fun i ((position, _) as stop) ->
            if i = active then (position, color) else stop)
      in
      App.Continue (Ramp.make ~active stops)
  | Close -> App.Quit

let view =
  W.column ~padding:16 ~spacing:8
    [
      W.label (V.const "Drag stops. Ctrl+click adds a stop.");
      W.color_ramp ~value:(V.from_model Fun.id)
        ~on_change:(fun ramp -> Edit ramp)
        ();
      W.swatch ~label:"Active stop"
        ~value:(V.from_model active_color)
        ~on_change:(fun color -> Color color)
        ();
      W.label
        (V.from_model (fun ramp ->
             Printf.sprintf "Selected stop: %d" (Ramp.active ramp + 1)));
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI gradient editor" ~width:420 ~height:180 ~init ~update view

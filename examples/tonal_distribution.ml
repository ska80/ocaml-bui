open Bui
module W = Widget
module V = Value

type preset = Shadows | Balanced | Highlights

type model = { preset : preset; rgb : bool }

type message = Choose of preset | Rgb of bool | Close

let distributions =
  let make center =
    let bell center x = exp (-.((x -. center) ** 2.) /. 0.025) in
    let bins =
      List.init 64 (fun i ->
          let x = float i /. 63. in
          (bell (center -. 0.08) x, bell center x, bell (center +. 0.08) x))
    in
    ( Histogram.single (List.map (fun (r, g, b) -> (r +. g +. b) /. 3.) bins),
      Histogram.rgb bins )
  in
  [ (Shadows, make 0.25); (Balanced, make 0.5); (Highlights, make 0.75) ]

let histogram model =
  let single, rgb = List.assoc model.preset distributions in
  if model.rgb then rgb else single

let update model = function
  | Choose preset -> App.Continue { model with preset }
  | Rgb rgb -> App.Continue { model with rgb }
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.const
           "Simulated tonal distribution: dark on the left, light on the right.");
      W.histogram (V.from_model histogram)
      |> W.size_request ~height:(V.const 180);
      W.dropdown ~label:"Distribution" ~equal:( = )
        ~choices:
          [
            (Shadows, "Shadows");
            (Balanced, "Balanced");
            (Highlights, "Highlights");
          ]
        ~value:(V.from_model (fun m -> m.preset))
        ~on_change:(fun preset -> Choose preset)
        ();
      W.checkbox ~label:"Show RGB channels"
        ~value:(V.from_model (fun m -> m.rgb))
        ~on_change:(fun rgb -> Rgb rgb)
        ();
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI tonal distribution" ~width:560 ~height:320
    ~init:{ preset = Balanced; rgb = true }
    ~update view

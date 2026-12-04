open Bui
module W = Widget
module V = Value

type preset = { label : string; color : Color.t }

type state = { selected : preset; accent : Color.t }

type message =
  | Select of preset
  | Apply of preset
  | Set_color of Color.t
  | Reset
  | Close

let default =
  { label = "Default"; color = Color.rgba ~r:0.18 ~g:0.48 ~b:0.85 ~a:0.8 }

let preset label r g b = { label; color = Color.rgb ~r ~g ~b }

let is_default p = String.equal p.label default.label

let reset_icon = Icon.of_name "LOOP_BACK"

let items =
  [
    default;
    preset "Moss" 0.22 0.56 0.31;
    preset "Gold" 0.96 0.66 0.16;
    preset "Plum" 0.58 0.32 0.68;
    preset "Coral" 0.92 0.33 0.28;
    preset "Slate" 0.36 0.45 0.51;
  ]
  |> List.map (fun p ->
      (p, p.label, if is_default p then None else Some p.color))

let initial = { selected = default; accent = default.color }

let update model = function
  | Select selected -> App.Continue { model with selected }
  | Apply selected -> App.Continue { selected; accent = selected.color }
  | Set_color accent -> App.Continue { model with accent }
  | Reset -> App.Continue initial
  | Close -> App.Quit

let channels color =
  let r, g, b, a = Color.channels color in
  Printf.sprintf "Red %.2f   Green %.2f   Blue %.2f   Alpha %.2f" r g b a

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.swatch ~label:"Accent"
        ~value:(V.from_model (fun m -> m.accent))
        ~on_change:(fun color -> Set_color color)
        ();
      W.label (V.from_model (fun m -> channels m.accent));
      W.label (V.const "Double-click a preset to apply it");
      W.grid_view
        ~equal:(fun a b -> String.equal a.label b.label)
        ~items
        ~icon_of:(fun p -> if is_default p then reset_icon else None)
        ~value:(V.from_model (fun m -> m.selected))
        ~on_change:(fun p -> Select p)
        ~on_activate:(fun p -> Apply p)
        ();
      W.row ~spacing:8
        [
          W.button ~text:"Reset" ~on_click:Reset ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~title:"BUI palette" ~width:360 ~height:420 ~init:initial ~update view

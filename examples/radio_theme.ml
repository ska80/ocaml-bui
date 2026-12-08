open Bui
module W = Widget
module V = Value

type message = Choose_theme of Theme.t | Close

let update _ = function
  | Choose_theme theme -> App.Continue theme
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.const "Choose a theme");
      W.radio_group ~equal:( = )
        ~choices:[ (Theme.Dark, "Dark"); (Theme.Light, "Light") ]
        ~value:(V.from_model Fun.id)
        ~on_change:(fun theme -> Choose_theme theme)
        ();
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~theme:(V.from_model Fun.id) ~title:"BUI radio choices" ~width:300
    ~height:132 ~init:Theme.Dark ~update view

open Bui

type message = Close

let view : (unit, message) element =
  Widget.column ~padding:12 ~spacing:8
    [
      Widget.label (Value.const "Hello from OCaml 5!");
      Widget.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI hello" ~width:320 ~height:100 ~init:()
    ~update:(fun () Close -> App.Quit)
    view

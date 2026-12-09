open Bui
module W = Widget
module V = Value

type model = { ticks : int; running : bool; notice : string }

type message = Tick | Run of bool | Notice | Reset | Close

let initial =
  { ticks = 0; running = true; notice = "Waiting for the one-shot timer." }

let timers =
  [
    ( Timer.every ~milliseconds:250
        ~enabled:(V.from_model (fun m -> m.running))
        (),
      Tick );
    (Timer.after ~milliseconds:3000 (), Notice);
  ]

let update model = function
  | Tick -> App.Continue { model with ticks = model.ticks + 1 }
  | Run running -> App.Continue { model with running }
  | Notice -> App.Continue { model with notice = "The one-shot timer fired." }
  | Reset -> App.Continue { model with ticks = 0 }
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.from_model (fun m -> Printf.sprintf "Native timer ticks: %d" m.ticks));
      W.checkbox ~label:"Run the repeating timer"
        ~value:(V.from_model (fun m -> m.running))
        ~on_change:(fun running -> Run running)
        ();
      W.label (V.from_model (fun m -> m.notice));
      W.row ~spacing:8
        [
          W.button ~text:"Reset count" ~on_click:Reset ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~timers ~title:"BUI native timers" ~width:420 ~height:160
    ~init:initial ~update view

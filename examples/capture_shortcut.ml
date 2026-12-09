open Bui
module W = Widget
module V = Value

type model = { key : Shortcut.t option }

type message = Capture of Shortcut.t | Clear | Test | Close

let choose () =
  let chosen = ref None in
  let update model = function
    | Capture key -> App.Continue { key = Some key }
    | Clear -> App.Continue { key = None }
    | Test ->
        chosen := model.key;
        App.Quit
    | Close -> App.Quit
  in
  let view =
    W.column ~padding:12 ~spacing:8
      [
        W.label
          (V.const
             "Click the control, then press a key with Ctrl, Shift, or Alt.");
        W.key_capture
          ~value:(V.from_model (fun m -> m.key))
          ~on_change:(fun key -> Capture key)
          ();
        W.label
          (V.from_model (fun m ->
               match m.key with
               | None -> "No shortcut selected."
               | Some key -> "Selected: " ^ Shortcut.label key));
        W.row ~spacing:8
          [
            W.button ~text:"Clear" ~on_click:Clear ();
            W.button ~text:"Test in next window" ~on_click:Test
              ~enabled:(V.from_model (fun m -> Option.is_some m.key))
              ();
            W.button ~text:"Close" ~on_click:Close ();
          ];
      ]
  in
  App.run ~on_close_request:Close ~title:"BUI shortcut capture" ~width:560
    ~height:160 ~init:{ key = None } ~update view;
  !chosen

let test key =
  let shortcuts =
    [ (key, `Trigger); (Shortcut.make Shortcut.Escape, `Close) ]
  in
  let update count = function
    | `Trigger -> App.Continue (count + 1)
    | `Close -> App.Quit
  in
  let view =
    W.column ~padding:12 ~spacing:8
      [
        W.label
          (V.const
             ("Press " ^ Shortcut.label key
            ^ " with the pointer over this label."));
        W.label (V.from_model (Printf.sprintf "Activations: %d"));
        W.button ~text:"Close" ~on_click:`Close ();
      ]
  in
  App.run ~shortcuts ~title:"BUI captured shortcut test" ~width:560 ~height:130
    ~init:0 ~update view

let () = Option.iter test (choose ())

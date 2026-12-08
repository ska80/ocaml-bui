open Bui
module W = Widget
module V = Value

type state = {
  clicks : int;
  enabled : bool;
  amount : float;
  focused : bool option;
}

type message =
  | Increment
  | Reset
  | Enable of bool
  | Set_amount of float
  | Focus of bool
  | Close

let init = { clicks = 0; enabled = true; amount = 35.; focused = None }

let update model = function
  | Increment -> App.Continue { model with clicks = model.clicks + 1 }
  | Reset -> App.Continue { init with focused = model.focused }
  | Enable enabled -> App.Continue { model with enabled }
  | Set_amount amount -> App.Continue { model with amount }
  | Focus focused -> App.Continue { model with focused = Some focused }
  | Close -> App.Quit

let status model =
  let focus =
    match model.focused with
    | None -> ""
    | Some true -> "   |   Focused"
    | Some false -> "   |   Not focused"
  in
  Printf.sprintf "Clicks: %d%s" model.clicks focus

let increment_key = Shortcut.make ~ctrl:true (Shortcut.Letter 'i')

let reset_key = Shortcut.make ~ctrl:true (Shortcut.Letter 'r')

let close_key = Shortcut.make Shortcut.Escape

let shortcuts =
  [
    (increment_key, Increment);
    (reset_key, Reset);
    (Shortcut.make Shortcut.Home, Reset);
    (close_key, Close);
  ]

let actions =
  [
    Menu.action ?icon:(Icon.of_name "ADD") ~label:"Add one"
      ~shortcut:increment_key Increment;
    Menu.action ?icon:(Icon.of_name "LOOP_BACK") ~label:"Reset"
      ~shortcut:reset_key Reset;
    Menu.separator;
    Menu.submenu
      ?icon:(Icon.of_name "PREFERENCES")
      ~label:"Slider"
      [
        Menu.action ?icon:(Icon.of_name "CHECKMARK") ~label:"Enable slider"
          (Enable true);
        Menu.action ?icon:(Icon.of_name "X") ~label:"Disable slider"
          (Enable false);
      ];
  ]

module Controls : Element with type model = state and type msg = message =
struct
  type model = state

  type msg = message

  let spec =
    spec
      (W.box ~padding:10 ~spacing:6
         [
           W.checkbox ~label:"Enable slider"
             ~value:(V.from_model (fun m -> m.enabled))
             ~on_change:(fun enabled -> Enable enabled)
             ();
           W.slider ~label:"Amount" ~min:0. ~max:100.
             ~value:(V.from_model (fun m -> m.amount))
             ~enabled:(V.from_model (fun m -> m.enabled))
             ~on_change:(fun amount -> Set_amount amount)
             ();
           W.progress (V.from_model (fun m -> m.amount /. 100.));
         ])
end

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.menu_bar
        ~menus:
          [
            ("Actions", actions);
            ( "Window",
              [
                Menu.action ?icon:(Icon.of_name "CANCEL") ~label:"Close"
                  ~shortcut:close_key Close;
              ] );
          ]
        ~status:(V.from_model status) ();
      W.row ~spacing:8
        [
          W.button ~text:"Add one" ~on_click:Increment ();
          W.button ~text:"Reset" ~on_click:Reset ();
        ];
      W.separator ();
      (module Controls);
      W.button ~text:"Close (Esc)" ~on_click:Close ();
    ]

let width, height = (360, 240)

let snapshot path =
  Offscreen.with_view ~shortcuts ~width ~height ~init ~update view (fun t ->
      let pixels = Offscreen.rgb t in
      Out_channel.with_open_bin path (fun out ->
          Printf.fprintf out "P6\n%d %d\n255\n" width height;
          output_bytes out pixels))

let () =
  match Array.to_list Sys.argv with
  | [ _ ] ->
      App.run ~gpu:true ~shortcuts ~title:"BUI dashboard" ~width ~height ~init
        ~update
        ~on_focus_change:(fun focused -> Focus focused)
        view
  | [ _; "--ppm"; path ] -> snapshot path
  | _ ->
      prerr_endline "Usage: dashboard [--ppm FILE]";
      exit 2

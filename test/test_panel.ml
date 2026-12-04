open Bui
module W = Widget
module V = Value

type message = Toggle | Edit of string | Body | Footer

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:100 ~init ~update view use

let at t y = Offscreen.click t ~x:12 ~y

let test_focus_and_state () =
  let editor =
    W.text_input ~value:(V.const "") ~on_change:(fun text -> Edit text) ()
  in
  let view = W.panel ~title:"Options" ~expanded:fst ~on_toggle:Toggle editor in
  let update (expanded, events) message =
    let expanded =
      match message with
      | Toggle -> not expanded
      | Edit "a" -> false
      | _ -> expanded
    in
    App.Continue (expanded, message :: events)
  in
  with_view (true, []) update view (fun t ->
      at t 35;
      Offscreen.keys t [ Text "a" ];
      assert (Offscreen.model t = (false, [ Edit "a" ]));
      Offscreen.keys t [ Text "ignored" ];
      at t 35;
      assert (Offscreen.model t = (false, [ Edit "a" ]));
      at t 10;
      at t 35;
      Offscreen.keys t [ End; Text "b" ];
      assert (Offscreen.model t = (true, [ Edit "ab"; Toggle; Edit "a" ])))

let test_layout () =
  let panel =
    W.panel ~title:"Panel" ~expanded:fst ~on_toggle:Toggle
      (W.button ~text:"Body" ~on_click:Body ())
  in
  let view =
    W.column ~spacing:0 [ panel; W.button ~text:"Footer" ~on_click:Footer () ]
  in
  let update (expanded, events) message =
    let expanded = if message = Toggle then not expanded else expanded in
    App.Continue (expanded, message :: events)
  in
  with_view (false, []) update view (fun t ->
      at t 35;
      at t 10;
      at t 35;
      at t 10;
      at t 35;
      assert (
        Offscreen.model t = (false, [ Footer; Toggle; Body; Toggle; Footer ])))

let test_drag_does_not_toggle_other_panels () =
  let panel title msg =
    W.panel ~title
      ~expanded:(fun () -> true)
      ~on_toggle:msg
      (W.label (V.const "Content"))
  in
  let view =
    W.column ~spacing:0 [ panel "First" Toggle; panel "Second" Body ]
  in
  let events = ref [] in
  let update () message =
    events := message :: !events;
    App.Continue ()
  in
  with_view () update view (fun t ->
      Offscreen.drag t ~from:(150, 10) ~to_:(150, 66);
      assert (!events = []);
      at t 10;
      at t 66;
      assert (List.rev !events = [ Toggle; Body ]))

let () =
  test_focus_and_state ();
  test_layout ();
  test_drag_does_not_toggle_other_panels ();
  print_endline "BUI panel tests passed"

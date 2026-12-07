open Bui
module W = Widget
module V = Value

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:80 ~init ~update view use

let test_model_control () =
  let view =
    W.toggle ~label:"Show grid"
      ~value:(V.from_model (fun (pressed, _, _) -> pressed))
      ~enabled:(V.from_model (fun (_, enabled, _) -> enabled))
      ~on_change:(fun pressed -> `Edit pressed)
      ()
  in
  let update (pressed, enabled, edits) = function
    | `Edit pressed -> App.Continue (pressed, enabled, pressed :: edits)
    | `Set pressed -> App.Continue (pressed, enabled, edits)
    | `Enable enabled -> App.Continue (pressed, enabled, edits)
  in
  with_view (false, true, []) update view (fun t ->
      let inbox = Offscreen.inbox t in
      let post message =
        assert (App.Inbox.post inbox message);
        Offscreen.flush t
      in
      let click () = Offscreen.click t ~x:12 ~y:10 in
      click ();
      assert (Offscreen.model t = (true, true, [ true ]));
      click ();
      assert (Offscreen.model t = (false, true, [ false; true ]));
      post (`Set true);
      assert (Offscreen.model t = (true, true, [ false; true ]));
      click ();
      assert (Offscreen.model t = (false, true, [ false; false; true ]));
      post (`Enable false);
      click ();
      assert (Offscreen.model t = (false, false, [ false; false; true ])))

let test_drag () =
  let toggle key =
    W.toggle ~label:key
      ~value:(V.from_model (fun _ -> false))
      ~on_change:(fun pressed -> (key, pressed))
      ()
  in
  let view = W.row ~spacing:0 [ toggle "Left"; toggle "Right" ] in
  with_view []
    (fun seen message -> App.Continue (message :: seen))
    view
    (fun t ->
      Offscreen.drag t ~from:(12, 10) ~to_:(112, 10);
      let seen = [ ("Right", true); ("Left", true) ] in
      assert (Offscreen.model t = seen);
      (* Reject both edits. The next click still switches the button on. *)
      Offscreen.click t ~x:112 ~y:10;
      assert (Offscreen.model t = ("Right", true) :: seen))

let test_pressed_icon () =
  let icon = Option.get (Icon.of_name "HIDE_ON") in
  let pressed_icon = Option.get (Icon.of_name "HIDE_OFF") in
  let frame ?pressed_icon () =
    let view =
      W.toggle ~label:"" ~icon ?pressed_icon ~value:(V.const true)
        ~on_change:(fun _ -> ())
        ()
    in
    with_view () (fun () () -> App.Continue ()) view Offscreen.rgb
  in
  assert (not (Bytes.equal (frame ()) (frame ~pressed_icon ())))

let test_label () =
  match
    W.toggle ~label:"First\nSecond" ~value:(V.const false) ~on_change:Fun.id ()
  with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected a multiline toggle label to be rejected"

let () =
  test_model_control ();
  test_drag ();
  test_pressed_icon ();
  test_label ();
  print_endline "BUI toggle tests passed"

open Bui
module W = Widget
module V = Value

let with_decorator ?(enabled = V.const true) value init update use =
  Offscreen.with_view ~width:40 ~height:20 ~init ~update
    (W.decorator ~enabled ~value ~on_change:(fun value -> `Change value) ())
    use

let test_toggle () =
  with_decorator (V.from_model fst) (false, [])
    (fun (_, seen) (`Change value) -> App.Continue (value, value :: seen))
    (fun view ->
      Offscreen.click view ~x:20 ~y:10;
      assert (Offscreen.model view = (true, [ true ]));
      let diamond = Offscreen.rgb view in
      Offscreen.click view ~x:20 ~y:10;
      assert (Offscreen.model view = (false, [ false; true ]));
      assert (not (Bytes.equal diamond (Offscreen.rgb view))))

let test_model_update () =
  let update (_, seen) = function
    | `Set value -> App.Continue (value, seen)
    | `Change value -> App.Continue (value, value :: seen)
  in
  with_decorator (V.from_model fst) (false, []) update (fun view ->
      assert (App.Inbox.post (Offscreen.inbox view) (`Set true));
      Offscreen.flush view;
      assert (Offscreen.model view = (true, []));
      Offscreen.click view ~x:20 ~y:10;
      assert (Offscreen.model view = (false, [ false ])))

let test_rejection () =
  with_decorator (V.from_model Fun.id) false
    (fun value (`Change _) -> App.Continue value)
    (fun view ->
      Offscreen.move_pointer view ~x:20 ~y:10;
      let before = Offscreen.rgb view in
      Offscreen.click view ~x:20 ~y:10;
      assert (not (Offscreen.model view));
      assert (Bytes.equal before (Offscreen.rgb view)))

let test_const () =
  with_decorator (V.const false) []
    (fun seen (`Change value) -> App.Continue (value :: seen))
    (fun view ->
      Offscreen.click view ~x:20 ~y:10;
      Offscreen.click view ~x:20 ~y:10;
      assert (Offscreen.model view = [ false; true ]))

let test_enabled () =
  let view =
    W.decorator ~enabled:(V.from_model fst) ~value:(V.const false)
      ~on_change:(fun value -> `Change value)
      ()
  in
  Offscreen.with_view ~width:40 ~height:20 ~init:(false, [])
    ~update:(fun (enabled, seen) -> function
      | `Enable -> App.Continue (true, seen)
      | `Change value -> App.Continue (enabled, value :: seen))
    view
    (fun view ->
      Offscreen.click view ~x:20 ~y:10;
      assert (Offscreen.model view = (false, []));
      assert (App.Inbox.post (Offscreen.inbox view) `Enable);
      Offscreen.flush view;
      Offscreen.click view ~x:20 ~y:10;
      assert (Offscreen.model view = (true, [ true ])))

let test_batch () =
  let marker id =
    W.decorator ~value:(V.const false) ~on_change:(fun value -> (id, value)) ()
  in
  Offscreen.with_view ~width:40 ~height:20 ~init:[]
    ~update:(fun seen event -> App.Continue (event :: seen))
    (W.row ~padding:0 ~spacing:0 [ marker 0; marker 1 ])
    (fun view ->
      (* BUI's native boolean drag toggles each marker before returning to OCaml. *)
      Offscreen.drag view ~from:(10, 10) ~to_:(30, 10);
      assert (Offscreen.model view = [ (1, true); (0, true) ]))

let () =
  test_toggle ();
  test_model_update ();
  test_rejection ();
  test_const ();
  test_enabled ();
  test_batch ();
  print_endline "BUI decorator tests passed"

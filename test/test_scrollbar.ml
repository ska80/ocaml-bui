open Bui
module W = Widget
module V = Value

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:40 ~init ~update view use

let record seen request = App.Continue (request :: seen)

let test_requests () =
  let bar =
    W.scrollbar ~orientation:W.Horizontal
      ~range:(V.const (0., 0.25))
      ~on_scroll:Fun.id ()
  in
  with_view [] record (W.column [ bar ]) (fun t ->
      Offscreen.click t ~x:155 ~y:5;
      assert (Offscreen.model t = [ W.Move_to 0.75 ]);
      Offscreen.scroll t ~x:80 ~y:5 (Notches 2);
      let before_drag = [ W.Scroll_units 2; W.Move_to 0.75 ] in
      assert (Offscreen.model t = before_drag);
      (* The press requests a jump. The drag requests a second position. *)
      Offscreen.drag t ~from:(70, 5) ~to_:(120, 5);
      match Offscreen.model t with
      | W.Move_to dragged :: W.Move_to jumped :: earlier ->
          assert (earlier = before_drag);
          assert (0.30 < jumped && jumped < 0.33);
          assert (0.61 < dragged && dragged < 0.65)
      | _ -> failwith "Expected separate jump and drag requests")

let test_vertical () =
  let bar = W.scrollbar ~range:(V.const (0., 0.25)) ~on_scroll:Fun.id () in
  with_view [] record bar (fun t ->
      Offscreen.click t ~x:5 ~y:38;
      assert (Offscreen.model t = [ W.Move_to 0.75 ]))

let test_model_range () =
  let bar =
    W.scrollbar ~orientation:W.Horizontal ~range:(V.from_model fst)
      ~on_scroll:(fun request -> `Request request)
      ()
  in
  let update (range, seen) = function
    | `Range range -> App.Continue (range, seen)
    | `Request request -> App.Continue (range, request :: seen)
  in
  with_view
    ((0., 0.25), [])
    update (W.column [ bar ])
    (fun t ->
      let before = Offscreen.rgb t in
      let inbox = Offscreen.inbox t in
      assert (App.Inbox.post inbox (`Range (0.5, 0.75)));
      Offscreen.flush t;
      assert (Offscreen.model t = ((0.5, 0.75), []));
      assert (not (Bytes.equal before (Offscreen.rgb t))))

let test_disabled () =
  let bar =
    W.scrollbar ~orientation:W.Horizontal ~enabled:(V.const false)
      ~range:(V.const (0., 0.25))
      ~on_scroll:Fun.id ()
  in
  with_view [] record (W.column [ bar ]) (fun t ->
      Offscreen.drag t ~from:(70, 5) ~to_:(120, 5);
      Offscreen.scroll t ~x:80 ~y:5 (Notches 2);
      assert (Offscreen.model t = []))

let test_invalid_range () =
  let check range =
    let bar = W.scrollbar ~range:(V.const range) ~on_scroll:Fun.id () in
    match with_view [] record bar ignore with
    | exception Invalid_argument _ -> ()
    | () -> failwith "Expected the scrollbar to reject an invalid range"
  in
  List.iter check [ (0.75, 0.25); (nan, 0.5); (0., 1.1) ]

let () =
  test_requests ();
  test_vertical ();
  test_model_range ();
  test_disabled ();
  test_invalid_range ();
  print_endline "BUI scrollbar tests passed"

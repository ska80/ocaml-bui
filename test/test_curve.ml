open Bui
module W = Widget
module V = Value

let initial = Curve.make [ (0., 0.); (1., 1.) ]

let points = [ (0., 0.); (1., 1.); (0.5, 0.5) ]

let three = Curve.make points

let with_view ?(enabled = V.const true) value init update use =
  let view =
    W.curve ~enabled ~value ~on_change:(fun curve -> `Change curve) ()
  in
  Offscreen.with_view ~width:160 ~height:160 ~init ~update view use

let test_values () =
  let points = [ (1., 0.); (0., 1.); (0., 0.5) ] in
  assert (Curve.points (Curve.make points) = points);
  let rounded = Int32.float_of_bits (Int32.bits_of_float 0.1) in
  assert (
    Curve.points (Curve.make [ (0.1, 0.1); (1., 1.) ])
    = [ (rounded, rounded); (1., 1.) ]);
  let reject points =
    match Curve.make points with
    | exception Invalid_argument _ -> ()
    | _ -> failwith "Expected an invalid curve to be rejected"
  in
  List.iter reject
    [
      [];
      [ (0., 0.) ];
      List.init 65 (fun _ -> (0., 0.));
      [ (nan, 0.); (1., 1.) ];
      [ (0., infinity); (1., 1.) ];
      [ (-0.1, 0.); (1., 1.) ];
      [ (0., 0.); (1., 1.1) ];
    ];
  ignore (Curve.make (List.init 64 (fun i -> (float i /. 64., 0.5))))

let test_edits () =
  let update (_, seen) (`Change curve) = App.Continue (curve, curve :: seen) in
  with_view (V.from_model fst) (initial, []) update (fun t ->
      Offscreen.click t ~x:80 ~y:80;
      let curve, seen = Offscreen.model t in
      (* v0.6.0 evaluates after appending the point, so this insertion has y=0. *)
      let inserted = Curve.make [ (0., 0.); (1., 1.); (0.5, 0.) ] in
      assert (Curve.equal curve inserted);
      assert (List.length seen = 1);
      Offscreen.drag t ~from:(80, 159) ~to_:(40, 40);
      let moved = Curve.make [ (0., 0.); (1., 1.); (0.25, 0.75) ] in
      let curve, seen = Offscreen.model t in
      assert (Curve.equal curve moved);
      (match seen with
      | [ drag; insertion ] ->
          assert (Curve.equal drag moved);
          assert (Curve.equal insertion inserted)
      | _ -> failwith "Expected insertion and drag snapshots");
      Offscreen.keys t [ Delete; Delete ];
      let curve, seen = Offscreen.model t in
      assert (Curve.equal curve initial);
      assert (List.length seen = 3);
      assert (Curve.equal (List.nth seen 1) moved);
      assert (Curve.equal (List.nth seen 2) inserted))

let test_batch_snapshots () =
  with_view (V.const initial) []
    (fun seen (`Change curve) -> App.Continue (curve :: seen))
    (fun t ->
      (* Press inserts and drag moves the new point before OCaml gets either event. *)
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      match Offscreen.model t with
      | [ moved; inserted ] ->
          assert (
            Curve.equal moved (Curve.make [ (0., 0.); (1., 1.); (0.25, 0.75) ]));
          assert (
            Curve.equal inserted (Curve.make [ (0., 0.); (1., 1.); (0.5, 0.) ]))
      | _ -> failwith "Expected separate press and drag snapshots in one batch")

let test_model_update () =
  let update (_, seen) = function
    | `Set curve -> App.Continue (curve, seen)
    | `Change curve -> App.Continue (curve, curve :: seen)
  in
  with_view (V.from_model fst) (initial, []) update (fun t ->
      let before = Offscreen.rgb t in
      assert (App.Inbox.post (Offscreen.inbox t) (`Set three));
      Offscreen.flush t;
      let curve, seen = Offscreen.model t in
      assert (Curve.equal curve three && seen = []);
      assert (not (Bytes.equal before (Offscreen.rgb t)));
      Offscreen.move_pointer t ~x:80 ~y:80;
      Offscreen.keys t [ Delete ];
      assert (Offscreen.model t = (three, []));
      Offscreen.click t ~x:80 ~y:80;
      assert (Offscreen.model t = (three, []));
      Offscreen.keys t [ Delete ];
      let curve, seen = Offscreen.model t in
      assert (Curve.equal curve initial && List.length seen = 1))

let test_rejected_and_disabled () =
  with_view (V.from_model Fun.id) three
    (fun curve (`Change _) -> App.Continue curve)
    (fun t ->
      let before = Offscreen.rgb t in
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      assert (Curve.equal (Offscreen.model t) three);
      assert (Bytes.equal before (Offscreen.rgb t)));
  with_view ~enabled:(V.const false) (V.const three) []
    (fun seen (`Change curve) -> App.Continue (curve :: seen))
    (fun t ->
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      Offscreen.keys t [ Delete ];
      assert (Offscreen.model t = []))

let test_mixed_snapshots () =
  let curve =
    W.curve ~value:(V.const three) ~on_change:(fun c -> `Curve c) ()
  in
  let text =
    W.text_input ~value:(V.const "") ~on_change:(fun s -> `Text s) ()
  in
  Offscreen.with_view ~width:160 ~height:200 ~init:[]
    ~update:(fun seen message -> App.Continue (message :: seen))
    (W.column ~spacing:0 [ curve; text ])
    (fun t ->
      Offscreen.click t ~x:80 ~y:80;
      Offscreen.click t ~x:12 ~y:170;
      Offscreen.move_pointer t ~x:80 ~y:80;
      (* The one-byte text snapshot puts the curve at an unaligned offset. *)
      Offscreen.keys t [ Text "x"; Enter; Delete ];
      match Offscreen.model t with
      | [ `Curve deleted; `Text "x" ] -> assert (Curve.equal deleted initial)
      | _ -> failwith "Expected text and curve snapshots in one batch")

let test_limit () =
  let full = Curve.make (List.init 64 (fun _ -> (0., 0.5))) in
  with_view (V.const full) []
    (fun seen (`Change curve) -> App.Continue (curve :: seen))
    (fun t ->
      Offscreen.click t ~x:80 ~y:80;
      assert (Offscreen.model t = []))

let () =
  test_values ();
  test_edits ();
  test_batch_snapshots ();
  test_model_update ();
  test_rejected_and_disabled ();
  test_mixed_snapshots ();
  test_limit ();
  print_endline "BUI curve tests passed"

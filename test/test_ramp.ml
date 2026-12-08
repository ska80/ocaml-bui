open Bui
module W = Widget
module V = Value

let red = Color.rgb ~r:1. ~g:0. ~b:0.

let blue = Color.rgb ~r:0. ~g:0. ~b:1.

let green = Color.rgb ~r:0. ~g:1. ~b:0.

let initial = Ramp.make [ (0.25, red); (0.75, blue) ]

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:80 ~init ~update (W.column [ view ])
    use

let test_snapshots () =
  let view = W.color_ramp ~value:(V.from_model fst) ~on_change:Fun.id () in
  let update (_, seen) ramp = App.Continue (ramp, ramp :: seen) in
  with_view (initial, []) update view (fun t ->
      Offscreen.drag t ~from:(120, 10) ~to_:(80, 10);
      let current, seen = Offscreen.model t in
      let moved = Ramp.make ~active:1 [ (0.25, red); (0.5, blue) ] in
      let selected = Ramp.make ~active:1 (Ramp.stops initial) in
      assert (Ramp.equal current moved);
      (match seen with
      | [ drag; press ] ->
          assert (Ramp.equal drag moved);
          assert (Ramp.equal press selected)
      | _ -> failwith "Expected a selection and a drag snapshot");
      Offscreen.keys t [ Delete ];
      let remaining, seen = Offscreen.model t in
      assert (Ramp.equal remaining (Ramp.make [ (0.25, red) ]));
      match seen with
      | [ _; drag; press ] ->
          assert (Ramp.equal drag moved);
          assert (Ramp.equal press selected)
      | _ -> failwith "Expected deletion to preserve the earlier snapshots")

let test_mixed_snapshots () =
  let ramp =
    W.color_ramp ~value:(V.const initial) ~on_change:(fun ramp -> `Ramp ramp) ()
  in
  let text =
    W.text_input ~value:(V.const "") ~on_change:(fun text -> `Text text) ()
  in
  with_view []
    (fun seen message -> App.Continue (message :: seen))
    (W.column ~spacing:0 [ ramp; text ])
    (fun t ->
      Offscreen.click t ~x:12 ~y:42;
      Offscreen.move_pointer t ~x:12 ~y:10;
      (* A one-byte text snapshot comes before the ramp in the byte buffer. *)
      Offscreen.keys t [ Text "x"; Enter; Delete ];
      match Offscreen.model t with
      | [ `Ramp ramp; `Text "x" ] ->
          assert (Ramp.equal ramp (Ramp.make [ (0.75, blue) ]))
      | _ -> failwith "Expected text and ramp snapshots from the same batch")

let test_model_update () =
  let view =
    W.color_ramp ~value:(V.from_model fst)
      ~on_change:(fun ramp -> `Change ramp)
      ()
  in
  let update (_, seen) = function
    | `Set ramp -> App.Continue (ramp, seen)
    | `Change ramp -> App.Continue (ramp, ramp :: seen)
  in
  with_view (initial, []) update view (fun t ->
      let before = Offscreen.rgb t in
      let replacement = Ramp.make ~active:1 [ (0., green); (1., red) ] in
      assert (App.Inbox.post (Offscreen.inbox t) (`Set replacement));
      Offscreen.flush t;
      let current, seen = Offscreen.model t in
      assert (Ramp.equal current replacement && seen = []);
      assert (not (Bytes.equal before (Offscreen.rgb t)));
      (* Hover without selecting. Delete uses the active stop from the model. *)
      Offscreen.move_pointer t ~x:12 ~y:10;
      Offscreen.keys t [ Delete ];
      let current, seen = Offscreen.model t in
      assert (List.length seen = 1);
      assert (Ramp.equal current (Ramp.make [ (0., green) ])))

let test_values () =
  let stops = [ (1., blue); (0., red); (0., green) ] in
  let ramp = Ramp.make ~active:1 stops in
  assert (Ramp.active ramp = 1);
  assert (Ramp.stops ramp = stops);
  let reject make =
    match make () with
    | exception Invalid_argument _ -> ()
    | _ -> failwith "Expected an invalid ramp to be rejected"
  in
  reject (fun () -> Ramp.make []);
  reject (fun () -> Ramp.make (List.init 33 (fun _ -> (0., green))));
  reject (fun () -> Ramp.make ~active:1 [ (0., red) ]);
  reject (fun () -> Ramp.make [ (nan, blue) ])

let test_interpolation () =
  let black = Color.rgb ~r:0. ~g:0. ~b:0. in
  let white = Color.rgb ~r:1. ~g:1. ~b:1. in
  let ramp = Ramp.make [ (0., black); (1., white) ] in
  let render ?interpolation () =
    let view =
      W.color_ramp ?interpolation ~value:(V.const ramp) ~on_change:Fun.id ()
    in
    with_view () (fun () _ -> App.Continue ()) view Offscreen.rgb
  in
  let frame mode = render ~interpolation:(V.const mode) () in
  let linear = frame Ramp.Linear
  and ease = frame Ramp.Ease
  and constant = frame Ramp.Constant in
  assert (Bytes.equal linear (render ()));
  let gray pixels x =
    let offset = 3 * ((8 * 160) + x) in
    let r = Char.code (Bytes.get pixels offset) in
    assert (r = Char.code (Bytes.get pixels (offset + 1)));
    assert (r = Char.code (Bytes.get pixels (offset + 2)));
    r
  in
  assert (gray constant 40 < gray ease 40 && gray ease 40 < gray linear 40);
  assert (gray ease 120 > gray linear 120);
  let view =
    W.color_ramp ~interpolation:(V.from_model fst) ~value:(V.const ramp)
      ~on_change:(fun ramp -> `Edit ramp)
      ()
  in
  let update (mode, seen) = function
    | `Mode mode -> App.Continue (mode, seen)
    | `Edit ramp -> App.Continue (mode, ramp :: seen)
  in
  with_view (Ramp.Linear, []) update view (fun t ->
      List.iter
        (fun (mode, expected) ->
          assert (App.Inbox.post (Offscreen.inbox t) (`Mode mode));
          Offscreen.flush t;
          assert (Offscreen.model t = (mode, []));
          assert (Bytes.equal expected (Offscreen.rgb t)))
        [ (Ramp.Ease, ease); (Ramp.Linear, linear); (Ramp.Constant, constant) ];
      Offscreen.click t ~x:120 ~y:10;
      let selected = Ramp.make ~active:1 (Ramp.stops ramp) in
      assert (snd (Offscreen.model t) = [ selected ]);
      assert (App.Inbox.post (Offscreen.inbox t) (`Mode Ramp.Linear));
      Offscreen.flush t;
      assert (snd (Offscreen.model t) = [ selected ]);
      Offscreen.keys t [ Delete ];
      assert (snd (Offscreen.model t) = [ Ramp.make [ (0., black) ]; selected ]))

let () =
  test_values ();
  test_snapshots ();
  test_mixed_snapshots ();
  test_model_update ();
  test_interpolation ();
  print_endline "BUI ramp tests passed"

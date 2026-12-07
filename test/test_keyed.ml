open Bui
module W = Widget
module V = Value

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:120 ~init ~update view use

let click t = Offscreen.click t ~x:10 ~y:10

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_focus layout =
  let initial = ([ "a"; "b" ], [ ("a", ""); ("b", "") ]) in
  let created = ref [] and edits = ref [] in
  let item key =
    created := key :: !created;
    W.text_input
      ~value:(V.from_model (fun (_, values) -> List.assoc key values))
      ~on_change:(fun text -> (key, text))
      ()
  in
  let update (order, values) ((key, text) as edit) =
    edits := edit :: !edits;
    let values = edit :: List.remove_assoc key values in
    App.Continue
      (match (key, text) with
      | "a", "t" -> ([ "b"; "a" ], values)
      | "a", "tβ!" -> ([ "b" ], List.remove_assoc "a" values)
      | "b", "x" -> ([ "a"; "b" ], ("a", "") :: values)
      | _ -> (order, values))
  in
  with_view initial update (layout ~keys:fst ~item) (fun t ->
      click t;
      Offscreen.keys t [ Text "t" ];
      assert (fst (Offscreen.model t) = [ "b"; "a" ]);
      (* Render the new order before sending more input to the focused field. *)
      Offscreen.resize t ~width:200 ~height:120;
      Offscreen.keys t [ Text "β"; Text "!" ];
      assert (fst (Offscreen.model t) = [ "b" ]);
      Offscreen.keys t [ Text "ignored" ];
      assert (snd (Offscreen.model t) = [ ("b", "") ]);
      click t;
      Offscreen.keys t [ Text "x" ];
      (* A child was inserted before the focused field. Keep typing. *)
      ignore (Offscreen.render t);
      Offscreen.keys t [ Text "y" ];
      assert (List.assoc "b" (snd (Offscreen.model t)) = "xy");
      click t;
      Offscreen.keys t [ Text "z" ];
      assert (List.assoc "a" (snd (Offscreen.model t)) = "z");
      assert (List.rev !created = [ "a"; "b"; "a" ]);
      assert (
        List.rev !edits
        = [
            ("a", "t");
            ("a", "tβ");
            ("a", "tβ!");
            ("b", "x");
            ("b", "xy");
            ("a", "z");
          ]))

let test_final_model_only () =
  let item key =
    assert (key = "a");
    W.text_input ~value:(V.const "") ~on_change:Fun.id ()
  in
  let update _ text =
    let keys = if text = "x" then [ "intermediate" ] else [ "a" ] in
    App.Continue (keys, text)
  in
  let view = W.keyed_column ~keys:fst ~item () in
  with_view ([ "a" ], "") update view (fun t ->
      click t;
      (* Both edits reach OCaml, but only the final model changes the tree. *)
      Offscreen.keys t [ Text "x"; Text "y" ];
      Offscreen.keys t [ Text "z" ];
      assert (Offscreen.model t = ([ "a" ], "xyz")))

let test_nested_cleanup () =
  let weak = Weak.create 2 in
  let item key =
    let edited = ref 0 and submitted = ref 0 in
    Weak.set weak 0 (Some edited);
    Weak.set weak 1 (Some submitted);
    W.text_input ~placeholder:key ~value:(V.const "")
      ~on_change:(fun _ ->
        incr edited;
        ())
      ~on_submit:(fun _ ->
        incr submitted;
        ())
      ()
  in
  let view =
    W.keyed_column
      ~keys:(fun live -> if live then [ "group" ] else [])
      ~item:(fun key -> W.keyed_column ~keys:(fun _ -> [ key ]) ~item ())
      ()
  in
  with_view true
    (fun _ () -> App.Continue false)
    view
    (fun t ->
      assert (Weak.check weak 0 && Weak.check weak 1);
      click t;
      Offscreen.keys t [ Text "remove the group's only child" ];
      assert (not (Offscreen.model t));
      Gc.full_major ();
      assert (not (Weak.check weak 0 || Weak.check weak 1));
      Offscreen.keys t [ Enter ];
      assert (not (Offscreen.model t)))

let test_invalid_and_failed_updates () =
  let created = ref [] in
  let item key =
    if key = "raise" then raise Exit;
    created := key :: !created;
    W.button ~text:key ~on_click:() ()
  in
  let view =
    W.column ~spacing:0
      [
        W.button ~text:"Update" ~on_click:() ();
        W.keyed_column ~keys:Fun.id ~item ();
      ]
  in
  let keep keys () = App.Continue keys in
  expect_invalid (fun () -> with_view [ "a"; "a" ] keep view ignore);
  assert (!created = []);
  with_view [ "old" ]
    (fun _ () -> App.Continue [ "new"; "new" ])
    view
    (fun t ->
      expect_invalid (fun () -> click t);
      expect_invalid (fun () -> Offscreen.model t));
  assert (!created = [ "old" ]);
  (match
     with_view [ "old" ]
       (fun _ () -> App.Continue [ "new"; "raise" ])
       view click
   with
  | exception Exit -> ()
  | () -> failwith "Expected the child factory to raise");
  assert (List.mem "new" !created);
  with_view [ "ready" ] keep view (fun t -> assert (Offscreen.render t > 0))

let () =
  test_focus (fun ~keys ~item -> W.keyed_column ~spacing:0 ~keys ~item ());
  test_focus (fun ~keys ~item -> W.keyed_row ~spacing:0 ~keys ~item ());
  test_final_model_only ();
  test_nested_cleanup ();
  test_invalid_and_failed_updates ();
  print_endline "BUI keyed layout tests passed"

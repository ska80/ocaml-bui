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

let test_grid_reflow () =
  let item key =
    W.text_input ~value:(V.const "")
      ~on_change:(fun text -> `Edit (key, text))
      ()
  in
  let view =
    W.keyed_grid ~columns:(V.from_model fst)
      ~keys:(fun _ -> [ "a"; "b"; "c" ])
      ~item ()
  in
  let update (columns, edits) = function
    | `Columns columns -> App.Continue (columns, edits)
    | `Edit (key, text) -> App.Continue (columns, (key, text) :: edits)
  in
  with_view (2, []) update view (fun t ->
      Offscreen.click t ~x:110 ~y:10;
      Offscreen.keys t [ Text "a" ];
      let inbox = Offscreen.inbox t in
      assert (App.Inbox.post inbox (`Columns 1));
      Offscreen.flush t;
      ignore (Offscreen.render t);
      Offscreen.keys t [ Text "b" ];
      assert (Offscreen.model t = (1, [ ("b", "ab"); ("b", "a") ]));
      (* The same field is now in the second row instead of the second column. *)
      Offscreen.click t ~x:10 ~y:32;
      Offscreen.keys t [ End; Text "c" ];
      assert (Offscreen.model t = (1, [ ("b", "abc"); ("b", "ab"); ("b", "a") ]));
      assert (App.Inbox.post inbox (`Columns 0));
      expect_invalid (fun () -> Offscreen.flush t);
      expect_invalid (fun () -> Offscreen.model t))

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

let test_remove_during_rename describe =
  let mounts = ref 0 in
  let original = "Original" in
  let item _ =
    incr mounts;
    let mount = !mounts in
    W.column ~spacing:0
      [
        describe ~label:original ~on_rename:(fun value label ->
            `Rename (mount, value, label));
      ]
  in
  let view =
    W.keyed_column
      ~keys:(fun (present, _) -> if present then [ "editor" ] else [])
      ~item ()
  in
  let update (present, renames) = function
    | `Present present -> App.Continue (present, renames)
    | `Rename rename ->
        assert present;
        App.Continue (present, rename :: renames)
  in
  with_view (true, []) update view (fun t ->
      let inbox = Offscreen.inbox t in
      let post_present present =
        assert (App.Inbox.post inbox (`Present present))
      in
      let hover () = Offscreen.move_pointer t ~x:12 ~y:12 in
      ignore (Offscreen.render t);
      for mount = 1 to 16 do
        let _, renames = Offscreen.model t in
        hover ();
        let before_edit = Offscreen.rgb t in
        Offscreen.keys t [ F2; Text "Draft" ];
        assert (not (Bytes.equal before_edit (Offscreen.rgb t)));
        assert (Offscreen.model t = (true, renames));
        post_present false;
        let renames =
          if mount mod 2 = 0 then (
            (* A native submit reaches update before the posted removal. *)
            Offscreen.keys t [ Enter ];
            (mount, "item", "Draft") :: renames)
          else (
            Offscreen.flush t;
            renames)
        in
        assert (Offscreen.model t = (false, renames));
        Offscreen.keys t [ Text "Ignored"; Enter ];
        assert (Offscreen.model t = (false, renames));
        post_present true;
        Offscreen.flush t;
        assert (!mounts = mount + 1);
        Offscreen.keys t [ Text "Ignored"; Enter ];
        assert (Offscreen.model t = (true, renames));
        (* The replacement has a fresh label, editor, and rename handler. *)
        hover ();
        Offscreen.keys t [ F2; End; Text " again"; Enter ];
        assert (
          Offscreen.model t
          = (true, (mount + 1, "item", original ^ " again") :: renames))
      done)

let test_rename_cleanup () =
  let on_change _ = failwith "Unexpected selection during rename" in
  test_remove_during_rename (fun ~label ~on_rename ->
      W.list_view ~rows:2 ~equal:String.equal
        ~items:[ ("item", label) ]
        ~value:(V.const "item") ~on_change ~on_rename ());
  test_remove_during_rename (fun ~label ~on_rename ->
      W.tree_view ~rows:2 ~key:Fun.id
        ~roots:[ Tree.item ~label "item" [] ]
        ~selected:(V.const (Some "item")) ~on_change ~on_rename ())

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
  test_focus (fun ~keys ~item ->
      W.keyed_grid ~columns:(V.const 2) ~keys ~item ());
  test_grid_reflow ();
  test_final_model_only ();
  test_nested_cleanup ();
  test_rename_cleanup ();
  test_invalid_and_failed_updates ();
  print_endline "BUI keyed layout tests passed"

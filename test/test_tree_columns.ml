open Bui
module W = Widget
module V = Value

type item = Group | Cube | Light

let key = function
  | Group -> "group"
  | Cube -> "cube"
  | Light -> "light"

let name = function
  | Group -> "Group"
  | Cube -> "Cube"
  | Light -> "Light"

let roots =
  [
    Tree.item ~label:"Group" Group [ Tree.item ~label:"Cube" Cube [] ];
    Tree.item ~label:"Light" Light [];
  ]

type model = {
  names : (item * string) list;
  count : int;
  selected : item option;
  renames : (item * string) list;
  reject : bool;
}

let initial =
  { names = []; count = 0; selected = Some Cube; renames = []; reject = false }

let label model item =
  Option.value (List.assoc_opt item model.names) ~default:(name item)

let rename model item text = (item, text) :: List.remove_assoc item model.names

let update model = function
  | `Select item -> App.Continue { model with selected = Some item }
  | `Rename (item, text) ->
      App.Continue
        {
          model with
          names = (if model.reject then model.names else rename model item text);
          renames = (item, text) :: model.renames;
        }
  | `Set (item, text) ->
      App.Continue { model with names = rename model item text }
  | `Tick -> App.Continue { model with count = model.count + 1 }
  | `Expanded _ -> App.Continue model

let columns =
  [
    Tree.Column.text ~title:"Kind"
      ~value:(fun _ -> function
        | Group -> "Collection"
        | Cube -> "Mesh"
        | Light -> "Lamp")
      ();
    Tree.Column.make ~title:"Count"
      ~value:(fun m _ -> m.count)
      ~format:string_of_int ();
  ]

let tree ?(controlled = true) ?(columns = columns) () =
  let label_of = if controlled then Some label else None in
  W.tree_view ~key ~roots ~columns ?label_of ~rows:4
    ~selected:(V.from_model (fun m -> m.selected))
    ~on_change:(fun item -> `Select item)
    ~on_rename:(fun item text -> `Rename (item, text))
    ~on_expansion_change:(fun item open_ -> `Expanded (item, open_))
    ()

let with_view ?(init = initial) view use =
  Offscreen.with_view ~width:360 ~height:160 ~init ~update (W.column [ view ])
    use

let test_cells_and_identity () =
  let reads = ref 0 in
  let columns =
    [
      Tree.Column.make ~title:"Count"
        ~value:(fun m _ ->
          incr reads;
          m.count)
        ~format:string_of_int ();
    ]
  in
  with_view (tree ~columns ()) (fun t ->
      assert (!reads = 3);
      let before = Offscreen.rgb t in
      assert (!reads = 3);
      assert (App.Inbox.post (Offscreen.inbox t) `Tick);
      Offscreen.flush t;
      assert (!reads = 6);
      assert ((Offscreen.model t).renames = []);
      assert (not (Bytes.equal before (Offscreen.rgb t)));
      Offscreen.click t ~x:300 ~y:10;
      assert ((Offscreen.model t).selected = Some Cube);
      assert (!reads = 6);
      (* Clicking an extra cell selects the row's item, not a column value. *)
      Offscreen.click t ~x:300 ~y:50;
      assert ((Offscreen.model t).selected = Some Cube);
      Offscreen.click t ~x:300 ~y:70;
      assert ((Offscreen.model t).selected = Some Light))

let test_cell_update_keeps_rename () =
  with_view (tree ()) (fun t ->
      Offscreen.move_pointer t ~x:60 ~y:50;
      Offscreen.keys t [ F2; Text "Draft" ];
      assert (App.Inbox.post (Offscreen.inbox t) `Tick);
      Offscreen.flush t;
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (Light, "Sun")));
      Offscreen.flush t;
      Offscreen.keys t [ Text "!"; Enter ];
      assert ((Offscreen.model t).renames = [ (Cube, "Draft!") ]);
      assert (label (Offscreen.model t) Light = "Sun"))

let test_programmatic_label_cancels_rename () =
  with_view (tree ()) (fun t ->
      Offscreen.move_pointer t ~x:60 ~y:50;
      Offscreen.keys t [ F2; Text "Uncommitted" ];
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (Cube, "Updated")));
      Offscreen.flush t;
      Offscreen.flush t;
      assert ((Offscreen.model t).renames = []);
      Offscreen.keys t [ Text "ignored" ];
      assert ((Offscreen.model t).renames = []);
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert ((Offscreen.model t).renames = [ (Cube, "Updated!") ]))

let test_rejected_rename () =
  with_view ~init:{ initial with reject = true } (tree ()) (fun t ->
      Offscreen.move_pointer t ~x:60 ~y:50;
      Offscreen.keys t [ F2; Text "Rejected"; Enter ];
      assert (label (Offscreen.model t) Cube = "Cube");
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (
        (Offscreen.model t).renames = [ (Cube, "Cube!"); (Cube, "Rejected") ]))

let test_uncontrolled_rename () =
  with_view (tree ~controlled:false ()) (fun t ->
      Offscreen.move_pointer t ~x:60 ~y:50;
      Offscreen.keys t [ F2; Text "Native"; Enter ];
      assert (App.Inbox.post (Offscreen.inbox t) `Tick);
      Offscreen.flush t;
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (
        (Offscreen.model t).renames = [ (Cube, "Native!"); (Cube, "Native") ]))

let test_hidden_item_updates () =
  with_view (tree ()) (fun t ->
      Offscreen.click t ~x:12 ~y:30;
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (Cube, "Hidden cube")));
      assert (App.Inbox.post (Offscreen.inbox t) `Tick);
      Offscreen.flush t;
      Offscreen.click t ~x:12 ~y:30;
      Offscreen.move_pointer t ~x:60 ~y:50;
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert ((Offscreen.model t).renames = [ (Cube, "Hidden cube!") ]))

let expect_invalid use =
  match use () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected invalid tree column data to be rejected"

let test_validation () =
  expect_invalid (fun () ->
      Tree.Column.text ~title:"" ~value:(fun _ _ -> "") ());
  expect_invalid (fun () ->
      Tree.Column.text ~title:"Bad\nheader" ~value:(fun _ _ -> "") ());
  let extra title = Tree.Column.text ~title ~value:(fun _ _ -> "") () in
  expect_invalid (fun () -> tree ~columns:[ extra "Name" ] ());
  expect_invalid (fun () -> tree ~columns:[ extra "Same"; extra "Same" ] ());
  expect_invalid (fun () ->
      tree ~columns:(List.init 16 (fun i -> extra (string_of_int i))) ());
  expect_invalid (fun () ->
      W.tree_view ~key ~roots ~label_header:"" ~selected:(V.const None)
        ~on_change:Fun.id ());
  expect_invalid (fun () ->
      W.tree_view ~key ~roots
        ~label_of:(fun _ item -> name item)
        ~selected:(V.const None) ~on_change:Fun.id ());
  List.iter
    (fun bad ->
      expect_invalid (fun () ->
          with_view
            ~init:{ initial with names = [ (Cube, bad) ] }
            (tree ()) ignore);
      let bad_column =
        Tree.Column.text ~title:"Value"
          ~value:(fun m _ -> if m.count = 0 then "Valid" else bad)
          ()
      in
      with_view (tree ~columns:[ bad_column ] ()) (fun t ->
          assert (App.Inbox.post (Offscreen.inbox t) `Tick);
          if bad = "" then Offscreen.flush t
          else expect_invalid (fun () -> Offscreen.flush t)))
    [ ""; "bad\000text"; "bad\ntext"; "\255" ]

let test_failed_label_refresh_cleanup () =
  with_view (tree ()) (fun t ->
      Offscreen.move_pointer t ~x:60 ~y:50;
      Offscreen.keys t [ F2; Text "Draft" ];
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (Cube, "")));
      expect_invalid (fun () -> Offscreen.flush t);
      expect_invalid (fun () -> Offscreen.rgb t))

let test_headerless_controlled_labels () =
  let plain = with_view (tree ~controlled:false ~columns:[] ()) Offscreen.rgb in
  with_view (tree ~columns:[] ()) (fun t ->
      assert (Bytes.equal plain (Offscreen.rgb t));
      Offscreen.move_pointer t ~x:60 ~y:30;
      Offscreen.keys t [ F2; Text "Plain"; Enter ];
      assert ((Offscreen.model t).renames = [ (Cube, "Plain") ]))

let test_empty_and_maximum () =
  let make ?label_header () =
    W.tree_view ~key ~roots:[] ?label_header ~selected:(V.const None)
      ~on_change:(fun item -> `Select item)
      ()
  in
  let plain = with_view (make ()) Offscreen.rgb in
  with_view (make ~label_header:"Items" ()) (fun t ->
      assert (not (Bytes.equal plain (Offscreen.rgb t))));
  let columns =
    List.init 15 (fun i ->
        Tree.Column.make
          ~title:(Printf.sprintf "Column %d" i)
          ~value:(fun m _ -> m.count + i)
          ~format:string_of_int ())
  in
  with_view (tree ~columns ()) (fun t -> ignore (Offscreen.rgb t))

let () =
  test_cells_and_identity ();
  test_cell_update_keeps_rename ();
  test_programmatic_label_cancels_rename ();
  test_rejected_rename ();
  test_uncontrolled_rename ();
  test_hidden_item_updates ();
  test_validation ();
  test_failed_label_refresh_cleanup ();
  test_headerless_controlled_labels ();
  test_empty_and_maximum ();
  print_endline "BUI tree column tests passed"

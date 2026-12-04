open Bui
module W = Widget
module V = Value

type item = Root | Red | Blue | Outside | Missing

type message =
  | Select of item
  | Rename of item * string
  | Expansion of item * bool

let key = function
  | Root -> "root"
  | Red -> "red"
  | Blue -> "blue"
  | Outside -> "outside"
  | Missing -> "missing"

let describe_roots ?blue_icon () =
  [
    Tree.item ~label:"Root" Root
      [
        Tree.item ~label:"Red" Red [];
        Tree.item ?icon:blue_icon ~label:"Blue" Blue [];
      ];
    Tree.item ~label:"Outside" Outside [];
  ]

let roots = describe_roots ()

let tree ?(roots = roots) ?on_expansion_change selected =
  W.tree_view ~rows:4 ~key ~roots ~selected ?on_expansion_change
    ~on_change:(fun item -> Select item)
    ~on_rename:(fun item label -> Rename (item, label))
    ()

let with_view init update view use =
  Offscreen.with_view ~width:200 ~height:110 ~init ~update (W.column [ view ])
    use

let update (selected, events) event =
  let selected =
    match event with
    | Select item -> Some item
    | _ -> selected
  in
  App.Continue (selected, event :: events)

let test_identity_across_collapse () =
  let plain =
    with_view (Some Red, []) update (tree (V.from_model fst)) Offscreen.rgb
  in
  let blue_icon = Option.get (Icon.of_name "OUTLINER_OB_MESH") in
  let roots = describe_roots ~blue_icon () in
  with_view (Some Red, []) update
    (tree ~roots (V.from_model fst))
    (fun t ->
      assert (not (Bytes.equal plain (Offscreen.rgb t)));
      (* Hover the tree without selecting a row. Blue is row 2 only until Root closes. *)
      Offscreen.move_pointer t ~x:12 ~y:1;
      Offscreen.keys t
        [
          Down;
          F2;
          Text "Ocean";
          Enter;
          Left;
          Left;
          Down;
          F2;
          Text "Field";
          Enter;
        ];
      let selected, events = Offscreen.model t in
      assert (selected = Some Outside);
      assert (
        List.rev events
        = [
            Select Blue;
            Rename (Blue, "Ocean");
            Select Root;
            Select Outside;
            Rename (Outside, "Field");
          ]))

let notify item open_ = Expansion (item, open_)

let test_expansion_snapshots () =
  let roots =
    [
      Tree.item ~label:"Root" Root
        [
          Tree.item ~label:"Red" ~expanded:false Red
            [ Tree.item ~label:"Blue" Blue [] ];
        ];
      Tree.item ~label:"Outside" Outside [];
    ]
  in
  with_view (Some Red, []) update
    (tree ~roots ~on_expansion_change:notify (V.from_model fst))
    (fun t ->
      Offscreen.click t ~x:12 ~y:1;
      (* The entire sequence runs in BUI before OCaml reads the queued states. *)
      Offscreen.keys t
        [ Right; Right; Down; Left; Left; Left; Left; Right; Down; Right ];
      let selected, events = Offscreen.model t in
      assert (selected = Some Red);
      assert (
        List.rev events
        = [
            Expansion (Red, true);
            Select Blue;
            Select Red;
            Expansion (Red, false);
            Select Root;
            Expansion (Root, false);
            Expansion (Root, true);
            Select Red;
            Expansion (Red, true);
          ]))

let test_disclosure_click () =
  with_view (None, []) update
    (tree ~on_expansion_change:notify (V.from_model fst))
    (fun t ->
      Offscreen.click t ~x:10 ~y:12;
      assert (Offscreen.model t = (None, [ Expansion (Root, false) ]));
      Offscreen.click t ~x:16 ~y:12;
      assert (
        Offscreen.model t
        = (None, [ Expansion (Root, true); Expansion (Root, false) ])))

let test_context_menu () =
  with_view (Some Root, []) update
    (tree ~on_expansion_change:notify (V.from_model fst))
    (fun t ->
      Offscreen.context_menu t ~x:42 ~y:12;
      assert (Offscreen.model t = (Some Root, []));
      Offscreen.keys t [ Down; Down; Enter ];
      assert (Offscreen.model t = (Some Root, [ Expansion (Root, false) ]));
      Offscreen.context_menu t ~x:42 ~y:12;
      Offscreen.keys t [ Down; Enter ];
      assert (
        Offscreen.model t
        = (Some Root, [ Expansion (Root, true); Expansion (Root, false) ])))

let test_none_and_rejection () =
  let reject (selected, events) event =
    App.Continue (selected, event :: events)
  in
  with_view (None, []) reject
    (tree (V.from_model fst))
    (fun t ->
      Offscreen.click t ~x:42 ~y:32;
      Offscreen.click t ~x:72 ~y:32;
      assert (Offscreen.model t = (None, [ Select Red; Select Red ])))

let test_remove_tree () =
  let view =
    W.keyed_column
      ~keys:(fun active -> if active then [ "tree" ] else [])
      ~item:(fun _ -> tree (V.const None))
      ()
  in
  with_view true
    (fun _ _ -> App.Continue false)
    view
    (fun t ->
      Offscreen.click t ~x:42 ~y:52;
      assert (not (Offscreen.model t));
      Offscreen.keys t [ F2; Text "Ignored"; Enter ];
      assert (not (Offscreen.model t)))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_validation () =
  expect_invalid (fun () -> Tree.item ~label:"" Root []);
  expect_invalid (fun () ->
      tree
        ~roots:(roots @ [ Tree.item ~label:"Duplicate" Red [] ])
        (V.const None));
  expect_invalid (fun () ->
      with_view (None, []) update (tree (V.const (Some Missing))) ignore);
  expect_invalid (fun () ->
      with_view (None, []) update (tree ~roots:[] (V.const (Some Root))) ignore);
  with_view (None, []) update
    (tree ~roots:[] (V.const None))
    (fun t ->
      assert (Offscreen.render t > 0);
      Offscreen.click t ~x:42 ~y:32;
      assert (Offscreen.model t = (None, [])))

let () =
  test_identity_across_collapse ();
  test_expansion_snapshots ();
  test_disclosure_click ();
  test_context_menu ();
  test_none_and_rejection ();
  test_remove_tree ();
  test_validation ();
  print_endline "BUI tree view tests passed"

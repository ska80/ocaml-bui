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

module Controlled = struct
  type control_message =
    | Chosen of item
    | Expanded of item * bool
    | Renamed of item * string
    | Set_open of item list

  type model = {
    expanded : item list;
    selected : item option;
    seen : control_message list;
  }

  let roots =
    [
      Tree.item ~label:"Root" Root
        [
          Tree.item ~label:"Red" ~expanded:false Red
            [ Tree.item ~label:"Blue" Blue [] ];
        ];
      Tree.item ~label:"Outside" Outside [];
    ]

  let initial item = { expanded = [ Root ]; selected = Some item; seen = [] }

  let view () =
    W.tree_view ~rows:5 ~key ~roots
      ~selected:(V.from_model (fun model -> model.selected))
      ~expanded_of:(fun model item -> List.mem item model.expanded)
      ~on_change:(fun item -> Chosen item)
      ~on_rename:(fun item label -> Renamed (item, label))
      ~on_expansion_change:(fun item state -> Expanded (item, state))
      ()

  let update ?(accept = true) model message =
    let model =
      match message with
      | Chosen item -> { model with selected = Some item }
      | Expanded (item, open_) when accept ->
          let expanded = List.filter (( <> ) item) model.expanded in
          {
            model with
            expanded = (if open_ then item :: expanded else expanded);
          }
      | Set_open expanded -> { model with expanded }
      | Expanded _ | Renamed _ -> model
    in
    App.Continue { model with seen = message :: model.seen }

  let hover t = Offscreen.move_pointer t ~x:40 ~y:12

  let shift key = Offscreen.Chord (Shortcut.make ~shift:true key)

  let seen t = (Offscreen.model t).seen

  let test_recursive_snapshots () =
    with_view (initial Root) (update ~accept:true) (view ()) (fun t ->
        hover t;
        (* The root starts open. Only its child changes, after the native selection. *)
        Offscreen.keys t [ shift Right; Down ];
        let opened = [ Expanded (Red, true); Chosen Red ] in
        assert (seen t = opened);
        Offscreen.keys t [ Up; shift Left; shift Right ];
        assert (seen t = Chosen Root :: opened);
        assert (App.Inbox.post (Offscreen.inbox t) (Set_open []));
        Offscreen.keys t [ shift Left ];
        assert (
          seen t
          = [
              Set_open [];
              Expanded (Red, false);
              Expanded (Root, false);
              Chosen Root;
            ]
            @ opened))

  let test_rejection () =
    with_view (initial Root) (update ~accept:false) (view ()) (fun t ->
        hover t;
        Offscreen.keys t [ shift Right ];
        Offscreen.keys t [ shift Right ];
        assert ((Offscreen.model t).expanded = [ Root ]);
        assert (seen t = [ Expanded (Red, true); Expanded (Red, true) ]))

  let test_model_writes_end_draft () =
    with_view (initial Outside) (update ~accept:true) (view ()) (fun t ->
        hover t;
        Offscreen.keys t [ F2; Text "Draft" ];
        let command = Set_open [ Root; Red ] in
        assert (App.Inbox.post (Offscreen.inbox t) command);
        Offscreen.flush t;
        Offscreen.keys t [ Text "Ignored"; Enter ];
        assert (seen t = [ command ]);
        Offscreen.click t ~x:70 ~y:52;
        assert (seen t = [ Chosen Blue; command ]))

  let test_required_handler () =
    expect_invalid (fun () ->
        W.tree_view ~key ~roots ~selected:(V.const None)
          ~expanded_of:(fun () _ -> false)
          ~on_change:(fun _ -> ())
          ());
    expect_invalid (fun () ->
        W.keyed_tree_view ~key
          ~roots:(fun () -> roots)
          ~selected:(V.const None)
          ~expanded_of:(fun () _ -> false)
          ~on_change:(fun _ -> ())
          ())
end

let test_model_row_icons () =
  let mesh = Option.get (Icon.of_name "OUTLINER_OB_MESH") in
  let folder = Option.get (Icon.of_name "FILE_FOLDER") in
  let widget ?icon_of roots =
    W.tree_view ~rows:4 ~key ~roots ?icon_of ~selected:(V.const (Some Blue))
      ~expanded_of:(fun (_, open_, _) item -> item = Root && open_)
      ~on_expansion_change:(fun _ _ ->
        failwith "A model write changed expansion")
      ~on_change:(fun item -> `Select item)
      ~on_rename:(fun item text -> `Rename (item, text))
      ()
  in
  let update (icon, open_, seen) = function
    | `Icon icon -> App.Continue (icon, open_, seen)
    | `Open open_ -> App.Continue (icon, open_, seen)
    | (`Select _ | `Rename _) as event ->
        App.Continue (icon, open_, event :: seen)
  in
  let snapshot roots =
    with_view (None, true, []) update (widget roots) Offscreen.rgb
  in
  let seeded = describe_roots ~blue_icon:mesh () in
  let plain = snapshot roots and mesh_frame = snapshot seeded in
  let folder_frame = snapshot (describe_roots ~blue_icon:folder ()) in
  assert (not (Bytes.equal plain mesh_frame));
  assert (not (Bytes.equal mesh_frame folder_frame));
  let controlled =
    widget seeded ~icon_of:(fun (icon, _, _) item ->
        if item = Blue then icon else None)
  in
  let set t message =
    assert (App.Inbox.post (Offscreen.inbox t) message);
    Offscreen.flush t
  in
  with_view (None, true, []) update controlled (fun t ->
      assert (Bytes.equal (Offscreen.rgb t) plain);
      set t (`Icon (Some mesh));
      assert (Bytes.equal (Offscreen.rgb t) mesh_frame);
      set t (`Open false);
      let closed = Offscreen.rgb t in
      set t (`Icon (Some folder));
      assert (Bytes.equal (Offscreen.rgb t) closed);
      set t (`Open true);
      assert (Bytes.equal (Offscreen.rgb t) folder_frame);
      set t (`Icon None);
      assert (Bytes.equal (Offscreen.rgb t) plain);
      assert (Offscreen.model t = (None, true, []));
      Offscreen.move_pointer t ~x:70 ~y:52;
      Offscreen.keys t [ F2; Text "Draft" ];
      set t (`Icon (Some mesh));
      Offscreen.keys t [ Text "!"; Enter ];
      assert (Offscreen.model t = (Some mesh, true, [ `Rename (Blue, "Draft!") ])))

let () =
  test_identity_across_collapse ();
  test_expansion_snapshots ();
  test_disclosure_click ();
  test_context_menu ();
  test_none_and_rejection ();
  test_remove_tree ();
  test_validation ();
  Controlled.test_recursive_snapshots ();
  Controlled.test_rejection ();
  Controlled.test_model_writes_end_draft ();
  Controlled.test_required_handler ();
  test_model_row_icons ();
  print_endline "BUI tree view tests passed"

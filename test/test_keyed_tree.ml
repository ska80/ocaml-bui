open Bui
module W = Widget
module V = Value

type item = { id : string; stamp : int }

let value ?(stamp = 0) id = { id; stamp }

let node ?label ?icon ?(stamp = 0) ?(expanded = true) id children =
  Tree.item ?icon
    ~label:(Option.value label ~default:(String.uppercase_ascii id))
    ~expanded (value ~stamp id) children

let a = value "a"

let p = value "p"

type event =
  | Select of item
  | Rename of item * string
  | Flag of item * bool
  | Expand of item * bool

type model = {
  forest : item Tree.t list;
  selected : item option;
  events : event list;
  hidden : string list;
  names : (string * string) list;
  icons : (string * Icon.t) list;
  visible : bool;
  reject : bool;
}

let init forest selected =
  {
    forest;
    selected;
    events = [];
    hidden = [];
    names = [];
    icons = [];
    visible = true;
    reject = false;
  }

let update model = function
  | `Noop -> App.Continue model
  | `Replace (forest, selected) -> App.Continue { model with forest; selected }
  | `Visible visible -> App.Continue { model with visible }
  | `Icons icons -> App.Continue { model with icons }
  | `Event event ->
      let model =
        match event with
        | Select selected -> { model with selected = Some selected }
        | Rename (item, label) ->
            {
              model with
              names =
                (if model.reject then model.names
                 else (item.id, label) :: List.remove_assoc item.id model.names);
            }
        | Flag (item, state) ->
            {
              model with
              hidden =
                (if state then
                   item.id :: List.filter (( <> ) item.id) model.hidden
                 else List.filter (( <> ) item.id) model.hidden);
            }
        | Expand _ -> model
      in
      App.Continue { model with events = event :: model.events }

let view ?(columns = []) ?(toggles = []) ?label_of ?icon_of ?expanded_of
    ?selected () =
  W.keyed_tree_view ~rows:6
    ~key:(fun item -> item.id)
    ~roots:(fun model -> model.forest)
    ~columns ~toggles ?label_of ?icon_of ?expanded_of
    ~selected:
      (Option.value selected ~default:(V.from_model (fun m -> m.selected)))
    ~on_change:(fun item -> `Event (Select item))
    ~on_rename:(fun item label -> `Event (Rename (item, label)))
    ~on_expansion_change:(fun item state -> `Event (Expand (item, state)))
    ()

let with_view model element use =
  Offscreen.with_view ~width:360 ~height:220 ~init:model ~update
    (W.column [ element ]) use

let replace t forest selected =
  assert (App.Inbox.post (Offscreen.inbox t) (`Replace (forest, selected)));
  Offscreen.flush t

let last t = List.hd (Offscreen.model t).events

let test_reorder_reparent_and_return () =
  with_view
    (init [ node "a" []; node "b" [] ] (Some a))
    (view ())
    (fun t ->
      Offscreen.move_pointer t ~x:40 ~y:10;
      Offscreen.keys t [ F2; Text "Native"; Enter ];
      replace t [ node "b" []; node ~label:"Ignored" "a" [] ] (Some a);
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (last t = Rename (a, "Native!"));
      replace t [ node "b" []; node "c" [ node "a" [] ] ] (Some a);
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (last t = Rename (a, "Native!!"));
      replace t [] None;
      replace t [ node ~label:"Fresh" "a" [] ] None;
      Offscreen.click t ~x:40 ~y:10;
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (last t = Rename (a, "Fresh!")))

let test_promote_descendants () =
  with_view
    (init [ node "p" [ node "a" []; node "b" [] ]; node "c" [] ] (Some a))
    (view ())
    (fun t ->
      replace t [ node "a" [ node "c" [] ]; node "b" [] ] (Some a);
      Offscreen.move_pointer t ~x:40 ~y:10;
      Offscreen.keys t [ F2; Text "Promoted"; Enter ];
      assert (last t = Rename (a, "Promoted"));
      Offscreen.click t ~x:60 ~y:30;
      assert (last t = Select (value "c")))

let test_latest_values_and_unchanged_editor () =
  let columns =
    [
      Tree.Column.make ~title:"Version"
        ~value:(fun _ item -> item.stamp)
        ~format:string_of_int ();
    ]
  in
  with_view
    (init [ node "a" []; node "b" [] ] (Some a))
    (view ~columns ())
    (fun t ->
      Offscreen.move_pointer t ~x:40 ~y:30;
      Offscreen.keys t [ F2; Text "Draft" ];
      replace t [ node ~stamp:7 "a" []; node "b" [] ] (Some a);
      Offscreen.keys t [ Text "!"; Enter ];
      assert (last t = Rename (value ~stamp:7 "a", "Draft!")))

let test_structure_cancels_editor () =
  with_view
    (init [ node "a" []; node "b" [] ] (Some a))
    (view ())
    (fun t ->
      Offscreen.move_pointer t ~x:40 ~y:10;
      Offscreen.keys t [ F2; Text "Discarded" ];
      replace t [ node "b" []; node "a" [] ] (Some a);
      Offscreen.flush t;
      assert ((Offscreen.model t).events = []);
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (last t = Rename (a, "A!")))

let test_expansion_and_flags () =
  let icon name = Option.get (Icon.of_name name) in
  let toggles =
    [
      Tree.Toggle.make ~off_icon:(icon "HIDE_OFF") ~on_icon:(icon "HIDE_ON")
        ~value:(fun model item -> List.mem item.id model.hidden)
        ~on_change:(fun item state -> `Event (Flag (item, state)))
        ();
    ]
  in
  with_view
    (init [ node "p" [ node "a" [] ]; node "b" [] ] None)
    (view ~toggles ())
    (fun t ->
      Offscreen.click t ~x:347 ~y:30;
      assert (last t = Flag (a, true));
      Offscreen.click t ~x:10 ~y:10;
      assert (last t = Expand (p, false));
      replace t [ node "b" []; node "p" [ node "c" []; node "a" [] ] ] None;
      (* Retained P is still collapsed. Open it at its new row. *)
      Offscreen.click t ~x:10 ~y:30;
      assert (last t = Expand (p, true));
      Offscreen.click t ~x:347 ~y:70;
      assert (last t = Flag (a, false)))

let test_native_events_before_removal () =
  with_view
    (init [ node "a" []; node "b" [] ] (Some a))
    (view ())
    (fun t ->
      Offscreen.move_pointer t ~x:40 ~y:10;
      assert (
        App.Inbox.post (Offscreen.inbox t) (`Replace ([ node "b" [] ], None)));
      Offscreen.keys t [ F2; Text "Before removal"; Enter ];
      assert (last t = Rename (a, "Before removal"));
      assert ((Offscreen.model t).selected = None))

let test_popup_retained_rename_target () =
  with_view
    (init [ node "p" [ node "a" [] ] ] (Some a))
    (W.popover ~text:"Open" (view ()))
    (fun t ->
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.click t ~x:60 ~y:60;
      Offscreen.click t ~x:60 ~y:60;
      Offscreen.keys t [ Text "Draft" ];
      Offscreen.click t ~x:320 ~y:190;
      replace t [ node "p" [] ] None;
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.click t ~x:50 ~y:40;
      Offscreen.click t ~x:50 ~y:40;
      Offscreen.keys t [ Text "Safe"; Enter ];
      assert (last t = Rename (p, "Safe")))

let test_hide_then_remove_edited_item () =
  let element = W.visible (V.from_model (fun m -> m.visible)) (view ()) in
  with_view
    (init [ node "a" []; node "b" [] ] (Some a))
    element
    (fun t ->
      Offscreen.move_pointer t ~x:40 ~y:10;
      Offscreen.keys t [ F2; Text "Draft" ];
      assert (App.Inbox.post (Offscreen.inbox t) (`Visible false));
      Offscreen.flush t;
      replace t [] None)

let expect_invalid use =
  match use () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected invalid keyed tree data to be rejected"

let test_validation_and_cycles () =
  expect_invalid (fun () ->
      with_view (init [ node "a" []; node "a" [] ] None) (view ()) ignore);
  with_view
    (init [ node "a" [] ] (Some a))
    (view ())
    (fun t ->
      assert (App.Inbox.post (Offscreen.inbox t) (`Replace ([], Some a)));
      expect_invalid (fun () -> Offscreen.flush t));
  with_view (init [] None) (view ()) (fun t ->
      for i = 1 to 60 do
        replace t [ node "p" [ node ~stamp:i "a" []; node "b" [] ] ] None;
        replace t [ node "b" []; node "a" [] ] None;
        replace t [] None
      done)

let test_static_and_dynamic_trees () =
  let fixed_value = value "fixed" in
  let fixed =
    W.tree_view ~rows:6
      ~key:(fun item -> item.id)
      ~roots:[ node "fixed" [] ]
      ~selected:(V.const (Some fixed_value))
      ~on_change:(fun _ -> `Noop)
      ~on_rename:(fun item text -> `Event (Rename (item, text)))
      ()
  in
  with_view
    (init [ node "a" [] ] None)
    (W.row ~spacing:0 [ fixed; view () ])
    (fun t ->
      replace t [ node "b" [] ] None;
      Offscreen.move_pointer t ~x:30 ~y:10;
      Offscreen.keys t [ F2; Text "Draft" ];
      replace t [] None;
      Offscreen.keys t [ Text "!"; Enter ];
      assert (last t = Rename (fixed_value, "Draft!")))

let test_controlled_labels () =
  let label_of model item =
    Option.value
      (List.assoc_opt item.id model.names)
      ~default:(String.uppercase_ascii item.id)
  in
  let model =
    {
      (init [ node "a" [] ] (Some a)) with
      names = [ ("a", "Controlled") ];
      reject = true;
    }
  in
  with_view model (view ~label_of ()) (fun t ->
      Offscreen.move_pointer t ~x:40 ~y:10;
      Offscreen.keys t [ F2; Text "Rejected"; Enter ];
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (last t = Rename (a, "Controlled!")));
  expect_invalid (fun () ->
      with_view { model with names = [ ("a", "") ] } (view ~label_of ()) ignore)

let test_constant_selection () =
  with_view
    (init [ node "a" []; node "b" [] ] None)
    (view ~selected:(V.const (Some a)) ())
    (fun t ->
      replace t [ node "b" []; node "a" [] ] None;
      Offscreen.move_pointer t ~x:40 ~y:10;
      Offscreen.keys t [ F2; Text "Retained"; Enter ];
      assert (last t = Rename (a, "Retained"));
      replace t [ node "b" [] ] None;
      Offscreen.keys t [ F2; Text "Nothing"; Enter ];
      assert (last t = Rename (a, "Retained")))

let test_controlled_expansion_lifetime () =
  let branch stamp = node ~stamp "branch" [ node "leaf" [] ] in
  let forest children = [ node "p" children ] in
  let view =
    W.keyed_column
      ~keys:(fun m -> if m.visible then [ "tree" ] else [])
      ~item:(fun _ -> view ~expanded_of:(fun _ item -> item.id = "p") ())
      ()
  in
  with_view
    (init (forest [ branch 0; node "b" [] ]) (Some p))
    view
    (fun t ->
      let run () =
        Offscreen.move_pointer t ~x:55 ~y:12;
        Offscreen.keys t [ Chord (Shortcut.make ~shift:true Right) ]
      in
      let set_visible visible =
        assert (App.Inbox.post (Offscreen.inbox t) (`Visible visible));
        Offscreen.flush t
      in
      run ();
      assert (last t = Expand (value "branch", true));
      replace t (forest [ node "b" []; branch 1 ]) (Some p);
      run ();
      let before_removal =
        [
          Expand (value ~stamp:1 "branch", true); Expand (value "branch", true);
        ]
      in
      assert ((Offscreen.model t).events = before_removal);
      replace t [] None;
      run ();
      set_visible false;
      run ();
      assert ((Offscreen.model t).events = before_removal);
      replace t (forest [ branch 2 ]) (Some p);
      set_visible true;
      run ();
      assert (
        (Offscreen.model t).events
        = Expand (value ~stamp:2 "branch", true) :: before_removal))

let test_model_icons_follow_keys () =
  let folder = Option.get (Icon.of_name "FILE_FOLDER") in
  let mesh = Option.get (Icon.of_name "OUTLINER_OB_MESH") in
  let oracle =
    with_view
      (init [ node ~icon:folder "b" []; node "a" [] ] (Some a))
      (view ()) Offscreen.rgb
  in
  let plain =
    with_view
      (init [ node "b" []; node "a" [] ] (Some a))
      (view ()) Offscreen.rgb
  in
  assert (not (Bytes.equal oracle plain));
  let initial =
    {
      (init [ node ~icon:folder "a" []; node ~icon:mesh "b" [] ] (Some a)) with
      icons = [ ("a", mesh) ];
    }
  in
  let set_icons t icons =
    assert (App.Inbox.post (Offscreen.inbox t) (`Icons icons))
  in
  with_view initial
    (view ~icon_of:(fun model item -> List.assoc_opt item.id model.icons) ())
    (fun t ->
      set_icons t [ ("b", folder) ];
      replace t [ node ~icon:mesh "b" []; node ~icon:mesh "a" [] ] (Some a);
      assert ((Offscreen.model t).events = []);
      assert (Bytes.equal (Offscreen.rgb t) oracle);
      Offscreen.move_pointer t ~x:55 ~y:30;
      Offscreen.keys t [ F2; Text "Draft" ];
      set_icons t [ ("a", mesh) ];
      Offscreen.flush t;
      Offscreen.keys t [ Text "!"; Enter ];
      assert ((Offscreen.model t).events = [ Rename (a, "Draft!") ]);
      replace t [] None;
      set_icons t [];
      replace t [ node ~icon:folder "b" []; node ~icon:mesh "a" [] ] (Some a);
      Offscreen.move_pointer t ~x:0 ~y:215;
      assert (Bytes.equal (Offscreen.rgb t) plain))

let () =
  test_reorder_reparent_and_return ();
  test_promote_descendants ();
  test_latest_values_and_unchanged_editor ();
  test_structure_cancels_editor ();
  test_expansion_and_flags ();
  test_native_events_before_removal ();
  test_popup_retained_rename_target ();
  test_hide_then_remove_edited_item ();
  test_validation_and_cycles ();
  test_static_and_dynamic_trees ();
  test_controlled_labels ();
  test_constant_selection ();
  test_controlled_expansion_lifetime ();
  test_model_icons_follow_keys ();
  print_endline "BUI keyed tree tests passed"

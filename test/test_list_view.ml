open Bui
module W = Widget
module V = Value

type item = Kick | Snare | Hihat | Bass | Fx | Missing

type message = Select of item | Rename of item * string | Jump

let items =
  [
    (Kick, "Sample");
    (Snare, "Sample");
    (Hihat, "Hihat");
    (Bass, "Bass");
    (Fx, "Effects");
  ]

let with_view init update view use =
  Offscreen.with_view ~width:180 ~height:100 ~init ~update view use

let click t y = Offscreen.click t ~x:12 ~y

let list ?(rows = 2) ?icon_of () =
  W.list_view ~rows ?icon_of ~equal:( = ) ~items ~value:(V.from_model fst)
    ~on_change:(fun item -> Select item)
    ~on_rename:(fun item title -> Rename (item, title))
    ()

let update (selected, events) event =
  let selected =
    match event with
    | Select item -> item
    | Jump -> Fx
    | _ -> selected
  in
  App.Continue (selected, event :: events)

let test_navigation () =
  with_view (Fx, []) update
    (W.column [ list () ])
    (fun t ->
      (* The initial last row is in view, with Bass above it. *)
      click t 32;
      assert (Offscreen.model t = (Fx, []));
      click t 12;
      Offscreen.keys t [ Down; Home; Down ];
      Offscreen.scroll t ~x:12 ~y:12 (Notches 1);
      click t 32;
      Offscreen.keys t [ End; Up ];
      let selected, events = Offscreen.model t in
      assert (selected = Bass);
      assert (
        List.rev events
        = List.map
            (fun item -> Select item)
            [ Bass; Fx; Kick; Snare; Hihat; Fx; Bass ]))

let test_model_updates () =
  let view =
    W.column ~spacing:0 [ W.button ~text:"Jump" ~on_click:Jump (); list () ]
  in
  with_view (Kick, []) update view (fun t ->
      click t 10;
      (* A model selection scrolls into view, without another selection event. *)
      assert (Offscreen.model t = (Fx, [ Jump ]));
      click t 52;
      assert (Offscreen.model t = (Fx, [ Jump ]));
      click t 32;
      assert (Offscreen.model t = (Bass, [ Select Bass; Jump ])));
  let reject (selected, events) e = App.Continue (selected, e :: events) in
  with_view (Kick, []) reject
    (W.column [ list () ])
    (fun t ->
      click t 12;
      Offscreen.keys t [ End ];
      (* A different x avoids BUI interpreting the second click as rename. *)
      Offscreen.click t ~x:30 ~y:12;
      Offscreen.keys t [ End ];
      assert (Offscreen.model t = (Kick, [ Select Fx; Select Fx ])))

let test_rename_snapshots () =
  let plain =
    with_view (Kick, []) update (W.column [ list () ]) Offscreen.rgb
  in
  let snare_icon = Option.get (Icon.of_name "FILE_FOLDER") in
  let icon_of = function
    | Snare -> Some snare_icon
    | _ -> None
  in
  let band y pixels = Bytes.sub pixels (y * 180 * 3) (16 * 180 * 3) in
  with_view (Kick, []) update
    (W.column [ list ~icon_of () ])
    (fun t ->
      (* Both rows say "Sample", but the icon belongs only to Snare. *)
      let decorated = Offscreen.rgb t in
      assert (Bytes.equal (band 4 plain) (band 4 decorated));
      assert (not (Bytes.equal (band 24 plain) (band 24 decorated)));
      click t 32;
      Offscreen.keys t [ F2; Text "Draft"; Enter; F2; Text "Final"; Enter ];
      Offscreen.keys t [ F2; Text "Discarded"; Escape ];
      assert (
        Offscreen.model t
        = ( Snare,
            [ Rename (Snare, "Final"); Rename (Snare, "Draft"); Select Snare ]
          ));
      Offscreen.keys t [ Down ];
      assert (fst (Offscreen.model t) = Hihat))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_validation () =
  let create ?rows items selected =
    W.list_view ?rows ~equal:( = ) ~items ~value:(V.const selected)
      ~on_change:(fun i -> Select i)
      ()
  in
  expect_invalid (fun () -> create [] Kick);
  expect_invalid (fun () -> create [ (Kick, "A"); (Kick, "B") ] Kick);
  expect_invalid (fun () -> create ~rows:0 items Kick);
  expect_invalid (fun () ->
      with_view () (fun () _ -> App.Continue ()) (create items Missing) ignore)

module Keyed = struct
  type row = string * int

  type message =
    | Choose of row option
    | Rename of row * string
    | Replace of (row * string) list
    | Set of row option

  type model = {
    rows : (row * string) list;
    selected : row option;
    events : message list;
  }

  let a = ("a", 0)

  and b = ("b", 0)

  and c = ("c", 0)

  let rows = [ (a, "Alpha"); (b, "Beta"); (c, "Gamma") ]

  let initial selected = { rows; selected; events = [] }

  let update ?(accept_rename = true) model message =
    let next =
      match message with
      | Choose selected | Set selected -> { model with selected }
      | Rename (item, text) when accept_rename ->
          let rows =
            List.map
              (fun (row, old) ->
                (row, if fst row = fst item then text else old))
              model.rows
          in
          { model with rows }
      | Rename _ -> model
      | Replace rows ->
          let selected =
            Option.bind model.selected (fun item ->
                List.find_map
                  (fun (row, _) ->
                    if fst row = fst item then Some row else None)
                  rows)
          in
          { model with rows; selected }
    in
    App.Continue { next with events = message :: model.events }

  let view ?(rows = 4) ?icon_of ?(selected = V.from_model (fun m -> m.selected))
      () =
    W.column
      [
        W.keyed_list_view ~rows ?icon_of ~key:fst
          ~items:(fun m -> m.rows)
          ~selected
          ~on_change:(fun item -> Choose item)
          ~on_rename:(fun item text -> Rename (item, text))
          ();
      ]

  let post t message = assert (App.Inbox.post (Offscreen.inbox t) message)

  let apply t message =
    post t message;
    Offscreen.flush t

  let seen t = (Offscreen.model t).events

  let undo = Offscreen.Chord (Shortcut.make ~ctrl:true (Letter 'z'))

  let test_batch_and_reorder () =
    let a2 = ("a", 1) and b2 = ("b", 1) and d = ("d", 0) in
    let after = [ (b2, "New beta"); (d, "Delta"); (a2, "New alpha") ] in
    with_view (initial (Some a)) (update ~accept_rename:true) (view ())
      (fun t ->
        click t 12;
        post t (Replace after);
        Offscreen.keys t [ Down; F2; Text "Edit beta"; Enter; Up ];
        assert (
          seen t
          = [
              Replace after;
              Choose (Some a);
              Rename (b, "Edit beta");
              Choose (Some b);
            ]);
        click t 52;
        Offscreen.keys t [ F2; End; Text "!"; Enter ];
        assert (List.hd (seen t) = Rename (a2, "New alpha!"));
        assert ((Offscreen.model t).selected = Some a2))

  let test_model_labels () =
    with_view (initial (Some a)) (update ~accept_rename:false) (view ())
      (fun t ->
        click t 12;
        Offscreen.keys t [ F2; Text "Draft" ];
        let other_label = [ (a, "Alpha"); (b, "Changed beta"); (c, "Gamma") ] in
        apply t (Replace other_label);
        Offscreen.keys t [ End; Text "!"; Enter ];
        assert (List.hd (seen t) = Rename (a, "Draft!"));
        Offscreen.keys t [ F2; End; Text "?"; Enter ];
        assert (List.hd (seen t) = Rename (a, "Alpha?"));
        Offscreen.keys t [ F2; Text "Discard" ];
        let this_label =
          [ (a, "Changed alpha"); (b, "Changed beta"); (c, "Gamma") ]
        in
        apply t (Replace this_label);
        Offscreen.keys t [ Text "Ignored"; Enter ];
        assert (List.hd (seen t) = Replace this_label);
        Offscreen.keys t [ F2; End; Text "."; Enter ];
        assert (List.hd (seen t) = Rename (a, "Changed alpha.")))

  let test_native_selection_lifetime () =
    let initial = initial (Some a) in
    let keep = update ~accept_rename:true in
    with_view initial keep
      (view ~selected:(V.const (Some a)) ())
      (fun t ->
        click t 12;
        Offscreen.keys t [ Down; F2; Text "Discard" ];
        assert (seen t = [ Choose (Some b) ]);
        let reversed = [ (c, "Gamma"); (a, "Alpha"); (b, "Beta") ] in
        apply t (Replace reversed);
        Offscreen.keys t [ Enter; undo ];
        assert (seen t = [ Replace reversed; Choose (Some b) ]);
        click t 52;
        assert (List.hd (seen t) = Replace reversed);
        apply t (Replace []);
        Offscreen.keys t [ Down; F2; Enter; undo ];
        assert (List.hd (seen t) = Replace []);
        let returned = [ (b, "Fresh beta") ] in
        apply t (Replace returned);
        Offscreen.click t ~x:45 ~y:12;
        Offscreen.keys t [ F2; End; Text "!"; Enter; undo ];
        assert (
          List.filter
            (function
              | Choose _ | Rename _ -> true
              | _ -> false)
            (seen t)
          = [
              Choose None;
              Rename (b, "Fresh beta!");
              Choose (Some b);
              Choose (Some b);
            ]))

  let test_jump () =
    with_view (initial (Some a)) (update ~accept_rename:true) (view ~rows:2 ())
      (fun t ->
        apply t (Set (Some c));
        click t 32;
        assert (seen t = [ Set (Some c) ]);
        Offscreen.keys t [ Up ];
        assert (seen t = [ Choose (Some b); Set (Some c) ]))

  let test_projected_icons () =
    let icon = Option.get (Icon.of_name "FILE_FOLDER") in
    let icon_of (_, version) = if version = 0 then None else Some icon in
    with_view (initial (Some a)) (update ~accept_rename:true) (view ~icon_of ())
      (fun t ->
        let before = Offscreen.rgb t in
        let after = [ (a, "Alpha"); (("b", 1), "Beta"); (c, "Gamma") ] in
        apply t (Replace after);
        let band rgb = Bytes.sub rgb (180 * 3 * 24) (180 * 3 * 16) in
        assert (not (Bytes.equal (band before) (band (Offscreen.rgb t))));
        apply t (Replace rows);
        assert (Bytes.equal before (Offscreen.rgb t)))

  let test_validation () =
    let update = update ~accept_rename:true in
    let invalid_mount model =
      expect_invalid (fun () -> with_view model update (view ()) ignore)
    in
    expect_invalid (fun () -> view ~rows:0 ());
    invalid_mount
      { (initial None) with rows = [ (a, "Alpha"); (("a", 1), "Duplicate") ] };
    invalid_mount { (initial None) with rows = [ (a, "Line\nbreak") ] };
    invalid_mount (initial (Some ("missing", 0)));
    with_view (initial (Some a)) update (view ()) (fun t ->
        let inbox = Offscreen.inbox t in
        assert (App.Inbox.post inbox (Set (Some ("missing", 0))));
        expect_invalid (fun () -> Offscreen.flush t);
        assert (not (App.Inbox.post inbox (Set None))));
    with_view
      { (initial None) with rows = [] }
      update (view ())
      (fun t ->
        click t 12;
        Offscreen.keys t [ Down; F2; Enter ];
        assert (seen t = []))
end

let () =
  test_navigation ();
  test_model_updates ();
  test_rename_snapshots ();
  test_validation ();
  Keyed.test_batch_and_reorder ();
  Keyed.test_model_labels ();
  Keyed.test_native_selection_lifetime ();
  Keyed.test_jump ();
  Keyed.test_projected_icons ();
  Keyed.test_validation ();
  print_endline "BUI list view tests passed"

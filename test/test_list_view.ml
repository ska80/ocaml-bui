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

let () =
  test_navigation ();
  test_model_updates ();
  test_rename_snapshots ();
  test_validation ();
  print_endline "BUI list view tests passed"

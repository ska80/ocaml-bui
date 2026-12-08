open Bui
module W = Widget
module V = Value

type choice = First | Second | Missing

let choices = [ (First, "First"); (Second, "Second") ]

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:80 ~init ~update view use

let record seen choice = App.Continue (choice :: seen)

let group ?enabled ?orientation value on_change =
  W.radio_group ?enabled ?orientation ~equal:( = ) ~choices ~value ~on_change ()

let test_native_selection () =
  with_view [] record
    (group (V.const First) Fun.id)
    (fun t ->
      Offscreen.click t ~x:12 ~y:10;
      assert (Offscreen.model t = []);
      Offscreen.click t ~x:12 ~y:30;
      assert (Offscreen.model t = [ Second ]);
      let undo = Shortcut.make ~ctrl:true (Shortcut.Letter 'z') in
      Offscreen.keys t [ Chord undo ];
      (* Undo cannot leave a radio group with no selection. *)
      Offscreen.click t ~x:32 ~y:30;
      assert (Offscreen.model t = [ Second ]);
      Offscreen.click t ~x:12 ~y:10;
      assert (Offscreen.model t = [ First; Second ]))

let test_rejected_selection () =
  let reject (selected, seen) choice =
    App.Continue (selected, choice :: seen)
  in
  with_view (First, []) reject
    (group (V.from_model fst) Fun.id)
    (fun t ->
      Offscreen.click t ~x:12 ~y:30;
      Offscreen.click t ~x:32 ~y:30;
      assert (Offscreen.model t = (First, [ Second; Second ])))

let test_model_control () =
  let view =
    group ~orientation:W.Horizontal
      ~enabled:(V.from_model (fun (_, enabled, _) -> enabled))
      (V.from_model (fun (selected, _, _) -> selected))
      (fun choice -> `Pick choice)
  in
  let update (selected, enabled, seen) = function
    | `Pick choice -> App.Continue (choice, enabled, choice :: seen)
    | `Select choice -> App.Continue (choice, enabled, seen)
    | `Enable enabled -> App.Continue (selected, enabled, seen)
  in
  with_view (First, true, []) update view (fun t ->
      let inbox = Offscreen.inbox t in
      let post message =
        assert (App.Inbox.post inbox message);
        Offscreen.flush t
      in
      post (`Select Second);
      Offscreen.click t ~x:120 ~y:10;
      assert (Offscreen.model t = (Second, true, []));
      Offscreen.click t ~x:12 ~y:10;
      assert (Offscreen.model t = (First, true, [ First ]));
      post (`Enable false);
      Offscreen.click t ~x:120 ~y:10;
      assert (Offscreen.model t = (First, false, [ First ])))

let test_independent_groups () =
  let choices = group (V.const First) Fun.id in
  with_view [] record
    (W.row ~spacing:0 [ choices; choices ])
    (fun t ->
      Offscreen.click t ~x:12 ~y:30;
      Offscreen.click t ~x:110 ~y:30;
      assert (Offscreen.model t = [ Second; Second ]))

let test_invalid_selection () =
  match with_view [] record (group (V.const Missing) Fun.id) ignore with
  | exception Invalid_argument _ -> ()
  | () -> failwith "Expected the radio group to reject a missing choice"

let () =
  test_native_selection ();
  test_rejected_selection ();
  test_model_control ();
  test_independent_groups ();
  test_invalid_selection ();
  print_endline "BUI radio group tests passed"

open Bui
module W = Widget
module V = Value

type page = First | Second | Missing

type message =
  | Selected of page
  | Edited of string
  | Submitted of string
  | Checked of bool
  | Clicked

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:100 ~init ~update view use

let body t = Offscreen.click t ~x:12 ~y:35

let tab t x = Offscreen.click t ~x ~y:10

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let page_name = function
  | First -> "First"
  | Second -> "Second"
  | Missing -> "Missing"

let show_message = function
  | Selected page -> "Selected " ^ page_name page
  | Edited text -> Printf.sprintf "Edited %S" text
  | Submitted text -> Printf.sprintf "Submitted %S" text
  | Checked value -> Printf.sprintf "Checked %b" value
  | Clicked -> "Clicked"

let expect_events expected actual =
  if actual <> expected then
    failwith
      ("Expected: "
      ^ String.concat ", " (List.map show_message expected)
      ^ "\nObserved: "
      ^ String.concat ", " (List.map show_message actual))

let field () =
  W.text_input ~value:(V.const "")
    ~on_change:(fun text -> Edited text)
    ~on_submit:(fun text -> Submitted text)
    ()

let test_retained_pages () =
  let checkbox =
    W.checkbox ~label:"Enabled" ~value:(V.const false)
      ~on_change:(fun checked -> Checked checked)
      ()
  in
  let view =
    W.tabs ~equal:( = )
      ~pages:[ (First, "A", field ()); (Second, "B", checkbox) ]
      ~selected:(V.const Second)
      ~on_change:(fun p -> Selected p)
      ()
  in
  with_view []
    (fun events msg -> App.Continue (msg :: events))
    view
    (fun t ->
      body t;
      tab t 10;
      body t;
      Offscreen.keys t [ Text "a" ];
      (* Ctrl-wheel changes tabs without first clicking away from the editor. *)
      Offscreen.scroll ~ctrl:true t ~x:12 ~y:10 (Notches 1);
      (* There is no editor focus now. Enter acts on the visible checkbox
         at the last pointer position, not on the old editor. *)
      Offscreen.keys t [ Text "ignored"; Enter ];
      tab t 10;
      tab t 10;
      body t;
      Offscreen.keys t [ End; Text "b" ];
      expect_events
        [
          Checked true;
          Selected First;
          Edited "a";
          Selected Second;
          Checked false;
          Selected First;
          Edited "ab";
        ]
        (List.rev (Offscreen.model t)))

let test_model_selection_clears_focus () =
  let view =
    W.tabs ~equal:( = )
      ~pages:
        [
          (First, "A", field ());
          (Second, "B", W.button ~text:"Other page" ~on_click:Clicked ());
        ]
      ~selected:(V.from_model fst)
      ~on_change:(fun p -> Selected p)
      ()
  in
  let update (page, events) msg =
    let page =
      match msg with
      | Edited "switch" -> Second
      | Selected p -> p
      | _ -> page
    in
    App.Continue (page, msg :: events)
  in
  with_view (First, []) update view (fun t ->
      body t;
      Offscreen.keys t [ Text "switch" ];
      assert (Offscreen.model t = (Second, [ Edited "switch" ]));
      Offscreen.keys t [ Text "ignored" ];
      body t;
      tab t 10;
      body t;
      Offscreen.keys t [ End; Text "!" ];
      assert (
        Offscreen.model t
        = (First, [ Edited "switch!"; Selected First; Clicked; Edited "switch" ])))

let icon name = Option.get (Icon.of_name name)

let test_side_tabs () =
  let checkbox =
    W.checkbox ~label:"Enabled" ~value:(V.const false)
      ~on_change:(fun checked -> Checked checked)
      ()
  in
  let view =
    W.side_tabs ~equal:( = )
      ~pages:
        [
          (First, "A", icon "USER", field ());
          (Second, "B", icon "WINDOW", checkbox);
        ]
      ~selected:(V.const Second)
      ~on_change:(fun page -> Selected page)
      ()
  in
  with_view []
    (fun events msg -> App.Continue (msg :: events))
    view
    (fun t ->
      let body () = Offscreen.click t ~x:45 ~y:12 in
      let first_tab () = Offscreen.click t ~x:12 ~y:22 in
      body ();
      first_tab ();
      body ();
      Offscreen.keys t [ Text "a" ];
      (* A plain wheel step over the side strip changes pages. *)
      Offscreen.scroll t ~x:12 ~y:22 (Notches 1);
      Offscreen.move_pointer t ~x:45 ~y:12;
      Offscreen.keys t [ Text "ignored"; Enter ];
      first_tab ();
      body ();
      Offscreen.keys t [ End; Text "b" ];
      expect_events
        [
          Checked true;
          Selected First;
          Edited "a";
          Selected Second;
          Checked false;
          Selected First;
          Edited "ab";
        ]
        (List.rev (Offscreen.model t)))

let test_side_icons () =
  let snapshot name =
    let view =
      W.side_tabs ~equal:( = )
        ~pages:[ (First, "A", icon name, W.label (V.const "Page")) ]
        ~selected:(V.const First) ~on_change:Fun.id ()
    in
    with_view () (fun () _ -> App.Continue ()) view Offscreen.rgb
  in
  assert (not (Bytes.equal (snapshot "ADD") (snapshot "REMOVE")))

let test_invalid_pages () =
  let tabs pages selected =
    W.tabs ~equal:( = ) ~pages ~selected:(V.const selected)
      ~on_change:(fun p -> Selected p)
      ()
  in
  expect_invalid (fun () -> tabs [] First);
  expect_invalid (fun () ->
      tabs [ (First, "A", field ()); (First, "B", field ()) ] First);
  expect_invalid (fun () ->
      tabs [ (First, "A", field ()); (Second, "A", field ()) ] First);
  expect_invalid (fun () -> tabs [ (First, "", field ()) ] First);
  let hidden = W.visible (V.const false) (field ()) in
  expect_invalid (fun () -> tabs [ (First, "A", hidden) ] First);
  let keep () _ = App.Continue () in
  with_view () keep
    (tabs [ (First, "A", W.column [ hidden ]) ] First)
    (fun t -> assert (Offscreen.render t > 0));
  expect_invalid (fun () ->
      with_view () keep (tabs [ (First, "A", field ()) ] Missing) ignore);
  with_view () keep
    (tabs [ (First, "A", field ()) ] First)
    (fun t -> assert (Offscreen.render t > 0))

let () =
  test_retained_pages ();
  test_model_selection_clears_focus ();
  test_side_tabs ();
  test_side_icons ();
  test_invalid_pages ();
  print_endline "BUI tab tests passed"

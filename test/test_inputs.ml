open Bui

let with_view init update view f =
  Offscreen.with_view ~width:220 ~height:120 ~init ~update view f

let click t = Offscreen.click t ~x:10 ~y:10

let keep model _ = App.Continue model

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let edit_text value =
  Widget.text_input ~placeholder:"Name" ~value
    ~on_change:(fun text -> `Edit text)
    ~on_submit:(fun text -> `Submit text)
    ()

let test_text_messages () =
  let view = edit_text (Value.const "") in
  with_view []
    (fun messages msg -> App.Continue (msg :: messages))
    view
    (fun t ->
      click t;
      Offscreen.keys t [ Enter ];
      assert (Offscreen.model t = [ `Submit "" ]);
      click t;
      expect_invalid (fun () ->
          Offscreen.keys t [ Text "Ignored"; Text "\xff" ]);
      Offscreen.keys t [ Text "é"; Text "🙂"; Backspace; Enter ];
      assert (
        List.rev (Offscreen.model t)
        = [ `Submit ""; `Edit "é"; `Edit "é🙂"; `Edit "é"; `Submit "é" ]);
      click t;
      Offscreen.keys t [ End; Text "!"; Escape ];
      assert (List.hd (Offscreen.model t) = `Edit "é!"))

let test_text_replacement () =
  let view =
    Widget.text_input ~value:(Value.from_model Fun.id) ~on_change:Fun.id ()
  in
  let edits = ref [] in
  let update _ text =
    edits := text :: !edits;
    App.Continue (if String.equal text "xy" then "a🙂" else text)
  in
  with_view "x" update view (fun t ->
      click t;
      Offscreen.keys t [ End; Text "y" ];
      assert (Offscreen.model t = "a🙂");
      Offscreen.keys t [ Text "z" ];
      assert (Offscreen.model t = "a🙂z");
      assert (List.rev !edits = [ "xy"; "a🙂z" ]))

let test_text_queue () =
  let count = 40 in
  let chunk = String.make 9 'x' in
  let edits =
    List.init count (fun i -> `Edit (String.make (9 * (i + 1)) 'x'))
  in
  let keys = List.init count (fun _ -> Offscreen.Text chunk) @ [ Enter ] in
  let view () = edit_text (Value.const "") in
  let update messages message =
    Gc.minor ();
    App.Continue (message :: messages)
  in
  with_view [] update (view ()) (fun t ->
      click t;
      Offscreen.keys t keys;
      let final_text = String.make (9 * count) 'x' in
      assert (List.rev (Offscreen.model t) = edits @ [ `Submit final_text ]);
      click t;
      Offscreen.keys t [ End; Backspace; Enter ];
      let shorter = String.make ((9 * count) - 1) 'x' in
      match Offscreen.model t with
      | `Submit final :: `Edit last :: _ ->
          assert (final = shorter && last = shorter)
      | _ -> failwith "Expected a shorter edit and a submit");
  with_view ()
    (fun () _ -> App.Quit)
    (view ())
    (fun t ->
      click t;
      Offscreen.keys t keys;
      expect_invalid (fun () -> Offscreen.keys t [ Enter ]))

let test_text_area () =
  let edits = ref [] in
  let update _ text =
    edits := text :: !edits;
    App.Continue (if String.equal text "xy" then "heading\n🙂" else text)
  in
  let view =
    Widget.text_area ~rows:3 ~value:(Value.from_model Fun.id) ~on_change:Fun.id
      ()
  in
  with_view "x" update view (fun t ->
      click t;
      Offscreen.keys t [ End; Text "y" ];
      assert (Offscreen.model t = "heading\n🙂");
      Offscreen.keys t [ Text "z"; Enter; Tab; Text "é"; Backspace ];
      assert (Offscreen.model t = "heading\n🙂z\n    ");
      assert (
        List.rev !edits
        = [
            "xy";
            "heading\n🙂z";
            "heading\n🙂z\n";
            "heading\n🙂z\n    ";
            "heading\n🙂z\n    é";
            "heading\n🙂z\n    ";
          ]))

let test_dropdown () =
  let first = (1, fun () -> "PNG") and second = (2, fun () -> "WebP") in
  let equal (i, _) (j, _) = i = j in
  let view =
    Widget.dropdown ~label:"Format" ~equal
      ~choices:[ (first, "PNG"); (second, "WebP") ]
      ~value:(Value.from_model Fun.id) ~on_change:Fun.id ()
  in
  let picked = ref [] in
  let reject current (i, name) =
    picked := (i, name ()) :: !picked;
    App.Continue current
  in
  (* Use a value that compares equal to a choice but has a different function. *)
  let initial = (1, fun () -> "initial") in
  with_view initial reject view (fun t ->
      click t;
      Offscreen.keys t [ Down; Enter ];
      click t;
      Offscreen.keys t [ Down; Enter ];
      assert (!picked = [ (2, "WebP"); (2, "WebP") ]));
  with_view initial
    (fun _ selected -> App.Continue selected)
    view
    (fun t ->
      click t;
      Offscreen.keys t [ Down; Enter ];
      assert (fst (Offscreen.model t) = 2);
      click t;
      Offscreen.keys t [ Up; Enter ];
      assert (fst (Offscreen.model t) = 1))

let test_search_filter () =
  let entries = [ ("a", "Amber"); ("b", "Birch"); ("c", "Blue") ] in
  let keys (query, _) =
    let prefix = String.lowercase_ascii query in
    List.filter_map
      (fun (key, title) ->
        if String.starts_with ~prefix (String.lowercase_ascii title) then
          Some key
        else None)
      entries
  in
  let item key =
    Widget.button ~text:(List.assoc key entries) ~on_click:(`Pick key) ()
  in
  let view =
    Widget.column ~padding:0 ~spacing:0
      [
        Widget.search_input ~value:(Value.from_model fst)
          ~on_change:(fun text -> `Query text)
          ~on_submit:(fun text -> `Submit text)
          ();
        Widget.keyed_column ~padding:0 ~spacing:0 ~keys ~item ();
      ]
  in
  let update (query, events) event =
    let query =
      match event with
      | `Query text -> text
      | `Clear -> ""
      | _ -> query
    in
    App.Continue (query, event :: events)
  in
  with_view ("", []) update view (fun t ->
      click t;
      Offscreen.keys t [ Text "B" ];
      (* This edit removes more rows without taking focus from the search. *)
      Offscreen.keys t [ Text "l"; Enter ];
      Offscreen.click t ~x:12 ~y:30;
      assert (
        Offscreen.model t
        = ("Bl", [ `Pick "c"; `Submit "Bl"; `Query "Bl"; `Query "B" ]));
      assert (App.Inbox.post (Offscreen.inbox t) `Clear);
      Offscreen.flush t;
      Offscreen.click t ~x:12 ~y:30;
      assert (
        Offscreen.model t
        = ( "",
            [
              `Pick "a";
              `Clear;
              `Pick "c";
              `Submit "Bl";
              `Query "Bl";
              `Query "B";
            ] )))

let test_invalid_inputs () =
  let dropdown choices value =
    Widget.dropdown ~label:"Format" ~equal:Int.equal ~choices ~value
      ~on_change:Fun.id ()
  in
  expect_invalid (fun () -> dropdown [] (Value.const 1));
  expect_invalid (fun () ->
      dropdown [ (1, "PNG"); (1, "WebP") ] (Value.const 1));
  expect_invalid (fun () -> dropdown [ (1, "PNG"); (2, "PNG") ] (Value.const 1));
  expect_invalid (fun () -> dropdown [ (1, "-") ] (Value.const 1));
  expect_invalid (fun () ->
      with_view () keep (dropdown [ (1, "PNG") ] (Value.const 2)) ignore);
  expect_invalid (fun () ->
      with_view () keep (edit_text (Value.const "two\nlines")) ignore);
  expect_invalid (fun () ->
      Widget.search_input ~placeholder:"two\nlines" ~value:(Value.const "")
        ~on_change:Fun.id ());
  let area ?rows text =
    Widget.text_area ?rows ~value:(Value.const text) ~on_change:Fun.id ()
  in
  expect_invalid (fun () -> area ~rows:0 "");
  expect_invalid (fun () -> area ~rows:4097 "");
  expect_invalid (fun () -> with_view () keep (area "line\n\000") ignore);
  with_view () keep (area "one\ntwo") (fun t -> assert (Offscreen.render t > 0))

let test_headless_clipboard () =
  assert (Clipboard.get_text () = Error Clipboard.Unavailable);
  let view = Widget.label (Value.const "No native clipboard") in
  with_view () keep view (fun _ ->
      assert (Clipboard.get_text () = Error Clipboard.Unavailable);
      assert (Clipboard.set_text "Text" = Error Clipboard.Unavailable));
  Domain.join
    (Domain.spawn (fun () ->
         expect_invalid Clipboard.get_text;
         expect_invalid (fun () -> Clipboard.set_text "Text")))

let () =
  test_headless_clipboard ();
  test_text_messages ();
  test_text_replacement ();
  test_text_queue ();
  test_text_area ();
  test_dropdown ();
  test_search_filter ();
  test_invalid_inputs ();
  print_endline "BUI text, search, and dropdown tests passed"

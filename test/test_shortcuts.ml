open Bui
module S = Shortcut
module W = Widget
module V = Value

let with_view ?shortcuts init update view use =
  Offscreen.with_view ?shortcuts ~width:180 ~height:130 ~init ~update view use

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_dispatch () =
  let reset = S.make ~ctrl:true (S.Letter 'R') in
  let shifted = S.make ~ctrl:true ~shift:true (S.Letter 'r') in
  let help = S.make (S.Function 1) in
  let slot = S.make ~alt:true (S.Digit 2) in
  let bindings =
    [ (reset, `Reset); (shifted, `Alternate); (help, `Help); (slot, `Slot) ]
  in
  with_view ~shortcuts:bindings []
    (fun events msg -> App.Continue (msg :: events))
    (W.column [])
    (fun t ->
      Offscreen.keys t
        [
          Text "r";
          Chord reset;
          Chord (S.make (S.Letter 'r'));
          Chord shifted;
          Chord slot;
          Chord help;
          Chord reset;
        ];
      assert (
        List.rev (Offscreen.model t)
        = [ `Reset; `Alternate; `Slot; `Help; `Reset ]))

let test_priority () =
  let reset = S.make ~ctrl:true (S.Letter 'r') in
  let copy = S.make ~ctrl:true (S.Letter 'c') in
  let escape = S.make S.Escape in
  let shortcuts = [ (reset, `Reset); (copy, `Copy); (escape, `Escape) ] in
  let view =
    W.column ~spacing:0
      [
        W.text_input ~value:(V.const "") ~on_change:(fun text -> `Edit text) ();
        W.dropdown ~label:"Format" ~equal:Int.equal
          ~choices:[ (1, "PNG"); (2, "WebP") ]
          ~value:(V.const 1)
          ~on_change:(fun i -> `Choose i)
          ();
      ]
  in
  with_view ~shortcuts []
    (fun events msg -> App.Continue (msg :: events))
    view
    (fun t ->
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.keys t [ Chord reset; Text "x"; Chord escape ];
      assert (Offscreen.model t = [ `Edit "x" ]);
      Offscreen.keys t [ Chord reset ];
      assert (Offscreen.model t = [ `Reset; `Edit "x" ]);
      Offscreen.click t ~x:12 ~y:30;
      Offscreen.keys t [ Chord reset; Chord escape ];
      assert (Offscreen.model t = [ `Reset; `Edit "x" ]);
      Offscreen.keys t [ Chord escape; Chord copy ];
      (* Escape is now available. The hovered dropdown itself handles Ctrl+C. *)
      assert (Offscreen.model t = [ `Escape; `Reset; `Edit "x" ]);
      Offscreen.click t ~x:12 ~y:100;
      Offscreen.keys t [ Chord copy ];
      assert (Offscreen.model t = [ `Copy; `Escape; `Reset; `Edit "x" ]))

let navigation_keys =
  [
    (S.Enter, "Enter");
    (S.Tab, "Tab");
    (S.Backspace, "Backspace");
    (S.Delete, "Delete");
    (S.Insert, "Insert");
    (S.Space, "Space");
    (S.Left, "Left");
    (S.Right, "Right");
    (S.Up, "Up");
    (S.Down, "Down");
    (S.Home, "Home");
    (S.End, "End");
    (S.Page_up, "Page Up");
    (S.Page_down, "Page Down");
  ]

let test_navigation_keys () =
  for modifiers = 0 to 7 do
    let ctrl = modifiers land 1 <> 0
    and shift = modifiers land 2 <> 0
    and alt = modifiers land 4 <> 0 in
    let prefix =
      (if ctrl then "Ctrl+" else "")
      ^ (if shift then "Shift+" else "")
      ^ if alt then "Alt+" else ""
    in
    let shortcuts =
      List.mapi
        (fun index (key, label) ->
          let chord = S.make ~ctrl ~shift ~alt key in
          assert (S.label chord = prefix ^ label);
          (chord, index))
        navigation_keys
    in
    with_view ~shortcuts []
      (fun events index -> App.Continue (index :: events))
      (W.column [])
      (fun t ->
        Offscreen.keys t
          (List.map (fun (chord, _) -> Offscreen.Chord chord) shortcuts);
        assert (
          List.rev (Offscreen.model t)
          = List.init (List.length navigation_keys) Fun.id))
  done;
  (* Unmodified offscreen keys use an independent native key mapping. *)
  let pairs =
    [
      (S.Enter, Offscreen.Enter);
      (S.Tab, Offscreen.Tab);
      (S.Backspace, Offscreen.Backspace);
      (S.Delete, Offscreen.Delete);
      (S.Left, Offscreen.Left);
      (S.Right, Offscreen.Right);
      (S.Up, Offscreen.Up);
      (S.Down, Offscreen.Down);
      (S.Home, Offscreen.Home);
      (S.End, Offscreen.End);
    ]
  in
  let shortcuts = List.mapi (fun i (key, _) -> (S.make key, i)) pairs in
  with_view ~shortcuts []
    (fun events index -> App.Continue (index :: events))
    (W.column [])
    (fun t ->
      Offscreen.keys t (List.map snd pairs);
      assert (
        List.rev (Offscreen.model t) = List.init (List.length pairs) Fun.id))

let test_navigation_editor_priority () =
  let enter = S.make S.Enter and left = S.make S.Left in
  let shortcuts = [ (enter, `Shortcut_enter); (left, `Shortcut_left) ] in
  let editor =
    W.text_input ~value:(V.const "ab")
      ~on_change:(fun text -> `Edit text)
      ~on_submit:(fun text -> `Submit text)
      ()
  in
  with_view ~shortcuts []
    (fun events msg -> App.Continue (msg :: events))
    (W.column [ editor ])
    (fun t ->
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.keys t [ End; Chord left; Text "x"; Chord enter ];
      assert (List.rev (Offscreen.model t) = [ `Edit "axb"; `Submit "axb" ]);
      Offscreen.move_pointer t ~x:12 ~y:100;
      Offscreen.keys t [ Chord enter; Chord left ];
      assert (
        List.rev (Offscreen.model t)
        = [ `Edit "axb"; `Submit "axb"; `Shortcut_enter; `Shortcut_left ]))

let test_validation_and_capacity () =
  expect_invalid (fun () -> S.make (S.Letter '7'));
  expect_invalid (fun () -> S.make (S.Digit 10));
  expect_invalid (fun () -> S.make ~shift:true (S.Digit 1));
  expect_invalid (fun () -> S.make (S.Function 13));
  let reset = S.make ~ctrl:true (S.Letter 'r') in
  let keep model _ = App.Continue model in
  let blank () = W.column [] in
  expect_invalid (fun () ->
      with_view
        ~shortcuts:[ (reset, ()); (S.make ~ctrl:true (S.Letter 'R'), ()) ]
        () keep (blank ()) ignore);
  let letters ctrl =
    List.init 26 (fun i ->
        S.make ~ctrl (S.Letter (Char.chr (Char.code 'a' + i))))
  in
  let functions = List.init 12 (fun i -> S.make (S.Function (i + 1))) in
  let bindings =
    List.mapi
      (fun index key -> (key, index))
      (letters false @ letters true @ functions)
  in
  expect_invalid (fun () ->
      with_view
        ~shortcuts:((S.make S.Escape, -1) :: bindings)
        0 keep (blank ()) ignore);
  with_view ~shortcuts:bindings 0
    (fun _ msg -> App.Continue msg)
    (blank ())
    (fun t ->
      Offscreen.keys t [ Chord (S.make (S.Function 12)) ];
      assert (Offscreen.model t = 63))

let test_named_symbols () =
  List.iter
    (fun name -> expect_invalid (fun () -> S.make (S.Named name)))
    [ ""; "two words"; "a+b"; "bad\000name"; "é"; String.make 32 'a' ];
  assert (S.equal (S.make (S.Letter 'A')) (S.make (S.Named "a")));
  assert (S.equal (S.make (S.Function 1)) (S.make (S.Named "f1")));
  assert (
    S.equal (S.make ~shift:true S.Tab) (S.make ~shift:true (S.Named "Tab")));
  assert (S.label (S.make ~ctrl:true (S.Named "return")) = "Ctrl+Enter");
  let chords =
    [
      S.make (S.Named "F13");
      S.make ~shift:true (S.Named "exclam");
      S.make ~ctrl:true (S.Named "+");
      S.make ~alt:true (S.Named "KP_Enter");
    ]
  in
  let shortcuts = List.mapi (fun i key -> (key, i)) chords in
  with_view ~shortcuts []
    (fun seen i -> App.Continue (i :: seen))
    (W.column [])
    (fun t ->
      Offscreen.keys t (List.map (fun key -> Offscreen.Chord key) chords);
      assert (List.rev (Offscreen.model t) = [ 0; 1; 2; 3 ]));
  expect_invalid (fun () ->
      with_view
        ~shortcuts:[ (S.make (S.Function 1), ()); (S.make (S.Named "f1"), ()) ]
        ()
        (fun () () -> App.Continue ())
        (W.column []) ignore)

let test_session_scope () =
  let escape = S.make S.Escape in
  with_view
    ~shortcuts:[ (escape, ()) ]
    ()
    (fun () () -> App.Quit)
    (W.column [])
    (fun t ->
      Offscreen.keys t [ Chord escape ];
      expect_invalid (fun () -> Offscreen.keys t [ Chord escape ]));
  with_view 0
    (fun model () -> App.Continue (model + 1))
    (W.column [])
    (fun t ->
      Offscreen.keys t [ Chord escape ];
      assert (Offscreen.model t = 0))

let () =
  test_dispatch ();
  test_priority ();
  test_navigation_keys ();
  test_navigation_editor_priority ();
  test_validation_and_capacity ();
  test_named_symbols ();
  test_session_scope ();
  print_endline "BUI shortcut tests passed"

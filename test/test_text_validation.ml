open Bui
module W = Widget
module V = Value

let invalid_texts =
  [
    "\255";
    "\128";
    "\192\175";
    "\237\160\128";
    "\244\144\128\128";
    "\226\130";
    "A\000B";
  ]

let expect_bad_text text use =
  let expected =
    if String.contains text '\000' then "Bui: Text must not contain NUL bytes."
    else "Bui: Use valid UTF-8 text."
  in
  match use () with
  | exception Invalid_argument message -> assert (message = expected)
  | _ -> failwith "Expected invalid display text to be rejected"

let fixed_widgets =
  [
    (fun text -> W.button ~text ~on_click:() ());
    (fun label ->
      W.checkbox ~label ~value:(V.const false) ~on_change:(fun _ -> ()) ());
    (fun label ->
      W.slider ~label ~min:0. ~max:1. ~value:(V.const 0.5)
        ~on_change:(fun _ -> ())
        ());
  ]

let with_view init update view use =
  Offscreen.with_view ~width:320 ~height:160 ~init ~update view use

let test_fixed_labels () =
  List.iter
    (fun text ->
      List.iter
        (fun make -> expect_bad_text text (fun () -> make text))
        fixed_widgets)
    invalid_texts

let test_mount_failure () =
  List.iter
    (fun text ->
      let label =
        W.column
          [
            W.button ~text:"Before invalid label" ~on_click:() ();
            W.label (V.const text);
          ]
      in
      let menu =
        W.menu_bar
          ~menus:[ ("Tools", [ Menu.action ~label:"Action" () ]) ]
          ~status:(V.const text) ()
      in
      List.iter
        (fun view ->
          let entered = ref false in
          expect_bad_text text (fun () ->
              with_view ()
                (fun () () -> App.Continue ())
                view
                (fun _ -> entered := true));
          assert (not !entered))
        [ label; menu ])
    invalid_texts

let test_model_failure () =
  let source = V.from_model Fun.id in
  let views =
    [
      (false, W.column [ W.label source ]);
      ( true,
        W.column
          [
            W.menu_bar
              ~menus:[ ("Tools", [ Menu.action ~label:"Action" "chosen" ]) ]
              ~status:source ();
          ] );
    ]
  in
  List.iter
    (fun text ->
      List.iter
        (fun (open_menu, view) ->
          with_view "Valid 日本語"
            (fun _ text -> App.Continue text)
            view
            (fun view ->
              if open_menu then Offscreen.click view ~x:12 ~y:10;
              assert (App.Inbox.post (Offscreen.inbox view) text);
              expect_bad_text text (fun () -> Offscreen.flush view);
              match Offscreen.rgb view with
              | exception Invalid_argument _ -> ()
              | _ -> failwith "A failed text refresh must invalidate the view"))
        views)
    invalid_texts

let test_window_title () =
  List.iter
    (fun title ->
      (* Validation must run before display discovery, even in a headless test. *)
      expect_bad_text title (fun () ->
          App.run ~title ~width:160 ~height:80 ~init:()
            ~update:(fun () () -> App.Quit)
            (W.label (V.const "Title"))))
    invalid_texts

let test_valid_text () =
  List.iter
    (fun text ->
      let children =
        W.label (V.const text) :: List.map (fun make -> make text) fixed_widgets
      in
      with_view ()
        (fun () () -> App.Continue ())
        (W.column ~spacing:0 children)
        (fun view -> assert (Bytes.length (Offscreen.rgb view) = 320 * 160 * 3)))
    [ ""; "ASCII"; "Zażółć gęślą jaźń"; "日本語 🙂" ];
  with_view ()
    (fun () () -> App.Continue ())
    (W.label (V.const "First line\n第二行"))
    (fun view -> assert (Bytes.length (Offscreen.rgb view) = 320 * 160 * 3))

let () =
  test_fixed_labels ();
  test_mount_failure ();
  test_model_failure ();
  test_window_title ();
  test_valid_text ();
  print_endline "BUI text validation tests passed"

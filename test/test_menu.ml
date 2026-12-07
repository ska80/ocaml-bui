open Bui
module M = Menu
module W = Widget
module S = Shortcut

let with_view ?shortcuts init update view use =
  Offscreen.with_view ?shortcuts ~width:320 ~height:200 ~init ~update view use

let open_menu t = Offscreen.click t ~x:12 ~y:10

let reset = S.make ~ctrl:true (S.Letter 'R')

let escape = S.make S.Escape

let test_actions () =
  let menu =
    W.menu_button
      ?icon:(Icon.of_name "PREFERENCES")
      ~text:"Actions"
      ~items:
        [
          M.action ?icon:(Icon.of_name "CANCEL") ~label:"Unavailable"
            ~enabled:false `Disabled;
          M.separator;
          M.action ?icon:(Icon.of_name "LOOP_BACK") ~label:"Reset"
            ~shortcut:reset `Reset;
          M.submenu
            ?icon:(Icon.of_name "FILE_FOLDER")
            ~label:"Unavailable submenu" ~enabled:false
            [ M.action ~label:"Hidden action" `Disabled ];
          M.submenu ~label:"More"
            [
              M.submenu
                ?icon:(Icon.of_name "PREFERENCES")
                ~label:"Tools"
                [
                  M.action ?icon:(Icon.of_name "ADD") ~label:"Nested action"
                    `Nested;
                ];
            ];
        ]
      ()
  in
  let view = W.column [ menu ] in
  let update events event = App.Continue (event :: events) in
  assert (S.label reset = "Ctrl+R");
  with_view [] update view (fun t ->
      Offscreen.keys t [ Chord reset ];
      assert (Offscreen.model t = []);
      open_menu t;
      Offscreen.keys t [ Down; Enter ];
      open_menu t;
      Offscreen.keys t [ Down; Down; Right; Down; Right; Down; Enter ];
      assert (Offscreen.model t = [ `Nested; `Reset ]);
      open_menu t;
      Offscreen.keys t [ Text "Hidden"; Enter ];
      assert (Offscreen.model t = [ `Nested; `Reset ]);
      Offscreen.keys t [ Escape; Text "Nested"; Enter ];
      assert (Offscreen.model t = [ `Nested; `Nested; `Reset ]));
  with_view
    ~shortcuts:[ (escape, `Escape); (reset, `Reset) ]
    [] update view
    (fun t ->
      open_menu t;
      Offscreen.keys t [ Chord reset; Chord escape ];
      assert (Offscreen.model t = []);
      Offscreen.keys t [ Chord reset; Chord escape ];
      assert (Offscreen.model t = [ `Escape; `Reset ]))

let test_remove_open_menu () =
  let hide = S.make ~ctrl:true (S.Letter 'd') in
  let view =
    W.keyed_column
      ~keys:(fun visible -> if visible then [ "menu" ] else [])
      ~item:(fun _ ->
        W.menu_button ~text:"Tools"
          ~items:
            [ M.submenu ~label:"More" [ M.action ~label:"Action" `Action ] ]
          ())
      ()
  in
  let update _ = function
    | `Hide -> App.Continue false
    | `Action -> failwith "Removed menu sent an action"
  in
  with_view
    ~shortcuts:[ (hide, `Hide) ]
    true update view
    (fun t ->
      (* Queue the removal while the menu is closed, then open it and its
       submenu before OCaml handles the removal. *)
      Offscreen.keys t [ Chord hide; Enter; Down; Right ];
      assert (not (Offscreen.model t));
      Offscreen.keys t [ Down; Enter ];
      assert (not (Offscreen.model t)))

let test_bar_actions_and_status () =
  let view =
    W.column ~padding:0 ~spacing:0
      [
        W.menu_bar
          ~menus:
            [
              ("A", [ M.action ~label:"Reset" `Reset ]);
              ("B", [ M.submenu ~label:"More" [ M.action ~label:"Run" `Run ] ]);
            ]
          ~status:
            (Value.from_model (fun events ->
                 Printf.sprintf "Actions: %d" (List.length events)))
          ();
      ]
  in
  let update events event = App.Continue (event :: events) in
  let right_pixels t =
    let rgb = Offscreen.rgb t in
    List.init 28 (fun y ->
        Bytes.sub_string rgb (((y * 320) + 160) * 3) (160 * 3))
  in
  with_view [] update view (fun t ->
      let initial = right_pixels t in
      Offscreen.click t ~x:12 ~y:14;
      Offscreen.keys t [ Down; Enter ];
      assert (Offscreen.model t = [ `Reset ]);
      assert (right_pixels t <> initial);
      Offscreen.click t ~x:12 ~y:14;
      Offscreen.move_pointer t ~x:50 ~y:14;
      assert (Offscreen.model t = [ `Reset ]);
      Offscreen.keys t [ Down; Right; Down; Enter ];
      assert (Offscreen.model t = [ `Run; `Reset ]))

let test_remove_open_bar () =
  let view =
    W.keyed_column ~padding:0
      ~keys:(fun visible -> if visible then [ "bar" ] else [])
      ~item:(fun _ ->
        W.menu_bar
          ~menus:
            [
              ("A", [ M.action ~label:"Run" `Run ]);
              ("B", [ M.submenu ~label:"More" [ M.action ~label:"Run" `Run ] ]);
            ]
          ())
      ()
  in
  let update _ = function
    | `Hide -> App.Continue false
    | `Run -> failwith "Removed menu bar sent an action"
  in
  with_view true update view (fun t ->
      Offscreen.click t ~x:50 ~y:14;
      assert (App.Inbox.post (Offscreen.inbox t) `Hide);
      (* Open the submenu in native input before handling the posted removal. *)
      Offscreen.keys t [ Down; Right ];
      assert (not (Offscreen.model t));
      Offscreen.keys t [ Down; Enter ];
      assert (not (Offscreen.model t)))

let test_hide_open_menu () =
  let menu =
    W.menu_button ~text:"Actions" ~items:[ M.action ~label:"Run" `Run ] ()
  in
  let view = W.column [ W.visible (Value.from_model fst) menu ] in
  let update (shown, runs) = function
    | `Show shown -> App.Continue (shown, runs)
    | `Run -> App.Continue (shown, runs + 1)
  in
  with_view (true, 0) update view (fun t ->
      let inbox = Offscreen.inbox t in
      let show shown =
        assert (App.Inbox.post inbox (`Show shown));
        Offscreen.flush t
      in
      open_menu t;
      show false;
      Offscreen.keys t [ Down; Enter ];
      assert (Offscreen.model t = (false, 0));
      show true;
      open_menu t;
      Offscreen.keys t [ Down; Enter ];
      assert (Offscreen.model t = (true, 1)))

let test_icons () =
  let snapshots ?button ?action ?submenu () =
    let menu =
      W.menu_button ?icon:button ~text:"Actions"
        ~items:
          [
            M.action ?icon:action ~label:"Run" ();
            M.submenu ?icon:submenu ~label:"More" [ M.action ~label:"Tool" () ];
          ]
        ()
    in
    with_view ()
      (fun () () -> App.Continue ())
      (W.column [ menu ])
      (fun t ->
        let button = Offscreen.rgb t in
        open_menu t;
        (button, Offscreen.rgb t))
  in
  let plain_button, plain_menu = snapshots () in
  let icon = Option.get (Icon.of_name "FILE_FOLDER") in
  let with_button_icon, _ = snapshots ~button:icon () in
  let _, with_action_icon = snapshots ~action:icon () in
  let _, with_submenu_icon = snapshots ~submenu:icon () in
  assert (not (Bytes.equal plain_button with_button_icon));
  assert (not (Bytes.equal plain_menu with_action_icon));
  assert (not (Bytes.equal plain_menu with_submenu_icon))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_validation () =
  expect_invalid (fun () -> M.action ~label:"-" ());
  expect_invalid (fun () -> M.action ~label:"" ());
  expect_invalid (fun () -> M.submenu ~label:"Submenu" []);
  expect_invalid (fun () -> W.menu_button ~text:"Empty" ~items:[] ());
  let entries = [ M.action ~label:"Run" () ] in
  expect_invalid (fun () -> W.menu_bar ~menus:[] ());
  expect_invalid (fun () -> W.menu_bar ~menus:[ ("", entries) ] ());
  expect_invalid (fun () -> W.menu_bar ~menus:[ ("File\nEdit", entries) ] ());
  expect_invalid (fun () ->
      W.menu_bar ~menus:[ ("A", entries); ("A", entries) ] ());
  expect_invalid (fun () -> W.menu_bar ~menus:[ ("Empty", []) ] ())

let () =
  test_actions ();
  test_remove_open_menu ();
  test_bar_actions_and_status ();
  test_remove_open_bar ();
  test_hide_open_menu ();
  test_icons ();
  test_validation ();
  print_endline "BUI menu tests passed"
